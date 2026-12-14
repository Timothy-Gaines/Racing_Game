extends RefCounted

func run(qa):
	var game=qa.game
	var cam=game.camera
	game.fixed_camera=true
	game.hud.hide()
	var samples=[
		[88,Vector3(-9.7,4.1,-136),Vector3(9.8,5.4,-256),44.],
		[104,Vector3(9.7,2.91,-174),Vector3(-3.4,6.2,-243),41.],
		[1510,Vector3(1471.,88.,-256.),Vector3(1237.,19.,279.),36.],
		[61,Vector3(5.4,1.5,-132),Vector3(-1.521,.92,-119.),22.],
		[204,Vector3(-9.46,5.1,-399.),Vector3(-1.7,6.,-430.),39.],
		[0,Vector3(-8.9,3.48,-2.),Vector3(4.61,4.12,-87.61),33.],
		[112,Vector3(5.,1.8,-230.),Vector3(.0,1.,-224.),27.],
		[39,Vector3(-3.44,1.19,-84.3),Vector3(.29,1.,-78.),24.6],
	]
	for i in samples.size():
		var spec=samples[i]
		qa.place_at(spec[0])
		game.car.sync(game.sim)
		cam.position=spec[1]
		var floor_y=game.path.height_at(Vector2(cam.position.x,cam.position.z))
		var aim=spec[2]
		if cam.position.y<floor_y+.34:
			cam.position.y+=floor_y
			aim.y+=floor_y
		cam.fov=spec[3]
		cam.look_at(aim)
		game.surround.retake=3
		await qa.shot("mesa-lens-%d-%d"%[game.period,i],24)
	print("Mesa camera study complete")
