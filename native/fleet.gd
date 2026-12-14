extends Node3D
## Models and sound sources for the five other cars. The car under inspection
## always uses the full player rig, including the cockpit and working gauges.
const Model=preload("res://vehicle.gd")
const Trails=preload("res://traces.gd")
const Player=preload("res://lap_player.gd")
const Heat=preload("res://heat.gd")
const Layer=256
const NOISE_LIMIT=147.
var event
var rivals=[]
var puffs=[]
var engines=[]
var tires=[]
var playbacks=[]
var watched=[]
var phase=[]

var marker:=-1
var chime=AudioStreamPlayer.new()
var ready_tone:AudioStreamWAV
var go_tone:AudioStreamWAV
var is_film:=false

var focus:=0

func _ready():
	name="APEX field"
	chime.bus="K34"
	chime.volume_db=-12.3
	add_child(chime)
	ready_tone=tone(618.,.124)
	go_tone=tone(924.,.377)

func tone(hz:float,duration:float) -> AudioStreamWAV:
	var cue=AudioStreamWAV.new()
	cue.format=AudioStreamWAV.FORMAT_16_BITS
	cue.mix_rate=24000
	var data=PackedByteArray()
	var length=roundi(duration*cue.mix_rate)
	data.resize(2*length)
	for i in length:
		var t=float(i)/cue.mix_rate
		var edge=smoothstep(.0,.006,t)*(1.-smoothstep(duration*.618,duration,t))
		var a=TAU*hz*t
		data.encode_s16(2*i,roundi(11600.*(sin(a)+.176*sin(2.*a+.14)+.068*sin(3.*a))*edge))
	cue.data=data
	return cue

func source(parent,sample,bias):
	var sound=AudioStreamPlayer3D.new()
	sound.bus="K34"
	sound.unit_size=bias
	sound.max_distance=NOISE_LIMIT
	sound.attenuation_filter_cutoff_hz=4840.
	sound.attenuation_filter_db=-12.
	sound.max_db=1.
	sound.volume_db=-80
	sound.stream=sample
	sound.position=Vector3(0.,.421,2.03) if parent.v10 else Vector3(-.358,.36,2.3)
	parent.add_child(sound)
	sound.play(.081*engines.size())
	return sound

func build_rival(app,i:int,which:int):
	if rivals[i-1]:
		engines[i-1].stop()
		tires[i-1].stop()
		rivals[i-1].free()
	var rival=Model.new(Model.mesh_for(which,true))
	rival.name="Rival%d"%i
	add_child(rival)

	for obj in rival.find_children("*","MeshInstance3D",true,false):
		# One external layer is visible to the wet road, the body's
		# reflection cameras and the three actual cockpit mirrors.
		if obj.layers==64:continue
		obj.layers=Layer
		obj.lod_bias=.622

		var part=String(obj.name).get_slice("__",0)
		if not part in ["Paint","Trim","WheelRubber","Cabin"]:
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rival.add_lights()
	for beam in rival.beams:
		beam.spot_range=29.
		beam.distance_fade_enabled=true
		beam.distance_fade_begin=20.
		beam.distance_fade_length=17.
	for lamp in rival.tails:
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=17.
		lamp.distance_fade_length=14.
	# Pair two phase-locked power bands with a separate coast band.
	var mix=AudioStreamSynchronized.new()
	mix.stream_count=3
	for j in 3:
		mix.set_sync_stream(j,app.sound.wave(("v10_" if which else "")+["power_2520","power_6120","coast_4920"][j],true))
		mix.set_sync_stream_volume(j,-32.)
	engines[i-1]=source(rival,mix,4.61)
	tires[i-1]=source(rival,app.sound.wave("spray" if event.cars[0].wet else "road",true),3.9)
	rivals[i-1]=rival

func spawn(app):
	for i in range(1,Heat.COUNT):
		rivals.append(null)
		tires.append(null)
		engines.append(null)
		build_rival(app,i,event.cars[i].model)
		var trail=Trails.new()
		trail.track=app.path
		add_child(trail)
		puffs.append(trail)
		phase.append(.0)
		playbacks.append(Player.new())
		watched.append(-1)

func setup(heat,app):
	event=heat
	focus=0
	is_film=false
	if rivals.is_empty():spawn(app)
	marker=-1

	for i in rivals.size():
		puffs[i].track=event.track
		puffs[i].restart(true)
		playbacks[i].stop()
		watched[i]=-1
		phase[i]=.0
		if tires[i].stream!=load("res://audio/"+("spray" if event.cars[0].wet else "road")+".wav"):
			tires[i].stream=app.sound.wave("spray" if event.cars[0].wet else "road",true)
			tires[i].play(.037*i)
	apply_focus(app,0)
	show()

func fit(car,e):
	car.set_paint(e.car_color)
	car.set_graphics(e.livery)
	car.set_wheel_style(e.rims)
	car.set_entry(e.id)
	car.paint.set_shader_parameter("picture_car",event.showcase)
	car.set_surface(event.cars[e.id].wet)

func apply_focus(app,id:int):
	focus=id

	var e=event.entries[id]
	app.use_model(event.cars[id].model)
	fit(app.car,e)
	for i in rivals.size():
		var slot=0 if i+1==id else i+1
		if rivals[i].model!=event.cars[slot].model:build_rival(app,i+1,event.cars[slot].model)
		var car=rivals[i]
		e=event.entries[slot]
		watched[i]=slot
		fit(car,e)
		car.set_time(app.period)
		puffs[i].period=app.period
		puffs[i].restart(true)
		if is_film:
			var view=playbacks[i]
			view.load_trace(event.track,event.cars[slot].t,event.cars[slot].wet,e.history.frames,event.elapsed)
	app.surround.retake=2

func silence():
	for player in engines+tires:player.volume_db=-80.
	chime.stop()

func clear():
	hide()
	silence()
	for i in rivals.size():
		puffs[i].restart(true)
		playbacks[i].stop()
		engines[i].stream_paused=true
		tires[i].stream_paused=true
	is_film=false
	event=null

func physics():
	for i in puffs.size():
		var s=event.cars[i+1]
		if s.pos.distance_squared_to(event.cars[0].pos)<132.*132.:
			puffs[i].tick(s)
		elif not puffs[i].puffs.is_empty() or puffs[i].last[0]!=null:
			puffs[i].restart()

func reset_playback():
	for view in playbacks:view.stop()
	is_film=false

func state(index:int):
	return playbacks[index].sim if is_film else event.cars[watched[index]]

func audio(index:int,s,listener,position_ref:Vector3,inside:bool,rate:float,volume:float):
	var engine=engines[index]
	var tire=tires[index]
	var dist=position_ref.distance_to(rivals[index].position)
	var near_voice=dist<NOISE_LIMIT and volume>.0
	if engine.stream_paused==near_voice:
		engine.stream_paused=not near_voice
		tire.stream_paused=not near_voice
	if not near_voice:return
	# Rate of range change along the sightline, not absolute vehicle speed.
	# An equally fast car driving beside the listener has no Doppler shift.
	var separation:Vector2=s.pos-listener.pos
	var relative=Heat.Contact.velocity(s)-Heat.Contact.velocity(listener)
	var radial=relative.dot(separation.normalized())
	var factor=clampf(343./(343.+radial),.764,1.346)*rate
	var gas=s.gas*(0. if s.cut else 1.)
	var band=smoothstep(2300.,7150. if s.model else 6650.,s.rpm)
	var gain=.384*volume*(.46 if inside else 1.)*(1.-.232*float(s.cut))
	engine.pitch_scale=clampf(factor*s.rpm/3600.,.05,9.)
	engine.stream.set_sync_stream_volume(0,linear_to_db(maxf(.0001,(1.-band)*gas)))
	engine.stream.set_sync_stream_volume(1,linear_to_db(maxf(.0001,band*gas)))
	engine.stream.set_sync_stream_volume(2,linear_to_db(maxf(.0001,.41*(1.-gas))))
	engine.volume_db=linear_to_db(maxf(.0001,gain*(.66+band*.34)))
	tire.pitch_scale=clampf(factor*(.64+.681*smoothstep(.0,48.,absf(s.u))),.08,8.)
	tire.volume_db=linear_to_db(maxf(.0001,gain*smoothstep(1.,42.,absf(s.u))*(.426 if s.wet else .269)))

func render(app,listener,dt:float,shutter:float,period:int,photo:bool=false):
	if not event or not visible:return
	var rate=app.replay.speed() if is_film else 1.
	var play=not photo and dt>0. and app.focused and not app.profile.muted
	var color=event.light_step if event.phase==Heat.LIGHTS else (6 if event.phase>=Heat.LIVE else 0)
	if marker!=color and not photo:
		if color>0 and not is_film and play:
			chime.stream=go_tone if color==6 else ready_tone
			chime.play()
		marker=color
	for i in rivals.size():
		var model=rivals[i]
		if is_film:playbacks[i].sample(app.replay.current)
		var s=state(i)
		var d=s.pos.distance_squared_to(listener.pos)
		var near_car=d<327.*327.
		var disabled=event.skip[i+1] if not is_film else 0.
		model.visible=near_car and (disabled<.01 or photo or fposmod(disabled,.317)<.229)
		if near_car:
			if model.period!=period:model.set_time(period)
			model.sync(s,shutter if d<70.*70. else 0.)
			if d<50.*50. and (phase[i]>0. or s.wet):
				var wet=s.wet and app.profile.rain
				if wet and (model.inside<.8 or phase[i]<.72):
					phase[i]=fposmod(phase[i]+dt*rate*(.446+.26*smoothstep(2.,51.,absf(s.u))+.011*i),1.)
				if not wet:phase[i]=.0
				app.rain.stroke(model,phase[i])
				model.front_glass.set_shader_parameter("moving_blades",wet)
				model.front_glass.set_shader_parameter("sweep_cycle",phase[i])
		audio(i,s,listener,app.camera.position,app.camera.cockpit,rate,1. if play and near_car else 0.)
		var plume=puffs[i]
		plume.period=period
		if is_film:
			plume.visible=d<132.*132.
			if plume.visible:
				playbacks[i].render_traces(plume)
				playbacks[i].cut=false
		else:
			plume.show()
			plume.render_puffs()

func shutdown():
	silence()
	for player in engines+tires:
		player.stop()
		player.stream=null
	chime.stream=null
