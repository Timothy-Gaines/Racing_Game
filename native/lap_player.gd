extends RefCounted
## A read-only view of a recorded lap. The live car, clock and session remain
## suspended while the user moves along the timeline or changes the camera.
const Timing=preload("res://timing.gd")
const Physics=preload("res://simulation.gd")
const CAMERAS=["Chase","Far chase","Hood","Cockpit","Trackside","Rolling","Director"]
const Picture=preload("res://picture_camera.gd")
var picture
const RATES=[1.,.5,.25,2.]
var sim
var frames:Array
var current:=0.
var length:=0.
var paused:=false
var camera:=4
var rate:=0
var active:=false
var cut:=false
var was_hidden:=false
var was_telemetry:=false
var frame:=PackedFloat32Array()
var tire_data:=false
var emission_time:=0.

func start(track,profile) -> bool:
	if not profile.has_replay():return false
	load_trace(track,profile.best_setup,profile.wet,profile.best_trace,profile.best)
	return true

func load_trace(track,tune,wet:bool,source:Array,duration:float):
	sim=Physics.new(track,tune,wet)
	sim.moving=true
	frames=source
	frame.resize(frames[0].size())
	tire_data=frame.size()>=Timing.THERMAL_WIDTH
	length=duration
	camera=4
	paused=false
	rate=0
	active=true
	seek(0.)

func stop():
	picture=null
	active=false
	frames=[]
	sim=null

func preview_cut(enable:bool):
	if enable:
		if not picture:
			picture=Picture.new()
			if not picture.load_cameras():picture=null
	else:picture=null
	if not picture and camera==Picture.MODE:camera=4

func directed()->bool:
	return camera==Picture.MODE and picture!=null

func modes()->int:
	return CAMERAS.size() if picture else CAMERAS.size()-1

func speed()->float:
	return RATES[rate]*(picture.velocity(current) if directed() else 1.)

func toggle():
	if current>=length:
		seek(0.)
		paused=false
	else:paused=not paused

func seek(t:float):
	cut=true
	sample(clampf(t,0.,length))

func tick(dt:float):
	if paused:return
	var delta=dt*RATES[rate]
	var next=picture.advance(current,delta) if directed() else current+delta
	sample(minf(next,length))
	if current>=length:paused=true

func sample(t:float):
	current=t
	var i=Timing.lower_frame(frames,0,t)
	var a=frames[i]
	var b=frames[i+1]
	var f=clampf((t-a[0])/maxf(.00001,b[0]-a[0]),0.,1.)
	var near_frame=b if f>=.5 else a
	for j in range(1,frame.size()):frame[j]=lerpf(a[j],b[j],f)
	sim.elapsed=t
	sim.last_distance=frame[1]
	sim.pos=Vector2(frame[2],frame[3])
	sim.heading=lerp_angle(a[4],b[4],f)
	sim.steer=frame[5]
	sim.heave=frame[6]
	sim.pitch=frame[7]
	sim.roll=frame[8]
	sim.u=frame[10]
	sim.v=frame[11]
	sim.rpm=frame[12]
	sim.gear=clampi(roundi(near_frame[13]),0,6)
	sim.boost=frame[14]
	sim.gas=frame[15]
	sim.braking=frame[16]
	sim.handbrake=frame[17]
	sim.steer_wheel=frame[18]
	sim.ax=frame[19]
	sim.ay=frame[20]
	sim.slip=frame[21]
	sim.offroad=frame[22]
	sim.on_kerb=frame[23]
	sim.shift_time=frame[24]
	sim.shift_dir=int(near_frame[25])
	sim.cut=bool(near_frame[26])
	sim.throttle_limit=frame[27]
	sim.impact=frame[28]
	sim.abs_active=bool(near_frame[29])
	sim.esc_active=bool(near_frame[30])
	sim.tc_active=bool(near_frame[31])
	if frame.size()==Timing.FRAME_WIDTH:
		# Reconstruct time relative to the pulse instead of mixing the
		# reset and the previous event into a false flash when seeking.
		var k=Timing.THERMAL_WIDTH
		var use_next=b[k]<a[k] and t>=b[0]-b[k]
		var source=b if use_next else a
		sim.exhaust_age=clampf(source[k]+t-source[0],.0,1.)
		sim.exhaust_peak=source[k+1]
	for w in 4:
		var j=32+Timing.WHEEL_FIELDS*w
		# Preserve whole revolutions at high wheel speeds. At 20 Hz, the
		# shortest arc alone would make the rims spin backwards.
		var theta=angle_difference(a[j],b[j])
		var step=(a[j+1]+b[j+1])*.5*(b[0]-a[0])
		sim.wheel_angle[w]=a[j]+(theta+roundf((step-theta)/TAU)*TAU)*f
		sim.wheel_speed[w]=frame[j+1]
		sim.compression[w]=frame[j+2]
		sim.loads[w]=frame[j+3]
		sim.temperatures[w]=frame[j+4]
		sim.camber[w]=frame[j+5]
		sim.alignment[w]=frame[j+6]
		sim.road_y[w]=frame[j+7]
		sim.hub_travel[w]=frame[j+7]
		if tire_data:
			j=Timing.CLASSIC_WIDTH+Timing.EXTRA_FIELDS*w
			sim.disc_temp[w]=frame[j]
			sim.long_force[w]=frame[j+1]
			sim.lat_force[w]=frame[j+2]
			sim.limit_force[w]=frame[j+3]
			sim.slip_ratio[w]=frame[j+4]
			sim.slip_angle[w]=frame[j+5]
			sim.slip_level[w]=frame[j+6]
			sim.tire_kind[w]=roundi(near_frame[j+7])
	sim.road=sim.track.project(sim.pos,roundi(sim.last_distance/sim.track.STEP))
	sim.update_surface()

func render_traces(particles):
	# Tire marks and mist in replay have their own pool. Advance the same
	# 120 Hz emitter at playback speed. A seek reconstructs the recent wake
	# instead of drawing a long skid across the track from the prior frame.
	if not tire_data:return
	var target=current
	if cut or target<emission_time or target-emission_time>.29:
		particles.restart(true)
		emission_time=maxf(0.,target-.73)
	var stepped=false
	while emission_time+Physics.DT<=target+.00001:
		emission_time+=Physics.DT
		sample(emission_time)
		particles.tick(sim)
		stepped=true
	if stepped:
		sample(target)
		particles.render_puffs()

func director(cam,car):
	# Choose a fixed observation point for each span of track, panning
	# toward the actual car. Stay in front of the fence in tight bends.
	var path=sim.track
	var distance=sim.last_distance
	var segment=floori(distance/49.)
	var index=posmod(roundi((segment*49.+34.)/path.STEP),path.count)
	var curve=path.curvature[index]
	var side=-signf(curve) if absf(curve)>.004 else (1. if posmod(segment,3) else -1.)
	var high=posmod(segment,4)==2
	cam.cockpit=false
	cam.h_offset=0.
	cam.v_offset=0.
	cam.position=path.point(index,side*10.07,5.75 if high else (1.48 if posmod(segment,3) else .88))
	var aim=car.position+Vector3.UP*.756
	var range_m=cam.position.distance_to(aim)
	cam.look_at(aim)
	cam.fov=clampf(rad_to_deg(2.*atan2(2.73+.019*range_m,range_m)),10.5,61.)
