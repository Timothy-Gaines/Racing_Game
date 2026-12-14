extends RefCounted
## Fixed manual save slots. Only read small headers for the menu. The six
## traces are stored in separate compressed blocks, never executable objects.
const Heat=preload("res://heat.gd")
const Circuit=preload("res://circuit.gd")
const Setup=preload("res://setup.gd")
const Timing=preload("res://timing.gd")
const Physics=preload("res://simulation.gd")
const COUNT=3
const PICTURE=COUNT
const FEATURE="res://assets/last_light.k34"
const MAGIC=0x33585041
const BLOCK=8_000_000
const HEADER=196608
var folder:String
var slots=[{},{},{}]

func _init(path:String=""):
	folder=path
	refresh()

func path_at(index:int):
	return folder.path_join("race-%d.k34"%(index+1))

func refresh():
	if folder.is_empty():return
	for i in COUNT:
		var path=path_at(i)
		slots[i]={}
		if not FileAccess.file_exists(path):continue
		var f=FileAccess.open(path,FileAccess.READ)
		var card=header(f)
		slots[i]=card if card else {"unavailable":true}

static func digest(bytes):
	var ctx=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()

static func header(f):
	if not f or f.get_length()<72 or f.get_length()>50_000_000:return {}
	if f.get_32()!=MAGIC:return {}
	var size=f.get_32()
	if not size or size>HEADER:return {}
	var checksum=f.get_buffer(32)
	var raw=f.get_buffer(size)
	if raw.size()!=size or digest(raw)!=checksum:return {}
	var info=bytes_to_var(raw)
	if not info is Dictionary:return {}
	for key in ["course","round","level","day","laps","place","frames","winner"]:
		if info.get(key) is not int:return {}
	for key in ["duration","flag","time"]:
		var value=info.get(key)
		if value is not float or not is_finite(value) or value<=0. or value>2.e6:return {}
	if info.get("image") is not PackedByteArray:return {}
	if info.get("wet") is not bool or info.get("cup") is not bool:return {}
	if info.get("date") is not String or info.date.length()>24:return {}
	if info.laps<1 or info.laps>5 or info.frames<2 or info.frames>18000:return {}
	if info.course<0 or info.course>=Circuit.NAMES.size() or info.level<0 or info.level>2:return {}
	if info.round<0 or info.round>4 or info.day<0 or info.day>2:return {}
	if info.winner<0 or info.winner>=Heat.COUNT or info.place<1 or info.place>Heat.COUNT:return {}
	if info.get("drivers") is not Array or info.drivers.size()!=Heat.COUNT:return {}
	var rows=[]
	var expected=f.get_position()
	for d in info.drivers:
		if d is not Dictionary or d.get("setup") is not Dictionary:return {}
		for key in ["row","car_color","rims","livery","bytes","size"]:
			if d.get(key) is not int:return {}
		if d.row<0 or d.row>=Heat.COUNT or d.row in rows:return {}
		rows.append(d.row)
		if d.car_color<0 or d.car_color>7 or d.rims<0 or d.rims>3 or d.livery<0 or d.livery>2:return {}
		if d.get("hash") is not PackedByteArray or d.hash.size()!=32:return {}
		if d.size<1 or d.size>BLOCK or d.bytes<1 or d.bytes>BLOCK:return {}
		expected+=d.size
		for key in ["best","finished","top","progress"]:
			if d.get(key) is not float or not is_finite(d[key]):return {}
		if d.get("laps") is not Array or d.laps.size()>5:return {}
		for lap in d.laps:
			if lap is not float or lap<=.0 or not is_finite(lap):return {}
	if expected!=f.get_length():return {}
	return info

func save(index:int,race,day:int) -> bool:
	if not race.classified or not race.can_watch() or race.archive or index<0 or index>=COUNT:return false
	if folder.is_empty():return false
	var user=race.entries[0]
	var info={
		"date":Time.get_datetime_string_from_system(false,true).left(16),
		"image":race.thumbnail,"course":race.track.course,"level":race.difficulty,"laps":race.count_laps,
		"wet":race.cars[0].wet,"day":day,"cup":race.team,"round":race.heat,
		"place":user.place,"winner":race.order[0].id,"time":user.finished,"flag":race.flag_time,
		"duration":race.elapsed,"frames":user.history.frames.size(),"drivers":[]
	}
	var payload=[]
	for e in race.entries:
		var raw=var_to_bytes(e.history.frames)
		var data=raw.compress(FileAccess.COMPRESSION_ZSTD)
		if raw.size()>BLOCK or data.is_empty() or data.size()>BLOCK:return false
		info.drivers.append({"row":e.row,"car_color":e.car_color,"rims":e.rims,"livery":e.livery,
			"setup":race.cars[e.id].t.duplicate(),"best":e.best,"finished":e.finished,"progress":e.progress,
			"laps":e.laps.duplicate(),"top":e.top,"hash":digest(data),"size":data.size(),"bytes":raw.size()})
		payload.append(data)
	var target=path_at(index)
	var f=FileAccess.open(target+".tmp",FileAccess.WRITE)
	if not f:return false
	var meta=var_to_bytes(info)
	f.store_32(MAGIC)
	f.store_32(meta.size())
	f.store_buffer(digest(meta))
	f.store_buffer(meta)
	for section in payload:f.store_buffer(section)
	f.flush()
	var good=f.get_error()==OK
	f.close()
	if not good:return false
	# Check the finished temporary file before replacing a previous recording.
	var check=FileAccess.open(target+".tmp",FileAccess.READ)
	if not header(check):return false
	check.close()
	if DirAccess.rename_absolute(target+".tmp",target)!=OK:return false
	slots[index]=info
	race.saved=index
	return true

func read(index:int):
	var feature=index==PICTURE
	if not feature and (index<0 or index>=COUNT or folder.is_empty() or not slots[index]):return {}
	var f=FileAccess.open(FEATURE if feature else path_at(index),FileAccess.READ)
	var info=header(f)
	if not info:return {}
	var master=[]
	for d in info.drivers:
		var data=f.get_buffer(d.size)
		if data.size()!=d.size or digest(data)!=d.hash:return {}
		var raw=data.decompress(d.bytes,FileAccess.COMPRESSION_ZSTD)
		if raw.size()!=d.bytes:return {}
		var samples=bytes_to_var(raw)
		if samples is not Array or samples.size()!=info.frames:return {}
		var previous=-1.
		for k in samples.size():
			var frame=samples[k]
			if frame is not PackedFloat32Array or frame.size()!=Timing.FRAME_WIDTH:return {}
			if frame[0]<previous or (master and frame[0]!=master[k][0]):return {}
			previous=frame[0]
			for v in frame:
				if not is_finite(v) or absf(v)>1.e8:return {}
		if samples[0][0]!=0. or absf(previous-info.duration)>.25:return {}
		if master.is_empty():master=samples
		d.frames=samples
	info.saved=index
	return info

static func restore(info:Dictionary,path,history):
	var driver=info.drivers[0]
	var sim=Physics.new(path,Setup.validated(driver.setup),info.wet)
	var grid=range(Heat.COUNT)
	for i in Heat.COUNT:grid[info.drivers[i].row]=i
	var race=Heat.new(path,sim,history,info.laps,info.level,driver.row,info.round,grid,Setup.model_of(info.drivers[1].setup)!=sim.model)
	race.showcase=info.saved==PICTURE
	race.classified=true
	race.archive=true
	race.saved=info.saved
	race.thumbnail=info.image
	race.elapsed=info.duration
	race.flag_time=info.flag
	race.phase=Heat.FLAG
	for e in race.entries:
		var d=info.drivers[e.id]
		e.history.frames=d.frames
		e.car_color=d.car_color
		e.rims=d.rims
		e.livery=d.livery
		e.finished=d.finished
		e.laps=d.laps
		e.best=d.best
		e.progress=d.progress
		e.top=d.top
		if e.id>0:race.cars[e.id]=Physics.new(path,Setup.validated(d.setup),info.wet)
		race.place(race.cars[e.id],e.progress,.0)
	race.update_positions()
	return race
