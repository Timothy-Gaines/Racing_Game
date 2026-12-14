extends RefCounted
## Full game test in a transient profile. Includes the mixed grid, both
## workshop rigs and the read-only recording distributed with the game.
var game
var qa
var checks:=0
var failures:=0
var folder="solis-native"
var quick:=false

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func capture(label:String,n:int=12):
	if quick:
		await qa.wait_frames(2)
		return
	await qa.shot(folder+"/"+label,n)

func run(harness):
	qa=harness
	game=qa.game
	quick="--quick" in game.args
	for arg in game.args:
		if arg.begins_with("--plate="):folder=arg.get_slice("=",1).get_file()
	DirAccess.make_dir_recursive_absolute(qa.output.path_join(folder))
	var p=game.profile
	var m=game.menus
	var s=game.studio
	var cam=game.camera
	game.focused=true
	game.automatic_test=false
	game.action("tune")
	await qa.wait_frames(4)
	m.choose_car(0)
	m.choose_color(4)
	m.choose_car(1)
	check(p.model==0 and game.car.v10 and game.display_model.model==1,"Preview keeps the active car paused")
	m.select_tab("Alignment")
	await qa.wait_frames(3)
	var rack=m.list.find_child("steering_angle",true,false)
	check(rack is HSlider and rack.value==42,"Default angle in garage")
	if rack:
		rack.value=49
		check(m.draft.steering_angle==49 and p.tune.steering_angle==42,"Preview angle separate from live car")
		rack.value=42
	await capture("00-alignment",10)
	m.select_tab("Powertrain")
	check(m.color_index==6 and m.rim_index==1,"Factory trim")
	await capture("01-tuning",22)
	m.choose_preset("Qualifying")
	m.choose_graphics(2)
	await capture("02-power")
	m.compare_setup()
	await capture("03-dyno")
	m.choose_trial(true)
	await capture("04-handling")
	m.back_to_tuning()
	m.toggle_setups()
	m.save_slot(0)
	check(p.slots[0].is_empty() and p.garage(1).slots[0].tune.ram==145,"Model-specific save slot")
	m.load_slot(0)
	check(absf(game.car.v_inlets.position.y+.0174)<.00001,"Inlet tuning moves the trumpets")
	m.choose_graphics(0)
	game.action("showcase")
	for i in 5:
		s.set_pose(i,cam,true)
		await capture("gt-%d"%i,14)
	if not quick:
		s.set_pose(0,cam,true)
		cam.orbit=-.565
		cam.elevation=-.065
		cam.zoom=.847
		await capture("gt-lamps",15)
		s.set_pose(0,cam,true)
		cam.orbit=s.VIEWS_V[0][1]-PI
		cam.elevation=-.085
		cam.zoom=.768
		await capture("gt-face",16)
		check(absf(cam.global_position.x)<.001 and absf(cam.h_offset)<.001,"Symmetric headlamp view")
		s.set_pose(0,cam,true)
		cam.orbit=s.VIEWS_V[0][1]-PI
		cam.elevation=.267
		cam.zoom=.852
		await capture("gt-beak",15)
	if "--showroom" in game.args:
		for k in 8:
			m.choose_color(k)
			m.hide()
			s.set_pose(0,cam,true)
			cam.orbit=.21
			await capture("color-%d"%k,15)
		m.choose_color(6)
		m.hide()
		s.set_pose(1,cam,true)
		cam.orbit=.169
		await capture("profile",18)
	game.action("hood")
	var bay=s.engine
	var timeout=Time.get_ticks_msec()+3300
	while bay.lift<1. and Time.get_ticks_msec()<timeout:await qa.wait_frames(1)
	print("Service cover, %d parts, travel %.2f, opening %0.2f°"%[bay.panel.size(),bay.lift,rad_to_deg(bay.panel[0].rotation.x)])
	check(bay.opened and bay.lift==1. and bay.panel.size()>3,"Rear hatch fully raised")
	for ram in bay.rams:
		var shaft=ram[2].transform
		var piston=ram[3].transform
		var tip=bay.panel[0].transform*ram[1]
		check((shaft*ram[0]).distance_to(ram[0])<.0001 and (piston*ram[1]).distance_to(tip)<.0001,"Strut mounts stay on the two pivots")
		check((shaft.basis*(ram[1]-ram[0])).normalized().dot((tip-ram[0]).normalized())>.99999,"Piston and sleeve coaxial")
	await capture("hatch",15)
	s.set_pose(6,cam,true)
	await capture("trumpets")
	if "--showroom" in game.args:
		game.action("showcase")
		game.action("resume")
		print("Studio session ",checks," checks / ",failures," failures")
		return
	game.action("rev")
	timeout=Time.get_ticks_msec()+500
	while game.display_model.rpm<=1300. and Time.get_ticks_msec()<timeout:await qa.wait_frames(1)
	check(game.display_model.rpm>1300. and game.display_model.boost==.0,"Naturally aspirated V10 blip")
	game.action("showcase")
	m.choose_car(0)
	check(not game.car.v10 and m.color_index==4 and not s.engine,"K34 draft restored, rear actuator released")
	game.action("hood")
	await qa.wait_frames(2)
	check(s.engine and not s.engine.v10,"Original K26 six")
	m.choose_car(1)
	check(game.car.v10 and not s.engine.opened,"Return to the V10 with hatch latched")
	game.action("resume")
	check(game.car.model==0 and p.model==0 and p.paint==0,"Cancel restored the original car")
	game.action("tune")
	m.choose_car(1)
	m.choose_graphics(2)
	m.choose_preset("Qualifying")
	m.apply_setup()
	check(p.model==1 and game.sim.model==1 and game.car.v10 and game.sound!=null,"New model applied")
	await capture("05-applied",23)
	game.action("pause")
	await capture("06-pause")
	game.action("resume")
	game.action("courses")
	m.choose_race("mode",1,"Quick race")
	m.choose_race("field",1,"Mixed")
	m.choose_race("laps",0,"1")
	m.choose_course(2)
	await capture("07-event")
	m.choose_race("mode",2,"APEX Cup")
	await capture("08-cup")
	m.choose_race("mode",1,"Quick race")
	game.action("load_course")
	while game.switching:await qa.wait_frames(1)
	check(game.heat and game.heat.mixed and game.sim.model==1 and game.heat.cars[1].model==0,"Solis versus K34")
	await capture("09-grid",18)
	p.camera=3
	cam.reset()
	await capture("10-cockpit",18)
	check(game.cabin.mirrors.size()==3 and game.cabin.active,"Three live mirrors")
	cam.glance.x=-.834
	cam.dragging=true
	await capture("11-left")
	cam.glance.x=1.
	await capture("12-right")
	cam.reset()
	game.action("courses")
	m.choose_race("mode",3,"Replays")
	await capture("13-library")
	m.events.feature(m)
	while game.switching:await qa.wait_frames(1)
	check(game.heat and game.heat.showcase and game.fleet.focus==1 and game.replay.active,"Featured race loaded")
	if game.replay.active:
		game.replay.paused=true
		game.replay.seek(34.26)
		game.replay.camera=5
		await capture("14-rolling",20)
		for i in 6:
			var seat=game.fleet.focus
			var expected=seat%2
			check(game.car.model==expected and game.replay.sim.model==expected,"Vehicle on focus %d"%seat)
			for j in 5:check(game.fleet.rivals[j].model==game.fleet.watched[j]%2,"Opponent on focus %d/%d"%[seat,j])
			game.change_driver(1)
			await qa.wait_frames(2)
		game.replay.camera=3
		game.replay.seek(54.68)
		await capture("15-onboard",14)
		game.replay.camera=5
		game.replay.seek(96.41)
		await capture("16-duel",14)
		game.review_command("exit_review")
		await capture("17-results")
		game.action("solo")
		await qa.wait_frames(4)
		check(p.model==1 and game.sim.model==1 and game.car.model==1 and not game.heat,"Return to personal configuration")
		check(not game.car.paint.get_shader_parameter("picture_car"),"No residual film graphics")
		check(p.library.slots==[{},{},{}],"Featured race leaves all three slots untouched")
	print("Solis session ",checks," checks / ",failures," failures")
