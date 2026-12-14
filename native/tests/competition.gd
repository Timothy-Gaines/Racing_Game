extends SceneTree
## Headless competition tests. All disk writes go to an isolated test folder.
const Profile=preload("res://profile.gd")
const Circuit=preload("res://circuit.gd")
const Physics=preload("res://simulation.gd")
const Timing=preload("res://timing.gd")
const Player=preload("res://lap_player.gd")
const Setup=preload("res://setup.gd")
const Heat=preload("res://heat.gd")
const Cup=preload("res://cup.gd")
const Pair=preload("res://contact_pair.gd")
var ok:=0
var fail:=0
var courses=[]
var scratch=Profile.new(true)

func check(condition:bool,what:String):
	if condition:ok+=1
	else:
		fail+=1
		push_error(what)

func field(track=0,wet=false,tune={},laps=1,level=1,grid=4,round_id=0,seed_order=[]):
	var path=courses[track]
	return Heat.new(path,Physics.new(path,tune,wet),Timing.new(path,scratch),laps,level,grid,round_id,seed_order)

func _init():
	for i in Circuit.NAMES.size():courses.append(Circuit.new(i))
	map_data()
	racing()
	drafting()
	aero()
	checkpoints()
	history()
	analysis()
	season()
	ignition()
	film()
	print("Competition tests   %d passed, %d failed"%[ok,fail])
	quit(0 if not fail else 1)

func map_data():
	var p=courses[2]
	check(p.desert and p.count==2963 and absf(p.length-5925.9)<.15,"Red Mesa survey length")
	check(p.BENDS.size()==14 and p.samples[0].length()<.01,"Mesa bends and grid")
	check(p.in_tunnel(Vector2(2,-249))>.6 and p.in_tunnel(Vector2(0,-310))==.0,"Vault over racing line")
	var worst=0.
	var highest=-INF
	var low=INF
	var gap=.0
	for i in p.count:
		var a=p.point(i,0)
		var b=p.point(i+1,0)
		highest=maxf(highest,a.y)
		low=minf(low,a.y)
		worst=maxf(worst,absf(b.y-a.y)/p.STEP)
		if absf(p.samples[i].x)<7.22 and absf(p.samples[i].y)<149.:gap=maxf(gap,absf(a.y))
	check(worst<.108 and highest-low>60.,"No discontinuous elevation on the mesa")
	check(gap<.01,"Start line and staging surface are level")
	for turn in p.BENDS:
		var corner=turn[2]
		var t=p.project(p.samples[corner]+p.right[corner]*2.4,corner)
		check(absf(t.y-2.4)<.033,"Position at "+turn[3])
	print("Mesa length %.3f m, %d turns, %.1f m elevation span, peak grade %.1f%%"%[p.length,p.BENDS.size(),highest-low,100.*worst])

func racing():
	for slot in Heat.COUNT:
		var r=field(0,false,{},1,1,slot)
		check(r.order[slot].id==0 and r.entries[0].place==slot+1,"Grid P%d"%[slot+1])
		for i in Heat.COUNT:
			check(absf(r.entries[i].progress+5.492+6.92*(r.entries[i].row>>1)+(3.43 if r.entries[i].row%2 else .0))<.0002,"Box alignment")
		if slot!=2:continue
		var at=r.cars[0].pos
		for k in 120:r.step(.0,.0,.0)
		check(r.phase==Heat.GRID and r.elapsed==0.,"No idle time penalty")
		var lights=[]
		for k in 420:
			r.step(1.,.0,.0)
			if r.light_step not in lights:lights.append(r.light_step)
		check(lights==[1,2,3,4,5] and r.cars[0].pos==at and r.cars[0].rpm>3400.,"Launch lights and limiter")
		while r.phase==Heat.LIGHTS:r.step(1.,.0,.0)
		check(r.elapsed==0. and r.phase==Heat.LIVE and r.entries[0].history.frames.size()==1,"Green clock")
		for i in 322:r.step(1.,.0,.0)
		check(r.cars[0].speed_kph>38. and r.timing.time>2.,"Keyboard launch")
		var old=r.entries[0].progress
		r.recover()
		check(r.skip[0]>3. and r.cars[0].last_distance==old and r.cars[0].speed_kph<.01,"Recovery position and grace interval")
		for i in 800:r.step(.0,.0,.0)
		check(r.skip[0]==0. and r.order[5].id==0,"Recovery auto-reengages and AI can pass a stopped car")
		check(r.timing.profile.best==0. and r.timing.profile.laps.is_empty(),"No time trial contamination")

func drafting():
	var race=field()
	var a=race.cars[0]
	var b=race.cars[1]
	race.place(a,-14.,0.)
	race.place(b,.0,.0)
	a.u=44.
	b.u=46.
	var wake=Pair.tow(a,b)
	check(wake>.9 and Pair.tow(b,a)==.0,"Direction of slipstream")
	race.place(b,.0,4.)
	check(Pair.tow(a,b)==0.,"Outside the wake")
	race.place(b,67.,0.)
	check(Pair.tow(a,b)==0.,"Distant driver has no effect")
	race.place(a,2.,.0)
	race.place(b,6.56,.0)
	# The road normal can change even over a few metres. Impose
	# an exactly collinear hit before testing an offset one.
	b.heading=a.heading
	b.pos=a.pos+Vector2.from_angle(a.heading).orthogonal()*4.56
	a.u=40.
	b.u=30.
	var speed=Pair.solve(a,b)
	check(absf(speed-10.)<.01 and a.u<b.u,"Closing speed and separation")
	check(absf(a.u+b.u-70.)<.001 and a.u*a.u+b.u*b.u<2500.,"Momentum and kinetic energy")
	check(absf(a.yaw)+absf(b.yaw)<.002,"No torque in a centre hit")
	var before=Pair.velocity(a)+Pair.velocity(b)
	race.place(b,6.54,.576)
	a.u=37.
	b.u=30.
	before=Pair.velocity(a)+Pair.velocity(b)
	Pair.solve(a,b)
	check(absf(a.yaw)>.013 and (Pair.velocity(a)+Pair.velocity(b)).distance_to(before)<.001,"Off-centre impulse")
	race.place(a,10.,1.)
	race.place(b,10.,5.)
	check(Pair.solve(a,b)<.0,"Clear side-by-side")


func aero():
	var stock=Setup.aero(Setup.validated())
	var lip=Setup.aero(Setup.validated({"splitter":1}))
	var attack=Setup.aero(Setup.validated({"splitter":2}))
	var gt=Setup.aero(Setup.validated({"wing":1,"incidence":0}))
	var steep=Setup.aero(Setup.validated({"wing":1,"incidence":16}))
	var data=Setup.validated({"incidence":95,"wing":1,"splitter":2,"tray":1})
	var all=Setup.aero(data)
	check(data.incidence==16 and Setup.validated({"incidence":-5}).incidence==0,"Wing stops")
	check(Setup.aero(Setup.validated({"incidence":16}))==stock,"No change in road spoiler incidence")
	check(attack.y>lip.y and lip.y>stock.y and attack.x>lip.x and lip.x>stock.x,"Splitter")
	check(steep.z>gt.z and steep.x>gt.x and gt.z>stock.z and steep.y<stock.y,"Wing lever and drag")
	check(all.y>attack.y and all.z>steep.z,"Ground effect")
	var base=Physics.new(courses[0])
	var tuned=Physics.new(courses[0],data)
	var tow=Physics.new(courses[0],data)
	for car in [base,tuned,tow]:
		car.tick(0.,0.,0.)
		check(car.front_aero+car.rear_aero==0.,"Zero airspeed")
		car.u=25.
		car.tick(0.,0.,0.)
		var half=car.front_aero+car.rear_aero
		car.u=50.
		car.tick(0.,0.,0.)
		check(is_equal_approx(car.front_aero+car.rear_aero,4.*half),"Quadratic law")
		for k in 180:
			car.u=50.
			for i in 4:car.wheel_speed[i]=50./Physics.RADIUS
			if car==tow:car.draft=1.
			car.tick(0.,0.,0.)
	check(tuned.heave<base.heave-.002 and tuned.heave<tow.heave,"Aero affects ride height")
	check(tuned.resistance>base.resistance and tuned.resistance>tow.resistance,"Induced and slipstream drag")
	check(tow.front_aero/tuned.front_aero<tow.rear_aero/tuned.rear_aero,"Understeer in dirty air")
	print("At 180 km/h, aero %.1f / %.1f N, drag %.1f / %.1f N, heave %.2f / %.2f mm"%[base.front_aero+base.rear_aero,tuned.front_aero+tuned.rear_aero,base.resistance,tuned.resistance,1000.*base.heave,1000.*tuned.heave])

func checkpoints():
	var race=field(2,false,{},2)
	var s=race.cars[0]
	var e=race.entries[0]
	s.road.y=race.track.HALF_WIDTH+2.
	for i in 61:race.score(e,s)
	check(e.penalties==0,"Grace on short excursions")
	for i in 14:race.score(e,s)
	check(e.penalties==1 and e.cut>2.,"Track limits penalty")
	race.commands(1.,.0,.0,.0,false)
	check(race.moves[0].x==0.,"Throttle cut")
	s.road.y=0.
	e.progress=.01
	for i in 6:
		var gate=(i+1)*race.track.length/3.
		e.progress=gate-.125
		race.elapsed=40.*(i+1)
		s.delta_s=.25
		race.score(e,s)
		check(e.sector==(i+1)%3 and e.laps.size()==(i+1)/3,"Ordered checkpoint %d"%i)
		s.delta_s=-.25
		race.score(e,s)
		s.delta_s=.25
		race.score(e,s)
		check(e.sector==(i+1)%3,"Cannot double-count a gate")
	check(absf(e.finished-(240.-Physics.DT*.5))<.0001,"Interpolated finish line")
	race.entries[2].finished=e.finished+.348
	race.entries[3].progress=e.progress+20.
	race.update_positions()
	check(race.order[0].id==0 and race.order[1].id==2 and absf(race.order[1].lag-.348)<.0001,"Finish order and timing gaps")

func history():
	var race=field(1,true,{"wing":1})
	for i in 1240:race.step(1.,.0,.0,.0,true)
	# Finish between regular samples, just like the race director.
	if race.ticks%race.recording_step:race.snapshot()
	var player=Player.new()
	for i in Heat.COUNT:
		var frames=race.entries[i].history.frames
		var sim=race.cars[i]
		check(frames.size()==race.entries[0].history.frames.size() and frames.size()>100,"Field recording")
		player.load_trace(race.track,sim.t,sim.wet,frames,frames.back()[0])
		player.seek(3.21)
		var p=player.sim.pos
		check(player.sim.wet and player.sim.t.wing==sim.t.wing,"Driver setup in replay")
		player.seek(3000.)
		check(player.sim.pos.distance_to(sim.pos)<.0001,"End position in replay")
		player.seek(3.21)
		check(player.sim.pos==p,"Reproducible rewind")
		player.stop()
	var a=race.entries[0].history.frames
	var first=a.front()
	for e in race.entries:
		var frames=e.history.frames
		frames.resize(18000)
		frames[17998]=first
	race.snapshot()
	check(race.recording_step==12 and a.size()==9001 and a[0]==first and a.back()[0]>6.,"Long replay preserves endpoints")

func analysis():
	var Charts=preload("res://lap_data.gd")
	var p=Profile.new(true)
	var path=courses[0]
	var car=Physics.new(path)
	var data=Timing.new(path,p)
	check(not Charts.recent([],0.) and not Charts.recent([PackedFloat32Array(),PackedFloat32Array()],10.),"No traces, no graphs")
	# Include a reversal and a second lap. Only the first arrival counts.
	var target=path.length
	for entry in [[.0,.0,10.],[5.,.25,30.],[9.,.20,5.],[11.,.25,25.],[16.,.5,35.],[24.,1.,40.],[30.,1.5,30.],[37.,2.,30.]]:
		car.u=entry[2]
		car.gas=car.u/40.
		car.braking=1.-car.gas
		data.sample(car,entry[0],entry[1]*target)
	var one=Charts.sample(data.frames,target,24.)
	var next=Charts.sample(data.frames,target,13.,1,24.)
	var n=Charts.N
	check(one.time.size()==n+1 and one.time[n]==24. and next.time[n]==13.,"Time graph closes on the measured lap time")
	check(absf(one.time[n/4]-5.)<.0001 and one.time[n/4+1]>11.,"First pass at a repeated distance")
	check(absf(one.speed[n/8]-72.)<.01 and absf(one.gas[n/8]-.5)<.0001,"Interpolated true speed and throttle")
	check(absf(next.time[n/2]-6.)<.0001 and absf(next.brake[n/2]-.25)<.0001,"Second lap uses its own clock")
	var local=data.frames.slice(0,6)
	p.record_lap(24.,144.,[10.,8.,6.],local,car.t,true)
	var solo=Charts.new(path,p)
	check(solo.a and not solo.b,"First lap is useful on its own")
	for id in 9:p.record_lap(25.+id,144.,[11.+id,8.,6.],local,car.t,true)
	var race=Charts.new(path,p)
	check(race.us.size()==6 and not p.laps[6].has("curve"),"Six recent graphs are kept in this category")
	check(race.b.span==24. and race.a.span==33. and race.delta(n)==9.,"Current lap versus best")
	race.cycle(false)
	check(race.a.span==32. and race.b.span==24.,"Switch just one lap")
	race.visit(-1)
	race.jump(1)
	check(race.nearest()==0 and race.focus==race.apex(0),"Corner picker wraps")
	race.imperial=true
	check(race.units(100.)==62 and race.offset(1.)=="3 ft","Imperial analysis")
	p.select_route(2,false)
	check(not Charts.new(courses[2],p).a,"Independent session data per track")
	p.select_route(0,false)
	check(Charts.new(path,p).us.size()==6,"Previous course comparison restored")

func season():
	var dir=ProjectSettings.globalize_path("res://../output/qa/competition_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]).simplify_path()
	if DirAccess.make_dir_recursive_absolute(dir)!=OK:
		check(false,"Create isolated save directory")
		return
	var p=Profile.new(false,dir)
	p.race_laps=4
	p.resolution=3
	p.race_slot=1
	p.tune=Setup.validated(Setup.PRESETS.Qualifying)
	p.store_setup(2,p.tune,3,2,1)
	for i in Cup.SERIES.size():
		var t=Cup.SERIES[i]
		var cup=p.cups[1]
		var h=field(t.track,t.wet,p.tune,t.laps,1,cup.next_grid(),i,cup.next_field())
		h.team=true
		check(not cup.record(h),"No early result")
		if i:
			for k in Heat.COUNT:check(h.order[k].id==cup.history.back()[5-k],"Reverse the entire grid")
		else:check(h.order[3].id==0,"First start position")
		h.phase=Heat.FLAG
		h.classified=true
		h.order=h.entries.duplicate()
		if i%2:h.order[0]=h.entries[1];h.order[1]=h.entries[0]
		check(not p.cups[0].record(h),"No cross-division scoring")
		check(cup.record(h) and not cup.record(h),"Exactly one result")
		p.save()
		p=Profile.new(false,dir)
		check(p.cups[1].history.size()==i+1 and p.cups[0].history.is_empty(),"Persistent season")
		if i==1:check(p.cups[1].ranking[0]==1,"Countback then most recent")
	var c=p.cups[1]
	check(c.complete() and c.titles==1 and c.seasons==1 and c.points[0]==54 and c.wins==3,"Championship title")
	c.clear()
	check(not c.complete() and c.points[0]==0 and c.titles==1,"Clear current season only")
	c.read({"history":[[0,1,2,3,4,4]]})
	check(c.history.is_empty(),"Reject duplicate driver")
	check(p.resolution==3,"3D scale preference")
	check(p.race_laps==4 and p.race_slot==1 and p.slots[2].tune.wing==1 and p.slots[2].tune.incidence==8 and p.tune.splitter==2,"Restore custom kit")
	for i in range(6):
		p.select_route(i/2,bool(i%2))
		var trace=Timing.new(courses[i/2],p)
		var sim=Physics.new(courses[i/2],p.tune,p.wet)
		trace.sample(sim,0.,.0)
		trace.sample(sim,110.+i,sim.track.length)
		p.peak=201.+i
		p.record_lap(110.+i,201.+i,[31.,34.,45.+i],trace.frames,sim.t,true)
	p.save()
	p=Profile.new(false,dir)
	for i in range(6):
		p.select_route(i/2,bool(i%2))
		check(p.peak==201.+i and p.best==110.+i and p.has_replay() and p.best_setup.tray==1,"Independent wet & dry save %d"%i)
	# A Series II lap retains rotor and grip channels without new pulse data.
	p.select_route(0,false)
	var old=[]
	for data in p.best_trace:old.append(data.slice(0,Timing.THERMAL_WIDTH))
	old[old.size()-1][0]=109.
	p.record_lap(109.,207.,[31.,34.,44.],old,p.tune,true)
	var legacy=Profile.new(false,dir)
	var player=Player.new()
	check(legacy.has_replay() and player.start(courses[0],legacy) and player.tire_data,"Series II lap compatibility")
	check(player.active and player.sim.exhaust_peak==.0,"No spurious exhaust on a vintage lap")

func ignition():
	for mode in [0,1]:
		var car=Physics.new(courses[2],Setup.PRESETS.Qualifying)
		var record=Timing.new(courses[2],scratch)
		var stamps=[]
		for k in 1200:
			car.tick(1. if mode else .18,0.,0.)
			record.tick(car)
			if car.exhaust_age==.0:
				check(car.rpm>5000.,"No low-RPM flash")
				stamps.append(car.elapsed)
		if not mode:
			check(not stamps,"Gentle cruise has no exhaust flash")
			continue
		check(stamps.size()>=2,"High-load upshifts")
		var player=Player.new()
		player.load_trace(courses[2],car.t,false,record.frames,car.elapsed)
		for t in stamps:
			player.seek(t+.025)
			check(absf(player.sim.exhaust_age-.025)<.001,"Flame phase at random access")
			player.seek(t-.003)
			check(player.sim.exhaust_age>.25,"No early pulse on timeline")
			player.rate=2
			player.tick(.1)
			check(absf(player.sim.exhaust_age-.022)<.001,"Slow motion ignition time")

func film():
	var dir=ProjectSettings.globalize_path("res://../output/qa/films_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]).simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var Lib=preload("res://race_library.gd")
	var reel=Lib.new(dir)
	var race=field(2,true,Setup.PRESETS.Qualifying,1,2,3,2)
	race.appearance(3,3,2)
	for i in 1200:race.step(1.,.0,.0,.0,true)
	check(not reel.save(0,race,0),"Unfinished race cannot be saved")
	if race.ticks%race.recording_step:race.snapshot()
	race.phase=Heat.FLAG
	race.flag_time=race.elapsed
	race.team=true
	race.classified=true
	for e in race.entries:
		e.finished=race.elapsed-.16+e.place*.023
		e.laps=[e.finished]
		e.best=e.finished
	if not reel.save(0,race,2):
		check(false,"Write compressed archive")
		return
	reel=Lib.new(dir)
	check(reel.slots[0].day==2 and reel.slots[1].is_empty(),"Only saved slots populated")
	var info=reel.read(0)
	if not info:
		check(false,"Read compressed archive")
		return
	var new_race=Lib.restore(info,race.track,race.timing)
	check(new_race.archive and new_race.can_watch() and new_race.classified and not new_race.team,"Recorded event never awards points")
	for i in Heat.COUNT:
		var actual=new_race.entries[i]
		var source=race.entries[i]
		check(actual.history.frames==source.history.frames and actual.car_color==source.car_color,"Lossless field replay")
		check(new_race.cars[i].t==race.cars[i].t and actual.laps==source.laps,"Archived tune and classification")
	check(reel.save(0,race,1) and reel.read(0).day==1,"Atomic replacement")
	var f=FileAccess.open(reel.path_at(0),FileAccess.READ_WRITE)
	f.seek_end(-7)
	var damaged=f.get_8()^5
	f.seek_end(-7)
	f.store_8(damaged)
	f.close()
	check(reel.read(0).is_empty(),"Reject damaged driver block")
