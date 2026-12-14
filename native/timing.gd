extends RefCounted
## The signed, unwrapped arc length prevents reversing through the beam or
## teleporting onto the start line from counting as a completed lap.
const CLASSIC_WIDTH=64
const EXTRA_FIELDS=8
const THERMAL_WIDTH=CLASSIC_WIDTH+EXTRA_FIELDS*4
const FRAME_WIDTH=THERMAL_WIDTH+2
const Trial=preload("res://performance.gd")
const WHEEL_FIELDS=8
var profile
var track
var lap:=1
var time:=0.0
var last:=0.0
var top:=0.0
var distance:=0.0
var completed:=0
var splits:=[]
var sectors:=[]
var frames:=[]
var recording:=true
var valid:=true
var last_valid:=true
var pace_trace:=[]
var delta:=0.0
var delta_ready:=false
var result:=""
var result_for:=0.0
var result_color=Color.WHITE
var saw_grass:=0.0
var out:=0.0
var sample_counter=0
var previous_speed:=0.
var kph100:=0.
var mph60:=0.
var sprint:=0.
var trap:=0.

func _init(circuit,save):
	track=circuit
	profile=save
	reset_reference()

static func clock(seconds:float) -> String:
	var ms=roundi(seconds*1000.)
	return "%02d:%02d.%03d"%[floori(ms/60000.),floori(ms/1000.)%60,ms%1000]

static func signed(seconds:float) -> String:
	return "%+.3f"%seconds

func reset_reference():
	pace_trace=[]
	var furthest=-1.
	for f in profile.best_trace:
		if f[1]>furthest:
			pace_trace.append(f)
			furthest=f[1]

func sample(sim,t:float,s:float):
	if not recording:return
	# Limit the optional ghost to half an hour without limiting lap duration.
	if frames.size()>=36000:
		frames=[]
		recording=false
		return
	# The first ten channels also drive the low-cost ghost. The replay stores
	# the actual inputs and suspension state, so changing the setup never
	# changes a recorded run. No input resimulation or live save writes.
	var values=PackedFloat32Array([
		t,s,sim.pos.x,sim.pos.y,sim.heading,sim.steer,sim.heave,sim.pitch,sim.roll,sim.wheel_angle[0],
		sim.u,sim.v,sim.rpm,sim.gear,sim.boost,sim.gas,sim.braking,sim.handbrake,sim.steer_wheel,
		sim.ax,sim.ay,sim.slip,sim.offroad,sim.on_kerb,sim.shift_time,sim.shift_dir,
		float(sim.cut),sim.throttle_limit,sim.impact,float(sim.abs_active),float(sim.esc_active),float(sim.tc_active)])
	for i in 4:
		values.append_array(PackedFloat32Array([sim.wheel_angle[i],sim.wheel_speed[i],
			sim.compression[i],sim.loads[i],sim.temperatures[i],sim.camber[i],sim.alignment[i],sim.wheel_height(i)]))
	# Append Series II channels after the original 64 for old lap support.
	for i in 4:
		values.append_array(PackedFloat32Array([sim.disc_temp[i],sim.long_force[i],sim.lat_force[i],sim.limit_force[i],
			sim.slip_ratio[i],sim.slip_angle[i],sim.slip_level[i],float(sim.tire_kind[i])]))
	values.append(sim.exhaust_age)
	values.append(sim.exhaust_peak)
	frames.append(values)

static func lower_frame(trace:Array,key:int,value:float) -> int:
	var low=0
	var high=trace.size()-1
	while low+1<high:
		var mid=(low+high)>>1
		if trace[mid][key]>value:high=mid
		else:low=mid
	return low

func reference_time(s:float) -> float:
	if pace_trace.size()<2:return 0.
	var i=lower_frame(pace_trace,1,s)
	var a=pace_trace[i]
	var b=pace_trace[i+1]
	return lerpf(a[0],b[0],clampf((s-a[1])/maxf(.00001,b[1]-a[1]),0.,1.))

func invalidate(reason:String):
	if not valid:return
	valid=false
	result=reason+"   /   LAP INVALID"
	result_for=2.8
	result_color=Color("#ff8757")

func tick(sim):
	if not sim.moving:return
	var dt=sim.DT
	if frames.is_empty() and recording:sample(sim,0.,0.)
	result_for=maxf(result_for-dt,0.)
	# If all four wheels stay beyond either edge the lap stays playable, but
	# cannot replace the ghost. Short kerb excursions are legal.
	out=out+dt if absf(sim.road.y)>track.HALF_WIDTH+1.76 else maxf(0.,out-dt*2.)
	saw_grass+=sim.offroad*dt
	if out>.38:invalidate("TRACK LIMITS")
	var speed=sim.speed_kph
	top=maxf(top,speed)
	if roundi(speed*1000.)>roundi(profile.peak*1000.):
		profile.peak=speed
		profile.dirty=true
	var old=distance
	time+=dt
	distance+=sim.delta_s
	if lap==1 and valid:
		if mph60==0. and speed>=Trial.MPH60:mph60=Trial.crossing(time,previous_speed,speed,Trial.MPH60)
		if kph100==0. and speed>=100.:kph100=Trial.crossing(time,previous_speed,speed,100.)
		if not sprint and old<200. and distance>=200.:
			sprint=Trial.crossing(time,old,distance,200.)
			trap=speed
		previous_speed=speed
	sample_counter+=1
	if sample_counter%6==0:sample(sim,time,distance)
	delta_ready=valid and distance>1. and pace_trace.size()>1
	if delta_ready:delta=time-reference_time(distance)
	var next=track.length*(splits.size()+1)/3.
	if distance<next or old>=next or sim.delta_s<=0:return
	# Interpolate the time at the beam rather than rounding to 1/120 s.
	var leftover=dt*clampf((distance-next)/sim.delta_s,0.,1.)
	var split=time-leftover
	sectors.append(split if splits.is_empty() else split-splits.back())
	splits.append(split)
	if splits.size()<3:
		result="S%d   %s"%[splits.size(),clock(sectors.back())]
		result_color=Color.WHITE
		if not profile.best_sectors.is_empty():
			var diff=sectors.back()-profile.best_sectors[splits.size()-1]
			result+="    "+signed(diff)
			result_color=Color("#82efac") if diff<=0. else Color("#ff975e")
		result_for=2.45
		return
	last=split
	last_valid=valid
	completed+=1
	if not frames.is_empty() and frames.back()[0]>=last-.0001:frames.pop_back()
	sample(sim,last,track.length)
	var record=profile.record_lap(last,top,sectors,frames,sim.t,valid)
	if record:reset_reference()
	result=("PERSONAL BEST" if record else ("LAP %02d"%lap if valid else "LAP INVALID"))+"   "+clock(last)
	result_for=4.15
	result_color=Color("#82efac") if record else (Color.WHITE if valid else Color("#ff8757"))
	lap+=1
	time=leftover
	distance-=track.length
	top=0.
	out=0.
	saw_grass=0.
	valid=true
	delta_ready=false
	sample_counter=0
	recording=true
	splits=[]
	sectors=[]
	frames=[]
	sample(sim,0.,0.)
