extends SceneTree
## Headless validation of the shipped rigs, model-specific save migration,
## shared championship and the read-only film. Never opens the user profile.
const Garage=preload("res://profile.gd")
const Car=preload("res://vehicle.gd")
const Setup=preload("res://setup.gd")
const Physics=preload("res://simulation.gd")
const Timers=preload("res://timing.gd")
const Circuit=preload("res://circuit.gd")
const Archive=preload("res://race_library.gd")
const Replay=preload("res://lap_player.gd")
const Trial=preload("res://performance.gd")
var failures=0
var checks=0

func check(ok:bool,caption:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL   ",caption)

func _initialize():deferred.call_deferred()
func deferred():
	var circuit=Circuit.new(2)
	verify_garages()
	for model in 2:
		for field in [false,true]:verify_mesh(model,field,circuit)
		drive(model,circuit)
	verify_film(circuit)
	print("Series IV   %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func verify_garages():
	var dir=ProjectSettings.globalize_path("res://../output/qa/cars_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]).simplify_path()
	check(DirAccess.make_dir_recursive_absolute(dir)==OK,"Temporary garage")
	var old=ConfigFile.new()
	old.set_value("garage","setup",{"split":58,"boost":1.46,"spring":67})
	old.set_value("garage","paint",4)
	old.set_value("garage","preset0",{"tune":{"height":128},"rims":3,"paint":1})
	old.set_value("cup","series_2",{"history":[[1,0,5,3,4,2]]})
	old.set_value("stats","peak",185.)
	old.set_value("seat","fov",55)
	check(old.save(dir.path_join("alpine-v1.ini"))==OK,"Write Series III fixture")
	var profile=Garage.new(false,dir)
	check(profile.model==0 and profile.paint==4 and profile.tune.split==58 and profile.tune.spring==67,"K34 setup migration")
	check(profile.slots[0].tune.height==128 and profile.slots[0].rims==3,"K34 preset migration")
	check(profile.cups[2].history.size()==1 and not profile.cups[2].mixed,"Series III one-make season migration")
	check(profile.seat.fov==55 and profile.peak==185.,"K34 view and top speed")
	var calc=Setup.validated({"model":1,"boost":1.7,"split":58,"ram":999,"coast":-4})
	check(calc.split==0 and calc.boost==0. and calc.ram==270 and calc.coast==0,"No cross-contamination of drivetrain fields")
	check(Setup.model_of({"model":2})==0 and Setup.model_of({"model":"1"})==0,"Unknown chassis fallback")
	for id in 2:
		profile.select_car(id)
		if id:
			check(profile.cups[2].history.is_empty() and not profile.slots[0],"Independent Solis garage")
			check(profile.seat.fov==61 and profile.seat.pitch==-12 and profile.paint==6 and profile.rims==1,"V10 road defaults")
			profile.tune=Setup.preset(1,"Qualifying")
			profile.store_setup(0,profile.tune,2,1,2)
			profile.cups[2].read({"history":[[0,1,2,4,3,5]],"mixed":true})
		for i in 6:
			profile.select_route(i>>1,bool(i%2))
			var best=150.+i+id*12.
			var a=PackedFloat32Array()
			a.resize(Timers.FRAME_WIDTH)
			var b=a.duplicate()
			b[0]=best
			b[2]=1.+id+2*i
			profile.peak=190.+i+id*10.
			check(profile.record_lap(best,profile.peak,[40.,50.,best-90.],[a,b],profile.tune,true),"Write championship record %d / %d"%[id,i])
			profile.save()
	var restored=Garage.new(false,dir)
	check(restored.model==1 and restored.tune.ram==145 and restored.cups[2].mixed,"Solis selection and mixed season")
	for id in [1,0,1]:
		restored.select_car(id)
		for i in 6:
			restored.select_route(i>>1,bool(i%2))
			check(restored.best==150.+i+12.*id and restored.best_setup.model==id and restored.peak==190.+i+10.*id,"Wet and dry records %d / %d"%[id,i])
			check(restored.has_replay() and restored.best_trace.back()[2]==1.+id+2*i,"Replay isolation %d / %d"%[id,i])
		check(restored.tune.model==id and restored.slots[0].tune.model==id and restored.cups[2].mixed==bool(id),"Season and tune isolation")
		check(restored.seat.fov==(61 if id else 55),"Seat isolation")

func verify_mesh(id:int,field:bool,circuit):
	var rig=Car.new(Car.mesh_for(id,field))
	root.add_child(rig)
	check(rig.model==id and rig.wheels.size()==4 and rig.rotors.size()==4,"Correct rig")
	var sim=Physics.new(circuit,Setup.preset(id,"Qualifying"))
	rig.add_lights()
	rig.sync(sim)
	rig.set_time(2)
	for k in 4:
		check(absf(rig.pivots[k].position.x-sim.sides[k])<.00001 and absf(rig.pivots[k].position.z+sim.axles[k])<.00001,"Hub geometry matches suspension")
	check(rig.beams.size()==2 and rig.beams[0].visible and rig.beams[0].position.is_equal_approx(rig.beams[1].position*Vector3(-1.,1.,1.)),"Bilateral beam anchors")
	check(rig.front_window and rig.windows and rig.blades.get_blend_shape_count()==10,"Glazing and ten sweep poses")
	check(rig.upper.size()==2 and rig.lower.size()==2,"Live arms")
	if id:
		rig.set_wheel_style(2)
		check(rig.exposure.solis and rig.exposure.design==1,"Alternate six-spoke casting")
		rig.set_wheel_style(1)
		check(rig.exposure.design==0 and rig.exposure.skin[0].surface_get_array_len(0)==rig.exposure.N*rig.exposure.Y7.size(),"Correct seven-pair blur")
		sim.exhaust_age=.046
		sim.exhaust_peak=1.
		rig.afterfire(sim)
		check(rig.exhaust.visible and rig.sister.visible and absf(rig.exhaust.position.x+.104)<.0001 and absf(rig.sister.position.x-.104)<.0001,"Twin afterfire matches both tips")
		sim.exhaust_age=.53
		rig.afterfire(sim)
		check(not rig.sister.visible and not rig.exhaust.visible,"Complete pulse decay")
	if not field:
		rig.detail_shadows(true)
		check(rig.road_casters.size()==7 and rig.road_shadows,"Seven shadow meshes")
		rig.detail_shadows(false)
		var raw=Car.mesh_for(id).instantiate()
		var triangles=0
		var baked=0
		var errors=0
		for obj in raw.get_children():
			if not obj is MeshInstance3D:continue
			var arrays=obj.mesh.surface_get_arrays(0)
			triangles+=arrays[Mesh.ARRAY_INDEX].size()/3
			if arrays[Mesh.ARRAY_COLOR]!=null:baked+=1
			for n in arrays[Mesh.ARRAY_NORMAL]:
				if not n.is_finite() or absf(n.length_squared()-1.)>.002:errors+=1
			if id and obj.name in ["Crystal__Lamps","Running","Lamp"]:
				var points=arrays[Mesh.ARRAY_VERTEX]
				var folded={}
				for p in points:
					var key=Vector3i((Vector3(absf(p.x),p.y,p.z)*100000.).round())
					folded[key]=folded.get(key,0)+int(signf(p.x))
				var bad=0
				for v in folded.values():bad+=absi(v)
				print("Overlay ",obj.name,"  ",points.size()," vertices, ",bad," unmatched at 10 microns")
				check(bad<points.size()*.01,"Matched lamps after import")
		print("Rig ",Setup.NAMES[id],"  ",triangles," triangles, ",baked," baked surfaces, ",errors," normal errors")
		check(triangles>(900000 if id else 730000) and errors==0,"Imported density and unit normals")
		check(baked>70,"Contact shading present")
		raw.free()
	rig.free()

func drive(id:int,circuit):
	var t=Setup.preset(id)
	var m=Physics.new(circuit,t)
	var measured=Trial.evaluate(circuit,t,false)
	check(measured.mph30>0. and measured.mph30<measured.mph60 and measured.mph60<measured.kph100,"Imperial timing splits")
	check(m.mass==Setup.WEIGHT[id] and m.rev_limit==Setup.ENGINE_LIMIT[id],"Mass and redline")
	check(absf(m.rest_loads.reduce(func(a,b):return a+b)-m.mass*m.G)<.03,"Static load balance")
	if id:
		var long=t.duplicate()
		long.ram=270
		var short=t.duplicate()
		short.ram=130
		check(Setup.torque(5200.,.0,long)>Setup.torque(5200.,.0,short) and Setup.torque(7940.,.0,long)<Setup.torque(7940.,.0,short),"Variable stacks shift torque both ways")
		var revs=preload("res://free_rev.gd").new()
		revs.frame(m,t,.0,1./60.)
		for i in 131:revs.frame(m,t,1.,1./60.)
		check(m.rpm>8300. and revs.limiter_hits>0 and m.boost==0.,"V10 limiter without boost")
	print("Factory ",Setup.NAMES[id],"  ",Setup.power(t)," hp  ",measured)

func verify_film(circuit):
	var file=Archive.new()
	var negative=file.read(Archive.PICTURE)
	check(negative and negative.course==2 and negative.laps==1 and negative.winner==1,"Featured replay integrity")
	if not negative:return
	var h=Archive.restore(negative,circuit,Timers.new(circuit,Garage.new(true)))
	check(h.showcase and h.mixed and h.classified and h.can_watch(),"Featured grid restored")
	check(absf(h.order[1].finished-h.order[0].finished-.009)<.0002,"Nine millisecond finish")
	check(not file.save(Archive.PICTURE,h,1),"Featured tape read-only")
	for id in 6:
		var e=h.entries[id]
		var player=Replay.new()
		player.load_trace(circuit,h.cars[id].t,false,e.history.frames,h.elapsed)
		var ok=true
		for t in [0.,15.1,34.44,54.1,75.,93.1,113.4,146.28,146.75,h.elapsed]:
			player.seek(t)
			ok=ok and player.sim.model==id%2 and player.sim.pos.is_finite() and player.sim.rpm>400. and player.sim.rpm<player.sim.rev_limit+720.
		check(ok,"Seek preserves vehicle %d"%id)
