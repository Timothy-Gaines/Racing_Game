extends Node
## Opt-in QA modes. Isolated from the player's settings, times and best lap.
var game
var output:String

func run(app):
	game=app
	output=(OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")).path_join("../output/").simplify_path()
	print("Test session ",game.args," at ",output)
	for arg in game.args:
		if arg.begins_with("--render="):
			var requested=arg.get_slice("=",1).split("x")
			if requested.size()==2:
				get_window().size=Vector2i(clampi(int(requested[0]),800,3840),clampi(int(requested[1]),450,2160))
	if "--cinema" in game.args:get_window().content_scale_size=Vector2i(1600,900)
	await wait_frames(2)
	print("Window ",get_window().size,", frame ",get_viewport().get_texture().get_image().get_size(),", graphics quality ",game.profile.quality)
	if "--cut-review" in game.args:await preload("res://tests/rushes.gd").new().run(self)
	elif "--solis-check" in game.args:await preload("res://tests/solis_check.gd").new().run(self)
	elif "--onboard" in game.args:await preload("res://tests/onboard.gd").new().run(self)
	elif "--race-film" in game.args:await preload("res://tests/director.gd").new().run(self)
	elif "--lap-check" in game.args:await lap_check()
	elif "--engine" in game.args:await engine_review()
	elif "--seat" in game.args:await seat_review()
	elif "--overrun" in game.args:await overrun()
	elif "--aero" in game.args:await aero_study()
	elif "--mesa-gallery" in game.args:await preload("res://tests/mesa_view.gd").new().run(self)
	elif "--field" in game.args:await preload("res://tests/field_review.gd").new().benchmark(self)
	elif "--race-test" in game.args or "--cup-check" in game.args:await preload("res://tests/field_review.gd").new().run(self)
	elif "--grid" in game.args:await grid()
	elif "--wheels" in game.args:await shutter_study()
	elif "--optics" in game.args:await light_study()
	elif "--stills" in game.args:await stills()
	elif "--squall" in game.args:await squall()
	elif "--pit" in game.args:await pit_review()
	elif "--locations" in game.args:await scenic()
	elif "--courses" in game.args:await course_changes()
	elif "--coast-gallery" in game.args:await roadtest()
	elif "--studio" in game.args:await showroom()
	elif "--photos" in game.args:await photos()
	elif "--smoke" in game.args:await smoke()
	elif "--soundcheck" in game.args:await soundcheck()
	elif "--inputs" in game.args:await input_test()
	elif "--lighting" in game.args:await lighting()
	elif "--review" in game.args:await review()
	elif "--pilot" in game.args:await pilot()
	elif "--cinema" in game.args:await cinema()
	elif "--gallery" in game.args:await gallery()
	elif "--endurance" in game.args or "--benchmark" in game.args:await endurance()
	else:await roadtest()
	game.shutdown()

func grid():
	game.race_config={"laps":1,"skill":1,"slot":4,"round":0,"cup":false}
	game.reset()
	var stem="wetgrid" if game.profile.wet else "grid"
	await shot(stem,45)
	game.automatic_test=true
	while game.heat.light_step<4 and game.heat.phase<game.Heat.LIVE:await wait_frames(1)
	await shot(stem+"-lights",7)
	game.profile.camera=3
	game.camera.reset()
	while game.heat.elapsed<1.32:await wait_frames(1)
	await shot(stem+"-cockpit",8)
	game.profile.camera=0
	game.camera.reset()
	game.camera.showcase=0.
	while game.heat.elapsed<4.16:await wait_frames(1)
	await shot(stem+"-go",5)
	game.profile.camera=1
	while game.heat.elapsed<7.54:await wait_frames(1)
	await shot(stem+"-field",6)
	game.profile.camera=3
	while game.heat.elapsed<11.78:await wait_frames(1)
	await shot(stem+"-turn",5)
	game.profile.camera=0
	game.camera.reset()
	game.camera.showcase=0.
	await shot(stem+"-curve",46)
	print("Race pace ",game.sim.speed_kph," km/h after ",game.heat.elapsed," s. P",game.heat.entries[0].place,". Contacts ",game.heat.impacts)
	game.automatic_test=false
	game.race_config={}
	game.reset()
	await wait_frames(9)
	if game.fleet.visible or game.heat:push_error("Failed to return to solo")

func wait_frames(n:int):
	for i in n:await RenderingServer.frame_post_draw

func course_changes():
	await wait_frames(56)
	await shot("before-trip",8)
	var m=game.menus
	await key(KEY_B)
	if m.opened!="courses":push_error("Tracks button failed")
	await shot("course-picker")
	for values in [[1,true,1],[1,false,0],[2,false,1],[2,true,2],[0,false,0]]:
		if m.opened!="courses":await key(KEY_B)
		m.choose_course(values[0])
		m.change_route_option(true,int(values[1]),"Wet" if values[1] else "Dry")
		m.change_route_option(false,values[2],"Sunset" if values[2] else "Daylight")
		m.apply.pressed.emit()
		await wait_frames(2)
		while game.switching:await wait_frames(1)
		if game.path.course!=values[0] or game.sim.wet!=values[1] or game.path!=game.sim.track or game.path!=game.aids.path or game.profile.daylight!=values[2] or game.hud.circuit!=game.path:
			push_error("Failed to change track or weather")
		print("Active route ",game.path.label,"  wet ",game.sim.wet,"  hours ",game.profile.daylight)
		await shot("course-%s-%s"%[values[0],int(values[1])],34)
	await key(KEY_B)
	await key(KEY_ESCAPE)
	if m.opened!="" or not game.hud.visible:push_error("Course cancellation")
	print("Course selection passed")

func engine_review():
	var cam=game.camera
	var shop=game.studio
	var m=game.menus
	await wait_frames(6)
	await key(KEY_T)
	m.choose_preset("Qualifying")
	m.select_tab("Powertrain")
	await wait_frames(8)
	await key(KEY_K)
	var bay=shop.engine
	if not bay or not bay.opened:
		push_error("Hood did not open")
		return
	await get_tree().create_timer(.989).timeout
	if bay.lift<.9999:push_error("Hood did not reach its full travel")
	print("Shop powerplant ",bay.motor.get_child_count()," motor parts / ",bay.panel.size()," hood parts / ",bay.drive.get_child_count()," on rotating assembly")
	if bay.motor.get_child_count()<11 or bay.panel.size()<5 or bay.drive.get_child_count()<2:push_error("Check station grouping")
	for i in 10:
		if i==1:await key(KEY_H)
		if i==2:await key(KEY_C)
		if i==3:cam.orbit=-.522;cam.elevation=.627;cam.zoom=.77
		if i==4:cam.orbit=.73;cam.elevation=.22;cam.zoom=.712
		if i==5:cam.orbit=-1.51;cam.zoom=.795;cam.elevation=.125
		if i==6:shop.set_pose(0,cam,true)
		if i==7:shop.set_pose(5,cam,true);cam.orbit=.371;cam.zoom=.777;cam.elevation=.09
		if i==8:
			m.choose_color(3)
			m.choose_rims(2)
			m.choose_graphics(1)
			m.hide()
			shop.set_pose(5,cam,true)
			cam.orbit=-.49
		if i==9:
			shop.set_pose(6,cam,true)
			hold(KEY_W,true)
		await shot("k26-"+str(i),40)
	hold(KEY_W,false)
	await wait_frames(2)
	if not bay.visible or game.display_model.rpm<1300.:push_error("No workshop engine test")
	await key(KEY_K)
	await get_tree().create_timer(.806).timeout
	if game.ambience.impacts!=2:push_error("Mechanical sounds did not follow the hood")
	if bay.visible or absf(game.car.hood[0].rotation.x)>.00001:push_error("Hood did not close")
	await shot("k26-shut",14)
	await key(KEY_K)
	await wait_frames(10)
	await key(KEY_H)
	await key(KEY_ESCAPE)
	await shot("k26-return",22)
	if bay.visible or shop.visible or game.car.hood[0].transform!=Transform3D.IDENTITY:push_error("Garage mechanism persisted on track")

func seat_review():
	game.race_config={"laps":1,"slot":3,"skill":1,"cup":false,"round":0}
	game.reset()
	await wait_frames(42)
	await key(KEY_ESCAPE)
	game.menus.set_pause_tab("Cockpit")
	await shot("seat-setup",29)
	if not game.camera.cockpit:push_error("No preview")
	for current in [0,1]:
		var options=game.profile.SEAT
		for i in options.size():
			var item=options[i]
			var slider=game.menus.holder.find_child(item[0].replace(" ","_"),true,false)
			slider.value=item[current+2]
			if game.profile.seat[item[1]]!=item[current+2]:push_error("Slider did not move")
		game.menus.pick_cluster(1)
		await wait_frames(3)
		game.menus.use_interior()
		await shot("seat-limit"+str(current),16)
		if game.profile.camera!=3 or not game.camera.cockpit:push_error("View not adopted")
		await key(KEY_ESCAPE)
		game.menus.set_pause_tab("Cockpit")
		await wait_frames(6)
	game.menus.factory_view()
	await wait_frames(2)
	game.menus.pick_cluster(1)
	await wait_frames(2)
	game.menus.use_interior()
	await shot("seat-live",12)
	game.hud.is_hidden=true
	for side in [-1,1]:
		game.camera.dragging=true
		game.camera.drag(Vector2(256*side,5))
		await shot("seat-look"+str(side),18)
		if not game.camera.cockpit:push_error("Left interior during free look")
		game.camera.dragging=false
		await wait_frames(65)
		if absf(game.camera.glance.x)>.06:push_error("Could not return to centre")
	game.hud.is_hidden=false
	game.automatic_test=true
	for i in 2200:
		if game.heat.elapsed>6.34:break
		game._physics_process(1./120.)
	await shot("seat-traffic",32)
	print("Mirrors ",game.cabin.mirrors.size(),"  Seat ",game.profile.seat)

func overrun():
	game.profile.tune=preload("res://setup.gd").validated(preload("res://setup.gd").PRESETS.Qualifying)
	game.reset()
	game.fixed_camera=true
	game.hud.hide()
	var s=game.sim
	var top=.0
	var stamp=.0
	var count=0
	for i in 1050:
		s.tick(1.,.0,.0)
		game.timing.tick(s)
		if s.exhaust_age==.0:
			count+=1
			print("Combustion ",s.gear," ",s.rpm," rpm ",s.boost," bar ",s.exhaust_peak)
			if s.exhaust_peak>top:
				stamp=s.elapsed
				top=s.exhaust_peak
	if count<2:push_error("No overrun")
	var player=preload("res://lap_player.gd").new()
	player.load_trace(game.path,s.t,s.wet,game.timing.frames,s.elapsed)
	game.sim=player.sim
	var cam=game.camera
	for i in 5:
		var age=[.023,.044,.073,.005,.12][i]
		player.seek(stamp+age)
		game.car.sync(player.sim,.008)
		cam.position=game.car.to_global([Vector3(-3.8,1.27,6.2),Vector3(-3.97,.85,3.98),Vector3(-1.91,.568,4.05),Vector3(-2.67,1.95,6.85),Vector3(-1.91,.568,4.05)][i])
		cam.look_at(game.car.to_global(Vector3(-.51,.495,1.71) if i in [1,2,4] else Vector3(0.,.65,0.)))
		cam.fov=32.
		await shot("flash"+str(i),18)
		print("Overrun %.3f   %.3f s   %s"%[player.sim.exhaust_peak,player.sim.exhaust_age,game.car.exhaust.visible])
		if absf(player.sim.exhaust_age-age)>.002:push_error("Replay pulse desync")
	print("Peak pulse ",top," at ",stamp)

func aero_study():
	var menu=game.menus
	await wait_frames(8)
	await key(KEY_T)
	menu.select_tab("Aero")
	await shot("aero-factory",29)
	for key_id in game.car.aeroparts:
		print("Kit ",key_id," sections ",game.car.aeroparts[key_id].size())
		if game.car.aeroparts[key_id].is_empty():push_error("Empty aero group "+key_id)
		else:
			for part in game.car.aeroparts[key_id]:
				if part.visible!=(key_id=="RoadWing"):push_error("Stock parts "+key_id)
	menu.choose_preset("Qualifying")
	await shot("aero-menu",18)
	for key_id in game.car.aeroparts:
		for part in game.car.aeroparts[key_id]:
			if part.visible==(key_id=="RoadWing"):push_error("GT parts "+key_id)
	await key(KEY_H)
	for k in [0,1,2,3,4]:
		game.studio.set_pose(k,game.camera,true)
		await shot("aero-view"+str(k),17)
	menu.choose_color(3)
	menu.choose_rims(2)
	menu.choose_graphics(1)
	menu.hide()
	game.studio.set_pose(0,game.camera,true)
	await shot("aero-red",22)
	game.studio.set_pose(2,game.camera,true)
	await shot("aero-tail",16)
	await key(KEY_H)
	menu.select_value("wing",0,"Road")
	await shot("aero-switch",16)
	menu.select_value("wing",1,"GT")
	await wait_frames(3)
	var control=menu.holder.find_child("incidence",true,false)
	if control:control.value=15
	else:push_error("Wing angle slider missing")
	await shot("aero-angle",14)
	menu.apply_setup()
	await shot("aero-road",46)
	if game.sim.t.incidence!=15 or game.car.aeroparts.Blade.is_empty() or absf(rad_to_deg(game.car.aeroparts.Blade[0].rotation.x)+15.)>.01:push_error("Wing incidence not carried to track")
	game.action("reset")
	await key(KEY_T)
	menu.choose_preset("Factory")
	await key(KEY_ESCAPE)
	await wait_frames(8)
	if not game.car.aeroparts.Blade[0].visible or game.car.aeroparts.RoadWing[0].visible:push_error("Aero cancel did not restore car")
	print("Active coefficients ",game.sim.coefficients)

func showroom():
	await wait_frames(7)
	await key(KEY_T)
	print("Workshop spoke counts ",game.car.spoke_sets[0].size()," ",game.car.spoke_sets[1].size())
	await shot("studio-menu",39)
	if "--rev-test" in game.args:await rev_check()
	await key(KEY_H)
	if "--rotate" in game.args:
		game.studio.spin=true
		await wait_frames(36)
		for index in 2:
			var t=Time.get_ticks_usec()
			await wait_frames(104)
			print("STUDIO moving ",game.studio.spin," average FPS ",104e6/(Time.get_ticks_usec()-t)," render ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			game.studio.spin=false
			await wait_frames(64)
	for k in [0,1,2,3,4]:
		game.studio.set_pose(k,game.camera,true)
		await shot("bay"+str(k),12)
	game.menus.choose_color(3)
	game.menus.choose_rims(2)
	game.menus.choose_graphics(1)
	game.studio.photo=true
	game.menus.hide()
	game.studio.set_pose(0,game.camera,true)
	await shot("bay-red",14)
	if "--album" in game.args:
		await key(KEY_F12)
		await wait_frames(24)
		while game.album.pending or game.album.worker:await get_tree().process_frame
		if not FileAccess.file_exists(game.album.folder.path_join(game.album.saved_name)):
			push_error("No photo written")
		game.album.hide()
	game.menus.choose_graphics(2)
	game.menus.choose_color(4)
	game.menus.choose_rims(3)
	game.menus.hide()
	game.studio.set_pose(1,game.camera,true)
	await shot("bay-grid",16)
	game.studio.set_pose(3,game.camera,true)
	await shot("bay-grid-nose",13)
	await key(KEY_H)
	await key(KEY_ESCAPE)
	if game.menus.opened!="" or game.profile.graphics!=0 or game.profile.rims!=0 or game.profile.paint!=0 or game.studio.visible:
		push_error("Workshop did not roll back preview")
	await shot("bay-home",16)

func cinema():
	# In-engine capture. The only driver inputs are throttle, brake and steering.
	# Overviews, tuning and replays all use the two actual maps and play states.
	var fps=60
	for arg in game.args:
		if arg.begins_with("--fps="):fps=clampi(arg.get_slice("=",1).to_int(),10,120)
	if game.path.coastal:
		await harbor_film(fps)
		return
	var cam=game.camera
	var m=game.menus
	game.action("tune")
	game.action("hide")
	game.studio.set_pose(0,cam,true)
	cam.orbit=-.331
	cam.zoom=1.041
	await wait_frames(roundi(.417*fps))
	# One rev, then let the flywheel spin back down as the camera travels.
	for i in roundi(3.43*fps):
		var t=float(i)/(3.43*fps)
		cam.orbit=lerpf(-.331,.201,smoothstep(-.19,1.27,t))
		cam.elevation=-.016+.023*t
		if i==roundi(.07*fps):hold(KEY_W,true)
		if i==roundi(.617*fps):hold(KEY_W,false)
		await wait_frames(1)
	game.studio.set_pose(4,cam,true)
	hold(KEY_W,true)
	for i in roundi(1.583*fps):
		if i==roundi(.357*fps):hold(KEY_W,false)
		cam.orbit=lerpf(.243,-.121,float(i)/(fps*1.583))
		cam.zoom=1.046
		await wait_frames(1)
	game.studio.set_pose(2,cam,true)
	cam.orbit=.184
	game.studio.spin=true
	await wait_frames(roundi(1.12*fps))
	hold(KEY_W,true)
	await wait_frames(roundi(.649*fps))
	hold(KEY_W,false)
	await wait_frames(roundi(.09*fps))
	if "--clip" in game.args:return
	m.choose_color(3)
	m.choose_rims(2)
	m.choose_graphics(1)
	m.hide()
	game.studio.set_pose(0,cam,true)
	cam.orbit=.213
	game.studio.spin=true
	await wait_frames(roundi(1.92*fps))
	m.choose_color(0)
	m.choose_rims(0)
	m.choose_graphics(0)
	game.action("hide")
	game.studio.set_pose(0,cam,true)
	await wait_frames(roundi(1.63*fps))
	m.select_tab("Powertrain")
	m.choose_preset("Qualifying")
	await wait_frames(roundi(.286*fps))
	hold(KEY_W,true)
	await wait_frames(roundi(.725*fps))
	hold(KEY_W,false)
	await wait_frames(roundi(1.077*fps))
	m.compare_setup()
	await wait_frames(roundi(2.26*fps))
	m.choose_trial(true)
	await wait_frames(roundi(2.42*fps))
	m.back_to_tuning()
	m.apply_setup()
	game.hud.is_hidden=false
	game.profile.line_on=true
	await wait_frames(roundi(.47*fps))
	game.automatic_test=true
	await wait_frames(roundi(5.374*fps))
	game.profile.line_on=false
	game.profile.camera=3
	game.hud.is_hidden=true
	await wait_frames(roundi(5.69*fps))
	game.profile.camera=4
	await wait_frames(roundi(3.59*fps))
	game.profile.camera=0
	cam.snap=true
	game.hud.is_hidden=false
	game.hud.telemetry=true
	await wait_frames(roundi(3.605*fps))
	game.hud.telemetry=false
	# Review the alpine gondolas and the lakeside on a clean timed pass.
	game.automatic_test=false
	game.reset()
	simulate_lap()
	if not game.profile.has_replay():
		push_error("Alpine lap did not qualify")
		return
	game.review_lap()
	seek_camera(1041,5)
	game.hud.is_hidden=true
	await wait_frames(roundi(4.2*fps))
	seek_camera(1103,0)
	game.hud.is_hidden=false
	await wait_frames(roundi(2.1*fps))
	print("Alpine film, lap ",game.profile.best)

func seek_camera(station:int,view:int):
	game.replay.seek(game.timing.reference_time(station*game.path.STEP))
	game.replay.paused=false
	game.replay.rate=0
	game.replay.camera=view
	game.camera.reset()
	game.camera.showcase=0.
	print("Film ",game.path.label,"   distance ",roundi(game.replay.sim.last_distance),"   time ",game.replay.current,"   view ",view)

func harbor_film(fps:int):
	var cam=game.camera
	game.action("courses")
	await wait_frames(roundi(2.347*fps))
	game.action("resume")
	simulate_lap()
	if not game.profile.has_replay():
		push_error("Bay lap did not qualify")
		return
	game.review_lap()
	seek_camera(86,0)
	game.hud.is_hidden=true
	await wait_frames(roundi(3.746*fps))
	seek_camera(491,3)
	await wait_frames(roundi(5.11*fps))
	seek_camera(839,0)
	await wait_frames(roundi(3.432*fps))
	# A moving overlook of the same recorded lap and the port skyline.
	game.fixed_camera=true
	cam.cockpit=false
	cam.fov=37.
	for j in roundi(3.37*fps):
		var t=j/(3.37*fps)
		cam.position=Vector3(997.-14.*t,54.-11.*t,-204.-28.*t)
		cam.look_at(Vector3(911.,24.,-69.+64.*t))
		await wait_frames(1)
	game.fixed_camera=false
	seek_camera(988,5)
	await wait_frames(roundi(3.36*fps))
	seek_camera(1711,4)
	await wait_frames(roundi(2.56*fps))
	game.review_command("exit_review")
	game.action("resume")
	game.profile.tune=game.profile.Setup.validated(game.profile.Setup.PRESETS.Rain)
	game.action("surface")
	game.hud.message_left=0.
	game.hud.is_hidden=true
	game.profile.camera=3
	game.automatic_test=true
	await wait_frames(roundi(5.868*fps))
	game.hud.is_hidden=false
	game.profile.camera=0
	cam.snap=true
	await wait_frames(roundi(3.27*fps))
	game.hud.is_hidden=true
	game.automatic_test=false
	game.reset()
	simulate_lap()
	if not game.profile.has_replay():
		push_error("Wet bay lap did not qualify")
		return
	game.review_lap()
	seek_camera(506,0)
	game.hud.is_hidden=true
	game.profile.daylight=2
	game.settings()
	await wait_frames(roundi(3.73*fps))
	seek_camera(865,3)
	await wait_frames(roundi(3.07*fps))
	seek_camera(951,5)
	await wait_frames(roundi(2.977*fps))
	game.action("photo")
	game.photo.select(2)
	game.photo.exposure=.383
	game.photo.clean=true
	game.photo.blur=.308
	for j in roundi(2.52*fps):
		game.photo.azimuth=.675-.313*j/(fps*2.52)
		game.photo.altitude=.096-.068*j/(fps*2.52)
		await wait_frames(1)
	print("Harbor film, wet pass ",game.profile.best)

func gallery():
	await shot("start-line",45)
	game.action("tune")
	await shot("suspension",66)
	game.menus.choose_preset("Qualifying")
	game.menus.choose_color(3)
	game.menus.select_tab("Powertrain")
	await shot("dyno",24)
	game.menus.compare_setup()
	await shot("comparison",15)
	game.menus.choose_trial(true)
	await shot("handling",14)
	game.menus.back_to_tuning()
	game.action("resume")
	game.automatic_test=true
	game.profile.line_on=true
	while game.sim.elapsed<4.0:await get_tree().process_frame
	await shot("approach",3)
	while game.sim.elapsed<6.6:await get_tree().process_frame
	game.profile.camera=3
	game.hud.is_hidden=true
	await shot("onboard",33)
	while game.sim.elapsed<11.86:await get_tree().process_frame
	await shot("turn-in",17)
	game.profile.camera=0
	game.profile.line_on=false
	game.camera.snap=true
	game.hud.is_hidden=false
	game.hud.telemetry=true
	await shot("data",34)
	game.hud.telemetry=false
	game.profile.daylight=1
	game.action("surface")
	game.hud.message_left=0.
	game.automatic_test=false
	await shot("sunset",47)
	game.hud.is_hidden=true
	await photos()

func shot(key:String,n:int=12):
	await wait_frames(n)
	var err=get_viewport().get_texture().get_image().save_png(output.path_join(key+".png"))
	print("Frame ",key,"  ",error_string(err),"    ",Engine.get_frames_per_second()," FPS")

func place_at(idx:int,lateral:=0.):
	var sim=game.sim
	var track=game.path
	idx=posmod(idx,track.count)
	sim.pos=track.samples[idx]+track.right[idx]*lateral
	sim.road=track.project(sim.pos,idx)
	sim.heading=track.right[idx].angle()
	sim.update_surface()
	game.car.sync(sim)
	game.camera.cockpit=false

func stills():
	await wait_frames(15)
	var prefix="lens-bay" if game.path.coastal else "lens-mountain"
	var p=game.photo
	var c=game.camera
	var initial=game.sim.pos
	var time=game.timing.time
	var sunlight=game.profile.daylight
	var cabin_was_on=game.cabin.active
	await key(KEY_O)
	if not p.active:
		push_error("Photo mode unavailable")
		return
	await shot(prefix+"-ui",34)
	await key(KEY_G)
	await shot(prefix+"-grid",5)
	await key(KEY_H)
	for i in p.POSES.size():
		if p.pose!=i:push_error("Photo camera cycling")
		await shot(prefix+str(i),26)
		await key(KEY_C)
	if not game.sim.pos.is_equal_approx(initial) or game.timing.time!=time:push_error("Snapshot moved live state")
	await key(KEY_H)
	await key(KEY_N)
	if p.local_period==sunlight:push_error("Photo lighting")
	p.adjust_lens(6.)
	p.tilt=3.6
	p.exposure=.05
	p.blur=.609
	p.framing=Vector2(-.128,.08)
	await shot(prefix+"-alternate",24)
	await key(KEY_F12)
	while p.shooting or game.album.pending or game.album.worker:await get_tree().process_frame
	if not FileAccess.file_exists(game.album.folder.path_join(game.album.saved_name)):
		push_error("No photo-mode album export")
	await key(KEY_ESCAPE)
	if p.active or c.attributes or game.profile.daylight!=sunlight or game.period!=sunlight or game.cabin.active!=cabin_was_on:push_error("Photo state leaked")
	await shot(prefix+"-home",19)
	game.automatic_test=true
	game.profile.camera=3
	while game.sim.elapsed<5.625:await get_tree().process_frame
	await key(KEY_ESCAPE)
	time=game.timing.time
	initial=game.sim.pos
	await key(KEY_O)
	p.select(2)
	await shot(prefix+"-race",31)
	await key(KEY_O)
	if p.active or game.menus.opened!="pause" or not game.menus.visible or game.timing.time!=time or initial!=game.sim.pos:
		push_error("Pause/photo/return changed the lap")
	await key(KEY_ESCAPE)
	await shot(prefix+"-restored",22)
	if not game.cabin.active or game.timing.time<=time or not game.car.front_window.visible and game.profile.wet:
		push_error("No driver view after photo")
	print("Photo controls, capture, clock and cockpit restored")

func squall():
	var prefix="marine-" if game.path.coastal else "alpine-"
	await shot(prefix+"squall",20)
	game.hud.hide()
	game.profile.camera=3
	game.camera.snap=true
	await shot(prefix+"pane",24)
	game.fixed_camera=true
	if game.car.blades.get_blend_shape_count()!=10:push_error("Wiper shape keys missing")
	game.profile.rain=false
	await shot(prefix+"clear",18)
	if game.rain.visible or game.car.front_window.visible:push_error("Streaks or droplets remain")
	game.profile.rain=true
	game.rain.freeze=true
	for j in 4:
		game.rain.cycle=[.06,.178,.359,.671][j]
		await shot(prefix+"stroke"+str(j),14)
	game.camera.cockpit=false
	game.camera.position=game.car.to_global(Vector3(-.518,1.741,-2.027))
	game.camera.look_at(game.car.body.to_global(Vector3(.06,1.119,-.64)))
	game.camera.fov=34.
	game.rain.cycle=.262
	await shot(prefix+"outer",18)
	game.rain.freeze=false
	game.fixed_camera=false
	game.automatic_test=true
	game.camera.snap=true
	while game.sim.elapsed<5.4:await get_tree().process_frame
	await shot(prefix+"motion",11)
	game.profile.camera=0
	game.camera.snap=true
	await shot(prefix+"water",31)
	if game.path.coastal:
		game.fixed_camera=true
		place_at(531)
		game.camera.snap=true
		game.camera.update(.021,game.sim,game.car,3,false,Vector2.ZERO)
		await shot(prefix+"shelter",75)
		print("Coverage inside ",game.path.in_tunnel(game.sim.pos)," Wet glass ",game.rain.moisture)
		if game.rain.visible:push_error("Rain in covered straight")
	print("Sweep cycle ",game.rain.cycle," wipers ",game.car.blades.get_blend_shape_count())

func pit_review():
	var cam=game.camera
	var p="dock-" if game.path.coastal else "pit-"
	await shot(p+"drive",25)
	game.hud.hide()
	game.fixed_camera=true
	place_at(8)
	game.sim.moving=true
	for row in [
		["grid",Vector3(1.632,1.31,-9.755),Vector3(-.471,1.972,-18.),36.],
		["home",Vector3(-12,19.,38),Vector3(-3,4.24,-57.),35.],
		["signals",Vector3(2.63,3.63,-33.),Vector3(0,6.7,-48.),25.],
		["box",Vector3(6,2.68,-22.),Vector3(-18,4.68,-50.),32.],
		["garage",Vector3(-10.37,1.61,-44.5),Vector3(-17,2.15,-51.33),43.],
		["bleachers",Vector3(-.369,2.58,-47.),Vector3(19,6.15,-68.),34.],
		["banner",Vector3(3,1.69,-109.),Vector3(15.7,9.,-122.),44.]]:
		cam.position=row[1]
		cam.look_at(row[2])
		cam.fov=row[3]
		await shot(p+row[0],8)

func scenic():
	game.hud.hide()
	game.fixed_camera=true
	var cam=game.camera
	var route=game.path
	var sea=route.coastal
	var prefix="port-" if sea else "range-"
	var shots=[
		[15,-1.67,5.87,1.31,-.24,.93,34.],
		[105,2.32,7.34,1.15,-.32,1.08,31.],
		[168,-1.671,6.18,1.878,.341,1.395,37.1],
		[399,3.61,-7.39,.94,-.42,.931,33.1],
		[682,7.61,19.41,7.19,-.21,1.369,38.61],
		[839,2.461,6.62,.947,-.265,.938,33.1],
		[1069,-1.439,7.37,1.12,.263,1.17,33.4],
		[1254,4.31,8.241,2.13,-.124,1.41,32.65]]
	if sea:
		shots=[
			[38,-2.14,6.94,1.561,.123,1.173,34.7],
			[122,2.38,7.52,1.19,-.22,1.474,33.],
			[531,-2.431,6.636,1.152,.261,.941,34.4],
			[846,2.912,7.121,1.183,-.26,1.237,34.],
			[896,-.921,7.861,1.457,.251,1.963,40.2],
			[1014,3.78,9.811,1.221,-.329,1.781,32.82],
			[1186,-2.67,-6.24,.941,.175,.943,34.1],
			[1776,1.981,6.32,1.013,.017,1.415,35.6]]
	if "--highlands" in game.args:
		shots=[
			[111,-2.414,7.53,1.537,.16,1.055,34.821],
			[265,2.019,7.853,1.297,-.066,1.24,38.78],
			[594,-3.353,8.856,1.656,.174,1.273,39.38],
			[731,-2.129,6.837,1.381,-.251,1.507,37.141],
			[1063,-5.323,4.251,1.185,.479,1.246,37.62],
			[1217,2.736,7.412,1.076,.173,1.57,35.01]]
	for row in shots:
		var idx=int(row[0])
		place_at(idx)
		var turn=Basis(Vector3.UP,-game.sim.heading)
		var center=game.car.position
		cam.position=center+turn*Vector3(row[1],row[3],row[2])
		cam.look_at(center+turn*Vector3(row[4],row[5],0.))
		cam.fov=row[6]
		await shot(prefix+str(idx),24)
	var overlooks=[]
	if sea:
		overlooks=[
			[939,Vector3(1006,58,-232),Vector3(899,22.,-47.),43.],
			[1012,Vector3(831,37,157),Vector3(951,25,-86),39.],
			[201,Vector3(-43,45,-279),Vector3(87,19,-453),38.],
			[843,Vector3(861,72,-395),Vector3(936,23,10),34.],
			[504,Vector3(548,1.76,-360),Vector3(539,1.989,-416),50.]]
	else:
		overlooks=[
			[25,Vector3(-21.,15.1,59.),Vector3(9.,3.691,-43.),34.],
			[0,Vector3(117,173,331),Vector3(249,64.,-158.),49.],
			[898,Vector3(518,84.,246),Vector3(339,41.,38.),37.]]
	if "--highlands" in game.args:
		overlooks=[
			[874,Vector3(347,14.7,159),Vector3(408,11.,50),36.],
			[1072,Vector3(422,49.,187.),Vector3(348.,15.,69.),42.],
			[715,Vector3(532,46.,-222),Vector3(588,42.,-102.),39.],
			[591,Vector3(348.,31.,-175),Vector3(115.,12.,136),46.],
			[1198,Vector3(164,37,218),Vector3(114,9.5,167),38.]]
		prefix="land-"
	for j in overlooks.size():
		var overlook=overlooks[j]
		place_at(overlook[0])
		cam.position=overlook[1]
		cam.look_at(overlook[2])
		cam.fov=overlook[3]
		await shot(prefix+"wide"+str(j),18)

func photos():
	game.hud.hide()
	game.fixed_camera=true
	var cam=game.camera
	cam.fov=37.
	var n=0
	for pose in [[Vector3(3.27,1.54,5.98),Vector3(-.396,1.12,.27)],[Vector3(-4.37,1.03,-5.42),Vector3(.35,.88,-.28)],[Vector3(0,2.14,6.68),Vector3(0,1.22,0)],[Vector3(6.5,1.12,.59),Vector3(0,.76,0)]]:
		cam.position=pose[0]
		cam.look_at(pose[1])
		await shot("car"+str(n),18)
		n+=1

func lap_check():
	var m=game.menus
	var p=game.profile
	simulate_lap()
	game.action("pause")
	m.set_pause_tab("Laps")
	m.show_analysis()
	await shot("analysis-solo")
	if not m.analysis or m.analysis.b:
		push_error("First lap data unavailable")
		return
	game.action("resume")
	game.action("resume")
	game.aids.planner=preload("res://driver.gd").new(game.path,.924)
	for i in 37000:
		var cmd=game.aids.planner.controls(game.sim)
		game.sim.tick(cmd.x,cmd.y,cmd.z)
		game.timing.tick(game.sim)
		if game.timing.completed>1:break
	game.action("pause")
	m.set_pause_tab("Laps")
	await shot("analysis-laps")
	m.show_analysis()
	await shot("analysis-both")
	var graph=m.analysis
	if not graph or not graph.b:
		push_error("Second lap comparison missing")
		return
	if absf(graph.delta(graph.N)-(graph.a.span-graph.b.span))>.0001:push_error("Finish split mismatch")
	for line in [graph.a,graph.b]:
		for k in range(1,graph.N+1):
			if line.time[k]<line.time[k-1]:
				push_error("Lap timing out of order")
				return
	var test=preload("res://tests/field_review.gd").new()
	test.menu=m
	for i in graph.limits.size():
		test.button("Next turn   ›")
		await wait_frames(1)
	test.button("‹   Previous turn")
	await shot("analysis-curve")
	var stamp=game.timing.time
	var start=graph.b.time[graph.focus]-2.25
	test.button("Watch best lap")
	await shot("analysis-watch")
	if not game.replay.active or game.replay.current<start-.1:push_error("Timeline did not seek")
	game.action("pause")
	await wait_frames(2)
	if not m.analysis or m.analysis.focus!=graph.focus:push_error("Did not remember the turn")
	game.action("resume")
	if m.analysis or m.pause_tab!="Laps" or stamp!=game.timing.time:push_error("Lap was not suspended")
	print("Lap analysis checked ",graph.limits.size()," bends, times ",graph.a.span," and ",graph.b.span,". Gap ",graph.delta(graph.N))

func simulate_lap():
	game.fixed_camera=true
	# Wet Shiosai routinely takes longer than the original 166 s test window.
	for i in 31200:
		var a=game.aids.planner.controls(game.sim)
		game.sim.tick(a.x,a.y,a.z)
		game.timing.tick(game.sim)
		if game.timing.completed>0:break
	game.fixed_camera=false
	game.camera.showcase=0.
	game.camera.snap=true
	print("Recorded ",game.profile.best_trace.size()," frames, ",game.profile.best)

func pilot():
	await wait_frames(22)
	game.profile.camera=3
	game.hud.is_hidden=true
	await shot("pilot0",33)
	hold(KEY_D,true)
	await get_tree().create_timer(.53).timeout
	await shot("pilot1",4)
	hold(KEY_D,false)
	hold(KEY_A,true)
	await get_tree().create_timer(.67).timeout
	await shot("pilot2",4)
	hold(KEY_A,false)
	game.reset()
	game.automatic_test=true
	for i in 5:
		while game.sim.elapsed<[4.,8.97,10.32,14.61,17.3][i]:
			await get_tree().process_frame
		await shot("pilot"+str(3+i),1)
	game.automatic_test=false
	game.profile.camera=0
	game.reset()
	await wait_frames(9)
	await photos()

func review():
	await wait_frames(24)
	simulate_lap()
	if not game.profile.has_replay():
		push_error("Could not create clean lap")
		return
	await get_tree().create_timer(1.15).timeout
	await shot("ghost-run")
	await key(KEY_ESCAPE)
	game.menus.set_pause_tab("Laps")
	await shot("watch")
	var old_time=game.timing.time
	var old_pos=game.sim.pos
	game.action("review")
	var player=game.replay
	await shot("review",42)
	await key(KEY_SPACE)
	await key(KEY_RIGHT)
	await key(KEY_V)
	await key(KEY_X)
	await shot("replay-paused")
	var spot=player.current
	await key(KEY_O)
	await shot("photo-replay",17)
	await key(KEY_H)
	await shot("photo-replay-clean",9)
	await key(KEY_ESCAPE)
	if not player.paused or player.current!=spot or game.photo.active:push_error("Photo changed replay cursor")
	if not game.replay.tire_data or game.traces.visible:push_error("No tire telemetry, or live effects leaked into replay")
	await key(KEY_V)
	await key(KEY_H)
	var cnt=0
	for t in [1.9,3.8,8.1,13.5,21.6,38.3,52.04,64.6,76.92,83.4,94.1,109.2]:
		player.seek(t)
		await shot("director%d"%cnt,12)
		cnt+=1
	await key(KEY_C)
	if player.camera!=5:push_error("Rolling camera cycle")
	var route="bay" if game.path.coastal else "ring"
	for j in range(9):
		player.seek(game.timing.reference_time(game.path.length*(.013+j*.111)))
		await shot("rolling-"+route+str(j),13)
		if not game.camera.position.is_finite() or game.camera.position.distance_to(game.car.position)<3.:push_error("Rolling view collision")
	player.seek(6.2)
	await key(KEY_C)
	await key(KEY_H)
	await key(KEY_SPACE)
	await shot("replay-chase",33)
	if game.sim.wet and game.replay_traces.puffs.is_empty():push_error("Missing replay tire spray")
	for i in 3:await key(KEY_C)
	await shot("replay-cockpit",27)
	await key(KEY_ESCAPE)
	if player.active or game.menus.opened!="pause" or game.sim.pos!=old_pos or game.timing.time!=old_time:
		push_error("Live run changed on replay exit")
	else:print("Review exited, live position and clock unchanged at ",old_time)
	await key(KEY_ESCAPE)
	await shot("restored")
	game.reset()
	game.sim.moving=true
	await get_tree().create_timer(2.72).timeout
	await shot("ghost-ahead")
	if not game.aids.ghost or not game.aids.ghost.visible:push_error("Ghost should be ahead of stationary player")
	await key(KEY_G)
	await wait_frames(3)
	if game.aids.ghost.visible:push_error("Ghost still visible when toggled off")

func lighting():
	for i in 3:
		game.profile.daylight=i
		game.settings()
		await shot("sun%d"%i,36)
	game.automatic_test=true
	await get_tree().create_timer(5.7).timeout
	await shot("evening")
	game.profile.camera=3
	await get_tree().create_timer(3.2).timeout
	await shot("after-dark")

func key(k):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	Input.parse_input_event(e)
	await get_tree().process_frame
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await get_tree().process_frame

func smoke():
	await shot("grid",30)
	await key(KEY_ESCAPE)
	game.menus.set_pause_tab("Settings")
	await shot("display-quality")
	for r in [0,1,3,2]:
		game.menus.select_option("resolution",r)
		await wait_frames(8)
		if not is_equal_approx(get_viewport().scaling_3d_scale,game.profile.RENDER_SCALE[r]):push_error("3D scale did not apply")
		if game.menus.holder.size.y>game.menus.size.y:push_error("Settings panel clipped")
	await key(KEY_ESCAPE)
	await key(KEY_F3)
	if not game.hud.show_fps:push_error("Frame counter missing")
	await key(KEY_F3)
	await key(KEY_T)
	await shot("garage",65)
	var m=game.menus
	m.choose_preset("Qualifying")
	m.select_tab("Tires & brakes")
	m.choose_color(3)
	await shot("tires")
	m.toggle_setups()
	m.save_slot(0)
	await shot("slots")
	m.choose_preset("Rain")
	m.toggle_setups()
	m.save_slot(0)
	if game.profile.slots[0].tune.compound!=2:push_error("Confirmation on overwrite failed")
	m.save_slot(1)
	m.load_slot(0)
	if m.draft.compound!=2 or m.color_index!=3:push_error("Stored setup did not reload")
	m.select_tab("Powertrain")
	await shot("engine")
	m.compare_setup()
	await shot("test-setup")
	print("Straight-line tests ",m.trial_results)
	var stamp=game.sim.elapsed
	var record_before=game.profile.best
	m.choose_trial(true)
	await shot("handling-wet" if game.sim.wet else "handling-dry",13)
	print("Setup panel ",m.holder.size," of ",m.size)
	if m.handling_results.size()!=2 or m.holder.size.y>m.size.y or m.holder.size.x>563. or not m.handling:
		push_error("Handling comparison is missing or out of bounds")
	var units=game.profile.units
	game.profile.units=1
	m.build()
	await wait_frames(6)
	var motion=InputEventMouseMotion.new()
	motion.position=Vector2(279,68)
	for ctrl in m.list.get_children():
		if ctrl.get_script()==preload("res://handling_plot.gd"):ctrl._gui_input(motion)
	await shot("handling-mph",8)
	game.profile.units=units
	if game.sim.elapsed!=stamp or game.profile.best!=record_before:push_error("Setup test changed the live run")
	m.choose_trial(false)
	m.back_to_tuning()
	m.select_tab("Gearing")
	await shot("gearing")
	m.select_tab("Alignment")
	await shot("alignment")
	await key(KEY_ESCAPE)
	print("Cancel state ",m.opened," paint ",game.profile.paint," height ",game.profile.tune.height)
	await key(KEY_T)
	m.choose_preset("Qualifying")
	m.apply_setup()
	game.automatic_test=true
	await shot("running",95)
	await key(KEY_V)
	await shot("telemetry",54)
	await key(KEY_ESCAPE)
	var first=game.timing.time
	await shot("paused")
	for tab in ["Settings","Controls","Laps"]:
		m.set_pause_tab(tab)
		await shot(tab)
	print("Pause delta ",game.timing.time-first)
	await key(KEY_ESCAPE)
	await key(KEY_L)
	await key(KEY_V)
	await shot("guide",30)
	await key(KEY_C)
	await shot("far")
	await key(KEY_C)
	await shot("hood")
	await key(KEY_C)
	await shot("cockpit",100)
	print("Smoke complete at ",game.sim.speed_kph," km/h")
	await key(KEY_ESCAPE)
	game.action("surface")
	await shot("changed-track")
	if game.sim.wet!=game.profile.wet or game.sim.elapsed>1.2:push_error("Wet course restart failed")

func hold(k,pressed):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=pressed
	Input.parse_input_event(e)

func input_test():
	await wait_frames(27)
	await key(KEY_T)
	var m=game.menus
	m.choose_preset("Slide")
	m.apply_setup()
	hold(KEY_W,true)
	await get_tree().create_timer(3.1).timeout
	print("Key drive ",game.sim.speed_kph," km/h at ",game.sim.pos)
	hold(KEY_D,true)
	hold(KEY_SPACE,true)
	await get_tree().create_timer(.64).timeout
	await shot("drift",4)
	print("Handbrake ",game.sim.handbrake," steer ",game.sim.steer," tyre marks ",game.traces.count," clouds ",game.traces.puffs.size())
	hold(KEY_D,false)
	hold(KEY_SPACE,false)
	await get_tree().create_timer(.72).timeout
	hold(KEY_W,false)
	await shot("smoke-trail",4)
	await key(KEY_F)
	await shot("recovery")
	print("Recovered at ",game.sim.road,"  lap valid ",game.timing.valid)
	await key(KEY_R)
	await key(KEY_M)
	hold(KEY_S,true)
	await get_tree().create_timer(1.94).timeout
	hold(KEY_S,false)
	await shot("reverse",4)
	print("Reverse gear ",game.sim.gear," forward speed ",game.sim.u," audio muted ",game.profile.muted)

func roadtest():
	var state=game.sim
	var locations=[109,175,278,410,502,633,705,845,1042,1133,1272,1385]
	if game.path.coastal:locations=[72,154,241,357,441,505,544,599,664,768,843,916,1023,1115,1227,1382,1522,1651,1753,1920,2031]
	if game.path.desert:locations=[0,53,92,119,133,205,299,381,494,594,690,785,869,996,1108,1228,1336,1477,1558,1678,1799,1904,2015,2166,2245,2362,2449,2535,2697,2801,2903]
	var tag="mesa-road" if game.path.desert else ("bay-road" if game.path.coastal else "road")
	if "--clear" in game.args:game.hud.is_hidden=true
	for idx in locations:
		while state.last_distance<idx*game.path.STEP and state.elapsed<354.:
			var controls=game.aids.planner.controls(state)
			state.tick(controls.x,controls.y,controls.z)
			game.timing.tick(state)
		game.camera.snap=true
		game.camera.showcase=0.
		game.camera.follow=state.heading
		game.camera.update(.03,state,game.car,0,false,Vector2.ZERO)
		await shot(tag+str(idx),16 if game.path.desert else 22)
	print("Road test at ",state.pos,"   ",state.speed_kph)

func soundcheck():
	await wait_frames(46)
	var bus=game.sound.bus_index
	var rec=AudioEffectRecord.new()
	rec.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus,rec)
	# Count actual mixed frames to align the simulator to the audio clock.
	var count=AudioEffectCapture.new()
	count.buffer_length=22.
	AudioServer.add_bus_effect(bus,count)
	rec.set_recording_active(true)
	count.clear_buffer()
	var v10=game.sim.model==game.profile.Setup.SOLIS
	var name="Solis-test-drive" if v10 else "K34-test-drive"
	if "--steady" in game.args:
		name="Solis-steady" if v10 else "K34-steady"
		game.fixed_camera=true
		game.profile.turbo_volume=0.
		game.sim.gas=1.
		var anchors=[960.,1500.,2340.,3000.,3600.,4600.,5550.,6480.,7260.,8170.]
		if v10:anchors.append(9160.)
		for rev in anchors:
			game.sim.rpm=rev
			await get_tree().create_timer(1.25).timeout
		game.fixed_camera=false
	else:
		await get_tree().create_timer(1.5).timeout
		var csv=FileAccess.open(output.path_join("solis-rpm.csv" if v10 else "sound-rpm.csv"),FileAccess.WRITE)
		csv.store_line("t,rpm,gear,kph,boost,gas,clutch,events,vents,frames")
		game.automatic_test=true
		var s=game.sim
		while s.elapsed<14.:
			await get_tree().process_frame
			csv.store_line("%.4f,%.2f,%d,%.3f,%.3f,%.3f,%.3f,%d,%d,%d"%[s.elapsed,s.rpm,s.gear,s.speed_kph,s.boost,s.gas,s.clutch,game.sound.changes,game.sound.vents,count.get_frames_available()])
		csv.close()
	rec.set_recording_active(false)
	var wav=rec.get_recording()
	if wav:
		var err=wav.save_to_wav(output.path_join(name+".wav"))
		print("Engine / gear / brake / tyre mix ",wav.get_length()," seconds  ",error_string(err))
		print("Shifts ",game.sound.changes,"  Blow-offs ",game.sound.vents,"  Afterfire ",game.sound.pops)
	else:push_error("Empty recording")

func endurance():
	var quick="--benchmark" in game.args
	var goal=26. if quick else 1830.
	for arg in game.args:
		if arg.begins_with("--duration="):goal=clampf(arg.get_slice("=",1).to_float(),5.,7200.)
		if arg.begins_with("--quality="):game.profile.quality=clampi(arg.get_slice("=",1).to_int(),0,2)
	game.settings()
	await wait_frames(44)
	var start=Time.get_ticks_usec()
	var split=start
	var prev=start
	var total=0
	var durations=[]
	var completed=0
	var lap_tick=0
	game.automatic_test=true
	while game.sim.elapsed<goal:
		await get_tree().process_frame
		var now=Time.get_ticks_usec()
		durations.append((now-prev)*.001)
		prev=now
		total+=1
		if now-split>5_000_000:
			durations.sort()
			var fps=durations.size()*1000000./(now-split)
			var p95=durations[floori(durations.size()*.95)]
			print("t %.1fs   %.1f fps  p95 %.2f ms   draw %s  tris %.2f M   memory %.0f MiB   VRAM %.0f MiB   pos %.0f m  %.0f km/h   lap %d  ok %s"%[game.sim.elapsed,fps,p95,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)*.000001,Performance.get_monitor(Performance.MEMORY_STATIC)*.00000095367,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)*.00000095367,game.sim.road.w,game.sim.speed_kph,game.timing.lap,game.timing.valid])
			durations=[]
			split=now
		if quick:
			if game.sim.elapsed>=10. and lap_tick==0:
				lap_tick=1
				game.profile.camera=3
			if game.sim.elapsed>=20. and lap_tick==1:
				lap_tick=2
				game.profile.camera=0
		if game.timing.completed>completed:
			completed=game.timing.completed
			print("FINISH  ",completed,"  time ",game.timing.last," clean ",game.timing.last_valid," best ",game.profile.best,"  trace ",game.profile.best_trace.size(),"  temps ",game.sim.temperatures)
			game.profile.camera=completed%4
			game.profile.line_on=completed%2==1
			game.hud.telemetry=completed%3==1
			if not quick:game.aids.planner=preload("res://driver.gd").new(game.path,[.957,.872,.909,.94][completed%4])
		if not game.sim.pos.is_finite() or not is_finite(game.sim.speed_kph):
			push_error("Non-finite value in endurance session")
			break
	print("ENDURANCE FINISHED  %.2f s  %d laps  %.1f FPS  best %.3f s  top %.1f km/h"%[(Time.get_ticks_usec()-start)*.000001,completed,total*1000000./(Time.get_ticks_usec()-start),game.profile.best,game.profile.peak])

func light_study():
	var start="lamp-"+("old-" if "--before" in game.args else "new-")+("rain-" if game.sim.wet else "")
	var cam=game.camera
	var car=game.car
	game.hud.hide()
	game.fixed_camera=true
	for idx in [0,1,2]:
		game.profile.daylight=idx
		game.settings()
		place_at(119 if game.path.coastal else 109)
		for k in [0,1,2,3,4,5]:
			game.sim.braking=1. if k in [2,5] else 0.
			cam.position=car.to_global([Vector3(2.9,1.12,-6.3),Vector3(-2.14,1.149,6.7),Vector3(2.275,1.026,6.54),Vector3(.845,.797,-3.773),Vector3(-.777,.757,3.887),Vector3(-.777,.757,3.887)][k])
			cam.look_at(car.to_global([Vector3(.03,.68,0.),Vector3(-.07,.686,-.04),Vector3(0,.74,.01),Vector3(.574,.621,-2.16),Vector3(-.513,.755,2.28),Vector3(-.513,.755,2.28)][k]))
			cam.fov=[24.,23.,24.,15.,14.,14.][k]
			if not (idx==1 and k>2):await shot(start+str(idx)+"-"+str(k),19)
		game.sim.braking=0.
		for station in ([527,986] if game.path.coastal else [567,685]):
			place_at(station)
			cam.position=car.to_global(Vector3(-.339,2.115,6.5))
			cam.look_at(car.to_global(Vector3(0,1.32,-.084)))
			cam.fov=48.5
			await shot(start+str(idx)+"-road"+str(station),20)
			cam.position=car.to_global(Vector3(0,1.146,-.997))
			cam.rotation=game.sim.incline+Vector3(-.119,0,0)
			cam.fov=65.
			await shot(start+str(idx)+"-hood"+str(station),18)

func shutter_study():
	await wait_frames(18)
	var v=game.sim
	var camera=game.camera
	game.hud.hide()
	game.fixed_camera=true
	place_at(119)
	var car=game.car
	for choice in [0,3]:
		car.set_wheel_style(choice)
		for k in 7:
			var kph=[0,12,22,45,78,120,203][k]
			for wheel in 4:
				v.wheel_speed[wheel]=kph/3.6/v.RADIUS
				v.wheel_angle[wheel]=.461
			camera.position=car.to_global(Vector3(2.85,.573,-1.977))
			camera.look_at(car.to_global(Vector3(.823,.37,-1.224)))
			camera.fov=22.
			await shot("hub-%d-%d"%[choice,k],13)
		camera.position=car.to_global(Vector3(-4.23,1.043,-5.94))
		camera.look_at(car.to_global(Vector3(.0,.773,-.339)))
		camera.fov=26.
		await shot("hub-%d-whole"%choice,16)
		v.wheel_speed.fill(0.)
		await wait_frames(2)
	game.fixed_camera=false
	game.reset()
	game.profile.camera=1
	game.automatic_test=true
	while game.sim.elapsed<5.08:await get_tree().process_frame
	await key(KEY_O)
	game.photo.select(3)
	await shot("hub-lens",15)
	game.photo.clean=true
	for denom in [40.,125.,250.,1000.]:
		game.photo.shutter=denom
		await shot("exposure-%d"%int(denom),17)
	game.photo.leave()
	game.reset()
	game.automatic_test=false
	await wait_frames(4)
	if game.car.exposure.covers[0].visible:push_error("Blur visible on parked car")

func rev_check():
	var menu=game.menus
	var before=game.timing.time
	var old_rpm=game.sim.rpm
	var old_pos=game.sim.pos
	menu.select_tab("Powertrain")
	menu.choose_preset("Qualifying")
	await wait_frames(8)
	hold(KEY_W,true)
	await get_tree().create_timer(.446).timeout
	await shot("test-rev",2)
	await get_tree().create_timer(1.015).timeout
	await shot("test-rev-high",1)
	var upper=game.display_model.rpm
	print("Audition  rpm ",upper," boost ",game.display_model.boost," cuts ",game.audition.limiter_hits)
	if upper<6830. or game.audition.limiter_hits==0 or game.display_model.boost>.3:push_error("Neutral limiter or boost")
	hold(KEY_W,false)
	await get_tree().create_timer(.66).timeout
	if game.display_model.rpm>=upper-700.:push_error("Throttle lift failed")
	await key(KEY_M)
	if not game.profile.muted:push_error("Mute in garage")
	await key(KEY_M)
	await get_tree().create_timer(3.53).timeout
	if game.audition.live or game.display_model.rpm!=920.:push_error("Sound did not return to idle")
	menu.rev_button.pressed.emit()
	await wait_frames(4)
	if not game.audition.live:push_error("Rev button")
	if game.sim.pos!=old_pos or game.timing.time!=before or game.sim.rpm!=old_rpm:push_error("Neutral disturbed live run")
	menu.choose_preset("Factory")
	menu.select_tab("Suspension")
	print("Engine preview  /  live RPM ",game.sim.rpm,"   clock ",game.timing.time)
