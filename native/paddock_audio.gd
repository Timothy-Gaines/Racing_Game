extends Node
## Quiet non-driving sounds bypass the engine filter and follow the
## master volume. Silent during a lap, replay, photo and the pause screen.
var room:AudioStreamPlayer
var outside:AudioStreamPlayer
var hood:AudioStreamPlayer
var applause:AudioStreamPlayer
var clips:={}
var was_open:=false
var catching:=false
var last_race:=0
var indoor:=.0
var outdoor:=.0
var impacts:=0
var cheers:=0

func voice():
	var p=AudioStreamPlayer.new()
	p.volume_db=-80.
	add_child(p)
	return p

func prepare(bank):
	for name_ in ["workshop","paddock","latch","catch","stands"]:
		clips[name_]=bank.wave(name_,name_ in ["workshop","paddock"])
	room=voice()
	outside=voice()
	hood=voice()
	applause=voice()
	room.stream=clips.workshop
	outside.stream=clips.paddock
	applause.stream=clips.stands

func shutdown():
	for p in get_children():
		p.stop()
		p.stream=null
	clips.clear()

func level(p,weight:float):
	if weight<.00016:
		if p.playing:p.stop()
		return
	p.volume_db=linear_to_db(weight)
	if not p.playing:p.play()

func update(game,dt):
	var master=game.profile.volume if game.focused and not game.profile.muted and not game.photo.active else .0
	var workshop=game.menus.opened=="garage"
	var events=game.menus.opened=="courses"
	var results=game.menus.opened=="results"
	var blend=1.-exp(-dt*6.6)
	indoor=lerpf(indoor,.041 if workshop else .0,blend)
	outdoor=lerpf(outdoor,.064 if events or results else .0,blend)
	level(room,master*indoor)
	level(outside,master*outdoor)
	var engine=game.studio.engine if workshop else null
	var opened=engine!=null and engine.opened
	var cue=""
	if not workshop:catching=false
	elif opened!=was_open:
		if opened:cue="latch"
		catching=not opened
	if catching and engine and engine.lift<.054:
		cue="catch"
		catching=false
	was_open=opened
	if not workshop or master<.001:
		if hood.playing:hood.stop()
	else:
		hood.volume_db=linear_to_db(master*.336)
		if cue:
			hood.stream=clips[cue]
			hood.play()
			impacts+=1
	var live_result=results and game.heat and not game.heat.archive
	if not live_result or master<.001:
		if applause.playing:applause.stop()
	elif game.heat.get_instance_id()!=last_race:
		last_race=game.heat.get_instance_id()
		applause.volume_db=linear_to_db(master*(.364 if game.heat.entries[0].place<4 else .185))
		applause.play()
		cheers+=1
