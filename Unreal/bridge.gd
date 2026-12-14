extends SceneTree
# Run the production game, including its input, saved tunes and 120 Hz tick.
# Only send render poses, one way on loopback. Nothing to install in native/.
var recording
var compact=false
var latch=false
var started=false
var game
var socket=PacketPeerUDP.new()
func _init():
	if socket.connect_to_host("127.0.0.1",47341)!=OK:
		quit(1)
		return
	if "--record-vista" in OS.get_cmdline_user_args():
		recording=FileAccess.open(get_script().resource_path.get_base_dir()+"/Exchange/run.jsonl",FileAccess.WRITE)
	game=preload("res://main.tscn").instantiate()
	root.add_child.call_deferred(game)
	RenderingServer.frame_pre_draw.connect(send_pose)

func xyz(p:Vector3):
	return [-p.z,p.x,p.y]

func pose(n:Node3D):
	var t=n.global_transform
	return [xyz(t.origin*100.),xyz(-t.basis.z),xyz(t.basis.y)]

func send_pose():
	if not is_instance_valid(game) or not game.input_ready or game.switching or not game.car:return
	if "--compare" in OS.get_cmdline_user_args():
		if not started:
			started=true
			game.action.call_deferred("courses")
			select_mesa.call_deferred()
		var key=Input.is_key_pressed(KEY_F8)
		if key and not latch:
			compact=not compact
			var rect=DisplayServer.screen_get_usable_rect(root.current_screen)
			root.mode=Window.MODE_WINDOWED
			root.size=Vector2i(400,225) if compact else Vector2i(1280,720)
			root.position=rect.position+Vector2i(16,rect.size.y-260) if compact else rect.position+(rect.size-root.size)/2
		latch=key
	var car=game.car
	var source=game.replay.sim if game.replay.active else game.sim
	var state={"course":game.path.course,"model":int(car.v10),"period":game.period,"wet":game.profile.wet,
		"camera":pose(game.camera),"vfov":game.camera.fov,"body":pose(car.body),"wheels":[],"hubs":[],
		"mph":source.speed_kph/1.609344,"rpm":source.rpm,"brake":source.braking,"gear":source.gear}
	for i in 4:
		state.wheels.append(pose(car.wheels[i]))
		state.hubs.append(pose(car.pivots[i]))
	socket.put_packet(JSON.stringify(state).to_utf8_buffer())
	if game.testing and game.fixed_camera:
		if recording:
			state["distance"]=source.last_distance
			recording.store_line(JSON.stringify(state))
			return
		var id=roundi(game.replay.sim.last_distance/100.)
		var dest=get_script().resource_path.get_base_dir()+"/Exchange/snapshot%d_%d.json"%[car.model,id]
		FileAccess.open(dest,FileAccess.WRITE).store_string(JSON.stringify(state))

func select_mesa():
	game.menus.pending_day=1
	game.menus.pending_wet=false
	game.menus.choose_course(2)
	if "--menu-proof" in OS.get_cmdline_user_args():
		for n in 45:await RenderingServer.frame_post_draw
		print("Menu ",game.menus.opened," course ",game.menus.pending_course," weather ",game.menus.pending_wet," light ",game.menus.pending_day)
		root.get_texture().get_image().save_png(get_script().resource_path.get_base_dir()+"/Captures/Menu.png")
		quit()

