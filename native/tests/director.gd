extends RefCounted
## Local movie capture using the same live game, garage, pilots and lap
## recordings as the release. Cuts use the game clock, not the PC clock.
const Heat=preload("res://heat.gd")
const Setup=preload("res://setup.gd")
const Timing=preload("res://timing.gd")
var qa
var game
var cam
var menu
var fps=60
var frame=0
var title:=""
var shop
var proof=false

func run(suite):
	qa=suite
	game=qa.game
	menu=game.menus
	cam=game.camera
	shop=game.studio
	proof="--proof" in game.args
	for s in game.args:
		if s.begins_with("--fps="):fps=clampi(s.get_slice("=",1).to_int(),10,120)
	if "--vista" in game.args:await vista()
	elif game.path.desert:await desert()
	elif game.path.coastal:await water()
	else:await alpine()
	cut("end")
	print("End film ",game.path.label," at %.3f s"%[float(frame)/fps])

func cut(name):
	title=name
	print("CUT ",title," at %d drawn %d  %.3f s"%[frame,Engine.get_frames_drawn(),float(frame)/fps])

func wait(seconds:float):
	var frames=roundi(seconds*fps)
	await qa.wait_frames(frames)
	frame+=frames

func more():
	await qa.wait_frames(1)
	frame+=1

func position(shot,a,h,zoom):
	shop.set_pose(shot,cam,true)
	cam.orbit=a
	cam.elevation=h
	cam.zoom=zoom

func angle(view:int,visible_hud:bool):
	cam.reset()
	cam.showcase=0.
	game.hud.is_hidden=not visible_hud
	game.hud.message_left=0.
	if game.replay.active:game.replay.camera=view
	else:game.profile.camera=view

func go():
	menu.apply.pressed.emit()
	await wait(.18)
	if not game.heat or game.heat.phase!=Heat.GRID:push_error("Expected grid")
	game.automatic_test=true

func race_after(time:float):
	# Fast-forward only between shots. All six cars complete the same steps.
	game.automatic_test=true
	for i in 120000:
		if game.heat.phase==Heat.FLAG or game.heat.elapsed>=time:break
		game._physics_process(1./120.)
	print("Cut to race clock ",game.heat.elapsed,"  at ",game.heat.entries[0].progress)

func watch():
	race_after(680.)
	if game.heat.phase!=Heat.FLAG:
		push_error("No finish")
		return
	game.automatic_test=false
	game.settle_results(true)
	game.review_lap()
	game.replay.paused=false

func seek(t:float,view:int,driver:int,rate=0,ui=false):
	if driver!=game.fleet.focus:game.change_driver(driver-game.fleet.focus)
	game.replay.seek(t)
	game.replay.rate=rate
	game.replay.paused=false
	angle(view,ui)
	print("Replay ",driver," time ",t,"  at ",game.replay.sim.last_distance)

func distance(m:float,id:int=0):
	var data=game.heat.entries[id].history.frames
	var k=Timing.lower_frame(data,1,m)
	return data[k][0]

func trackside(m:float,side:float,h:float,offset:float,duration:float,dilation=1,id=0,margin=3.4):
	var s=distance(m,id)-offset
	seek(s,0,id,dilation)
	game.fixed_camera=true
	cam.cockpit=false
	cam.h_offset=0.
	cam.v_offset=0.
	cam.position=game.path.point(roundi(m/game.path.STEP),side,h)
	var count=roundi(fps*duration)
	for i in count:
		var state=game.replay.sim
		var target=Vector3(state.pos.x,state.height+.668,state.pos.y)
		var dir=Vector3(sin(state.heading),0,-cos(state.heading))
		target+=dir*.3
		cam.look_at(target)
		var d=cam.position.distance_to(target)
		cam.fov=clampf(rad_to_deg(2.*atan2(margin+.0302*d,d)),8.,63.)
		await more()
	game.fixed_camera=false

# Moving camera arm in car coordinates, in metres. Each shot starts from
# a time in a completed six-car simulation and includes pre-roll for TAA.
func vista():
	game.race_config={"laps":1,"skill":1,"slot":3,"round":0,"cup":false}
	game.reset()
	await wait(.16)
	watch()
	var stations=[[72,650,1320,2140,2560,3100],[68,590,1460,2320,2970,3710],[69,286,780,1880,3010,3920]][game.path.course]
	var start=[Vector3(-3.4,2.2,11),Vector3(2.8,.64,-6.65),Vector3(-6,1,2),Vector3(1,10,17),Vector3(-2.1,.68,-6.6),Vector3(.4,1,6)]
	var end=[Vector3(-1,1.2,7),Vector3(.9,.46,-5.5),Vector3(-5,.58,-2),Vector3(3,2.7,11),Vector3(-4.3,1,-5.9),Vector3(-2.3,.68,5.5)]
	game.fixed_camera=true
	for k in 6:
		seek(distance(stations[k]),0,0,0 if k in [0,3,5] else 1)
		cam.cockpit=false
		cam.h_offset=0.
		cam.v_offset=0.
		var duration=roundi(3.6*fps)
		for j in range(-8,duration):
			var f=clampf(float(j)/duration,0.,1.)
			var state=game.replay.sim
			var anchor=Vector3(state.pos.x,state.height,state.pos.y)
			var arm=start[k].lerp(end[k],f)
			var basis=Basis(Vector3.UP,-state.heading)
			cam.position=anchor+basis*arm
			cam.look_at(anchor+basis*Vector3(0,[1.39,1.03,1.,1.8,1.,1.32][k],-2. if k==3 else 0.))
			cam.fov=[47.,34.,37.,47.,35.,46.][k]
			if j==0:cut("vista%d"%k)
			await more()
			if proof and j==6:
				await qa.shot("vista%d-%d"%[game.path.course,k],1)
				break
	game.fixed_camera=false

func desert():
	# Clean cobalt followed by the Attack package fitted in the garage.
	game.action("tune")
	menu.choose_preset("Qualifying")
	menu.select_tab("Aero")
	game.action("hide")
	position(0,-.429,-.018,1.018)
	await wait(.53)
	cut("Cobalt")
	for i in roundi(3.46*fps):
		var f=i/(3.46*fps)
		cam.orbit=lerpf(-.429,.111,smoothstep(-.21,1.28,f))
		cam.elevation=-.018+f*.025
		if i==roundi(.24*fps):qa.hold(KEY_W,true)
		if i==roundi(.861*fps):qa.hold(KEY_W,false)
		await more()
	cut("Bonnet")
	game.action("hood")
	position(0,.115,.135,1.038)
	for i in roundi(1.78*fps):
		cam.orbit=.115-.22*i/(1.78*fps)
		await more()
	cut("Twin turbo")
	position(6,-1.373,.129,.843)
	for i in roundi(3.28*fps):
		var f=i/(3.28*fps)
		cam.orbit=lerpf(-1.373,-.287,smoothstep(-.23,1.18,f))
		cam.elevation=.129+.354*f
		if i==roundi(.187*fps):qa.hold(KEY_W,true)
		if i==roundi(.841*fps):qa.hold(KEY_W,false)
		if i==roundi(1.44*fps):qa.hold(KEY_W,true)
		if i==roundi(1.98*fps):qa.hold(KEY_W,false)
		await more()
	cut("Aero")
	game.action("hood")
	game.action("hide")
	position(2,-.163,.082,.991)
	await wait(.776)
	var control=menu.holder.find_child("incidence",true,false)
	if control:
		for i in roundi(.8*fps):
			control.value=roundi(8.+7.*sin(PI*i/(.8*fps)))
			await more()
		control.value=8
	await wait(.965)
	menu.apply_setup()
	game.action("race")
	menu.choose_race("laps",0,"1")
	menu.choose_race("grid",3,"P4")
	cut("Setup")
	await wait(2.29)
	cut("Grid")
	await go()
	await wait(8.65)
	cut("On board")
	angle(3,false)
	await wait(4.269)
	watch()
	cut("Arch")
	await trackside(264.,10.1,1.52,.94,3.6,1,0,4.43)
	cut("K34")
	seek(distance(788.),5,0,1)
	await wait(3.98)
	cut("Overlook")
	await trackside(3024.,-10.1,3.03,1.59,3.122,0,0,3.46)
	cut("Chase")
	seek(distance(3944.),0,0,0,true)
	await wait(3.11)

func water():
	game.profile.paint=3
	game.profile.rims=2
	game.profile.graphics=1
	game.profile.tune=Setup.validated(Setup.PRESETS.Rain.merged({"splitter":2,"tray":1,"wing":1,"incidence":11},true))
	game.action("race")
	menu.choose_race("laps",0,"1")
	menu.choose_race("grid",4,"P5")
	await go()
	race_after(3.08)
	angle(0,false)
	await wait(.395)
	cut("Shiosai Bay")
	await wait(4.59)
	angle(3,false)
	cut("Glass")
	await wait(3.711)
	watch()
	cut("Pursuit")
	await trackside(183.,9.94,.77,1.,3.593,1,1,3.719)
	cut("Tunnel")
	seek(distance(1002.),0,0,0)
	await wait(3.59)
	cut("Rain")
	seek(distance(1724.),3,0,0)
	await wait(3.21)
	cut("Low")
	seek(distance(1903.),5,0,1)
	await wait(2.92)

func alpine():
	game.profile.paint=0
	game.profile.graphics=0
	game.profile.tune=Setup.validated({"splitter":2,"tray":1,"wing":1,"incidence":7})
	game.action("race")
	menu.choose_race("mode",2,"K34 Cup")
	await wait(.47)
	cut("Cup")
	await wait(2.353)
	await go()
	race_after(3.78)
	cut("Grid race")
	await wait(3.52)
	watch()
	cut("Pass")
	seek(5.42,4,0,1,true)
	await wait(1.55)
	seek(5.68,3,3,0,true)
	await wait(1.906)
	seek(5.33,5,5,1,false)
	await wait(2.416)
	cut("Hills")
	await trackside(2121.,9.78,1.481,1.,3.416,1,0,3.04)
	cut("Chequered")
	seek(game.heat.flag_time-1.15,4,0,1,false)
	game.hud.at_line=true
	game.finish_clock=.286
	game.hud.is_hidden=false
	await wait(3.31)
	cut("Results")
	await wait(1.845)
	menu.change_table(true)
	await wait(2.18)
	cut("Lap analysis")
	menu.show_analysis()
	await wait(2.143)
	if menu.analysis:
		var chart=menu.list.get_children().filter(func(c):return c.get_script()==preload("res://lap_chart.gd")).front()
		var from=menu.analysis.focus
		for i in roundi(fps*2.166):
			var ratio=smoothstep(.0,1.,float(i)/(fps*2.166))
			menu.analysis.focus=roundi(lerpf(from,menu.analysis.apex(11),ratio))
			chart.queue_redraw()
			await more()
		menu.close_analysis()
	game.action("solo")
	game.action("tune")
	menu.choose_color(3)
	menu.choose_rims(2)
	menu.choose_graphics(1)
	game.action("hide")
	position(2,-.116,-.061,1.081)
	cut("Crimson")
	for i in roundi(4.27*fps):
		var f=i/(4.27*fps)
		cam.orbit=lerpf(-.116,.387,smoothstep(-.12,1.03,f))
		if i==roundi(.39*fps):qa.hold(KEY_W,true)
		if i==roundi(1.286*fps):qa.hold(KEY_W,false)
		await more()
