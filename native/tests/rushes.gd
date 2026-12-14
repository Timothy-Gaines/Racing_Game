extends RefCounted
## Contact sheet and playback regression from the installed Last Light take.
func run(test):
	var game=test.game
	var m=game.menus
	var tape=game.replay
	game.focused=true
	game.action("courses")
	m.choose_race("mode",3,"Replays")
	m.events.feature(m)
	while game.switching:await test.wait_frames(1)
	if not tape.active or not game.heat or not game.heat.showcase or game.fleet.focus!=1 or not tape.directed():
		push_error("Missing directed Solis recording")
		return
	var rig=tape.picture
	var folder="camera-check"
	var picks=[]
	for arg in game.args:
		if arg.begins_with("--plate="):folder=arg.get_slice("=",1).get_file()
		if arg.begins_with("--cuts="):
			for n in arg.get_slice("=",1).split(","):picks.append(n.to_int())
	DirAccess.make_dir_recursive_absolute(test.output.path_join(folder))
	tape.paused=true
	game.hud.hide()
	var fastest=.0
	var slowest=1.
	var stamp=.0
	var err=.0
	for n in rig.SAMPLES-1:
		var time=rig.frames[rig.STEP*n]
		err=maxf(err,absf(time-stamp))
		stamp=rig.advance(stamp,1./rig.FPS)
		fastest=maxf(fastest,rig.velocity(time))
		slowest=minf(slowest,rig.velocity(time))
	print("Race clock maximum error ",err,"  range ",slowest," to ",fastest)
	if err>.002 or slowest>=.05 or fastest>1.0001:push_error("Review time mapping")
	var i=0
	var seen=0
	while i<rig.SAMPLES:
		var j=i+1
		var label=int(rig.frames[i*rig.STEP+1])
		while j<rig.SAMPLES and int(rig.frames[j*rig.STEP+1])==label:j+=1
		if picks.is_empty() or label in picks:
			var times=[floori((j+i)*.5)]
			if "--edges" in game.args:times=[i,floori((j+i)*.5),j-1]
			for point in times:
				var k=rig.frames[point*rig.STEP]
				tape.seek(k)
				var suffix="" if times.size()==1 else "-%d"%times.find(point)
				if "--quick" in game.args:await test.wait_frames(2)
				else:await test.shot(folder+"/cam-%02d%s"%[label,suffix],6)
				if rig.last!=label or not game.camera.transform.is_finite():push_error("Camera mismatch %d / %.6f"%[label,k])
			seen+=1
		i=j
	tape.seek(154.77)
	if "--quick" in game.args:await test.wait_frames(3)
	else:await test.shot(folder+"/cam-75",10)
	if rig.last!=75:push_error("Missing final sector view")
	tape.seek(146.738)
	await test.wait_frames(3)
	if rig.last!=72:push_error("Missing overhead")
	game.hud.show()
	game.change_driver(-1)
	await test.wait_frames(2)
	if tape.directed() or tape.camera!=4 or absf(tape.current-146.738)>.0001:push_error("Wrong manual driver cut")
	game.change_driver(1)
	tape.camera=5
	game.review_command("camera")
	await test.wait_frames(2)
	if not tape.directed():push_error("No director on No. 17")
	game.review_command("camera")
	if tape.camera!=0:push_error("Unable to resume chase camera")
	game.review_command("exit_review")
	if tape.picture:push_error("Leaked camera table")
	print("Reviewed ",seen," shots, slow motion, flag and focus")
