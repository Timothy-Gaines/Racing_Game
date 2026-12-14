extends RefCounted
## Fixed-step four-contact-patch simulation, all lengths in metres.
## u = forward, v = driver's right, positive yaw turns right.
const Setup=preload("res://setup.gd")
const HZ=120.0
const DT=1.0/HZ
const MASS=1540.0
const G=9.81
const INERTIA=2390.0
const RADIUS=.333
const WHEELBASE=2.66
const RAD_TO_RPM=60./TAU
const IDLE=920.
const ENGINE_INERTIA=.064
const WHEEL_INERTIA=1.554
const UNSPRUNG=[43.,43.,39.,39.]
const SPRUNG=MASS-164.
const STATIC_N=[MASS*G*1.44/5.32,MASS*G*1.44/5.32,MASS*G*1.22/5.32,MASS*G*1.22/5.32]
const HUB_STEPS=3
var ratios:Array
const SIDE=[-.78,.78,-.78,.78]
const AXLE=[1.22,1.22,-1.44,-1.44]
const COMPOUND=[.986,1.193,1.376,1.035]
const WATER_FACTOR=[.819,.728,.471,.934]
const TEMP_OPT=[58.0,75.0,91.0,55.]
const LIMIT=8420.0

# The first car's constants stay public for existing instruments and tests.
# All force and momentum calculations use the actual car's properties.
var model:=0
var mass:=MASS
var inertia:=INERTIA
var wheelbase:=WHEELBASE
var sprung:=SPRUNG
var rest_loads:Array=STATIC_N
var hub_mass:Array=UNSPRUNG
var sides:Array=SIDE
var axles:Array=AXLE
var rev_limit:=LIMIT
var polar:=Vector2(2170.,729.)
var cg_height:=.496
var half_width:=.947
var half_length:=2.31
var nose_offset:=.0

var track
var t:Dictionary
var pos:=Vector2.ZERO
var heading:=0.0
var u:=0.0
var v:=0.0
var yaw:=0.0
var ax:=0.0
var ay:=0.0
# Only the original offline film rehearsal uses the older contact model.
var legacy_tires:=false
# Dry slicks use a low, high-grip chassis with speed-dependent ground effect.
# Scale the tire envelope without adding static suspension compression.
var slick_gain:=0.
var steer:=0.0
var steer_wheel:=0.0
var gas:=0.0
var braking:=0.0
var handbrake:=0.0
var reverse_delay:=0.0
var gear:=1
var rpm:=920.0
var boost:=0.0
var shift_time:=0.0
var shift_dir:=0
var cut:=false
var abs_active:=false
var tc_active:=false
var esc_active:=false
var heave:=0.0
var pitch:=0.0
var roll:=0.0
var heave_rate:=0.0
var pitch_rate:=0.0
var roll_rate:=0.0
var impact:=0.0
var impact_speed:=0.0
var slip:=0.0
var offroad:=0.0
var on_kerb:=0.0
var road:=Vector4.ZERO
var incline:=Vector3.ZERO
var slope:=Vector2.ZERO
var height:=0.0
var vertical_accel:=0.0
var road_y:=[0.,0.,0.,0.]
var road_velocity:=[0.,0.,0.,0.]
var compression:=[0.,0.,0.,0.]
var hub_travel:=[0.,0.,0.,0.]
var hub_rate:=[0.,0.,0.,0.]
var support:=[0.,0.,0.,0.]
var tire_stiffness:=[0.,0.,0.,0.]
var wheel_angle:=[0.,0.,0.,0.]
var wheel_speed:=[0.,0.,0.,0.]
var slip_level:=[0.,0.,0.,0.]
var disc_temp:=[46.,46.,46.,46.]
var temperatures:=[0.,0.,0.,0.]
var loads:=[0.,0.,0.,0.]
var lat_force:=[0.,0.,0.,0.]
var long_force:=[0.,0.,0.,0.]
var tire_kind:=[0,0,0,0]
var alignment:=[0.,0.,0.,0.]
var camber:=[0.,0.,0.,0.]
var elapsed:=0.0
var delta_s:=0.0
var wrong_way:=false
var last_distance:=0.0
var moving:=false
var wet:=false
var throttle_limit:=1.0
var differential_force:=0.
var center_force:=0.
# Fraction of the full wake behind a moving car. Zero in solo runs.
var draft:=0.
var clutch:=0.
var shaft_inertia:=0.
var shift_duration:=.158
var shift_rpm:=IDLE
var demand_hold:=0.
var gear_hold:=0.
var limiter:=0.
var abs_valve:=[1.,1.,1.,1.]
var slip_ratio:=[0.,0.,0.,0.]
var slip_angle:=[0.,0.,0.,0.]
var limit_force:=[0.,0.,0.,0.]
var painted:=[0.,0.,0.,0.]
var coefficients:Vector3
# Time since the most recent combustion in the hot exhaust. The short
# event is latched so it survives the slower replay and audio sample rates.
var exhaust_age:=1.
var exhaust_peak:=0.
var exhaust_heat:=0.
var front_aero:=.0
var rear_aero:=.0
var resistance:=.0
var speed_kph:float:
	get:return sqrt(u*u+v*v)*3.6

func _init(circuit,settings:Dictionary={},wet_track:bool=false):
	track=circuit
	wet=wet_track
	t=Setup.validated(settings)
	model=t.model
	if model==Setup.SOLIS:
		mass=Setup.WEIGHT[model]
		inertia=1790.
		var f:float=Setup.AXLE_F[model]
		var r:float=Setup.AXLE_R[model]
		var a:float=Setup.TRACK_F[model]*.5
		var b:float=Setup.TRACK_R[model]*.5
		axles=[f,f,-r,-r]
		sides=[-a,a,-b,b]
		wheelbase=f+r
		hub_mass=[36.,36.,42.,42.]
		sprung=mass-156.
		var scale=mass*G/(2.*wheelbase)
		rest_loads=[scale*r,scale*r,scale*f,scale*f]
		rev_limit=Setup.ENGINE_LIMIT[model]
		polar=Vector2(1840.,614.)
		cg_height=.421
		half_width=1.008
		half_length=2.319
		nose_offset=.268
	coefficients=Setup.aero(t)
	ratios=[3.55,t.gear1,t.gear2,t.gear3,t.gear4,t.gear5,t.gear6]
	temperatures.fill(TEMP_OPT[t.compound]-10.)
	road=track.project(pos,0)
	for i in 4:
		var inflation:float=t.pressure_f if i<2 else t.pressure_r
		tire_stiffness[i]=(226000.+(inflation-32.)*3750.)*[.942,1.,1.096,.949][t.compound]
		loads[i]=rest_loads[i]
		support[i]=rest_loads[i]
		camber[i]=deg_to_rad(t.camber_f if i<2 else t.camber_r)
		alignment[i]=-signf(sides[i])*deg_to_rad(t.toe_f if i<2 else t.toe_r)

func driveline_rpm(g:int) -> float:
	# Angular velocity is in radians/s. Each axle carrier rotates at the mean
	# shaft speed. The selected drive split weights the centre coupling.
	var front:float=(wheel_speed[0]+wheel_speed[1])*.5
	var rear:float=(wheel_speed[2]+wheel_speed[3])*.5
	return absf(lerpf(rear,front,t.split*.01))*ratios[g]*t.final_drive*RAD_TO_RPM

func shift(new_gear:int) -> bool:
	if gear==0 or new_gear<1 or new_gear>6 or new_gear==gear or shift_time>0:
		return false
	var road_limit:float=absf(u)*ratios[new_gear]*t.final_drive*RAD_TO_RPM/RADIUS
	if maxf(road_limit,driveline_rpm(new_gear))>rev_limit and new_gear<gear:
		return false
	shift_dir=signi(new_gear-gear)
	shift_rpm=rpm
	gear=new_gear
	shift_duration=.158 if shift_dir>0 else .139
	if model==Setup.SOLIS:shift_duration=.083 if shift_dir>0 else .092
	shift_time=shift_duration
	gear_hold=.416
	return true

func _transmission(throttle:float,brake:float,parking:float) -> float:
	var speed=absf(u)
	# Holding brake at standstill engages reverse. W brakes back to forward.
	if speed<.27 and brake>.22 and throttle<.05:
		reverse_delay+=DT
		if reverse_delay>.43 and gear!=0:
			gear=0
			shift_time=0.
			gas=0.
			braking=0.
	else:
		reverse_delay=0.
	if gear==0 and throttle>.06 and u>-.33:
		gear=1
		shift_time=0.
		gas=0.
		braking=0.
	var reverse=gear==0
	var accel=brake if reverse else throttle
	var stopping=throttle if reverse else brake
	if not legacy_tires:
		accel*=1.-smoothstep(.18,.85,stopping)
	gas=lerpf(gas,accel,1.-exp(-DT*(10.9 if accel>gas else 23.0)))
	braking=lerpf(braking,stopping,1.-exp(-DT*((18.+slick_gain*26.) if stopping>braking else 31.)))
	handbrake=move_toward(handbrake,parking,DT*12.)
	if gas<.0001:gas=0.
	if braking<.0001:braking=0.
	shift_time=maxf(0.,shift_time-DT)
	gear_hold=maxf(0.,gear_hold-DT)
	demand_hold=maxf(accel,demand_hold-DT*.94)
	var ratio:float=ratios[gear]*t.final_drive
	var ground_rpm:float=speed*ratio*RAD_TO_RPM/RADIUS
	var coupled=driveline_rpm(gear)
	if t.manual==0 and not reverse and shift_time==0.:
		# Carry the driver's demand through a lift. A falling pedal near a
		# braking point used to lower the upshift threshold twice in 160 ms.
		var threshold=lerpf(3980.,rev_limit-460.,smoothstep(.11,.81,demand_hold))
		var revs=minf(ground_rpm*1.126,coupled)
		var loaded=accel>.11 and accel>=demand_hold-.083 and stopping<.04 and parking<.05
		var corner=absf(ay)>6.2 or absf(steer_wheel)>.62
		if loaded and revs>threshold and (gear_hold==0. or revs>rev_limit-330.) and (not corner or revs>rev_limit-600.):
			shift(gear+1)
		elif gear>1 and (gear_hold==0. or ground_rpm<1720.):
			var checkpoint=maxf(ground_rpm,coupled)
			var pull=2320.+maxf(accel*2010.+smoothstep(.68,.96,accel)*608.,braking*1410.)
			if model==Setup.SOLIS:pull+=633.*maxf(accel,braking)
			var next=gear
			# Select the lowest acceptable gear once on kickdown. Account for
			# the new ratio so a downshift can't demand an immediate upshift.
			while next>1 and checkpoint*ratios[next]/ratios[gear]<pull:
				var upper=threshold-670. if braking<.09 else 6410.
				if checkpoint*ratios[next-1]/ratios[gear]>=upper:break
				next-=1
			if next!=gear:shift(next)
	ratio=ratios[gear]*t.final_drive
	coupled=driveline_rpm(gear)
	# Modulate a launch clutch and rev-match a downshift. Once engaged, the
	# crank follows wheel speed directly, including slip under power or ABS.
	var launch_rpm=IDLE+gas*(1740. if gear<=1 else 924.)
	if model==Setup.SOLIS and gear==1:launch_rpm+=gas*1040.
	var slip_clutch=1.-smoothstep(launch_rpm*.593,launch_rpm*1.021,coupled)
	var target=maxf(launch_rpm,coupled)
	var transfer=1.
	if shift_time>0.:
		var f=1.-shift_time/shift_duration
		transfer=smoothstep(.657,.983,f)
		target=lerpf(shift_rpm,target,smoothstep(.051,.893,f))
		if shift_dir<0:target+=238.*sin(f*PI)
		rpm=target
	else:
		var follow=lerpf(74.,11.6,slip_clutch)
		rpm=lerpf(rpm,target,1.-exp(-follow*DT))
	rpm=clampf(rpm,IDLE,rev_limit+230.)
	clutch=transfer*(1.-slip_clutch*.861)
	if rpm>=rev_limit or coupled>rev_limit+120.:limiter=.067
	limiter=maxf(0.,limiter-DT)
	cut=shift_time>shift_duration*.32 or limiter>0.
	var power=0. if cut else gas*transfer
	if reverse:power*=clampf((15.-speed)/2.,0.,1.)
	var demand:float=t.boost*power*smoothstep(1560.,4230.,rpm)*lerpf(.732,1.,throttle_limit)
	if shift_time>0.:demand=maxf(demand,boost*.626)
	boost=lerpf(boost,demand,1.-exp(-DT*(3.981 if demand>boost else 8.2)))
	var produced=Setup.torque(rpm,boost,t)*power
	var pumping=(15.4+rpm*.00519)*(1.-gas)*clutch*smoothstep(.64,2.37,speed)
	var drag=pumping*signf(u)
	var drive=(produced*(-1. if reverse else 1.)-drag)*ratio*.885/RADIUS
	shaft_inertia=(.052 if model==Setup.SOLIS else ENGINE_INERTIA)*ratio*ratio*clutch
	return drive

func _contact(i:int,side:float,f:float,relative:float):
	var d=road.y+side*cos(relative)+f*sin(relative)
	var outside=absf(d)-track.HALF_WIDTH
	var s=fposmod(road.w+f*cos(relative)-side*sin(relative),track.length)
	var section=mini(track.count-1,floori(s*track.count/track.length))
	var kerb=outside>0 and outside<1.055 and track.kerb(section,d)
	var grass=outside>0.0 and not kerb and not track.paved(section)
	var h=.0011*sin(s*1.62+side)+.0008*sin(s*.54)
	tire_kind[i]=0
	painted[i]=1.-smoothstep(.064,.182,absf(absf(d)-7.047))
	if s<1. and outside<0.:painted[i]=1.
	if kerb:
		tire_kind[i]=1
		h=track.kerb_height(s,outside)
		on_kerb+=.25
	elif grass:
		tire_kind[i]=2
		h=-.007+.012*sin(s*2.2+side)+.009*sin(s*4.1)
		offroad+=.25
	elif outside>.1 and track.coastal and section>85 and section<track.count-57:
		tire_kind[i]=3
	road_velocity[i]=(h-road_y[i])/DT
	road_y[i]=h

func _suspension():
	# Each unsprung corner has its own vertical velocity. Tire deflection
	# generates the normal force, the spring and damper transmit a different
	# force into the body. A wheel can go light on the back of a kerb.
	var rate:float=t.spring*1000.
	var bump_at:float=(t.height-54)*.001
	var droop_at:float=(181.-t.height)*.00072+.034
	var damping:float=t.damping*1000.
	var rebound:float=t.rebound*.01
	var front_bar:float=t.anti_roll*20.*t.balance
	var rear_bar:float=t.anti_roll*20.*(100-t.balance)
	var step=DT/HUB_STEPS
	var y_left=0.
	var y_right=0.
	loads.fill(0.)
	support.fill(0.)
	for k in HUB_STEPS:
		for i in 4:
			var axle:float=axles[i]
			var side:float=sides[i]
			var front=i<2
			var wheel_mass:float=hub_mass[i]
			var rest:float=rest_loads[i]
			var hub:float=hub_travel[i]
			var velocity:float=hub_rate[i]
			# Compare the two wheels at the same instant, before stepping either.
			if i%2==0:
				y_left=hub
				y_right=hub_travel[i+1]
			var across=(y_right-y_left-2.*absf(side)*roll)*signf(side)
			var bar=across*(front_bar if front else rear_bar)
			var speed=velocity-heave_rate-side*roll_rate-axle*pitch_rate
			var travel=hub-heave-side*roll-axle*pitch
			var bump=maxf(0.,travel-bump_at)
			var extend=minf(0.,travel+droop_at)
			var stops=bump*(201000.+2270000.*bump)+extend*172000.
			# Digressive high-speed damping keeps a sharp kerb impact finite.
			var flow=clampf(speed,-.479,.479)
			var damper=(flow+.424*(speed-flow))*damping*(.88 if speed>0. else rebound)
			var spring=travel*rate+damper+bar+stops
			var gap:float=road_y[i]-road_velocity[i]*(HUB_STEPS-1-k)*step-hub
			var pneumatic:float=rest+gap*tire_stiffness[i]
			var relative=clampf(road_velocity[i]-velocity,-3.82,3.82)
			var normal=clampf(pneumatic+relative*1480.,0.,25800.) if pneumatic>0. else 0.
			var accel=(normal-rest-spring)/wheel_mass-vertical_accel
			velocity+=step*accel
			hub+=step*velocity
			hub_rate[i]=velocity
			hub_travel[i]=hub
			compression[i]=hub-heave-side*roll-axle*pitch
			loads[i]+=normal/HUB_STEPS
			support[i]+=(rest+spring)/HUB_STEPS

func wheel_height(i:int) -> float:
	# Account for the visible footprint without sinking the rigid wheel mesh
	# farther into a compressible tire than the sidewall can cover.
	return maxf(road_y[i]-.015,hub_travel[i])

# Backward Euler on angular momentum with a two-term brush curve. This
# quadratic has one physical root on [0,1]. It keeps the tire stable during
# a launch without snapping wheel rotation to vehicle speed every tick.
static func contact_force(delta:float,response:float,peak_delta:float,capacity:float) -> float:
	if capacity<=.0 or absf(delta)<.000001:return 0.
	var p=absf(delta)
	var scale=response*capacity
	if p>=peak_delta+scale:return signf(delta)*capacity
	var b=peak_delta+2.*scale
	var q=2.*p/(b+sqrt(maxf(.0,b*b-4.*scale*p)))
	return signf(delta)*capacity*q*(2.-q)

# A lumped thermal mass at each rotor. The brake only heats from work
# against a *turning* disc. A locked wheel sends slip energy to the tire.
const FADE_BEGIN=[282.,467.,689.]
const FADE_END=[533.,754.,926.]
const FADE_LOSS=[.513,.366,.287]
const COLD_LOSS=[0.,.025,.296]
const WARM_AT=[33.,40.,204.]
const DISC_CAPACITY=[4390.,4390.,3420.,3420.]

static func pad_bite(pad:int,celsius:float) -> float:
	var cold=1.-COLD_LOSS[pad]*(1.-smoothstep(7.,WARM_AT[pad],celsius))
	return cold*(1.-FADE_LOSS[pad]*smoothstep(FADE_BEGIN[pad],FADE_END[pad],celsius))

func rotor_step(i:int,applied:float,before:float,after:float,speed:float):
	var temp:float=disc_temp[i]
	var above=temp-(16. if wet else 24.)
	var watts=absf(applied)*.5*(absf(before)+absf(after))
	var air=12.4+1.23*speed
	if wet:air+=15.+.49*speed
	var radiation=.0000000058*(pow(temp+273.,4.)-pow(temp+273.-above,4.))
	var cooled=above*air+radiation
	disc_temp[i]=clampf(temp+DT*(.909*watts-cooled)/DISC_CAPACITY[i],15.,1110.)

func _tire(i:int,side:float,f:float,drive_force:float,load:float) -> Vector2:
	var front=f>0.
	var angle=atan2(wheelbase*tan(steer),wheelbase-side*tan(steer)) if front else 0.
	angle-=signf(side)*deg_to_rad(t.toe_f if front else t.toe_r)
	alignment[i]=angle
	camber[i]=deg_to_rad(t.camber_f if front else t.camber_r)-compression[i]*.36
	var road_camber:float=camber[i]-signf(side)*roll
	var sn=sin(angle)
	var cs=cos(angle)
	var xvel=u-yaw*side
	var yvel=v+yaw*f
	var forward=xvel*cs+yvel*sn
	var lateral=yvel*cs-xvel*sn
	var speed=absf(forward)
	var alpha=atan2(lateral,maxf(2.87,speed))
	var pressure:float=t.pressure_f if front else t.pressure_r
	# A deforming tire builds lateral force over distance, so a steering
	# reversal cannot instantly reverse its contact patch.
	var length=clampf(.284-(pressure-32.)*.006+(load-3800.)*.000018,.17,.426)
	var response=1.-exp(-DT*(15.+maxf(speed,3.2)/length))
	slip_angle[i]=lerpf(slip_angle[i],alpha,response)
	alpha=slip_angle[i]
	var thermal=clampf(1.-.000058*(temperatures[i]-TEMP_OPT[t.compound])**2,.79,1.)
	var mu:float=COMPOUND[t.compound]*(1.-.0026*(pressure-32.)**2)*thermal
	if model==Setup.SOLIS:mu*=1.009 if front else 1.047
	var use_lat=smoothstep(.01,.117,absf(alpha))
	var target_camber=-use_lat*(1.08 if t.compound==3 else .85+float(t.compound)*.46)
	mu*=clampf(1.-.0042*(rad_to_deg(road_camber)-target_camber)**2,.84,1.)
	if tire_kind[i]==2:mu=.524 if track.desert else .435
	elif tire_kind[i]==1:mu=minf(mu,.934)
	elif tire_kind[i]==3:mu*=.883
	if wet:
		if tire_kind[i]==2:mu=.391 if track.desert else .313
		elif tire_kind[i]==1:mu=.56
		else:
			var drainage:float=[.129,.103,.241,.031][t.compound]
			mu*=WATER_FACTOR[t.compound]*(1.-drainage*smoothstep(30.,67.,speed))
			if tire_kind[i]==3:mu*=.742
			mu*=1.-.229*painted[i]
	else:mu*=1.-.076*painted[i]
	var peak=load*mu*clampf(1.-.000032*(load-3750.),.70,1.09)
	var share:float=(t.split if front else 100-t.split)*.005
	var drive:float=drive_force*share+(-center_force if front else center_force)
	if not front:
		# A rear limited-slip coupling transfers torque from the faster shaft.
		# The two corrections are equal and opposite, including on overrun.
		var bias=clampf((load-loads[i^1])/maxf(100.,load+loads[i^1]),-.57,.57)
		drive=drive*(1.+bias*t.locking*.008)-signf(side)*differential_force
	var ground=slick_gain if tire_kind[i]==0 else 0.
	peak*=1.+ground
	var brake:float=braking*mass*(13.65+25.*slick_gain)*t.brake*.01*(t.bias if front else 100-t.bias)*.005
	brake*=pad_bite(t.pad,disc_temp[i])
	var park=handbrake if not front else 0.
	var cornering:float=11.14+(pressure-32.)*.136+(1.63 if not front else 0.)
	# On pavement, build lateral force with less tire scrub. A little
	# more reserve at the rear makes the breakaway easier to catch.
	var side_scale=1.
	if not legacy_tires and tire_kind[i]==0:
		var pavement=(.53 if wet else 1.)*smoothstep(4.,16.,speed)
		var reserve:float=[.09,.14,.168,.14][t.compound]
		if t.compound==2 and not wet:
			reserve+=.047*smoothstep(28.,40.,speed)
		side_scale+=pavement*(reserve+(.0 if front else .036))
		cornering*=1.+pavement*(.47 if front else .67)
	var lateral_use=tanh(alpha*cornering-signf(side)*road_camber*.661*smoothstep(.8,5.4,speed))
	# At full pedal, reserve more of the contact patch for slowing down.
	var priority=.87-.31*braking*minf(1.,ground*2.)
	var max_forward=peak*sqrt(maxf(.13,1.-priority*lateral_use*lateral_use))
	var pace=maxf(3.17,speed)
	var spin:float=wheel_speed[i]*RADIUS
	var kappa=(spin-forward)/pace
	var pushing=signf(u) if speed>1. else (-1. if gear==0 else 1.)
	var slip_peak:float=[.126,.113,.097,.137][t.compound]
	if wet:slip_peak*=1.097
	if tire_kind[i]==2:slip_peak=.203
	var wheel_inertia=WHEEL_INERTIA+shaft_inertia*share
	if model==Setup.SOLIS:wheel_inertia+=-.159 if front else .069
	var angular=DT*RADIUS*RADIUS/wheel_inertia
	var slide=smoothstep(slip_peak*.954,slip_peak*3.7,absf(kappa))
	# At large slip the sliding force opposes the velocity of the rubber
	# relative to the ground. The friction budget remains shared with Fy.
	var friction=peak*(1.-slide*(.184 if wet else .151))
	var sliding_dir=Vector2(spin-forward,-lateral).normalized()
	var longitudinal=lerpf(max_forward,friction*absf(sliding_dir.x),slide)
	var target=pace*slip_peak
	if t.tc and drive*pushing>0. and park<.05:
		var catch_up=clampf(1.-maxf(.0,pushing*kappa-slip_peak)*3.676,.23,1.)
		var cap=max_forward*.971*catch_up
		if not legacy_tires and not front:
			cap*=1.-.21*smoothstep(.52,.98,absf(lateral_use))
		if absf(drive)>cap:
			tc_active=true
			throttle_limit=minf(throttle_limit,cap/maxf(.1,absf(drive)))
			drive=signf(drive)*cap
	var want_valve=1.
	if t.abs_on and speed>1.18 and brake>10. and park<.06:
		var lockup=-kappa*signf(forward)
		var safe=maxf(0.,max_forward*.967+drive*signf(forward))
		want_valve=clampf(safe/brake,.0,1.)
		if lockup>slip_peak:want_valve*=clampf(1.-(lockup-slip_peak)*6.,.0,.94)
	abs_valve[i]=move_toward(abs_valve[i],want_valve,DT*(29. if want_valve<abs_valve[i] else 5.9))
	if brake>10. and abs_valve[i]<.995:abs_active=true
	brake=brake*abs_valve[i]+park*9300.
	# Solve for exactly zero wheel speed if the brake can hold the disc.
	# Never let a brake reverse a wheel by applying surplus torque.
	var lock_force=-signf(forward)*longitudinal*minf(1.,speed/target*(2.-minf(1.,speed/target)))
	var holding=drive+spin/angular-lock_force
	var brake_used=clampf(holding,-brake,brake)
	var free_speed=spin+angular*(drive-brake_used)
	var fx=contact_force(free_speed-forward,angular,target,longitudinal)
	var rolling=free_speed-angular*fx
	if absf(holding)<=brake and brake>0.:rolling=0.
	rotor_step(i,brake_used,spin,rolling,speed)
	var omega=clampf(rolling/RADIUS,-240.,318.)
	wheel_speed[i]=omega
	wheel_angle[i]=fmod(wheel_angle[i]+omega*DT,TAU)
	slip_ratio[i]=(rolling-forward)/pace
	var shoulder=clampf((absf(alpha)-.102)*3.25,0.,1.)
	var fy=lerpf(-peak*lateral_use*(1.-.087*shoulder),sliding_dir.y*friction,slide)
	# Fx and Fy share an ellipse. Keep the straight-line braking and
	# launch limits intact, including when a spinning tire breaks loose.
	side_scale=lerpf(side_scale,1.,slide)
	fy*=side_scale
	var side_cap=side_scale*sqrt(maxf(0.,friction*friction-fx*fx))
	fy=clampf(fy,-side_cap,side_cap)
	limit_force[i]=peak*side_scale
	lat_force[i]=fy
	long_force[i]=fx
	var scrub=smoothstep(slip_peak*.72,slip_peak*2.67,absf(slip_ratio[i]))
	var speed_factor=smoothstep(.76,5.8,maxf(speed,absf(rolling)))
	slip_level[i]=maxf(shoulder,scrub)*speed_factor
	slip=maxf(slip,slip_level[i])
	var generated=(absf(fy*lateral)+absf(fx*(rolling-forward)))*.000139
	var ambient=42.+minf(26.,speed*.654)
	if wet:ambient=25.+minf(12.,speed*.36)
	temperatures[i]=clampf(temperatures[i]+DT*(generated+(ambient-temperatures[i])*(.026 if wet else .014)),25.,165.)
	if tire_kind[i]==2:fx-=tanh(forward)*load*((.137+.0035*speed) if track.desert else (.093+.004*speed))
	return Vector2(fx*cs-fy*sn,fx*sn+fy*cs)

static func steering_range(speed:float) -> float:
	return clampf(.017+30.7/(speed*speed+53.),.038,.56)

func exhaust_step(dt:float,old_gas:float,was_cut:bool,neutral=false):
	exhaust_age=minf(1.,exhaust_age+dt)
	var hot=smoothstep(4620.,rev_limit-430.,rpm)
	var fuel=gas*hot*(.37+t.engine*.003+boost*.34)
	exhaust_heat=lerpf(exhaust_heat,fuel,1.-exp(-dt*(6.6 if fuel>exhaust_heat else 2.25)))
	if exhaust_age<.32 or hot<.25 or exhaust_heat<.11:return
	var lifting=old_gas>.61 and gas<=.61 and shift_time<=0.
	var shifting=cut and not was_cut and shift_time>0. and shift_dir>0
	var limiting=cut and not was_cut and shift_time<=0. and exhaust_age>.72
	if not (lifting or shifting or limiting):return
	var energy=exhaust_heat*hot*(.44+boost*.61)*(.61+t.engine*.0039)
	if model==Setup.SOLIS:energy*=1.654
	if neutral:energy*=.85
	elif lifting:energy*=.86
	elif limiting:energy*=.65
	if energy<.147:return
	exhaust_peak=clampf(energy,.0,1.3)
	exhaust_age=.0

# Human inputs need room to build front slip at speed. Keep the small
# corrections near center precise. Autopilots already request a wheel
# angle via steering_range(), so their calibrated inputs stay linear.
static func driver_angle(speed:float,wheel:float,water:bool)->float:
	var extra=.047*smoothstep(10.,28.,speed)
	# A smaller increment at very high speeds keeps the rear settled.
	extra*=1.-.53*smoothstep(47.,68.,speed)
	if water:extra*=.57
	return wheel*absf(wheel)*extra

# Nominal rack angle at rest. The two front wheels get individual
# Ackermann angles in _tire. Keep the existing recovery lock independent.
static func player_steer(speed:float,wheel:float,degrees:float,water:bool)->float:
	var base=wheel*steering_range(speed)+driver_angle(speed,wheel,water)
	var gain=deg_to_rad(degrees)/.56-1.
	var taper=1.-.90*smoothstep(31.,54.,speed)
	return base*(1.+gain*taper*(.46+.54*absf(wheel)))

func tick(throttle:float,brake:float,turn:float,parking:float=0.0,driver_input:bool=false):
	var speed=absf(u)
	if throttle>.01 or brake>.01:moving=true
	if moving:elapsed+=DT
	var old_gas=gas
	var was_cut=cut
	slick_gain=0.
	if not legacy_tires and not wet and t.compound==2:
		slick_gain=.48+.51*smoothstep(12.,70.,speed)
	var drive=_transmission(throttle,brake,parking)
	exhaust_step(DT,old_gas,was_cut)
	var lock_angle=steering_range(speed)
	# Allow recovery lock in the direction of a slide, including a power
	# slide with the assists disabled, without making straight running twitchy.
	if turn*v>0. and speed>5.:
		lock_angle+=.39*smoothstep(.097,.478,absf(atan2(v,speed)))
	steer_wheel=lerpf(steer_wheel,turn,1.-exp(-DT*((7.7 if absf(turn)>.01 else 12.)+slick_gain*5.)*t.response*.01))
	steer=steer_wheel*lock_angle
	if driver_input:
		var recovery=steer_wheel*(lock_angle-steering_range(speed))
		var angle_limit=deg_to_rad(t.steering_angle)
		steer=clampf(player_steer(speed,steer_wheel,t.steering_angle,wet)+recovery,-angle_limit,angle_limit)
		# Ease excessive front scrub on a held key. Retain full lock for
		# hairpins, correcting slides and deliberate handbrake turns.
		if t.esc and handbrake<.05 and steer*yaw>0. and speed>10.:
			var scrub=-signf(steer)*(slip_angle[0]+slip_angle[1])*.5
			var trim=smoothstep(.105,.26,scrub)*smoothstep(10.,21.,speed)
			steer*=1.-.24*trim
	var air=speed*speed
	resistance=coefficients.x*air*(1.-.32*draft)
	var drag=-signf(u)*resistance-tanh(u*2.)*mass*(.016 if wet else .014)*G
	var forces=Vector2(drag,0)
	# The wing and splitter are applied to the sprung mass. The springs
	# then carry the vertical force to each contact patch, including a
	# front-biased loss of load when running in another car's wake.
	front_aero=coefficients.y*air*(1.-.249*draft)
	rear_aero=coefficients.z*air*(1.-.121*draft)
	var vertical=-mass*G-sprung*vertical_accel-front_aero-rear_aero
	var pitch_torque:float=-rear_aero*axles[2]-front_aero*axles[0]
	var roll_torque=0.
	var moment=0.
	var relative=heading-road.z
	var prev_slip=slip
	offroad=0.
	on_kerb=0.
	tc_active=false
	abs_active=false
	throttle_limit=1.
	slip=0.
	for i in 4:
		_contact(i,sides[i],axles[i],relative)
	_suspension()
	var rear_delta:float=wheel_speed[3]-wheel_speed[2]
	var front_lead:float=(wheel_speed[0]+wheel_speed[1]-wheel_speed[2]-wheel_speed[3])*.5
	differential_force=clampf(rear_delta*139.,-1640.,1640.)*t.locking*.01
	if model==Setup.SOLIS:
		var lock=lerpf(t.coast,t.locking,smoothstep(.0,.21,gas))
		differential_force=clampf(rear_delta*155.,-1850.,1850.)*lock*.01
	center_force=clampf(front_lead*68.,-1040.,1040.)*smoothstep(0.,28.,float(t.split))*(1.-handbrake)
	for i in 4:
		var side:float=sides[i]
		var f:float=axles[i]
		var load:float=loads[i]
		vertical+=support[i]
		roll_torque+=side*support[i]
		pitch_torque+=f*support[i]
		var tire=_tire(i,side,f,drive,load)
		forces+=tire
		moment+=tire.y*f-tire.x*side
	slip=lerpf(prev_slip,slip,.134)
	# Electronic stability control. A bounded corrective yaw moment and drag
	# approximate selective braking and drive torque reduction at the outside wheel.
	esc_active=false
	if t.esc and u>4.0 and handbrake<.1:
		var side_angle=atan2(v,u)
		var grip:float=COMPOUND[t.compound]*(1.-.57*offroad)*(1.+slick_gain*(1.-offroad))
		if wet:grip*=WATER_FACTOR[t.compound]
		var target_yaw=clampf(tan(steer)*u/(wheelbase+.00135*u*u),-grip*G/u,grip*G/u)
		var corrective=(target_yaw-yaw)*5200.+(side_angle-clampf(side_angle,-.032,.032))*23900.
		corrective=clampf(corrective,-4100.,4100.)*smoothstep(4.,13.,u)
		moment+=corrective
		esc_active=absf(corrective)>1170.
		forces.x-=maxf(0.,absf(corrective)-680.)*.70
	var cg:float=(cg_height+(t.height-115)*.001)/(1.+slick_gain)
	heave_rate+=DT*vertical/sprung
	pitch_rate+=DT*(pitch_torque+forces.x*cg)/polar.x
	roll_rate+=DT*(roll_torque+forces.y*cg)/polar.y
	heave+=DT*heave_rate
	pitch+=DT*pitch_rate
	roll+=DT*roll_rate
	ax=forces.x/mass-G*sin(incline.x)
	ay=forces.y/mass-G*sin(incline.z)
	var du=ax+v*yaw
	var dv=ay-u*yaw
	u+=du*DT
	v+=dv*DT
	yaw+=DT*moment/inertia
	if speed<.3 and gas<.01:
		u=move_toward(u,0.,DT*2.0)
		v=move_toward(v,0.,DT*2.0)
		yaw=move_toward(yaw,0.,DT*.5)
	heading=wrapf(heading+DT*yaw,-PI,PI)
	var right=Vector2(cos(heading),sin(heading))
	var planar=u*Vector2(right.y,-right.x)+v*right
	pos+=DT*planar
	var q=track.project(pos,int(road.x))
	relative=heading-q.z
	var si=sin(relative)
	var co=cos(relative)
	impact=maxf(0.,impact-DT*4.5)
	impact_speed=0.
	var edge=track.WALL-absf(si)*half_length-absf(co)*half_width-signf(q.y)*si*nose_offset
	var penetration=absf(q.y)-edge
	if penetration>0:
		var side=signf(q.y)
		pos-=Vector2(cos(q.z),sin(q.z))*side*penetration
		q.y=edge*side
		var inbound=side*(si*u+co*v)
		if inbound>0:
			impact_speed=inbound
			impact=maxf(impact,minf(1.,inbound*.125))
			u-=side*si*inbound*1.23
			v-=side*co*inbound*1.23
			yaw*=.56
			u*=.961
	delta_s=q.w-road.w
	if delta_s < -track.length*.5:delta_s+=track.length
	elif delta_s > track.length*.5:delta_s-=track.length
	last_distance+=delta_s
	wrong_way=u*co-v*si < -1.9
	road=q
	update_surface(planar)

func update_surface(velocity:Vector2=Vector2.ZERO):
	height=track.height_at(pos)
	var grad=track.slope_at(pos)
	vertical_accel=clampf(velocity.dot(grad-slope)/DT,-4.7,5.8)
	slope=grad
	var axis=Vector2.from_angle(heading)
	incline=Vector3(atan(grad.dot(axis.orthogonal())),-heading,atan(grad.dot(axis)))
