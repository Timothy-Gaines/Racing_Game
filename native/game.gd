extends Node3D
## APEX. Input is sampled at 120 Hz independently of rendering.
const Physics=preload("res://simulation.gd")
const Timing=preload("res://timing.gd")
const Circuit=preload("res://circuit.gd")
const Heat=preload("res://heat.gd")
const Model=preload("res://vehicle.gd")
const Seat=preload("res://cockpit.gd")
const TESTS=["--cut-review","--solis-check","--onboard","--lap-check","--grid","--cup-check","--race-film","--overrun","--seat","--engine","--race-test","--field","--mesa-gallery","--aero","--wheels","--optics","--stills","--squall","--pit","--locations","--courses","--coast-gallery","--studio","--photos","--smoke","--endurance","--benchmark","--soundcheck","--roadtest","--inputs","--lighting","--review","--pilot","--cinema","--gallery"]
const PERIODS=["DAYLIGHT","SUNSET","DUSK"]
var period:=-1
var road_wet:=-1
var args=OS.get_cmdline_user_args()
var studio=preload("res://studio.gd").new()
var display_model
var audition=preload("res://free_rev.gd").new()
var photo=preload("res://photograph.gd").new()
var album=preload("res://album.gd").new()
var testing:=false
var path
var heat
var fleet=preload("res://fleet.gd").new()
var race_config:={}
var finish_clock:=.0
var world=preload("res://world.gd").new()
var car
var surround=preload("res://surround.gd").new()
var camera=preload("res://view.gd").new()
var cabin
var hud=preload("res://hud.gd").new()
var menus=preload("res://menus.gd").new()
var rain=preload("res://rain.gd").new()
var sound=preload("res://audio.gd").new()
var ambience=preload("res://paddock_audio.gd").new()
var aids=preload("res://assists.gd").new()
var replay_traces
var traces=preload("res://traces.gd").new()
var replay=preload("res://lap_player.gd").new()
var profile
var sim
var timing
var focused:=true
var pad:=-1
var fixed_camera:=false
var automatic_test:=false
var last_quality:=-1
var time_to_save:=15.
var garage_height:=115.
var input_ready:=false
var switching:=false
var chart_return
var last_window_mode:=DisplayServer.WINDOW_MODE_WINDOWED

func _ready():
	get_tree().auto_accept_quit=false
	for flag in TESTS:
		if flag in args:testing=true
	if not testing:fit_window()
	profile=preload("res://profile.gd").new(testing)
	if testing:
		if "--solis" in args:profile.select_car(1)
		profile.mixed="--mixed" in args
		profile.wet="--wet" in args
		profile.course=2 if "--mesa" in args else (1 if "--bay" in args or "--coast-gallery" in args else 0)
		if "--rain-tune" in args:profile.tune=profile.Setup.preset(profile.model,"Rain")
		for arg in args:
			if arg.begins_with("--scale="):profile.resolution=clampi(arg.get_slice("=",1).to_int(),0,3)
			if arg.begins_with("--quality="):profile.quality=clampi(arg.get_slice("=",1).to_int(),0,2)
			if arg.begins_with("--sun="):profile.daylight=clampi(arg.get_slice("=",1).to_int(),0,2)
	path=Circuit.new(profile.course)
	add_child(world)
	world.build(path)
	get_window().title="APEX   /   "+path.SHORT[path.course]
	add_child(camera)
	add_child(studio)
	add_child(surround)
	use_model(profile.model)
	add_child(sound)
	add_child(ambience)
	ambience.prepare(sound)
	add_child(fleet)
	hud.fleet=fleet
	add_child(rain)
	add_child(aids)
	aids.build(path)
	traces.track=path
	add_child(traces)
	var ui=CanvasLayer.new()
	add_child(ui)
	menus.profile=profile
	menus.path=path
	hud.profile=profile
	hud.circuit=path
	hud.replay=replay
	reset()
	ui.add_child(hud)
	ui.add_child(menus)
	ui.add_child(photo)
	ui.add_child(album)
	album.configure(testing)
	hud.command.connect(action)
	menus.command.connect(action)
	menus.preview.connect(preview)
	settings()
	check_pads()
	Input.joy_connection_changed.connect(check_pads)
	input_ready=true
	if testing:
		var test=preload("res://verification.gd").new()
		add_child(test)
		test.run.call_deferred(self)
	elif "--solis" in args:
		# Optional showroom shortcut. Esc always restores the saved setup.
		action("tune")
		menus.choose_car(1)

# The focused car owns the full-resolution rig and its live instruments.
# Workshop previews and replays deliberately leave the driving profile alone.
func use_model(id:int):
	if car and car.model==id:return
	if car:
		cabin.update_state(false)
		studio.release_model()
		car.free()
	car=Model.new(Model.mesh_for(id))
	add_child(car)
	car.add_lights()
	cabin=Seat.new(id)
	car.body.add_child(cabin)
	if surround.faces.is_empty():surround.build(car)
	else:surround.bind_model(car)
	car.set_surface(profile.wet)
	car.set_time(maxi(0,period))
	car.detail_shadows(profile.quality<2 and not studio.visible)
	camera.set_cull_mask_value(5,not studio.visible)
	camera.seat=profile.garage(id).seat
	cabin.sync_lighting()
	camera.snap=true

func fit_window():
	if DisplayServer.get_name()=="headless" or get_window().mode!=Window.MODE_WINDOWED:return
	var work=DisplayServer.screen_get_usable_rect(get_window().current_screen)
	if work.size.x<=0 or work.size.y<=0:return
	# Keep the full HUD and title bar accessible on smaller laptop displays.
	var maximum=work.size-Vector2i(48,76)
	var requested=get_window().size
	var factor=minf(float(maximum.x)/requested.x,float(maximum.y)/requested.y)
	if factor<=0. or factor>=1.:return
	get_window().size=Vector2i(Vector2(requested)*factor)
	get_window().position=work.position+(work.size-get_window().size)/2

func check_pads(_device=0,_connected=false):
	var ids=Input.get_connected_joypads()
	pad=ids[0] if ids.size() else -1
	hud.show_pad=pad>=0

func settings():
	camera.seat=profile.garage(car.model).seat
	if int(profile.wet)!=road_wet:
		road_wet=int(profile.wet)
		world.set_wet(profile.wet)
		car.set_surface(profile.wet)
		aids.planner=preload("res://driver.gd").new(path,.823 if profile.wet else 1.)
		period=-1
	if profile.daylight!=period:
		period=profile.daylight
		world.set_time(period)
		car.set_time(period)
		traces.period=period
		cabin.sync_lighting()
	var factor=profile.RENDER_SCALE[profile.resolution]
	var display=get_viewport()
	if not is_equal_approx(display.scaling_3d_scale,factor):
		# Scaling touches only 3D. Keep menus, atlas text and the HUD at
		# display resolution, including at 70% and 85% internal resolution.
		display.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
		display.scaling_3d_scale=factor
		if factor<1.:display.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR
	if last_quality==profile.quality:return
	var q=profile.quality
	get_viewport().msaa_3d=[Viewport.MSAA_2X,Viewport.MSAA_DISABLED,Viewport.MSAA_4X][q]
	get_viewport().use_taa=q>0
	get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if q==0 else Viewport.SCREEN_SPACE_AA_DISABLED
	world.env.ssil_enabled=q>0
	world.env.ssao_enabled=q>0
	world.env.ssr_enabled=q>0
	world.light.directional_shadow_max_distance=[70,108,165][q]
	world.light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q==2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	world.light.directional_shadow_split_1=.1 if q==2 else .201
	car.detail_shadows(q<2 and not studio.visible)
	last_quality=q

func preview(height:float,paint:int):
	if studio.visible and car.model!=menus.draft.model:
		use_model(menus.draft.model)
		display_model=Physics.new(path,menus.draft)
		audition=preload("res://free_rev.gd").new()
		menus.rev_rpm=0.
		car.sync(display_model)
		car.set_entry(-1)
		studio.fit(car)
		studio.set_pose(mini(studio.pose,4),camera,true)
	garage_height=height
	car.set_paint(paint)
	car.set_wheel_style(menus.rim_index)
	car.set_aero(menus.draft)
	car.set_graphics(menus.graphic_index)
	studio.update_pending=4

func reset(film:Dictionary={}):
	traces.restart(true)
	if not film:use_model(profile.model)
	camera.seat=profile.garage(car.model).seat
	var tuning=profile.tune.duplicate()
	if not race_config.is_empty() and profile.wet and race_config.get("fit_rain",true):tuning.compound=3
	sim=Physics.new(path,tuning,profile.wet)
	timing=Timing.new(path,profile)
	finish_clock=.0
	heat=null
	if not race_config.is_empty():
		if film:
			heat=preload("res://race_library.gd").restore(film,path,timing)
			sim=heat.cars[0]
		else:
			heat=Heat.new(path,sim,timing,race_config.laps,race_config.skill,race_config.slot,race_config.round,race_config.get("order",[]),race_config.get("mixed",profile.mixed))
			heat.team=race_config.cup
			heat.appearance(profile.paint,profile.rims,profile.graphics)
		fleet.setup(heat,self)
	else:
		fleet.clear()
		car.set_entry(-1)
		car.paint.set_shader_parameter("picture_car",false)
	hud.heat=heat
	menus.heat=heat
	menus.table=false
	hud.nav.clear()
	aids.guide_speeds=preload("res://driver.gd").guide(path,sim)
	hud.corner_speeds=aids.guide_speeds
	hud.sim=sim
	hud.timing=timing
	hud.fade=1.
	hud.message_left=0.
	car.sync(sim)
	if not film:fit_profile()
	camera.reset()
	if heat:camera.showcase=0.

func recover():
	if not sim.moving:return
	traces.restart()
	if heat:
		heat.recover()
		sim=heat.cars[0]
		hud.sim=sim
		camera.reset()
		camera.showcase=0.
		car.sync(sim)
		return
	var previous=sim
	var r=previous.road
	# Rejoin at the same longitudinal coordinate. Recovery cannot jump a sector.
	sim=Physics.new(path,profile.tune,profile.wet)
	sim.pos=previous.pos-Vector2(cos(r.z),sin(r.z))*r.y
	sim.road=path.project(sim.pos,int(r.x))
	sim.heading=r.z
	sim.update_surface()
	sim.temperatures=previous.temperatures
	sim.disc_temp=previous.disc_temp
	sim.elapsed=previous.elapsed
	sim.moving=true
	hud.sim=sim
	car.sync(sim)
	timing.invalidate("RECOVERED")
	camera.reset()
	camera.showcase=0.

func fit_profile():
	car.set_paint(profile.paint)
	car.set_wheel_style(profile.rims)
	car.set_graphics(profile.graphics)
	car.paint.set_shader_parameter("picture_car",false)
	camera.seat=profile.seat

func close_menu():
	if studio.visible:
		studio.leave(camera,world,car)
		use_model(profile.model)
		car.detail_shadows(profile.quality<2)
		car.set_time(period)
		traces.show()
		if car.model==sim.model:car.sync(sim)
	if heat:
		fleet.show()
		if not heat.archive:heat.appearance(profile.paint,profile.rims,profile.graphics)
		car.set_entry(0)
		for i in fleet.rivals.size():
			fleet.fit(fleet.rivals[i],heat.entries[i+1])
	if menus.opened!="":menus.dismiss()
	hud.show()
	if not heat or not heat.archive:fit_profile()
	camera.dragging=false
	if profile.dirty:profile.save()

func settle_results(block=false):
	if heat.classified:return
	heat.settle(0 if block else 7160)
	if heat.classified and heat.team:
		if profile.cups[heat.difficulty].record(heat):profile.save()

func finish(dt:float):
	if not replay.active:
		review_lap()
		hud.at_line=true
		replay.seek(maxf(.0,heat.flag_time-.946))
		replay.rate=1
		replay.camera=4
		finish_clock=.0
	settle_results()
	replay.length=minf(heat.elapsed,heat.flag_time+.608)
	if heat.thumbnail.is_empty() and finish_clock>1.56 and finish_clock<3.24:
		var image=get_viewport().get_texture().get_image()
		if image and not image.is_empty():
			var scale=416./image.get_width()
			image.resize(416,clampi(roundi(image.get_height()*scale),132,312),Image.INTERPOLATE_BILINEAR)
			heat.thumbnail=image.save_jpg_to_buffer(.89)
	finish_clock+=dt
	if finish_clock>3.23 and heat.classified:
		hud.at_line=false
		review_command("exit_review")

func finish_angle():
	# A fixed trackside lens follows the winner's or player's actual path
	# across the beam, keeping the chequered stripe visible in the frame.
	camera.cockpit=false
	camera.h_offset=0.
	camera.v_offset=0.
	camera.position=Vector3(10.6,1.71,-7.17)
	var point=car.position+Vector3.UP*.691
	camera.look_at(point)
	var distance=camera.position.distance_to(point)
	camera.fov=clampf(rad_to_deg(2.*atan2(2.788+.017*distance,distance)),9.,62.)

func results():
	camera.dragging=false
	hud.hide()
	menus.open("results",false)

func review_lap():
	if heat:
		if not heat.can_watch():return
		replay.load_trace(path,sim.t,sim.wet,heat.entries[0].history.frames,heat.elapsed)
	elif not replay.start(path,profile):return
	close_menu()
	if heat:
		fleet.is_film=true
		fleet.apply_focus(self,0)
	camera.reset()
	camera.showcase=0.
	replay.was_hidden=hud.is_hidden
	replay.was_telemetry=hud.telemetry
	hud.is_hidden=false
	hud.telemetry=false
	hud.sim=replay.sim
	hud.message_left=0.
	hud.nav.clear()
	traces.hide()
	replay_traces=preload("res://traces.gd").new()
	replay_traces.track=path
	replay_traces.period=period
	add_child(replay_traces)

func change_driver(step:int):
	if not heat or not replay.active:return
	var id=posmod(fleet.focus+step,Heat.COUNT)
	var clock=replay.current
	var angle=replay.camera
	var speed=replay.rate
	var still=replay.paused
	replay.load_trace(path,heat.cars[id].t,sim.wet,heat.entries[id].history.frames,heat.elapsed)
	replay.seek(clock)
	replay.camera=angle
	replay.preview_cut(heat.showcase and id==1)
	replay.rate=speed
	replay.paused=still
	hud.sim=replay.sim
	fleet.apply_focus(self,id)
	camera.reset()
	camera.showcase=0.
	hud.notify("#%02d    %s"%[Heat.NUMBERS[id],heat.driver_name(id).to_upper()],1.4)

func review_command(key:String):
	match key:
		"pause","resume","exit_review":
			replay.stop()
			replay_traces.queue_free()
			replay_traces=null
			hud.sim=sim
			hud.is_hidden=replay.was_hidden
			hud.telemetry=replay.was_telemetry
			hud.message_left=0.
			hud.nav.clear()
			hud.scrubbing=false
			traces.show()
			camera.reset()
			camera.showcase=0. if sim.moving or profile.camera else 1.
			if heat:
				fleet.reset_playback()
				fleet.apply_focus(self,0)
				car.sync(sim)
				results()
			else:
				action("pause")
				menus.set_pause_tab("Laps")
			if chart_return:
				menus.analysis=chart_return
				chart_return=null
				menus.build()
		"down":change_driver(-1)
		"up":change_driver(1)
		"play":replay.toggle()
		"reset":
			replay.seek(0.)
			replay.paused=false
		"seek_back":replay.seek(replay.current-5.)
		"seek_ahead":replay.seek(replay.current+5.)
		"rate":replay.rate=(replay.rate+1)%replay.RATES.size()
		"camera":
			replay.camera=(replay.camera+1)%replay.modes()
			camera.reset()
			camera.showcase=0.
			hud.notify(replay.CAMERAS[replay.camera].to_upper(),1.1)

func load_course():
	if switching or menus.opened!="courses":return
	switching=true
	var film={}
	var config={}
	if menus.pending_mode==3:
		if menus.tape_slot<0:
			switching=false
			return
		menus.apply.text="Loading replay…"
		menus.apply.disabled=true
		await RenderingServer.frame_post_draw
		if not input_ready:return
		film=profile.library.read(menus.tape_slot)
		if not film:
			menus.tape_message="Could not load this recording. The current run is unchanged."
			menus.build()
			switching=false
			return
		var grid=range(Heat.COUNT)
		for i in grid.size():grid[film.drivers[i].row]=i
		config={"laps":film.laps,"skill":film.level,"slot":grid.find(0),"cup":false,"round":film.round,"order":grid}
		config.mixed=profile.Setup.model_of(film.drivers[1].setup)!=profile.Setup.model_of(film.drivers[0].setup)
		menus.pending_course=film.course
		menus.pending_wet=film.wet
		menus.pending_day=film.day
	else:
		config=menus.events.race_spec(menus)
		profile.select_car(menus.pending_model)
	var next=menus.pending_course
	var water=menus.pending_wet
	var day=menus.pending_day
	menus.apply.text="Preparing track…"
	menus.apply.disabled=true
	await RenderingServer.frame_post_draw
	if not input_ready:return
	cabin.update_state(false)
	race_config=config
	profile.select_route(next,water)
	profile.daylight=day
	profile.save()
	if path.course!=next:
		remove_child(aids)
		aids.queue_free()
		remove_child(world)
		world.queue_free()
		path=Circuit.new(next)
		world=preload("res://world.gd").new()
		add_child(world)
		world.build(path)
		get_window().title="APEX   /   "+path.SHORT[path.course]
		get_world_3d().environment=world.env
		aids=preload("res://assists.gd").new()
		add_child(aids)
		aids.build(path)
		traces.track=path
		menus.path=path
		hud.set_course(path)
		last_quality=-1
		road_wet=-1
		period=-1
	settings()
	reset(film)
	if film:
		review_lap()
		if heat.showcase:
			change_driver(1)
			replay.camera=replay.Picture.MODE if replay.picture else 4
			hud.notify("LAST LIGHT    /    RED MESA",2.)
	else:close_menu()
	if not heat:hud.notify(path.label+"   /   "+("WET" if water else "DRY"),2.3)
	switching=false

func action(key:String):
	if switching:return
	if key=="fps":
		hud.show_fps=not hud.show_fps
		return
	if menus.analysis:
		if key=="resume":
			menus.close_analysis()
			return
		if key in ["watch_reference","watch_marker"]:
			var selection=menus.analysis
			var line=selection.b if key=="watch_reference" else selection.a
			if not line:return
			review_lap()
			if not replay.active:return
			chart_return=selection
			if heat and line.driver!=0:change_driver(line.driver)
			replay.seek(line.start+line.time[selection.focus]-2.25)
			replay.camera=3
			return
		if not key in ["quit","fullscreen","snapshot"]:return
	if hud.at_line and not key in ["mute","fullscreen","quit","snapshot"]:
		if key in ["pause","play","exit_review","resume"]:finish_clock=4.
		return
	if heat and heat.phase==Heat.FLAG and not replay.active:
		if key=="resume" and menus.opened=="results" and menus.saving:
			menus.film_picker(false)
			return
		if key=="resume" and menus.opened=="courses":
			results()
			return
		if key=="resume" and menus.opened=="results":key="courses"
		if not key in ["fullscreen","quit","courses","next_round","race","solo","watch","again","load_course","snapshot","mute","photos"]:return
	if key=="photo":
		photo.enter(self)
		return
	if key=="snapshot":
		album.take()
		return
	if key=="photos":
		album.open_folder()
		return
	if menus.opened=="garage":
		match key:
			"hood":
				studio.open_hood(car,camera)
				menus.hood_open=studio.engine.opened
				menus.hood_button.text=menus.hood_caption()
				return
			"rev":
				audition.blip()
				return
			"camera":
				studio.set_pose(studio.pose+1,camera)
				return
			"spin":
				studio.spin=not studio.spin
				return
			"hide","showcase":
				studio.photo=not studio.photo
				menus.visible=not studio.photo
				return
			"resume":
				if studio.photo:
					studio.photo=false
					menus.show()
					return
	if replay.active and not key in ["mute","hide","lighting","telemetry","fullscreen","quit"]:
		review_command(key)
		return
	match key:
		"review","watch":review_lap()
		"solo","again":
			if key=="again" and (not heat or heat.team):return
			if key=="solo":race_config={}
			reset()
			close_menu()
		"courses","race","next_round":
			var selected=0
			if heat:selected=3 if heat.archive else (2 if heat.team else 1)
			if key=="race":selected=1
			if key=="next_round":selected=2
			menus.open("courses",sim.moving,selected)
			camera.dragging=false
			hud.hide()
		"load_course":load_course()
		"surface":
			race_config={}
			profile.select_surface(not profile.wet)
			close_menu()
			settings()
			reset()
			hud.notify("WET TRACK   /   RAIN TIRES RECOMMENDED" if profile.wet else "DRY TRACK",2.4)
		"pause","tune":
			if profile.dirty:profile.save()
			camera.dragging=false
			if key=="tune":
				cabin.update_state(false)
				traces.hide()
				fleet.hide()
				fleet.silence()
				car.set_entry(-1)
				aids.update(sim,timing,profile,hud,false)
				display_model=Physics.new(path,profile.tune)
				audition=preload("res://free_rev.gd").new()
				car.sync(display_model)
				car.detail_shadows(false)
				studio.enter(camera,world,car)
			menus.open("pause" if key=="pause" else "garage",sim.moving)
			hud.hide()
		"resume":close_menu()
		"setup","paint":
			close_menu()
			if key=="setup":
				reset()
				hud.notify(profile.Setup.TITLES[profile.model]+"    /    SETUP APPLIED")
			else:hud.notify("SAVED")
		"garage_restored":
			camera.orbit=0.
			camera.zoom=1.
			camera.elevation=0.
		"reset":
			close_menu()
			reset()
		"recover":recover()
		"fullscreen":
			var current=DisplayServer.window_get_mode()
			if current in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
				DisplayServer.window_set_mode(last_window_mode)
			else:
				last_window_mode=current
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"settings":settings()
		"seat_view":camera.reset()
		"lighting":
			profile.daylight=(profile.daylight+1)%3
			settings()
			profile.save()
			hud.notify(PERIODS[profile.daylight],1.1)
		"mute","camera","line","ghost":
			if key=="mute":
				profile.muted=not profile.muted
				hud.notify("SOUND OFF" if profile.muted else "SOUND ON",1.1)
			if key=="camera":
				profile.camera=(profile.camera+1)%camera.VIEWS.size()
				camera.reset()
				camera.showcase=0. if heat or sim.moving or profile.camera else 1.
				hud.notify(camera.VIEWS[profile.camera].to_upper(),1.1)
			if key=="ghost":
				if heat:
					hud.notify("GHOST   /   TIME TRIAL ONLY")
					return
				profile.ghost_on=not profile.ghost_on
				hud.notify(("GHOST ON" if profile.best_trace else "SET A CLEAN LAP FOR A GHOST") if profile.ghost_on else "GHOST OFF")
			if key=="line":
				profile.line_on=not profile.line_on
				hud.notify("DRIVING GUIDE ON" if profile.line_on else "DRIVING GUIDE OFF")
			profile.save()
		"telemetry":hud.telemetry=not hud.telemetry
		"hide":hud.is_hidden=not hud.is_hidden
		"up","down":
			if sim.t.manual:sim.shift(sim.gear+(1 if key=="up" else -1))
			else:hud.notify("AUTOMATIC   /   CHANGE IN TUNING",1.4)
		"quit":
			shutdown()

func shutdown():
	if not input_ready:return
	input_ready=false
	if heat and heat.phase==Heat.FLAG:settle_results(true)
	if profile.dirty:profile.save()
	fleet.shutdown()
	ambience.shutdown()
	sound.shutdown()
	cabin.update_state(false)
	# Allow the mix thread to release queued WAV loop playbacks while the main
	# window fades. Retire GPU resources before closing the rendering device.
	var veil=CanvasLayer.new()
	veil.layer=20
	add_child(veil)
	var screen=ColorRect.new()
	veil.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.color=Color(0.,0.,0.,0.)
	await create_tween().tween_property(screen,"color",Color.BLACK,.231).finished
	var tree=get_tree()
	for child in get_children():
		if child!=veil:child.queue_free()
	for k in 8:await tree.process_frame
	tree.quit()

func _notification(event):
	if not input_ready:return
	if event==NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
		return
	if testing:return
	if event==NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused=false
		if photo.active:
			photo.drag=""
			return
		if replay.active:replay.paused=true
		elif (sim.moving or heat) and menus.opened=="":action("pause")
		camera.dragging=false
	elif event==NOTIFICATION_APPLICATION_FOCUS_IN:focused=true

func _input(e):
	if not input_ready:return
	if photo.active:
		photo.handle(e)
		get_viewport().set_input_as_handled()
		return
	var cmd=""
	if e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		camera.dragging=false
	if e is InputEventMouseMotion and camera.dragging:
		camera.drag(e.relative)
	if e is InputEventKey and e.pressed and not e.echo:
		hud.show_pad=false
		var k=e.keycode if e.keycode else e.physical_keycode
		cmd={KEY_ESCAPE:"pause",KEY_P:"pause",KEY_R:"reset",KEY_F:"recover",KEY_C:"camera",KEY_T:"tune",KEY_V:"telemetry",KEY_L:"line",KEY_G:"ghost",KEY_M:"mute",KEY_F11:"fullscreen",KEY_F3:"fps",KEY_F12:"snapshot",KEY_O:"photo",KEY_B:"courses",KEY_J:"race",KEY_H:"hide",KEY_Q:"down",KEY_E:"up",KEY_N:"lighting"}.get(k,"")
		if replay.active:
			cmd={KEY_SPACE:"play",KEY_LEFT:"seek_back",KEY_RIGHT:"seek_ahead",KEY_X:"rate",KEY_P:"play",KEY_BRACKETLEFT:"down",KEY_BRACKETRIGHT:"up",KEY_TAB:"up"}.get(k,cmd)
		if menus.opened=="garage" and studio.photo and k==KEY_SPACE:cmd="spin"
		if menus.opened=="garage" and k==KEY_K:cmd="hood"
	if e is InputEventJoypadButton and e.pressed:
		hud.show_pad=true
		if menus.opened!="" and e.button_index==JOY_BUTTON_DPAD_UP:return
		cmd={JOY_BUTTON_START:"pause",JOY_BUTTON_LEFT_SHOULDER:"down",JOY_BUTTON_RIGHT_SHOULDER:"up",JOY_BUTTON_Y:"camera",JOY_BUTTON_X:"recover",JOY_BUTTON_BACK:"telemetry",JOY_BUTTON_DPAD_DOWN:"photo",JOY_BUTTON_DPAD_UP:"tune"}.get(e.button_index,"")
		if replay.active:
			cmd={JOY_BUTTON_A:"play",JOY_BUTTON_B:"exit_review",JOY_BUTTON_X:"rate",JOY_BUTTON_DPAD_LEFT:"seek_back",JOY_BUTTON_DPAD_RIGHT:"seek_ahead"}.get(e.button_index,cmd)
		if menus.opened!="" and e.button_index==JOY_BUTTON_B:cmd="resume"
		if menus.opened=="garage" and e.button_index==JOY_BUTTON_LEFT_SHOULDER:cmd="hood"
	if cmd.is_empty():return
	if menus.opened!="":
		if cmd=="pause" or (menus.opened=="garage" and cmd=="tune") or (menus.opened=="courses" and cmd=="courses"):cmd="resume"
		if cmd in ["courses","race"] and menus.opened=="garage":return
		if cmd=="race" and menus.opened=="courses":cmd="resume"
		if not cmd in ["resume","tune","fullscreen","reset","snapshot","photo","courses","race"]:
			if menus.opened!="garage" or not cmd in ["camera","spin","hide","mute","hood"]:return
	get_viewport().set_input_as_handled()
	action(cmd)

func _unhandled_input(e):
	if photo.active or menus.opened in ["pause","courses","results"]:return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT:camera.dragging=true
		elif e.button_index==MOUSE_BUTTON_WHEEL_UP:camera.zoom=maxf(.524 if studio.visible else .715,camera.zoom-.064)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:camera.zoom=minf(1.256 if studio.visible else 1.45,camera.zoom+.064)

func axis(id:JoyAxis,dead:float=.13) -> float:
	if pad<0 or not focused:return 0.
	var v=Input.get_joy_axis(pad,id)
	return signf(v)*maxf(0.,absf(v)-dead)/(1.-dead)

func key(k:Key) -> float:
	return 1. if focused and Input.is_physical_key_pressed(k) else 0.

func button(k:JoyButton) -> float:
	return 1. if focused and pad>=0 and Input.is_joy_button_pressed(pad,k) else 0.

func _physics_process(_dt):
	if not input_ready or photo.active or replay.active or menus.opened!="" or fixed_camera or not focused or "--roadtest" in args:return
	var gas=maxf(maxf(key(KEY_W),key(KEY_UP)),axis(JOY_AXIS_TRIGGER_RIGHT,.036))
	var brake=maxf(maxf(key(KEY_S),key(KEY_DOWN)),axis(JOY_AXIS_TRIGGER_LEFT,.036))
	var turn=maxf(key(KEY_D),key(KEY_RIGHT))-maxf(key(KEY_A),key(KEY_LEFT))
	if not turn:turn=axis(JOY_AXIS_LEFT_X)
	var park=maxf(key(KEY_SPACE),button(JOY_BUTTON_A))
	if heat:
		if heat.phase==Heat.FLAG:return
		heat.step(gas,brake,turn,park,automatic_test)
		if heat.phase==Heat.LIVE:
			if heat.cars[0]!=sim:
				sim=heat.cars[0]
				hud.sim=sim
				traces.restart()
				camera.snap=true
			traces.tick(sim)
			fleet.physics()
		return
	if automatic_test:
		var test=aids.planner.controls(sim)
		gas=test.x
		brake=test.y
		turn=test.z
		park=0.
	sim.tick(gas,brake,turn,park,not automatic_test)
	timing.tick(sim)
	traces.tick(sim)
	time_to_save-=_dt
	if time_to_save<0.:
		if profile.dirty:profile.save()
		time_to_save=18.

func _process(delta):
	if not input_ready:return
	var dt=minf(delta,.12)
	ambience.update(self,dt)
	if photo.active:
		photo.compose(dt)
		return
	if heat and heat.phase==Heat.FLAG and (hud.at_line or (not replay.active and menus.opened=="")):
		finish(dt)
	var open=menus.opened!=""
	var garage=menus.opened=="garage"
	if not open and not (replay.active and replay.paused):
		if is_instance_valid(world.harbor_props):world.harbor_props.animate(dt)
		if is_instance_valid(world.alpine):world.alpine.animate(dt)
		if is_instance_valid(world.badlands):world.badlands.animate(dt)
	var vehicle=sim
	var seat_view=menus.opened=="pause" and menus.pause_tab=="Cockpit"
	var view=3 if seat_view else profile.camera
	if garage:
		rain.park(car)
		car.body.position.y=(garage_height-115.)*.001
		for i in 4:
			var camber=menus.draft.camber_f if i<2 else menus.draft.camber_r
			var toe=menus.draft.toe_f if i<2 else menus.draft.toe_r
			car.pivots[i].rotation.z=-signf(car.wheel_x[i])*deg_to_rad(camber)
			car.pivots[i].rotation.y=signf(car.wheel_x[i])*deg_to_rad(toe)
		surround.refresh(car,studio.env,profile.quality,true,period,0)
		studio.move(camera,dt,profile.quality,Vector2(axis(JOY_AXIS_RIGHT_X),axis(JOY_AXIS_RIGHT_Y)))
		var pedal=maxf(key(KEY_W),axis(JOY_AXIS_TRIGGER_RIGHT,.044))
		if menus.visible and is_instance_valid(menus.rev_button) and menus.rev_button.button_pressed:pedal=1.
		audition.frame(display_model,menus.draft,pedal if focused else 0.,dt)
		car.afterfire(display_model)
		if studio.engine:
			studio.engine.advance(car,display_model,audition.live,audition.shake,dt)
			if studio.engine.visible and studio.engine.lift<1.:studio.update_pending=3
		if audition.live or menus.rev_rpm>0.:
			menus.rev_rpm=display_model.rpm if audition.live else .0
			menus.rev_boost=display_model.boost
			menus.rev_cut=display_model.cut
			if is_instance_valid(menus.diagram):menus.diagram.queue_redraw()
			car.body.rotation.z=audition.shake*.0025
			studio.update_pending=2
		sound.sweep_speed=0.
		sound.update(display_model,profile,dt,not audition.live or not focused,false,1.,1.-smoothstep(.13,.92,audition.idle_time))
		return
	if replay.active:
		if not hud.scrubbing:replay.tick(dt)
		replay_traces.period=period
		replay.render_traces(replay_traces)
		if replay.cut:camera.snap=true
		replay.cut=false
		vehicle=replay.sim
		view=replay.camera
	else:traces.render_puffs()
	# A short exposure at 60 fps gives the spokes their actual arc of travel.
	var shutter=1./125. if profile.quality>0 else 0.
	if replay.active:shutter*=replay.speed()
	car.sync(vehicle,shutter)
	car.project_lights(world.asphalt)
	world.control.update(vehicle,timing,profile,replay.active,heat)
	if hud.at_line:
		finish_angle()
	elif testing and view==4 and not replay.active:
		replay.sim=sim
		replay.director(camera,car)
	elif replay.active and view==4:
		replay.director(camera,car)
	elif replay.active and replay.directed():
		replay.picture.shoot(camera,vehicle,car,dt,replay.current)
	elif replay.active and view==5:
		camera.rolling(dt,vehicle,car,Vector2(axis(JOY_AXIS_RIGHT_X),axis(JOY_AXIS_RIGHT_Y)))
	elif not fixed_camera and (menus.opened!="pause" or camera.snap or seat_view):
		camera.back=(Input.is_key_pressed(KEY_SHIFT) or button(JOY_BUTTON_RIGHT_STICK)) and not open
		camera.update(dt,vehicle,car,view,garage,Vector2.ZERO if seat_view else Vector2(axis(JOY_AXIS_RIGHT_X),axis(JOY_AXIS_RIGHT_Y)),heat!=null)
	if camera.cockpit!=cabin.active:
		cabin.update_state(camera.cockpit)
		camera.set_cull_mask_value(5,not camera.cockpit)
	var air_step=0. if open or (replay.active and (replay.paused or hud.scrubbing)) else dt
	hud.interior=camera.cockpit
	fleet.render(self,vehicle,air_step,shutter,period)
	rain.refresh(air_step*(replay.RATES[replay.rate] if replay.active else 1.),vehicle,car,camera,profile)
	if vehicle.wet:world.asphalt.set_shader_parameter("rain_time",rain.clock if profile.rain else -1.)
	surround.refresh(car,world.env,profile.quality,false,period,3 if camera.cockpit else view)
	world.water_image.follow(camera,car,vehicle.slope,profile.quality,world.wet,camera.cockpit or (view==2 and not camera.back),heat!=null)
	cabin.timing_page(heat,fleet.focus if heat and replay.active else 0,replay.current if replay.active else heat.elapsed if heat else .0)
	cabin.refresh(vehicle,profile,car,camera.glance.x)
	aids.update(sim,timing,profile,hud,not open and not replay.active,heat==null)
	if hud.visible:hud.update(dt)
	sound.sweep_speed=absf(sin(TAU*minf(1.,rain.cycle/.72))) if rain.active else 0.
	sound.update(vehicle,profile,dt,not focused or open or (replay.active and (replay.paused or hud.scrubbing)),camera.cockpit,replay.speed() if replay.active else 1.)
