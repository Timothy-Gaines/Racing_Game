extends SceneTree
## Director's qualifying tool. Choose a close contest from actual races,
## then export the race at the physics rate with its own in-game replay.
const Race=preload("res://heat.gd")
const Circuit=preload("res://circuit.gd")
const Physics=preload("res://simulation.gd")
const Setup=preload("res://setup.gd")
const Profile=preload("res://profile.gd")
const Timing=preload("res://timing.gd")
const Pilot=preload("res://pilot.gd")
const GRID=[[2,3,0,1,4,5],[4,2,3,0,1,5],[0,2,5,1,4,3],[2,0,3,4,5,1],[3,4,2,1,0,5],[4,3,0,2,1,5],[5,4,1,3,0,2],[2,3,1,0,5,4]]
const COLORS=[0,6,2,5,3,7]
const WHEELS=[0,1,2,3,2,0]
var path=Circuit.new(Circuit.MESA)
var stats=Profile.new(true)
var root_dir=ProjectSettings.globalize_path("res://../output/reel").simplify_path()
var stream:FileAccess
var count=0
var green=0
var recording=false
# Like a pair of precision drivers on a closed set, the two leads have
# separate lines and target paces on the shot list. They can only steer,
# accelerate or brake. No position, velocity or finishing order override.
class PicturePilot extends Pilot:
	var index=0
	var phase=.0
	var final_push=.0
	var boost_zone=.0
	var margin=.0
	func plan(s,cars:Array,skip:Array,clock:float):
		var m=s.last_distance
		var other=cars[1-index]
		var station=int(s.road.x)
		var speed=maxf(.0,s.u)
		var aim=(station+roundi((9.+speed*.706)/path.STEP))%path.count
		var line=ideal[aim]+.44*sin(m*.009)
		var side=-1. if not index else 1.
		var lead=m-other.last_distance
		var battling=1.-smoothstep(9.,22.,lead)
		var separation=1.862+.524*cos(.008*m+phase)
		var guard=maxf(1.723,separation)+.539*smoothstep(.002,.01,absf(path.curvature[aim]))
		var center=smoothstep(11.,22.,-lead)*(1.-smoothstep(283.,468.,m))
		if lead<0 and m>495.:center=smoothstep(18.,27.,-lead)
		var gap=mix_width(guard,battling,center)
		target=clampf(line+side*gap,-4.,4.)
		target=lerpf(side*3.,target,smoothstep(34.,178.,m))
		# The drivers alternate an early and a late brake point. At the
		# bottom of the return leg both go flat out to the timing beam.
		var zone=sin(.00382*m+phase)+.323*sin(.0082*m-.81)
		var attack=clampf(zone,-1.,1.)*side
		var reserve=smoothstep(465.,529.,m)*(1.-smoothstep(5240.,5390.,m))
		var objective=speed_limit[(station+3)%path.count]
		var turn=path.curvature[aim]
		objective*=clampf(1.-.53*turn*lane,.924,1.064)
		var pace_favor=clampf(lead*.083,-1.,1.)
		var adjustment=reserve*minf(.023,margin*attack-pace_favor*.064)
		desired_speed=objective*(1.+adjustment)
		power=clampf(1.+minf(.0,attack*.13-pace_favor*.06)*reserve,.72,1.)
		if m>5300:
			power=clampf(.949+side*final_push,.818,1.)
			desired_speed=minf(85.,desired_speed+9.*smoothstep(5440.,5780.,m))
		if m<500.:
			power=clampf(.976+side*boost_zone,.852,1.)
		var lateral_rate=s.u*sin(s.heading-s.road.z)+s.v*cos(s.heading-s.road.z)
		var excursion=absf(s.road.y+clampf(lateral_rate*.61,-4.8,4.8))
		if excursion>3.99:desired_speed*=clampf(1.-.09*(excursion-3.99),.48,1.)
		if clock<delay:desired_speed=0.
	func mix_width(base:float,close:float,wake:float)->float:
		return lerpf(.0,base,close)*(1.-wake)
const LABELS=["progress","x","z","height","heading","road_pitch","bank","heave","pitch","roll","steer","u","v","accel","lateral","gas","brake","rpm","gear","boost","clutch","traction","cut","exhaust_age","exhaust_peak","lane","draft","curb","slip","impact"]
const HUB=["height","alignment","camber","rotation","omega","disc","load","scrub"]
var log_series=[]
var master=[]
func _init():
	var args=OS.get_cmdline_user_args()
	var number=1
	var n=1
	var stride=1
	recording="--tape" in args
	for flag in args:
		if flag.begins_with("--take="):number=flag.get_slice("=",1).to_int()
		if flag.begins_with("--runs="):n=flag.get_slice("=",1).to_int()
		if flag.begins_with("--stride="):stride=flag.get_slice("=",1).to_int()
	if recording:n=1
	DirAccess.make_dir_recursive_absolute(root_dir)
	for i in n:
		if not run(number+i*stride):quit(1);return
	quit(0)

func emit_sample(race):
	var block=PackedFloat32Array()
	for e in race.entries:
		var s=race.cars[e.id]
		block.append_array(PackedFloat32Array([e.progress,s.pos.x,s.pos.y,s.height,s.heading,s.incline.x,s.incline.z,
			s.heave,s.pitch,s.roll,s.steer,s.u,s.v,s.ax,s.ay,s.gas,s.braking,s.rpm,s.gear,s.boost,s.clutch,s.throttle_limit,
			float(s.cut),s.exhaust_age,s.exhaust_peak,s.road.y,s.draft,s.on_kerb,s.slip,s.impact]))
		for i in 4:
			block.append_array(PackedFloat32Array([s.wheel_height(i),s.alignment[i],s.camber[i],s.wheel_angle[i],
				s.wheel_speed[i],s.disc_temp[i],s.loads[i],s.slip_level[i]]))
	stream.store_buffer(block.to_byte_array())
	count+=1

func run(number:int) -> bool:
	var rng=RandomNumberGenerator.new()
	rng.seed=1658+number*798
	var timer=Timing.new(path,stats)
	var staged=number>=100
	var grid=[0,1,2,3,4,5] if staged else GRID[number%GRID.size()]
	var race=Race.new(path,Physics.new(path),timer,1,2,grid.find(0),0,grid,true)
	race.capture=recording
	var lineup=[]
	var tune0=Setup.preset(0,"Qualifying")
	tune0.engine=[125,130,135,140][rng.randi_range(0,3)]
	tune0.boost=[1.35,1.45,1.60,1.70][rng.randi_range(0,3)]
	var pace0=rng.randf_range(1.061,1.111)
	var pace1=pace0+rng.randf_range(-.024,.027)
	var phi=rng.randf_range(.0,TAU)
	var charge=rng.randf_range(-.126,.096)
	var launch=rng.randf_range(-.081,.061)
	var change=rng.randf_range(.035,.066)
	for e in race.entries:
		var i=e.id
		var lane=1. if e.row%2 else -1.
		var tune=Setup.preset(i%2,"Qualifying")
		var pace=pace0 if i==0 else pace1
		if i>1:
			pace=pace0+rng.randf_range(-.112,-.064)
			if i%2:tune.engine=rng.randi_range(18,23)*5
			else:tune.engine=rng.randi_range(23,27)*5
			tune.incidence=rng.randi_range(6,13)
			if i==2:tune.wing=0
			if i==5:tune.wing=0
		elif i==0:tune=tune0
		else:tune.engine=rng.randi_range(21,24)*5
		if staged and i<2:
			pace=pace0
			if not i:
				tune.engine=135
				tune.boost=1.57
			else:tune.engine=110
		var a=Physics.new(path,tune,false)
		race.place(a,e.grid,lane*3.)
		race.cars[i]=a
		e.car_color=COLORS[i]
		e.rims=WHEELS[i]
		e.livery=1 if i in [0,1] else 2
		var offset=lane*rng.randf_range(.07,.46)
		var response=rng.randf_range(.048,.181)
		e.pilot=Pilot.new(path,pace,false,offset,1.,response)
		if staged and i<2:
			e.pilot=PicturePilot.new(path,pace,false,offset,1.,response)
			e.pilot.index=i
			e.pilot.phase=phi
			e.pilot.final_push=charge
			e.pilot.boost_zone=launch
			e.pilot.margin=change
		# Preserve the exact film take's original steering version. New
		# races use the revised side-by-side controller in pilot.gd.
		a.legacy_tires=true
		e.pilot.anticipate=false
		e.pilot.lane=lane*3.
		e.pilot.target=e.pilot.lane
		lineup.append({"id":i,"model":i%2,"paint":e.car_color,"rims":e.rims,"graphics":e.livery,"grid":e.row,
			"number":Race.NUMBERS[i],"name":Race.NAMES[i],"setup":a.t,"pace":pace,"bias":offset,"reaction":response})
	if recording:
		stream=FileAccess.open(root_dir.path_join("red-mesa.f32"),FileAccess.WRITE)
		if not stream:return false
		for frame in 120:
			emit_sample(race)
	var lead=race.order[0].id
	var wins=[]
	var swaps=0
	var pair=0
	var duel=0
	var nearest=0
	var prev=signf(race.entries[1].progress-race.entries[0].progress)
	var last_pass=.0
	var misses=0
	var far=0.
	while race.phase!=Race.LIVE:
		if recording:emit_sample(race)
		race.step(1.,0.,0.,0.,true)
	green=count
	for step in 24000:
		if recording:emit_sample(race)
		if race.phase==Race.FLAG:
			if race.order[-1].finished>0. and race.elapsed>race.order[-1].finished+2.8:break
			race.advance(.0,.0,.0,.0,true)
		else:race.step(1.,.0,.0,.0,true)
		if step%12==0:
			var gap=race.entries[1].progress-race.entries[0].progress
			if absf(gap)<24.:pair+=1
			if absf(gap)<4.81:duel+=1
			if race.order[0].progress-race.order[1].progress<8.:nearest+=1
			if absf(gap)>1.25 and signf(gap)!=prev:
				prev=signf(gap)
				swaps+=1
				last_pass=race.elapsed
			if lead!=race.order[0].id:
				lead=race.order[0].id
				wins.append([lead,snappedf(race.elapsed,.1)])
			if recording:
				log_series.append([step]+race.entries.map(func(e):return snappedf(e.progress,.01)))
			for car in race.cars:far=maxf(far,absf(car.road.y))
		if race.phase==Race.FLAG and not recording and race.order[-1].finished>0.:break
	for e in race.entries:
		misses+=int(e.finished<=.0)+e.penalties+e.recoveries
	var finish=race.entries.map(func(e):return snappedf(e.finished,.001))
	var result={"take":number,"time":finish,"order":race.order.map(func(e):return e.id),"gap":snappedf(absf(finish[0]-finish[1]),.001),
		"not_clean":misses,"lead":wins,"pair":pair,"duel":duel,"near":nearest,"passes":swaps,"last":snappedf(last_pass,.1),
		"contacts":race.impacts,"edge":snappedf(far,.01),"hit":snappedf(race.entries.map(func(e):return e.peak_hit).max(),.01)}
	print("TAKE ",JSON.stringify(result))
	if not recording:return true
	stream.close()
	if misses or count<green:return false
	race.update_positions()
	race.classified=true
	if race.ticks%race.recording_step:race.snapshot()
	var library=preload("res://race_library.gd").new(root_dir)
	if not library.save(0,race,1):return false
	var stored=library.read(0)
	if stored.is_empty():return false
	for e in race.entries:
		if stored.drivers[e.id].frames!=e.history.frames or stored.drivers[e.id].setup.model!=e.id%2:return false
	result.merge({"lineup":lineup,"green":green,"samples":count,"hz":120,"channels":LABELS,"hub":HUB,"series":log_series,"meters":path.length})
	var f=FileAccess.open(root_dir.path_join("red-mesa.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(result))
	f.close()
	print("Camera negative ",count," frames per car, start ",green," archive ",stored.frames," frames per car.")
	return true
