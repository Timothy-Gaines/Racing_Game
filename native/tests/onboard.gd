extends RefCounted
## Press camera, driven by the in-game recording at exact presentation times.
## Only the camera moves independently of the six recorded drivers.
const SAMPLES=[0.,2.8,7.7,14.83,24.46,34.79,41.4,52.96,54.19,63.25,74.81,85.07,92.45,99.97,113.66,121.49,128.47,135.04,142.4,146.42,147.71,149.83]
const LOOK=[
	[.0,.0,.51,1.26,-.325,-.033],
	[13.78,14.47,14.73,15.44,-.42,-.016],
	[34.16,34.62,34.92,35.68,-.576,-.061],
	[52.491,53.4,53.73,54.73,-.654,-.036],
	[74.17,74.63,74.81,75.53,-.398,-.017],
	[92.17,92.58,92.79,93.49,-.439,-.023],
	[113.16,113.58,113.89,114.55,-.326,-.031],
	[144.88,145.79,147.91,148.92,-.571,-.061],
	[146.07,146.84,147.43,148.32,-.357,-.023]]
var qa
var game
var cam
var tape
var folder="onboard"
var soft:=1.

func watch(t:float):
	var offset:=Vector2.ZERO
	for key in LOOK:
		if t<key[0] or t>key[3]:continue
		var wing=smoothstep(key[0],key[1],t) if key[0]!=key[1] else 1.
		var fade=1.-smoothstep(key[2],key[3],t)
		offset+=Vector2(key[4],key[5])*wing*fade
	# Centimetres of neck movement come from the normal seat camera.
	# Small eye movements keep the gaze from locking rigidly to the wheel.
	offset.x+=.0041*sin(2.977*t)+.00167*sin(8.317*t)
	offset.y+=.0027*cos(2.319*t)+.00109*cos(7.31*t)
	cam.glance=offset*soft
	tape.sample(t)

func run(suite):
	qa=suite
	game=qa.game
	var m=game.menus
	cam=game.camera
	tape=game.replay
	game.focused=true
	game.automatic_test=false
	game.action("courses")
	m.choose_race("mode",3,"Replays")
	m.events.feature(m)
	while game.switching:await qa.wait_frames(1)
	if not tape.active or not game.heat or not game.heat.showcase or game.fleet.focus!=1:
		push_error("Missing Solis recording")
		return
	tape.paused=true
	tape.camera=3
	tape.seek(.0)
	game.hud.is_hidden=true
	game.hud.hide()
	cam.reset()
	cam.dragging=true
	var view=cam.seat.duplicate()
	view.up=1
	view.forward=-25
	view.fov=63
	view.pitch=-10
	view.apex=76
	view.motion=81
	for arg in game.args:
		if arg.begins_with("--plate="):folder=arg.get_slice("=",1).get_file()
		if arg.begins_with("--gaze="):soft=clampf(arg.get_slice("=",1).to_float(),0.,1.3)
		for k in ["up","forward","pitch","fov","apex","motion"]:
			if arg.begins_with("--eye-"+k+"="):view[k]=arg.get_slice("=",1).to_int()
	if "--expose" in game.args:
		var gate=preload("res://exposure.gd").new()
		cam.compositor=Compositor.new()
		cam.compositor.compositor_effects=[gate]
	cam.seat=view
	game.profile.seat=view
	DirAccess.make_dir_recursive_absolute(qa.output.path_join(folder))
	watch(.0)
	await qa.wait_frames(48)
	print("Onboard #17  ",tape.length," s   ",tape.frames.size()," frames. First ",tape.frames[0][0],"  Last ",tape.frames[-1][0],"  ",cam.seat)
	if "--atelier" in game.args:
		for item in [[.0,.0,.371],[.0,-.764,.522],[7.7,.0,.003],[24.5,.16,.417],[52.96,-.222,.244],[95.1,.081,.322],[117.718,.081,.451],[131.75,-.724,.006],[147.4,-.127,.242]]:
			tape.seek(item[0])
			cam.glance=Vector2(item[1],item[2])
			await qa.shot(folder+"/lab-%d"%int(roundf(item[0])*10.0+item[2]*10),16)
		return
	if "--write-film" in game.args:
		await record()
		return
	for i in SAMPLES.size():
		var seconds=SAMPLES[i]
		tape.seek(seconds)
		watch(seconds)
		await qa.shot(folder+"/look-%02d"%i,12)
	print("Finished on board")

func record():
	var writer=preload("res://tests/film_writer.gd").new()
	var frames=9000
	var first=0
	for arg in game.args:
		if arg.begins_with("--frames="):frames=clampi(int(arg.get_slice("=",1)),1,9000)
		if arg.begins_with("--first="):first=clampi(int(arg.get_slice("=",1)),0,8999)
	if first+frames>9000:return
	var target=qa.output.path_join(folder).path_join("driver-17.mp4")
	var viewport=qa.get_viewport()
	var size=viewport.get_texture().get_image().get_size()
	for frame in range(first-42,first):
		watch(maxf(.0,frame/60.))
		await qa.wait_frames(1)
	if not writer.open(target,size,60):return
	var start=Time.get_ticks_msec()
	for frame in range(first,first+frames):
		watch(float(frame)/60.)
		await qa.wait_frames(1)
		if not writer.send(viewport.get_texture().get_image()):
			push_error("Lost frame %d"%frame)
			break
		if (frame-first)%60==0:
			print("Driver   %d / %d   %.3f s   %.3f s/frame"%[frame,first+frames,tape.current,(Time.get_ticks_msec()-start)*.001/(1+frame-first)])
	writer.finish()
