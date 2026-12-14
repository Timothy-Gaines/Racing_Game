extends Node
## A single phase-locked 720° bank, plus independent tire and drivetrain sounds.
## Six and ten cylinders share a timebase with 3 and 5 events per revolution.
const SPEEDS=[960,1680,2520,3600,4920,6120,7320,8400]
const TEN=[960,1680,2520,3600,4920,6120,7320,8400,9240]
const REFERENCE_RPM=3600.
var bank:AudioStreamSynchronized
var banks=[]
var anchors:Array
var model:=-1
var crank=AudioStreamPlayer.new()
var layers={}
var transients={}
var delay=AudioEffectDelay.new()
var filter=AudioEffectLowPassFilter.new()
var previous_gas:=0.
var previous_shift:=0.
var previous_impact:=0.
var previous_age:=1.
var pops:=0
var lift_delay:=0.
var impact_delay:=0.
var actual_volume:=0.
var gain:=0.
var rough:=0.
var turbo:=0.
var lift_peak:=0.
var outside:=1.
var passage:=0.
var sweep_speed:=0.
var was_cut:=false
var was_muted:=true
var previous_sim:int
var phase_rate:=1.
var bus_index:int
var changes:=0
var vents:=0

func _ready():
	bus_index=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus_index,"K34")
	AudioServer.set_bus_send(bus_index,"Master")
	AudioServer.set_bus_volume_db(bus_index,-80)
	delay.tap1_delay_ms=57.
	delay.tap2_delay_ms=113.
	delay.tap1_level_db=-80.
	delay.tap2_level_db=-80.
	delay.tap1_pan=-.54
	delay.tap2_pan=.63
	delay.feedback_active=true
	delay.feedback_delay_ms=163.
	delay.feedback_level_db=-80.
	delay.feedback_lowpass=2870.
	AudioServer.add_bus_effect(bus_index,delay)
	filter.cutoff_hz=18000.
	AudioServer.add_bus_effect(bus_index,filter)
	var soft=AudioEffectCompressor.new()
	soft.threshold=-7.3
	soft.ratio=3.2
	soft.attack_us=2600
	soft.release_ms=103
	soft.gain=0.
	AudioServer.add_bus_effect(bus_index,soft)
	for id in 2:
		var mix=AudioStreamSynchronized.new()
		var speed=TEN if id else SPEEDS
		mix.stream_count=speed.size()*2
		for i in speed.size():
			for state in 2:
				var index=2*i+state
				var key=("v10_" if id else "")+("coast_" if state else "power_")+str(speed[i])
				mix.set_sync_stream(index,wave(key,true))
				mix.set_sync_stream_volume(index,-80.)
		banks.append(mix)
	crank.name="Engine"
	crank.bus="K34"
	crank.pitch_scale=920./REFERENCE_RPM
	add_child(crank)
	set_model(0)
	for key in ["road","wind","rubber","gravel","whistle","gear","kerb","spray","shower","blade"]:
		add_layer(key)
	for key in ["lift","burble","shift","hit","crack"]:
		add_layer(key,false)

func set_model(id:int):
	if id==model:return
	for player in transients.values():player.stop()
	model=id
	bank=banks[id]
	anchors=TEN if id else SPEEDS
	crank.stop()
	crank.stream=bank
	crank.play()
	was_muted=true

func _exit_tree():
	if bus_index>0 and AudioServer.bus_count>bus_index:AudioServer.remove_bus(bus_index)

func shutdown():
	AudioServer.set_bus_volume_db(bus_index,-80.)
	for layer in get_children():
		layer.stop()
		layer.stream=null
	layers.clear()
	transients.clear()

func wave(key:String,loop:bool) -> AudioStreamWAV:
	var wav=load("res://audio/"+key+".wav") as AudioStreamWAV
	if loop:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin=0
		wav.loop_end=roundi(wav.get_length()*wav.mix_rate)
	return wav

func add_layer(key:String,loop:bool=true):
	var player=AudioStreamPlayer.new()
	player.name=key
	player.volume_db=-80.
	player.bus="K34"
	player.stream=wave(key,loop)
	add_child(player)
	if loop:
		player.play()
		layers[key]=player
	else:
		player.max_polyphony=3
		transients[key]=player

func level(key:String,amplitude:float,pitch:float=1.0):
	var player=layers[key]
	player.pitch_scale=clampf(pitch*phase_rate,.05,10.)
	player.volume_db=linear_to_db(maxf(.0001,amplitude))

func trigger(key:String,amplitude:float,pitch:float):
	if amplitude<.0002:return
	var player=transients[key]
	player.volume_db=linear_to_db(amplitude)
	player.pitch_scale=phase_rate*pitch
	player.play()

func engine(sim):
	# Crossfade the *response*, never the pitch. The selected anchors encode
	# the same waveform at similar crank angles, so blend linearly.
	var revs:float=sim.rpm
	crank.pitch_scale=phase_rate*revs/REFERENCE_RPM
	var loudness=lerpf(.54,.995,smoothstep(1010.,4890.,revs))
	var urgency=clampf(.938+.077*sim.boost+.002*(sim.t.engine-100.),.84,1.18)
	var drive=loudness*gain*urgency
	var coast=loudness*(1.-gain)*(.448 if sim.cut else .596)
	if sim.shift_time>0. and sim.shift_dir<0:coast*=1.15
	for i in anchors.size():
		var root:float=anchors[i]
		var blend=1.
		if i>0 and revs<root:blend=smoothstep(anchors[i-1],root,revs)
		elif i<anchors.size()-1 and revs>root:blend=1.-smoothstep(root,anchors[i+1],revs)
		bank.set_sync_stream_volume(2*i,linear_to_db(maxf(.0001,blend*drive)))
		bank.set_sync_stream_volume(2*i+1,linear_to_db(maxf(.0001,blend*coast)))

func road(sim,profile):
	var speed=clampf(sim.speed_kph/(3.6*73.),0.,1.3)
	var on_road:float=1.-sim.offroad
	# Eleven-tooth pinion on the final drive. Shifting the gearbox does
	# not abruptly change the tooth noise when the driven hubs stay steady.
	var hubs=absf(lerpf((sim.wheel_speed[2]+sim.wheel_speed[3])*.5,
		(sim.wheel_speed[0]+sim.wheel_speed[1])*.5,sim.t.split*.01))
	var gear_hz:float=hubs*sim.t.final_drive*11./TAU
	var whistle=profile.turbo_volume*.095*smoothstep(.34,1.53,turbo)*gain
	var rainfall=(1.-passage) if sim.wet and profile.rain else 0.
	level("shower",rainfall*lerpf(.139,.087,outside),.982+speed*.055)
	level("blade",(1.-outside)*sweep_speed*.131,.864+sweep_speed*.297)
	level("whistle",whistle,.74+turbo*.37+sim.rpm*.000025)
	level("gear",.036*speed*(1.31-gain*.6),gear_hz/590.)
	level("road",.266*pow(speed,.811)*on_road,.59+speed*.794)
	level("wind",(.292+.109*outside)*speed**1.63,.894+speed*.249)
	level("rubber",rough*(.286 if sim.wet else .571)*on_road,.717+rough*.199+speed*.211)
	level("spray",minf(.243,.371*speed)*on_road if sim.wet else 0.,.694+speed*.435)
	level("gravel",sim.offroad*.83*minf(1.,speed*3.6),.818+speed*.64)
	level("kerb",sim.on_kerb*.86*minf(1.,speed*4.),.155+speed*1.49)

func events(sim,profile,dt:float,reset:bool):
	lift_delay=maxf(0.,lift_delay-dt)
	impact_delay=maxf(0.,impact_delay-dt)
	if reset:
		lift_peak=sim.boost
		previous_gas=sim.gas
		previous_shift=sim.shift_time
		previous_impact=sim.impact
		was_cut=sim.cut
		previous_age=sim.exhaust_age
		lift_delay=0.
		impact_delay=0.
	lift_peak=maxf(sim.boost,lift_peak*exp(-dt*1.76))
	if previous_shift<=0. and sim.shift_time>0.:
		trigger("shift",.28,1.04 if sim.shift_dir>0 else .86)
		changes+=1
	# The limiter and ignition cut both interrupt torque with the pedal
	# still down. Only lifting the pedal can open this valve.
	if previous_gas>.45 and sim.gas<=.45 and lift_delay<=0. and sim.shift_time<=0.:
		var discharge=smoothstep(.53,1.27,lift_peak)
		if discharge>0. and profile.turbo_volume>0.:
			trigger("lift",.225*discharge*profile.turbo_volume,.876+lift_peak*.134)
			vents+=1
		if sim.rpm>4840.:
			trigger("burble",.242+minf(lift_peak,1.3)*.109,.912+sim.rpm*.000021)
		lift_delay=.31
		lift_peak=0.
	if sim.exhaust_age<previous_age and sim.exhaust_age<=.092:
		trigger("crack",.14+.217*sim.exhaust_peak,1.126-sim.exhaust_peak*.162)
		pops+=1
	previous_age=sim.exhaust_age
	if sim.cut and not was_cut and sim.shift_time<=0.:
		trigger("burble",.36,1.13)
	if sim.impact>previous_impact+.06 and impact_delay==0.:
		trigger("hit",minf(1.31,.36+sim.impact),1.32-sim.impact*.52)
		impact_delay=.29
	previous_impact=sim.impact
	previous_gas=sim.gas
	previous_shift=sim.shift_time
	was_cut=sim.cut

func update(sim,profile,dt:float,muted:bool,cockpit:bool=false,rate:float=1.,garage_volume:float=-1.):
	var target=0. if muted or profile.muted else profile.volume
	var garage=garage_volume>=.0
	if garage:target*=.817*garage_volume
	actual_volume=lerpf(actual_volume,target,1.-exp(-dt*25.))
	AudioServer.set_bus_volume_db(bus_index,linear_to_db(maxf(.0001,actual_volume)))
	if muted:
		was_muted=true
		return
	phase_rate=rate
	set_model(sim.model)
	var reset=was_muted or previous_sim!=sim.get_instance_id()
	var throttle:float=0. if sim.cut else sim.gas*(.39+.61*sim.throttle_limit)
	gain=lerpf(gain,throttle,1. if reset else 1.-exp(-dt*36.))
	rough=lerpf(rough,sim.slip,1. if reset else 1.-exp(-dt*13.))
	turbo=lerpf(turbo,sim.boost,1. if reset else 1.-exp(-dt*9.))
	outside=lerpf(outside,0. if cockpit else 1.,1.-exp(-dt*17.))
	filter.cutoff_hz=lerpf(2170.,18000.,outside**2)
	passage=lerpf(passage,.427 if garage else sim.track.in_tunnel(sim.pos),1. if reset else 1.-exp(-dt*11.))
	var room_db=linear_to_db(maxf(.0001,passage))
	delay.tap1_level_db=maxf(-60.,room_db-7.3)
	delay.tap2_level_db=maxf(-60.,room_db-10.1)
	delay.feedback_level_db=maxf(-60.,room_db-11.3)
	engine(sim)
	road(sim,profile)
	events(sim,profile,dt,reset)
	previous_sim=sim.get_instance_id()
	was_muted=false
