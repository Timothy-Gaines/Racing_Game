extends RefCounted
## The game only reads and writes its own Godot user data directory.
const Setup=preload("res://setup.gd")
const Timing=preload("res://timing.gd")
const Circuit=preload("res://circuit.gd")
const Cup=preload("res://cup.gd")
var cups=[]
var model:=0
var garages=[]
var mixed:=true
const SECTIONS=["garage","solis"]
const RECORDS=["stats","solis_stats"]
const SEASONS=["cup","solis_cup"]
const SEATS=["seat","solis_seat"]
var race_level:=1
var race_laps:=2
var race_slot:=4
var library
var settings_path:String
var replay_path:String
var transient:bool
var tune:=Setup.validated()
var slots:=[{},{},{}]
var paint:=0
var rims:=0
var graphics:=0
var course:=0
var peaks:=[0.,0.,0.,0.,0.,0.]
# Speeds in ConfigFile use decimal text. Canonical millikilometres/hour
# avoid a one-bit parser round-off making a reloaded record look different.
var peak:=0.:
	set(value):
		peak=roundi(clampf(value,0.,500.)*1000.)/1000. if is_finite(value) else 0.
var best:=0.
var best_speed:=0.
var best_sectors:=[]
var best_setup:={}
var best_trace:=[]
var volume:=.66
var turbo_volume:=.18
var muted:=false
var rain:=true
var ghost_on:=true
var line_on:=false
var units:=1
var quality:=1
const RENDER_SCALE=[.70,.85,1.,1.25]
var resolution:=2
var daylight:=0
var wet:=false
var conditions:={}
# Label, key, minimum, maximum, default, suffix.
const SEAT=[
	["Vertical field of view","fov",51,78,65,"°"],
	["Seat height","up",-42,48,0," mm"],
	["Seat forward","forward",-73,72,0," mm"],
	["View pitch","pitch",-15,-4,-9,"°"],
	["Look into turns","apex",0,100,54,"%"],
	["Head motion","motion",0,100,65,"%"]
]
var seat:={"instruments":0}
var camera:=0
var laps:=[]
var dirty:=false

func _init(testing:bool=false,directory:String="user://"):
	transient=testing
	mixed=not testing
	library=preload("res://race_library.gd").new("" if testing else directory)
	settings_path=directory.path_join("alpine-v1.ini")
	var c=ConfigFile.new()
	var saved=not testing and c.load(settings_path)==OK
	for id in SECTIONS.size():garages.append(read_car(c,id))
	if saved:
		model=clampi(int(c.get_value("settings","model",0)),0,1)
		mixed=bool(c.get_value("race","mixed",true))
		race_level=clampi(int(c.get_value("race","difficulty",1)),0,2)
		race_laps=clampi(int(c.get_value("race","laps",2)),1,5)
		race_slot=clampi(int(c.get_value("race","grid",4)),0,5)
		course=clampi(int(c.get_value("settings","course",0)),0,Circuit.NAMES.size()-1)
		volume=clampf(float(c.get_value("settings","volume",.66)),0.,1.)
		turbo_volume=clampf(float(c.get_value("settings","turbo_volume",.18)),0.,1.)
		rain=bool(c.get_value("settings","rain",true))
		muted=bool(c.get_value("settings","muted",false))
		ghost_on=bool(c.get_value("settings","ghost",true))
		line_on=bool(c.get_value("settings","guide",false))
		units=clampi(int(c.get_value("settings","units",1)),0,1)
		quality=clampi(int(c.get_value("settings","quality",1)),0,2)
		resolution=clampi(int(c.get_value("settings","resolution",2)),0,RENDER_SCALE.size()-1)
		daylight=clampi(int(c.get_value("settings","daylight",0)),0,2)
		wet=bool(c.get_value("settings","wet",false))
		camera=clampi(int(c.get_value("settings","view",0)),0,3)
	activate(model)
	restore_condition()

static func default_seat(id:int)->Dictionary:
	var adjustment={"instruments":0}
	for row in SEAT:adjustment[row[1]]=row[4]
	if id==Setup.SOLIS:
		adjustment.fov=61
		adjustment.pitch=-12
	return adjustment

static func read_car(c:ConfigFile,id:int):
	var key=SECTIONS[id]
	var data=c.get_value(key,"setup",{})
	if not data is Dictionary:data={}
	var base=Setup.validated(data.merged({"model":id},true))
	# Upgrade untouched road cars once. Respect custom setups, stored slots
	# and any explicit return to Factory after the upgrade.
	if not c.has_section_key(key,"track_defaults") and base==Setup.preset(id):
		base=Setup.preset(id,"Track")
	var saved=[{},{},{}]
	for i in saved.size():
		var slot=c.get_value(key,"preset%d"%i,{})
		if slot is Dictionary and slot.get("tune") is Dictionary:
			saved[i]={"tune":Setup.validated(slot.tune.merged({"model":id},true)),
				"paint":clampi(int(slot.get("paint",0)),0,7),"rims":clampi(int(slot.get("rims",0)),0,3),
				"graphics":clampi(int(slot.get("graphics",0)),0,2)}
	var v=id==Setup.SOLIS
	var field=SEATS[id]
	var view=default_seat(id)
	for row in SEAT:view[row[1]]=clampi(int(c.get_value(field,row[1],view[row[1]])),row[2],row[3])
	view.instruments=clampi(int(c.get_value(field,"instruments",0)),0,1)
	var divisions=[Cup.new(0),Cup.new(1),Cup.new(2)]
	for i in divisions.size():divisions[i].read(c.get_value(SEASONS[id],"series_%d"%i,{}))
	var speeds=[]
	for i in Circuit.NAMES.size()*2:
		var name="peak" if i==0 else "peak_%d"%i
		speeds.append(clampf(float(c.get_value(RECORDS[id],name,0.)),0.,500.))
	return {"tune":base,"slots":saved,"cups":divisions,"seat":view,"peaks":speeds,"conditions":{},
		"paint":clampi(int(c.get_value(key,"paint",6 if v else 0)),0,7),
		"rims":clampi(int(c.get_value(key,"rims",1 if v else 0)),0,3),
		"graphics":clampi(int(c.get_value(key,"graphics",0)),0,2)}

func retain():
	peaks[category()]=peak
	garages[model]={"tune":tune,"slots":slots,"cups":cups,"seat":seat,"peaks":peaks,"conditions":conditions,
		"paint":paint,"rims":rims,"graphics":graphics}

func garage(id:int):
	if id==model:retain()
	return garages[id]

func activate(id:int):
	model=id
	var state=garages[model]
	tune=state.tune
	slots=state.slots
	paint=state.paint
	rims=state.rims
	graphics=state.graphics
	peaks=state.peaks
	cups=state.cups
	seat=state.seat
	conditions=state.conditions

func store_condition():
	conditions[category()]=[best,best_speed,best_sectors,best_setup,best_trace,laps]
	retain()

func select_car(id:int):
	if id==model or id<0 or id>=garages.size():return
	store_condition()
	activate(id)
	restore_condition()
	if not transient:save()

func category() -> int:
	return course*2+int(wet)

func select_surface(water:bool):
	select_route(course,water)

func select_route(index:int,water:bool):
	index=clampi(index,0,Circuit.NAMES.size()-1)
	if index==course and wet==water:return
	store_condition()
	course=index
	wet=water
	restore_condition()
	if not transient:save()

func restore_condition():
	peak=peaks[category()]
	var state=conditions.get(category(),[0.,0.,[],{},[],[]])
	best=state[0]
	best_speed=state[1]
	best_sectors=state[2]
	best_setup=state[3]
	best_trace=state[4]
	laps=state[5]
	if not transient:load_record()

func load_record():
	replay_path=settings_path.get_base_dir().path_join(Circuit.FILES[course]+("-solis" if model else "")+("-wet" if wet else "")+".lap")
	if conditions.has(category()):return
	if not FileAccess.file_exists(replay_path):return
	var f=FileAccess.open(replay_path,FileAccess.READ)
	if not f or f.get_length()>17_000_000:return
	var record=f.get_var(false)
	f.close()
	if not record is Dictionary:return
	if not record.has_all(["time","peak","sectors","trace","setup"]):return
	if not record.setup is Dictionary or not record.trace is Array:return
	if Setup.model_of(record.setup)!=model:return
	if not record.sectors is Array or record.sectors.size()!=3:return
	if record.time is not float or record.time<=0 or not is_finite(record.time):return
	if record.peak is not float or not is_finite(record.peak):return
	for split in record.sectors:
		if split is not float or not is_finite(split):return
	if record.trace.size()>36000:return
	var previous=-1.
	var width=0
	for frame in record.trace:
		if not frame is PackedFloat32Array or not frame.size() in [10,Timing.CLASSIC_WIDTH,Timing.THERMAL_WIDTH,Timing.FRAME_WIDTH]:return
		if width>0 and frame.size()!=width:return
		width=frame.size()
		for value in frame:
			if not is_finite(value):return
		if frame[0]<previous or frame[0]>record.time+.015:return
		previous=frame[0]
	best=record.time
	best_speed=record.peak
	best_setup=Setup.validated(record.setup)
	best_sectors=record.sectors
	best_trace=record.trace

func has_replay() -> bool:
	return best_trace.size()>1 and best_trace[0].size() in [Timing.CLASSIC_WIDTH,Timing.THERMAL_WIDTH,Timing.FRAME_WIDTH]

func store_setup(i:int,custom:Dictionary,paint_id:int,wheels:int=0,vinyl:int=0):
	var shelf=garage(Setup.model_of(custom)).slots
	shelf[i]={"tune":Setup.validated(custom),"paint":clampi(paint_id,0,7),"rims":clampi(wheels,0,3),"graphics":clampi(vinyl,0,2)}
	save()

func save():
	if transient:return
	var c=ConfigFile.new()
	retain()
	c.set_value("settings","model",model)
	c.set_value("race","mixed",mixed)
	for id in garages.size():
		var state=garages[id]
		var section=SECTIONS[id]
		c.set_value(section,"setup",state.tune)
		c.set_value(section,"track_defaults",true)
		for k in ["paint","rims","graphics"]:c.set_value(section,k,state[k])
		for i in state.slots.size():c.set_value(section,"preset%d"%i,state.slots[i])
		for i in state.cups.size():c.set_value(SEASONS[id],"series_%d"%i,state.cups[i].write())
		for k in state.peaks.size():c.set_value(RECORDS[id],"peak" if k==0 else "peak_%d"%k,state.peaks[k])
		for key in state.seat:c.set_value(SEATS[id],key,state.seat[key])
	c.set_value("race","difficulty",race_level)
	c.set_value("race","laps",race_laps)
	c.set_value("race","grid",race_slot)
	c.set_value("settings","course",course)
	c.set_value("settings","volume",volume)
	c.set_value("settings","turbo_volume",turbo_volume)
	c.set_value("settings","muted",muted)
	c.set_value("settings","rain",rain)
	c.set_value("settings","ghost",ghost_on)
	c.set_value("settings","guide",line_on)
	c.set_value("settings","units",units)
	c.set_value("settings","quality",quality)
	c.set_value("settings","resolution",resolution)
	c.set_value("settings","daylight",daylight)
	c.set_value("settings","wet",wet)
	c.set_value("settings","view",camera)
	var err=c.save(settings_path+".tmp")
	if err==OK:err=DirAccess.rename_absolute(settings_path+".tmp",settings_path)
	if err!=OK:push_warning("Could not save settings (%d)"%err)
	dirty=err!=OK

func record_lap(time:float,top:float,sectors:Array,frames:Array,setup:Dictionary,valid:bool) -> bool:
	var summary={"time":time,"peak":top,"sectors":sectors,"setup":setup.duplicate(),"valid":valid}
	# Keep only compact curves for the six visible laps. Full recordings
	# remain exclusive to the best lap, exactly as before.
	if valid and frames.size()>1:summary.curve=preload("res://lap_data.gd").recent(frames,time)
	laps.push_front(summary)
	if laps.size()>6:laps[6].erase("curve")
	if laps.size()>40:laps.pop_back()
	if dirty:save()
	if not valid or (best>0. and time>=best):return false
	best=time
	best_speed=top
	best_sectors=sectors
	best_trace=frames
	best_setup=setup.duplicate()
	if not transient:
		var f=FileAccess.open(replay_path+".tmp",FileAccess.WRITE)
		if not f:
			push_warning("Could not write best lap")
			return true
		f.store_var({"time":best,"peak":best_speed,"sectors":best_sectors,"trace":best_trace,"setup":best_setup})
		f.flush()
		var ok=f.get_error()==OK
		f.close()
		if not ok or DirAccess.rename_absolute(replay_path+".tmp",replay_path)!=OK:
			push_warning("Could not replace saved best lap")
	return true

func displayed_speed(kph:float) -> int:
	return roundi(kph*.621371 if units==1 else kph)

func unit_name() -> String:
	return "MPH" if units else "KM/H"
