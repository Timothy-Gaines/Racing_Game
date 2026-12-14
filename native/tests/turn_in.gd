extends "res://tests/dynamics.gd"
## A two-second turn on flat pavement. Compare the original linear mapping,
## the new driver mapping on the same tires, and the dry and wet presets.
const Profile=preload("res://profile.gd")

func run_corner(model:int,k:int,hand:float,preset:String,driver:bool,degrees:int=0):
	var wet=preset=="Rain"
	var setup=Setup.preset(model,preset)
	if degrees:setup.steering_angle=degrees
	var car=at_speed(float(k),setup,wet,clampi(roundi(k/40.),2,6))
	car.legacy_tires=not driver
	var sustained=.0
	var early=.0
	var max_slip=.0
	var minimum=k*1.
	var overshoot=.0
	for i in 240:
		var throttle=clampf(.19+(k/3.6-car.u)*.42,.0,1.)
		car.tick(throttle,0.,hand,0.,driver)
		minimum=minf(minimum,car.speed_kph)
		if i==45:early=hand*car.ay/Sim.G
		if i>=120:sustained+=hand*car.ay/(Sim.G*120.)
		max_slip=maxf(max_slip,absf(atan2(car.v,car.u)))
		for wheel in 4:
			var force=Vector2(car.long_force[wheel],car.lat_force[wheel]).length()
			overshoot=maxf(overshoot,force-car.limit_force[wheel])
	var tag="%d %s %d %d %d"%[model,preset,k,hand,degrees]
	verify(overshoot<.1,"Tire force limit "+tag)
	if hand>0. and degrees:print(tag," speed ",minimum," beta ",rad_to_deg(max_slip))
	verify(max_slip<.15 and minimum>k*.87,"Stable at speed "+tag)
	for i in 180:car.tick(.13,0.,0.,0.,driver)
	verify(absf(car.yaw)<.04 and absf(car.v)<.45,"Straight after release "+tag)
	return Vector2(early,sustained)

func exit_test(model:int,hand:float,mph:int,braking:bool):
	var kph=mph*1.609344
	var car=at_speed(kph,Setup.preset(model,"Track"),false,roundi(mph/27.))
	var slip_max=.0
	var g=.0
	var speed=.0
	var demand=.0
	for i in 390:
		var gas=1. if not braking or i>=95 else 0.
		var pedal=.45 if braking and i<43 else 0.
		car.tick(gas,pedal,hand if i<210 else 0.,0.,true)
		slip_max=maxf(slip_max,absf(rad_to_deg(atan2(car.v,car.u))))
		if i>=90 and i<210:g+=car.ay*hand/(Sim.G*120.)
		if i==209:speed=car.speed_kph/1.609344
		for w in 4:
			if car.limit_force[w]>1.:
				demand=maxf(demand,Vector2(car.long_force[w],car.lat_force[w]).length()/car.limit_force[w])
	var tag="%s %d mph %d brake %s"%[Setup.NAMES[model],mph,hand,braking]
	verify(demand<1.001,"Shared contact limit "+tag)
	verify(slip_max<8. and absf(car.yaw)<.04,"Exit stability "+tag)
	verify(speed>mph*.82 and g>1.29,"Corner speed "+tag)
	if hand>0.:print(tag,"  %.2f g  %.1f deg  %.1f mph"%[g,slip_max,speed])

func track_stop(model:int,mph:int):
	var reference=.0
	for mode in 3:
		var car=at_speed(mph*1.609344,Setup.preset(model,"Track"),false,roundi(mph/27.))
		var distance=.0
		var slip=.0
		for i in 720:
			distance+=car.speed_kph/3.6*Sim.DT
			car.tick(1. if mode==1 else 0.,1.,1. if mode==2 and car.u>12. else 0.,0.,true)
			slip=maxf(slip,absf(rad_to_deg(atan2(car.v,maxf(10.,car.u)))))
			if car.speed_kph<1.:break
		var tag="%s %d mph stop %d"%[Setup.NAMES[model],mph,mode]
		verify(car.speed_kph<1. and slip<7.,tag+" stability")
		if mode==0:
			reference=distance
			var avg_g=(mph*.44704)**2/(2.*distance*Sim.G)
			verify(avg_g>(1.65 if mph==60 else 1.9) and avg_g<3.1,tag+" deceleration")
		elif mode==1:
			verify(absf(distance-reference)<.5,tag+" brake priority")
		else:
			verify(distance>reference and distance<reference*1.35,tag+" combined grip")

func _init():
	var profile=Profile.new(true)
	verify(profile.unit_name()=="MPH" and profile.displayed_speed(96.56064)==60,"New profile MPH")
	var circuit=preload("res://circuit.gd").new(1)
	var planner=preload("res://driver.gd")
	var dry_plan=planner.guide(circuit,at_speed(96.,Setup.preset(0,"Track")))
	var wet_plan=planner.guide(circuit,at_speed(96.,Setup.preset(0,"Rain"),true))
	verify(dry_plan.size()==circuit.count and dry_plan[802]>wet_plan[802],"Corner guide respects wet grip")
	for model in 2:
		for mph in [60,90,120]:
			for side in [-1.,1.]:
				exit_test(model,side,mph,true)
				exit_test(model,side,mph,false)
		var key=Profile.SECTIONS[model]
		var config=ConfigFile.new()
		var track=Setup.preset(model,"Track")
		var factory=Setup.preset(model)
		verify(Profile.read_car(config,model).tune==track,"Fresh dry setup")
		config.set_value(key,"setup",factory)
		verify(Profile.read_car(config,model).tune==track,"Update untouched road setup")
		config.set_value(key,"track_defaults",true)
		verify(Profile.read_car(config,model).tune==factory,"Keep explicit Factory choice")
		config.clear()
		var custom=factory.duplicate()
		custom.balance=39
		config.set_value(key,"setup",custom)
		verify(Profile.read_car(config,model).tune==custom,"Preserve custom tune")
		verify(track.steering_angle==42,"Default rack limit")
		var legacy=track.duplicate()
		legacy.erase("steering_angle")
		verify(Setup.validated(legacy)==track,"Older setup gets the updated angle")
		for deg in [24,32,42,54]:
			var adjusted=track.duplicate()
			adjusted.steering_angle=deg
			config.set_value(key,"setup",adjusted)
			verify(Profile.read_car(config,model).tune==adjusted,"Keep angle after reload")
			for hand in [-1.,1.]:
				var parked=at_speed(0.,adjusted)
				for tick in 180:parked.tick(0.,0.,hand,0.,true)
				verify(absf(rad_to_deg(parked.steer)-hand*deg)<.01,"Full lock in degrees")
			for speed in [10.,28.,45.,66.]:
				var full=Sim.player_steer(speed,1.,deg,false)
				verify(full>Sim.player_steer(speed,1.,deg-1,false),"Adjustable lock at speed")
				verify(absf(full+Sim.player_steer(speed,-1.,deg,false))<.00001,"Symmetric steering")
		verify(Sim.driver_angle(9.,1.,false)==0. and Sim.driver_angle(45.,.12,false)<.001,"Parking lock and small corrections")
		for mph in [60,100,150]:track_stop(model,mph)
		for k in [80,120,160,200,240]:
			for hand in [-1.,1.]:
				var old=run_corner(model,k,hand,"Factory",false)
				var road=run_corner(model,k,hand,"Factory",true)
				var dry=run_corner(model,k,hand,"Track",true)
				var rain=run_corner(model,k,hand,"Rain",true)
				run_corner(model,k,hand,"Track",true,54)
				verify(road.x>old.x+.10 and road.y>old.y+.04,"Corner entry and steady response")
				verify(dry.y>old.y*1.19 and rain.y<dry.y and rain.y>.64,"Setup and surface response")
				if k==160:verify(dry.y>2.4 and dry.y<3.2,"Fast corner grip")
				if hand>0.:print(Setup.NAMES[model]," ",k," km/h. Entry and sustained g. Original ",old," Road ",road," Track ",dry," Rain ",rain)
	print("Turn-in: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

