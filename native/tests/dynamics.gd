extends SceneTree
## Unbounded proving ground for tests which would hit a wall before reaching
## the limit on a real course. Vehicle, surface and setup code are unmodified.
const Sim=preload("res://simulation.gd")
const Setup=preload("res://setup.gd")
const Trial=preload("res://performance.gd")

class ProvingGround:
	const HALF_WIDTH=7.25
	const WALL=10000.
	const STEP=5.
	const count=8000
	const length=40000.
	var coastal=false
	var desert=false
	var paved_everywhere=true
	var gradient=Vector2.ZERO
	var bump=false

	func paved(_station):return paved_everywhere
	func kerb(_station,_offset):return bump
	func kerb_height(s,_offset):
		return .048*sin(PI*clampf((s-5012.)/1.54,0.,1.))**2
	func height_at(p):return p.dot(gradient)
	func slope_at(_p):return gradient
	func project(p,_station):
		var s=fposmod(-p.y+5000.,length)
		return Vector4(floor(s/STEP),p.x,0.,s)

var road=ProvingGround.new()
var failures=0
var checks=0

func verify(ok:bool,why:String):
	checks+=1
	if not ok:
		push_error(why)
		failures+=1

func at_speed(speed:float,settings:Dictionary={},wet=false,gear=3):
	var car=Sim.new(road,settings,wet)
	car.u=speed/3.6
	car.gear=gear
	car.wheel_speed.fill(car.u/car.RADIUS)
	car.rpm=car.driveline_rpm(gear)
	car.update_surface()
	return car

func stopping(settings:Dictionary,wet=false,offset=0.,start=100.):
	var car=at_speed(start,settings,wet)
	car.pos.x=offset
	car.road=road.project(car.pos,0)
	var locked=0
	var active=0
	var max_slip=0.
	for i in 1600:
		car.tick(0.,1.,0.)
		if car.u>3. and car.wheel_speed.min()<.12:locked+=1
		if car.abs_active:active+=1
		if car.u>4.:max_slip=maxf(max_slip,absf(car.slip_ratio.min()))
		if car.speed_kph<.3:break
	print("Brake  ",settings," wet ",wet," x ",offset,"   %.2fm, %d locked ticks, %d ABS, %.3f peak slip"%[car.last_distance,locked,active,max_slip])
	return [car.last_distance,locked,active,max_slip]

func drive_test(settings={},wet=false):
	var car=Sim.new(road,settings,wet)
	var slip=0.
	var assisted=0
	var drift=.0
	var full=0.
	for i in 480:
		car.tick(1.,0.,0.)
		if car.tc_active:assisted+=1
		if i>32:
			slip=maxf(slip,car.slip_ratio.max())
			drift=maxf(drift,absf(car.pos.x))
		full=maxf(full,car.rpm)
	print("Launch  ",settings," wet ",wet,"   %.2f kph, %.2f m, slip %.3f, TC %d, drift %.3f, RPM %.1f, gear %d"%[car.speed_kph,car.last_distance,slip,assisted,drift,full,car.gear])
	return [car.speed_kph,car.last_distance,slip,assisted,drift]

func run_up():
	var car=Sim.new(road)
	var ratios=[]
	var last=1
	var mismatch=0.
	var frames=0
	var first100=0.
	var first200=0.
	var highest=0.
	var count=0
	for i in 9000:
		car.tick(1.,0.,0.)
		if last!=car.gear:
			ratios.append(roundf(car.speed_kph*10.)*.1)
			last=car.gear
		if car.speed_kph>=100. and first100==0.:first100=car.elapsed
		if car.speed_kph>=200. and first200==0.:first200=car.elapsed
		if car.clutch>.999 and car.shift_time==0. and not car.cut and car.elapsed>2.:
			var target=car.driveline_rpm(car.gear)
			mismatch=maxf(mismatch,absf(car.rpm-target)/maxf(target,920.))
			frames+=1
		if car.tc_active:count+=1
		highest=maxf(highest,car.speed_kph)
	print("Speed trap  %.1f kph peak, 100 in %.3f, 200 in %.3f, shifts "%[highest,first100,first200],ratios," shaft error %.4f, %d samples, %d TC ticks"%[mismatch,frames,count])
	verify(mismatch<.027 and frames>7000,"Driven wheel RPM and clutch coupling")
	verify(ratios.size()>=4 and car.gear>=5,"Gear progression on long straight")
	verify(first100>3. and first100<6. and first200>10. and first200<23.,"Acceleration envelope")
	verify(highest>245. and highest<320.,"Drag-limited peak speed")

func circle():
	for tire in [0,1,2,3]:
		for wet in [false,true]:
			var car=at_speed(96.,{"compound":tire,"manual":1,"esc":0},wet)
			var highest=0.
			var off=0.
			for i in 768:
				car.tick(clampf((26.67-car.u)*.266+.139,0.,1.),0.,minf(1.,i/440.))
				highest=maxf(highest,absf(car.ay)/Sim.G)
				for w in 4:
					var force=Vector2(car.long_force[w],car.lat_force[w]).length()
					off=maxf(off,force-car.limit_force[w])
			print("Corner   tire ",tire," wet ",wet," peak %.3fg, speed %.1f, force overshoot %.4f N"%[highest,car.speed_kph,off])
			verify(off<.02,"Combined force never exceeds tire budget")
			verify(highest>.401 and highest<1.61,"Steady turning limit")

func straight():
	var abs_on=stopping({})
	var off=stopping({"abs_on":0})
	var brake_high=stopping({"bias":78,"brake":138})
	var locked=stopping({"abs_on":0,"brake":140},true)
	var rain=stopping(Setup.PRESETS.Rain,true)
	var slick=stopping(Setup.PRESETS.Qualifying,true)
	var edge=stopping({},true,6.26)
	road.coastal=true
	var apron=stopping({},true,9.1)
	road.coastal=false
	road.paved_everywhere=false
	var field=stopping({},true,9.1)
	road.paved_everywhere=true
	var standard=drive_test()
	var qual=drive_test(Setup.PRESETS.Qualifying,false)
	var tc=drive_test({"engine":150,"boost":1.8,"split":0,"tc":1},true)
	var open=drive_test({"engine":150,"boost":1.8,"split":0,"tc":0},true)
	var drift=drive_test(Setup.PRESETS.Slide)
	verify(abs_on[0]<off[0] and brake_high[1]<4 and edge[0]>abs_on[0],"Braking, pressure and paint")
	verify(abs_on[2]>10 and off[2]==0 and off[1]>15,"ABS responds to braking")
	verify(locked[1]>80 and abs_on[1]<3,"Locked wheel sustained with ABS off")
	verify(qual[0]>standard[0],"Qualifying starts faster")
	verify(apron[0]>rain[0] and field[0]>apron[0] and slick[0]>rain[0],"Surface and tread change stopping distance")
	verify(tc[3]>80 and open[3]==0 and tc[2]<open[2],"Wheelspin limited by TC")
	verify(drift[2]>standard[2],"Slide setup breaks traction")

func shifts():
	var car=at_speed(151.,{},false,3)
	car.gas=1.
	car.boost=.92
	for i in 130:
		car.tick(maxf(0.,1.-i*.043),float(i>35)*.78,0.)
	verify(car.gear==3,"Do not upshift on a lift toward the braking point")
	var box=at_speed(91.,{},false,6)
	for i in 31:box.tick(1.,0.,0.)
	verify(box.gear==2 and box.shift_time==0.,"One rev-matched kickdown on demand")
	var manual=at_speed(84.,{"manual":1},false,2)
	for i in 460:manual.tick(1.,0.,0.)
	verify(manual.gear==2 and manual.rpm>7640. and manual.rpm<=8650.,"Hold a manual gear at the limiter")
	verify(not manual.shift(1) and manual.shift(3),"Reject over-rev and accept a higher gear")
	var coast=at_speed(100.,{},false,3)
	for i in 82:coast.tick(0.,0.,0.)
	verify(coast.gear==3 and coast.speed_kph>93. and coast.speed_kph<100.,"Overrun without phantom upshift")

func drive_over(settings:Dictionary):
	var car=at_speed(62.,settings,false,2)
	road.bump=true
	car.pos.x=6.89
	car.road=road.project(car.pos,0)
	var lf=0.
	var rf=0.
	var rr=0.
	var peak=0.
	var f_at=0
	var r_at=0
	var unloading=7800.
	var settled=0.
	var deflection=0.
	for k in 359:
		car.tick(.109,0.,0.)
		if car.compression[1]>rf:
			rf=car.compression[1]
			f_at=k
		if car.compression[3]>rr:
			rr=car.compression[3]
			r_at=k
		lf=maxf(lf,car.compression[0])
		peak=maxf(peak,car.loads[1])
		unloading=minf(unloading,car.loads[1])
		deflection=maxf(deflection,absf(car.road_y[1]-car.hub_travel[1]))
		if k>310:settled=maxf(settled,absf(car.compression[1]))
	road.bump=false
	print("Step test  FL %.1f FR %.1f RR %.1f mm / %d ticks / %.0f..%.0f N / settles to %.1f mm / tire crush %.1f mm"%[lf*1000.,rf*1000.,rr*1000.,r_at-f_at,unloading,peak,settled*1000.,deflection*1000.])
	verify(rf>.022 and rf<.084 and lf<rf*.6 and rr>.02,"Nearside wheels take the kerb")
	verify(r_at-f_at>=15 and r_at-f_at<=23,"Axle arrival delay follows wheelbase and speed")
	verify(unloading<1200. and peak>7950. and peak<24400.,"A wheel gets light on rebound")
	verify(settled<.009 and deflection>.011,"Damped body settles on flexible tires")
	return [rf,peak,unloading,settled]

func weight_transfer():
	var car=at_speed(115.,{},false,3)
	var front=0.
	var rear=0.
	var dive=0.
	for i in 76:
		car.tick(0.,1.,0.)
		front+=car.loads[0]+car.loads[1]
		rear+=car.loads[2]+car.loads[3]
		dive=minf(dive,car.pitch)
	print("Full braking front load %.3f, pitch %.3f degrees"%[front/(front+rear),rad_to_deg(dive)])
	verify(front/(front+rear)>.673 and dive<-.011,"Braking transfers load onto the nose")
	for hand in [-1.,1.]:
		var turn=at_speed(102.,{},false,3)
		var outside=0.
		var inside=0.
		var tilt=0.
		var at_limit=0.
		var sliding=0.
		for i in 210:
			turn.tick(.173,0.,hand*.88)
			if i>70:
				for w in 4:
					var g=Vector2(turn.long_force[w],turn.lat_force[w]).length()
					at_limit=maxf(at_limit,g/maxf(1.,turn.limit_force[w]))
					sliding=maxf(sliding,absf(turn.slip_angle[w]))
					if signf(Sim.SIDE[w])==hand:inside+=turn.loads[w]
					else:outside+=turn.loads[w]
				tilt=maxf(tilt,hand*turn.roll)
		for i in 187:turn.tick(.108,0.,0.)
		print("Corner ",hand," load ratio %.3f, roll %.2f, tire %.2f, slip %.2f degrees, release yaw %.4f"%[outside/(outside+inside),rad_to_deg(tilt),at_limit,rad_to_deg(sliding),turn.yaw])
		verify(outside>inside*1.66 and tilt>.016,"Outside wheels take the cornering load")
		verify(at_limit>.65 and at_limit<1.001 and sliding<.24,"Turn-in uses combined grip")
		verify(absf(turn.yaw)<.03 and absf(turn.v)<.17,"Steering straightens after releasing the wheel")

func slide_recovery():
	var car=at_speed(92.,{},false,3)
	var rear=0.
	var front=0.
	for k in 45:
		car.tick(.04,0.,.16,1.)
		rear=maxf(rear,-car.slip_ratio[3])
		front=maxf(front,-car.slip_ratio[1])
	print("Handbrake  rear slip %.3f, front slip %.3f, yaw %.2f"%[rear,front,car.yaw])
	verify(rear>.8 and front<.18,"Handbrake acts on rear wheels")
	for k in 251:
		var counter=clampf(car.v*.214,-1.,1.)
		car.tick(.046,0.,counter)
	print("Recovery  lateral %.2f, yaw %.3f, slip %.3f"%[car.v,car.yaw,car.slip])
	verify(absf(car.v)<.35 and absf(car.yaw)<.055 and car.slip<.01,"Recover grip after a short slide")

func hot_brakes():
	var measured=[]
	for pad in 3:
		var test=Trial.evaluate(road,{"pad":pad},false)
		measured.append(test)
		print("Pads ",pad," cold %.2f m / hot %.2f m"%[test.stop100,test.stop_hot])
	verify(measured[2].stop100>measured[1].stop100 and measured[0].stop_hot>measured[1].stop_hot,
		"Cold race pads and hot street pads have less bite")
	verify(measured[2].stop_hot<measured[0].stop_hot,"Race compounds withstand the heat")
	var car=at_speed(190.,{"pad":1},false,5)
	for i in 840:
		car.tick(.0,1.,0.)
		if car.u<.6:break
	var before=car.disc_temp.duplicate()
	print("190 km/h brake temperatures ",before)
	verify(before[0]>before[2]+21. and before[0]>135.,"Brake energy follows weight transfer")
	for i in 900:car.tick(.0,.0,.0)
	verify(car.disc_temp[0]<before[0]-1.,"Stationary disc cools")
	var lock=at_speed(118.,{"abs_on":0,"brake":140},true,4)
	for i in 184:lock.tick(0.,1.,0.)
	var frozen:float=lock.disc_temp[0]
	for i in 25:lock.tick(0.,1.,0.)
	verify(lock.wheel_speed[0]==0. and lock.disc_temp[0]<frozen,"Locked disc cannot create brake heat")
	var run=at_speed(110.,{},false,3)
	for i in 295:run.tick(.58,.48,.0)
	verify(run.disc_temp.min()>60.,"Dragging the brakes heats both axles")

func repeated_stops():
	# Run several braking zones with full-throttle intervals between. No
	# temperature overrides or artificial cool-downs in this sequence.
	var outcomes=[]
	for compound in [0,1,2]:
		var car=at_speed(186.,{"pad":compound},false,4)
		var peak=0.
		var lengths=[]
		for j in 7:
			for k in 3100:
				if car.speed_kph>=186.:break
				car.tick(1.,0.,0.)
			var length=car.last_distance
			for k in 1700:
				car.tick(0.,1.,0.)
				peak=maxf(peak,car.disc_temp[0])
				if car.speed_kph<68.:break
			lengths.append(snappedf(car.last_distance-length,.1))
		outcomes.append(lengths[-1])
		print("Seven cycles 186-68 km/h  pads ",compound,"  peak %.1f C   "%peak,lengths)
		verify(peak>400. and peak<990. and lengths[-1]>65.,"Repeated brake applications heat each pad compound")
	verify(outcomes[0]>outcomes[2]*1.18,"Long-run fade differs across compounds")

func neutral_rev():
	var times=[]
	for setup in [Setup.PRESETS.Factory,Setup.PRESETS.Qualifying]:
		var s=Setup.validated(setup)
		var engine=preload("res://free_rev.gd").new()
		var car=Sim.new(road,s,false)
		for i in 24:engine.frame(car,s,1.,1./60.)
		verify(not engine.live and car.rpm==Sim.IDLE,"Opening garage with W held")
		engine.frame(car,s,0.,1./60.)
		# The first fuel cut already decelerates the crank. Check the
		# threshold just before the cut and the rpm drop just after it.
		var before=car.rpm
		for i in 720:
			before=car.rpm
			engine.frame(car,s,1.,engine.STEP)
			if engine.limiter_hits>0:
				times.append((i+1.)*engine.STEP)
				break
		verify(before>=Sim.LIMIT and before<Sim.LIMIT+65. and car.cut and car.rpm<before and car.rpm>Sim.LIMIT-36.,"Neutral limiter")
		verify(car.boost<.27 and car.speed_kph==0. and car.elapsed==0.,"No road load, distance or boost surge")
		for i in 360:engine.frame(car,s,0.,1./60.)
		verify(not engine.live and car.rpm==Sim.IDLE,"Neutral idle recovery")
	print("Unloaded rev to limiter, Factory and Qualifying ",times)
	verify(times.size()==2 and times[1]<times[0],"Tuned flywheel acceleration")

func handling_bench():
	var rig=preload("res://handling_trial.gd")
	var base=rig.evaluate({},false)
	var track=rig.evaluate(Setup.PRESETS.Qualifying,false)
	var rain=rig.evaluate(Setup.PRESETS.Rain,true)
	var slick=rig.evaluate(Setup.PRESETS.Qualifying,true)
	var loose=rig.evaluate(Setup.PRESETS.Rain,false)
	for record in [base,track,rain,slick,loose]:
		var copy=record.duplicate()
		copy.erase("series")
		print("Steering and kerb ",copy)
		verify(record.series[0].size()==360 and record.series[1].size()==144,"Complete handling traces")
		var expected=record.grip>1.95 and record.grip<2.4 if record==track else record.grip>.39 and record.grip<1.44
		verify(expected and record.roll>0. and record.steer>0.,"Sensible handling figures")
		verify(record.settle>.081 and record.settle<1.214 and record.travel>.016 and record.force>6700.,"Impulse and recovery")
	verify(base==rig.evaluate({},false),"Identical inputs produce identical measurements")
	verify(track.grip>base.grip and rain.grip>slick.grip,"Grippier tire advantage by surface")
	verify(loose.travel>track.travel and loose.roll>track.roll,"Kerb and corner comparison captures setup changes")

func _init():
	handling_bench()
	neutral_rev()
	repeated_stops()
	hot_brakes()
	shifts()
	var soft=drive_over(Setup.PRESETS.Rain)
	var firm=drive_over(Setup.PRESETS.Qualifying)
	verify(firm[0]<soft[0],"Firmer spring and damper reduce travel")
	weight_transfer()
	slide_recovery()
	straight()
	run_up()
	circle()
	print("Dynamics: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
