extends RefCounted
## End-to-end checks use the public event controls and the same physics loop.
## Fast-forward long straights without rendering every intermediate frame.
const Heat=preload("res://heat.gd")
var qa
var game
var menu
var shots:=true
var prefix="event-"

func snap(label:String,n:int=8):
	await qa.wait_frames(2)
	if menu.opened!="" and menu.visible:
		var ext=menu.holder.get_global_rect()
		if ext.position.y<0. or ext.end.y>menu.size.y+.5:push_error("Menu out of bounds %s %s"%[label,ext])
	if shots:await qa.shot(prefix+label,n)

func button(label:String):
	for item in menu.holder.find_children("*","Button",true,false):
		if item.text==label and not item.disabled:
			item.pressed.emit()
			return
	push_error("Missing button "+label)

func begin():
	menu.apply.pressed.emit()
	for i in 250:
		await qa.wait_frames(1)
		if not game.switching:break
	if game.switching:push_error("Track load failed")

func skip_to(stamp:float):
	game.automatic_test=true
	for i in 120000:
		if not game.heat or game.heat.phase==Heat.FLAG or game.heat.elapsed>=stamp:break
		game._physics_process(1./120.)
	game.automatic_test=false

func check_movie():
	var field=game.heat
	button("Watch race")
	await qa.wait_frames(5)
	if not game.replay.active:
		push_error("Replay did not start")
		return
	await qa.key(KEY_SPACE)
	game.replay.seek(5.42)
	await snap("replay",21)
	for i in range(1,6):
		await qa.key(KEY_BRACKETRIGHT)
		if game.fleet.focus!=i:push_error("Could not switch to driver %d"%i)
		game.replay.camera=i
		var saved=game.replay.current
		if i==1:await snap("far",13)
		if i==3:await snap("driver",16)
		if i==5:await snap("rolling",24)
		if game.replay.current!=saved:push_error("Replay controls lost pause")
		for j in 5:
			if game.fleet.watched[j]==i or game.fleet.playbacks[j].current!=saved:push_error("Other cars lost sync")
	await qa.key(KEY_BRACKETLEFT)
	if game.fleet.focus!=4:push_error("Could not switch back")
	game.replay.seek(field.elapsed)
	await qa.wait_frames(3)
	await qa.key(KEY_SPACE)
	await qa.key(KEY_X)
	await qa.wait_frames(9)
	if game.replay.current>=1. or not game.replay.active or game.replay.paused:push_error("Could not loop race")
	await qa.key(KEY_O)
	await snap("still",24)
	await qa.key(KEY_ESCAPE)
	await qa.key(KEY_ESCAPE)
	await qa.wait_frames(3)
	if menu.opened!="results" or game.replay.active or game.fleet.focus!=0 or game.car.paint.get_shader_parameter("entrant")!=0:push_error("Failed to restore race")

func run(harness):
	qa=harness
	game=harness.game
	menu=game.menus
	var folder=qa.output.path_join("qa/saves_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	game.profile.library=preload("res://race_library.gd").new(folder)
	var cup="--cup-check" in game.args
	shots=not "--fast" in game.args
	prefix="champ-" if cup else "event-"
	await snap("launch",32)
	await qa.key(KEY_J)
	if menu.opened!="courses" or menu.pending_mode!=1:
		push_error("Could not enter event picker")
		return
	await snap("choose")
	if cup:
		button("APEX Cup")
		await snap("series")
		button("Club")
	else:
		button("1")
		button("P4")
		await snap("options")
	await begin()
	if not game.heat or game.heat.team!=cup or game.heat.start_slot!=3:
		push_error("Setup did not reach the grid")
		return
	var level=game.heat.difficulty
	var season=game.profile.cups[level]
	var saved=game.profile.tune.duplicate()
	var count=season.SERIES.size() if cup else 1
	for j in count:
		var field=game.heat
		if j==0:
			await snap("start",36)
			await qa.key(KEY_T)
			await snap("pit")
			await qa.key(KEY_ESCAPE)
			await qa.hold(KEY_W,true)
			await qa.wait_frames(12)
			await qa.hold(KEY_W,false)
			if field.phase!=Heat.LIGHTS:push_error("Grid did not react to throttle")
			await qa.key(KEY_ESCAPE)
			var time=field.countdown
			await snap("pause")
			if time!=field.countdown:push_error("Pause did not suspend the lights")
			await qa.key(KEY_ESCAPE)
			await qa.key(KEY_R)
			if game.heat.phase!=Heat.GRID:push_error("Restart did not reset lights")
			field=game.heat
			skip_to(5.1)
			await snap("chase",15)
			await qa.key(KEY_F)
			if field.skip[0]<=0. or game.sim!=field.cars[0]:push_error("Player recovery did not reattach race")
			await qa.key(KEY_R)
			field=game.heat
		if cup and j>0:
			var order=season.next_field()
			for id in order.size():
				if field.order[id].id!=order[id]:push_error("Reverse grid mismatch")
		if game.sim.wet and game.sim.t.compound!=3:push_error("Rain tire override failed")
		if game.profile.tune!=saved:push_error("Changed the player's tune")
		print("Starting ",game.path.label," R",j+1," grid P",field.start_slot+1," for ",field.count_laps," laps.")
		skip_to(850.)
		if game.heat.phase!=Heat.FLAG:
			push_error("Unable to drive to the flag")
			return
		await qa.wait_frames(3)
		if shots and j==0:
			while game.finish_clock<1.71 and menu.opened=="":await qa.wait_frames(1)
			await snap("flag",2)
		else:game.finish_clock=4.
		for i in 1600:
			if menu.opened=="results":break
			await qa.wait_frames(1)
		await snap("finish%d"%j)
		if menu.opened!="results":
			push_error("Missing results")
			return
		print("Finish P%d of 6 after %.3f s. Best lap %.3f, %d frames."%[field.entries[0].place,field.flag_time,field.entries[0].best,field.entries[0].history.frames.size()])
		if j==0 and shots:await check_movie()
		if j in [0,2]:
			button("Lap analysis")
			await snap("data%d"%j)
			var graph=menu.analysis
			if not graph or graph.them.size()<2:
				push_error("Race data unavailable")
				return
			var ref=menu.holder.find_child("Reference",true,false)
			if ref:ref.pressed.emit()
			button("Next turn   ›")
			var corner=graph.focus
			var driver=graph.b.driver
			var marker=graph.b.start+graph.b.time[corner]-2.25
			button("Watch rival")
			await snap("rival%d"%j,5)
			if not game.replay.active or game.fleet.focus!=driver or game.replay.current<marker-.1:push_error("Did not open the selected driver's lap")
			game.action("pause")
			await qa.wait_frames(2)
			if not menu.analysis or menu.analysis.focus!=corner:push_error("Lost selection on return")
			button("Back")
		if j in [0,2,4]:
			button("Save replay")
			await snap("store%d"%j)
			if not menu.saving:
				push_error("No save picker")
				return
			if j==2:
				menu.choose_tape(0)
				menu.apply.pressed.emit()
				await snap("replace")
				if not menu.replace_tape or game.profile.library.slots[0].round!=0:push_error("Premature replacement")
				menu.choose_tape(1)
			menu.apply.pressed.emit()
			await qa.wait_frames(3)
			if game.heat.saved!=j/2 or menu.saving:
				push_error("Could not save race "+str(j)+" "+menu.tape_message)
				return
		if cup:
			button("Standings")
			await snap("points%d"%j)
			if season.history.size()!=j+1:push_error("Wrong number of races recorded")
			button("Cup summary" if j==count-1 else "Next round")
			await snap("calendar%d"%j)
			if j!=count-1:
				await begin()
				if not game.heat or game.heat.heat!=j+1:
					push_error("Wrong round loaded")
					return
			else:
				if not season.complete() or season.seasons!=1:push_error("Championship was not counted")
				await qa.key(KEY_ESCAPE)
		else:
			button("Events")
			await snap("choose2")
			await qa.key(KEY_ESCAPE)
	if menu.opened!="results":push_error("Cannot return to finish board")
	button("Time trial")
	await qa.wait_frames(12)
	if game.heat or game.fleet.visible or game.menus.opened!="" or not game.hud.visible:push_error("Could not return to time trial")
	var before=season.history.duplicate(true)
	game.profile.library=preload("res://race_library.gd").new(folder)
	await qa.key(KEY_J)
	button("Replays")
	await snap("library")
	if menu.tape_slot<0:
		push_error("No replay found")
		return
	if cup:menu.choose_tape(1)
	await begin()
	if not game.replay.active or not game.heat or not game.heat.archive:
		push_error("Cannot watch archived race "+menu.tape_message)
		return
	await qa.key(KEY_SPACE)
	game.replay.seek(9.04)
	await qa.key(KEY_BRACKETLEFT)
	await snap("restored",23)
	if game.fleet.focus!=5 or game.heat.team or (cup and game.path.course!=2):push_error("Incorrect replay data")
	await qa.key(KEY_ESCAPE)
	await snap("board")
	if season.history!=before:push_error("Watching old race changed standings")
	button("Race again")
	await qa.wait_frames(9)
	if not game.heat or game.heat.phase!=Heat.GRID or game.heat.team or game.heat.archive:push_error("Cannot rerun saved race as Quick Race")
	print("Verified every slot, playback, saved results and rematch")
	print("Event test finished. Championship table ",season.history," points ",season.points)

func benchmark(harness):
	qa=harness
	game=qa.game
	var slot=4
	game.race_config={"slot":slot,"round":0,"skill":1,"cup":false,"laps":2}
	game.reset()
	await qa.wait_frames(60)
	var frames=144
	for arg in game.args:
		if arg.begins_with("--span="):frames=clampi(int(arg.get_slice("=",1)),32,1490)
	game.automatic_test=true
	for camera in [0,3,1,0]:
		game.profile.camera=camera
		game.camera.reset()
		game.camera.showcase=0.
		await qa.wait_frames(30)
		var times=PackedFloat32Array()
		var start=Time.get_ticks_usec()
		var previous=start
		var time=game.heat.elapsed
		for i in frames:
			await qa.wait_frames(1)
			var now=Time.get_ticks_usec()
			times.append(.001*(now-previous))
			previous=now
		times.sort()
		var count=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var triangles=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("Field camera %d t=%.2f to %.2f, %d frames, %.2f FPS  p50=%.2f p95=%.2f ms  draw calls=%d primitives=%d"%[camera,time,game.heat.elapsed,frames,frames*1000000./(previous-start),times[frames>>1],times[int(frames*.95)],count,triangles])
		if "--samples" in game.args:await qa.shot("field-%d-%d-%d"%[game.path.course,camera,int(game.heat.elapsed)],1)
	game.automatic_test=false
	if not game.heat or game.heat.elapsed<.1:push_error("Benchmark failed to leave grid")
	print("Warm benchmark complete  ",game.path.label,"  wet ",game.profile.wet,"  Q",game.profile.quality)
