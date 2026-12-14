extends SceneTree
## Headless integration checks. No player data or mouse/keyboard input is used.
const Sim=preload("res://simulation.gd")
const Driver=preload("res://driver.gd")
const Setup=preload("res://setup.gd")
const Timing=preload("res://timing.gd")
const Profile=preload("res://profile.gd")
const Circuit=preload("res://circuit.gd")
var track=Circuit.new()
var failures=0
var count=0

func check(condition:bool,description:String):
	count+=1
	if not condition:
		failures+=1
		push_error(description)

func _init():
	course()
	coast_course()
	garage()
	longitudinal()
	water()
	suspension()
	timing_rules()
	records()
	stress()
	print("Regression: %d checks, %d failures"%[count,failures])
	quit(0 if failures==0 else 1)

func coast_course():
	var bay=Circuit.new(1)
	check(absf(bay.length-4244.5)<.2 and bay.count==2122,"Bay length and stations")
	check(bay.coastal and not track.coastal and bay.BENDS.size()==16,"Both course definitions")
	var max_step=0.
	var max_grad=0.
	var max_bend=0.
	var error=0.
	var high=0.
	for i in bay.count:
		var p=bay.samples[i]
		var project=bay.project(p+bay.right[i]*5.,i)
		max_step=maxf(max_step,p.distance_to(bay.samples[(i+1)%bay.count]))
		max_grad=maxf(max_grad,bay.slope_at(p).length())
		max_bend=maxf(max_bend,absf(bay.curvature[i]))
		high=maxf(high,bay.height_at(p))
		error=maxf(error,absf(project.y-5.))
	check(max_step<2.003 and bay.point(bay.count)==bay.point(0),"Closed bay route")
	check(max_grad<.10 and high>=13.6,"Bay gradients")
	check(max_bend<.023 and max_bend>.020,"Bay minimum radius")
	check(error<.003,"Bay projection")
	check(bay.in_tunnel(Vector2(540,-405))==1. and bay.in_tunnel(Vector2(0,-405))==0.,"Tunnel position")
	print("Shiosai Bay %.3f m, %.2f m high, %.2f%% max gradient, min radius %.2f m"%[bay.length,high,max_grad*100.,1./max_bend])
	for k in bay.BENDS.size():
		var bend=bay.BENDS[k]
		var apex=bend[2]*bay.STEP
		check(bay.upcoming_bend(apex-.3)==k and bay.upcoming_bend(apex+.3)==(k+1)%16 and absf(bay.curvature[bend[2]])>.004,"Bay guide "+bend[3])
	var data=Profile.new(true)
	data.select_route(1,false)
	for water in [false,true]:
		data.select_surface(water)
		var car=Sim.new(bay,Setup.PRESETS.Rain if water else {},water)
		var driver=Driver.new(bay,.816 if water else 1.)
		var clock=Timing.new(bay,data)
		var impact=0.
		var deviation=0.
		var distance=0.
		for k in 29000:
			var input=driver.controls(car)
			car.tick(input.x,input.y,input.z)
			clock.tick(car)
			impact=maxf(impact,car.impact_speed)
			deviation=maxf(deviation,absf(car.road.y))
			distance+=maxf(0.,car.u)*car.DT
			if clock.completed:break
		print("Bay wet=",water," time ",clock.last," peak ",data.peak," dev ",deviation," impact ",impact)
		check(impact==0. and deviation<bay.HALF_WIDTH,"Bay clear of walls and cuts")
		check(clock.completed==1 and clock.last_valid and absf(distance-bay.length)<125.,"Bay complete real lap")
		check(data.has_replay() and data.best_trace.size()>2200,"Bay replay")
		var best=data.best
		data.select_route(0,water)
		check(data.best==0. and data.laps.is_empty() and data.peak==0.,"Isolated alpine records")
		data.select_route(1,water)
		check(data.best==best and data.laps.size()==1,"Isolated bay records")

func course():
	check(absf(track.length-2987.175)<.1,"Length")
	check(track.upcoming_bend(0.)==0 and track.upcoming_bend(track.length-.1)==0,"Corner guide wraps to turn one")
	for i in track.BENDS.size():
		var apex=track.BENDS[i][2]*track.length/track.count
		check(track.upcoming_bend(apex-.5)==i and track.upcoming_bend(apex+.5)==(i+1)%track.BENDS.size(),"Locate apex at "+track.BENDS[i][3])
	var low=0.
	var high=0.
	var dif=0.
	var slope=0.
	var step=0.
	for i in track.count:
		var p=track.point(i)
		var sample=track.project(track.samples[i]+track.right[i]*3.,i)
		dif=maxf(dif,absf(sample.y-3.))
		step=maxf(step,p.distance_to(track.point(i+1)))
		low=minf(low,p.y)
		high=maxf(high,p.y)
		slope=maxf(slope,track.slope_at(track.samples[i]).length())
	check(dif<.02,"Consistent signed lateral offsets")
	check(high-low>17. and slope<.16,"Hills have plausible grades")
	check(step<2.038 and track.point(track.count)==track.point(0),"No gaps across track seam")
	print("Circuit %.3f m, height change %.2f m, maximum gradient %.1f %%"%[track.length,high-low,slope*100.])

func garage():
	var cfg=Setup.validated({"height":42,"split":102,"spring":NAN,"engine":INF,"gear1":"bad","compound":7})
	check(cfg.height==85 and cfg.split==60,"Clamp at limits")
	check(cfg.spring==66 and cfg.gear1==3.83 and cfg.engine==100,"Invalid input defaults")
	check(cfg.compound==3,"Enum clamped")
	for name in Setup.PRESETS:
		var t=Setup.validated(Setup.PRESETS[name])
		check(Setup.validated(t)==t,"Save roundtrip "+name)
		for j in range(1,6):check(t["gear%d"%j]>t["gear%d"%(j+1)],"Gearing order "+name)
	check(Setup.power(Setup.validated())==427,"Factory power")
	check(Setup.power(Setup.validated({"boost":1.8}))>Setup.power(Setup.validated({"boost":0.})),"Positive manifold pressure increases torque")

func sprint(settings={}):
	var car=Sim.new(track,settings)
	for n in int(15.*Sim.HZ):
		car.tick(1.,0.,0.)
		if car.speed_kph>=100.:break
	return car

func longitudinal():
	var stock=sprint()
	var Trial=preload("res://performance.gd")
	var estimates=Trial.evaluate(track,{},false)
	var faster=Trial.evaluate(track,Setup.PRESETS.Qualifying,false)
	var run=Sim.new(track)
	var counter=Timing.new(track,Profile.new(true))
	for i in 1600:
		run.tick(1.,0.,0.)
		counter.tick(run)
		if counter.sprint>0.:break
	check(absf(counter.sprint-estimates.sprint)<.001 and absf(counter.kph100-estimates.kph100)<.001,"Garage and track times match")
	check(counter.mph60>0. and counter.mph60<counter.kph100,"Imperial speed crossing")
	check(faster.sprint<estimates.sprint and faster.trap>estimates.trap,"Test range responds to tuning")
	check(faster.stop100<estimates.stop100 and faster.stop60<faster.stop100,"Brake comparison")
	print("Factory ",estimates," qualifying ",faster)
	var slow=sprint({"engine":75,"boost":0.})
	var quick=sprint(Setup.PRESETS.Qualifying)
	print("Full throttle straight run: ",stock.pos," yaw ",stock.heading)
	# Left and right tyres sample different millimetre-scale asphalt ripple.
	# Allow up to 3 cm of drift in 54 m with neutral steering.
	check(absf(stock.pos.x)<.03 and absf(stock.heading)<.0009,"Straight-line steering neutral")
	check(stock.speed_kph>=100. and stock.elapsed>3. and stock.elapsed<6.,"0 to 100")
	check(stock.elapsed<slow.elapsed and stock.elapsed>quick.elapsed,"Setup has measurable effect on acceleration")
	check(stock.boost>.65 and stock.gear>1,"Turbo and automatic upshift")
	var distance=stock.last_distance
	for i in 700:
		stock.tick(0.,1.,0.)
		if stock.speed_kph<.3:break
	var braking=stock.last_distance-distance
	check(braking>26. and braking<51. and stock.speed_kph<.35,"Brake to a stop")
	print("0 to 100 km/h: factory %.3f s, qualifying %.3f s, low power %.3f s. Factory stop %.1f m"%[sprint().elapsed,quick.elapsed,slow.elapsed,braking])
	for i in 225:stock.tick(0.,1.,0.)
	check(stock.gear==0 and stock.u<0 and stock.wrong_way,"Reverse on sustained brake")
	for i in 540:stock.tick(1.,0.,0.)
	check(stock.gear>=1 and stock.u>0 and not stock.wrong_way,"Forward again")
	var manual=Sim.new(track,{"manual":1})
	for i in 570:manual.tick(1.,0.,0.)
	check(manual.gear==1 and manual.rpm>7750.,"Manual first gear hits limiter")
	check(manual.shift(2) and not manual.shift(3),"Gear change cooldown")
	for i in 360:manual.tick(1.,0.,0.)
	check(not manual.shift(1),"Reject downshift beyond limiter")
	var wall=Sim.new(track)
	var crashed=false
	for i in 1200:
		wall.tick(1.,0.,.652 if i>263 else 0.)
		if wall.impact_speed>0.:crashed=true
	check(crashed and absf(wall.road.y)<track.WALL,"Armco contains vehicle")

func water():
	var results=[]
	for index in [0,1,2,3]:
		var car=Sim.new(track,{"compound":index},true)
		car.u=100./3.6
		car.gear=3
		car.wheel_speed.fill(car.u/car.RADIUS)
		for n in 1140:
			car.tick(0.,1.,0.)
			if car.speed_kph<.3:break
		check(car.speed_kph<.4 and car.last_distance>35.,"Longer wet braking distance %d"%index)
		results.append(car.last_distance)
	print("Wet 100-0 kph, street %.1f m, sport %.1f m, slick %.1f m, rain %.1f m"%results)
	check(results[3]<results[1] and results[1]<results[2],"Wet braking ranks rain, sport, slick")
	var clock=Timing.new(track,Profile.new(true))
	var driver=Driver.new(track,.823)
	var car=Sim.new(track,Setup.PRESETS.Rain,true)
	for n in 21900:
		var controls=driver.controls(car)
		car.tick(controls.x,controls.y,controls.z)
		clock.tick(car)
		if clock.completed>0:break
	check(clock.completed==1 and clock.last_valid,"Wet track full lap with rain setup")
	print("Wet lap %.3f s on rain setup, clean "%clock.last,clock.last_valid)

func suspension():
	var car=Sim.new(track)
	for i in 240:car.tick(0.,0.,0.)
	var weight=0.
	for n in car.loads:weight+=n
	check(absf(weight-Sim.MASS*Sim.G)<10.,"Sprung mass rests on four patches")
	for i in 130:car.tick(1.,0.,0.)
	check(car.pitch>0. and car.loads[2]>car.loads[0],"Rearward acceleration load transfer")
	for i in 46:car.tick(0.,1.,0.)
	check(car.pitch<0. and car.loads[0]>car.loads[2],"Forward braking load transfer")
	var rel=[]
	for k in [35,110]:
		var body=Sim.new(track,{"spring":k})
		for i in 192:body.tick(1.,0.,0.)
		for i in 59:body.tick(.41,0.,.627)
		check(body.roll>0. and body.loads[0]>body.loads[1],"Outside tires load in right turn")
		rel.append(absf(body.roll))
	check(rel[0]>rel[1],"Stiffer springs curb roll")
	print("Soft and firm peak sample roll %.2f, %.2f degrees"%[rad_to_deg(rel[0]),rad_to_deg(rel[1])])
	var curb=Sim.new(track)
	var i=0
	while not track.kerb(i,1.):i+=1
	curb.pos=track.samples[i]+track.right[i]*7.18
	curb.heading=track.right[i].angle()
	curb.road=track.project(curb.pos,i)
	curb.update_surface()
	curb.tick(0.,0.,0.)
	print("First kerb: ",i," centre ",curb.road," levels ",curb.road_y)
	check(curb.on_kerb>0. and curb.road_y[1]>.01,"Kerb raises outside wheel")
	check(curb.slip>=0. and curb.slip<=1.,"Bounded slip")

func timing_rules():
	var data=Profile.new(true)
	var time=Timing.new(track,data)
	var car=Sim.new(track)
	for i in 60:
		car.tick(0.,0.,0.)
		time.tick(car)
	check(time.time==0.,"Stationary grid has no lap time")
	for i in 515:
		car.tick(0.,1.,0.)
		time.tick(car)
	for i in 850:
		car.tick(1.,0.,0.)
		time.tick(car)
	check(time.distance>0. and time.completed==0 and data.best==0.,"Reverse beam crossing cannot manufacture a lap")
	car.delta_s=0.
	car.road.y=9.92
	for i in 48:time.tick(car)
	check(not time.valid,"Track limits invalidate")
	time.splits=[22.,55.]
	time.sectors=[22.,33.]
	time.distance=track.length-.1
	time.time=100.
	car.delta_s=.2
	time.tick(car)
	check(time.completed==1 and data.best==0. and not data.laps[0].valid,"Invalid laps stay out of best times")
	check(absf(time.last-100.-Sim.DT*.5)<.0001,"Interpolated beam crossing")
	check(Timing.clock(59.99978)=="01:00.000","Minute carry")

func records():
	var dir=ProjectSettings.globalize_path("res://../output/qa/%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]).simplify_path()
	check(DirAccess.make_dir_recursive_absolute(dir)==OK,"Create isolated record folder")
	var save=Profile.new(false,dir)
	var clock=Timing.new(track,save)
	var car=Sim.new(track)
	var robot=Driver.new(track,.9)
	var contacts=0
	for i in 39000:
		if clock.completed==1 and robot.pace<.95:
			robot=Driver.new(track,.983)
		var input=robot.controls(car)
		car.tick(input.x,input.y,input.z)
		clock.tick(car)
		if car.impact_speed>0:contacts+=1
		if clock.completed==2:break
	check(clock.completed==2 and contacts==0,"Back-to-back clean laps")
	if save.laps.size()<2:return
	check(save.laps[0].valid and save.laps[0].time<save.laps[1].time and save.best==save.laps[0].time,"Improved time replaces previous record")
	check(save.best_trace.size()>2000 and save.best_trace.size()<3200,"Ghost sampled at 20 Hz")
	check(absf(clock.reference_time(track.length)-save.best)<.01,"Ghost aligned to time at finish")
	check(clock.pace_trace.size()>500,"Reference pace interpolation")
	save.turbo_volume=.37
	save.rain=false
	save.paint=4
	save.graphics=2
	save.rims=3
	save.units=1
	save.tune=Setup.validated(Setup.PRESETS.Slide)
	save.store_setup(1,Setup.PRESETS.Rain,2,1,2)
	save.save()
	var again=Profile.new(false,dir)
	check(again.best==save.best and again.best>0. and again.best_trace.size()==save.best_trace.size(),"Reload improved ghost")
	check(again.best_setup==car.t and again.best_sectors.size()==3,"Best setup and sectors retained")
	check(again.graphics==2 and again.rims==3 and again.slots[1].rims==1 and again.slots[1].graphics==2,"Body graphics and wheels persist")
	check(not again.rain,"Wet weather visibility option saved")
	check(is_equal_approx(again.turbo_volume,.37),"Turbo and valve level saved")
	check(again.peak==save.peak and absf(again.peak-again.best_speed)<=.00051,"Peak speed precision across text saves")
	check(again.paint==4 and again.units==1 and again.tune==save.tune,"Setup and settings persist independently")
	check(again.slots[0].is_empty() and again.slots[1].tune.compound==3 and again.slots[1].paint==2,"Custom setup library persists")
	check(absf(again.best_sectors[0]+again.best_sectors[1]+again.best_sectors[2]-again.best)<.001,"Three sectors sum to the lap")
	check(not again.record_lap(4.,79.,[1.,1.,2.],[],{},false) and again.best==save.best,"Do not overwrite a record with an invalid lap")
	var viewer=preload("res://lap_player.gd").new()
	check(not viewer.start(track,Profile.new(true)),"No review without a saved trace")
	check(again.has_replay() and viewer.start(track,again),"Replay loads recorded data")
	var length=again.best_trace.size()
	var intact=true
	var thermal_intact=viewer.tire_data
	for i in range(0,length,11):
		var point=again.best_trace[i]
		viewer.seek(point[0])
		if absf(viewer.sim.disc_temp[0]-point[Timing.CLASSIC_WIDTH])>.002 or absf(viewer.sim.slip_ratio[0]-point[Timing.CLASSIC_WIDTH+4])>.0001:thermal_intact=false
		if viewer.sim.pos.distance_to(Vector2(point[2],point[3]))>.004 or absf(viewer.sim.loads[0]-point[35])>.1 or absf(viewer.sim.rpm-point[12])>.04 or viewer.sim.gear!=roundi(point[13]):intact=false
	check(thermal_intact,"Replay preserves disc heat and tire slip")
	check(intact,"Recorded position, wheel load, RPM and gear correspond on random access")
	viewer.seek(11.75)
	viewer.tick(.25)
	viewer.toggle()
	viewer.tick(3.)
	check(viewer.current==12. and viewer.paused,"Replay pause freezes exact playhead")
	viewer.toggle()
	viewer.rate=1
	viewer.tick(.5)
	check(viewer.current==12.25,"Replay runs at half speed")
	viewer.seek(again.best-.1)
	viewer.tick(1.)
	check(viewer.paused and viewer.current==again.best,"Replay stops precisely at finish")
	viewer.toggle()
	check(viewer.current==0. and not viewer.paused,"Replay loops on command")
	viewer.stop()
	check(not viewer.active and again.best_trace.size()==length and again.best==save.best,"Viewer preserves data")
	var old_dir=dir.path_join("classic")
	check(DirAccess.make_dir_recursive_absolute(old_dir)==OK,"Prior save test folder")
	var writer=Profile.new(false,old_dir)
	var frames=[]
	for data in again.best_trace:
		frames.append(data.slice(0,Timing.CLASSIC_WIDTH))
	writer.record_lap(again.best,again.best_speed,again.best_sectors,frames,again.best_setup,true)
	var old=Profile.new(false,old_dir)
	check(old.has_replay() and viewer.start(track,old) and not viewer.tire_data,"Series I recordings still play")
	viewer.seek(7.75)
	check(absf(viewer.sim.elapsed-7.75)<.0001 and viewer.sim.rpm>1000.,"Seek a 64-channel lap")
	viewer.stop()
	again.select_surface(true)
	check(again.best==0. and again.best_trace.is_empty(),"Empty wet record on first switch")
	again.record_lap(165.,133.,[50.,56.,59.],[],Setup.PRESETS.Rain,true)
	var third=Profile.new(false,dir)
	check(third.wet and third.best==165. and third.best_setup.compound==3,"Wet profile recalled on restart")
	third.select_surface(false)
	check(not third.wet and third.best==save.best and third.has_replay(),"Dry record is isolated")
	third.select_surface(true)
	check(third.best==165.,"Switching back restores wet record")
	third.select_route(1,true)
	check(third.best==0. and third.has_replay()==false,"First visit to bay")
	third.record_lap(184.,201.,[61.,62.,61.],[],{},true)
	third.select_route(1,false)
	third.record_lap(172.,213.,[60.,58.,54.],[],{},true)
	third.peak=213.
	third.save()
	var bay=Profile.new(false,dir)
	check(bay.course==1 and not bay.wet and bay.best==172. and bay.peak==213.,"Reload bay dry")
	bay.select_surface(true)
	check(bay.best==184.,"Bay wet record")
	bay.select_route(0,true)
	check(bay.best==165.,"Alpine wet record still present")
	bay.select_surface(false)
	check(bay.best==save.best and bay.has_replay() and bay.peak==save.peak,"Alpine dry record still present")
	print("Clean laps %.3f, %.3f s. Reloaded %d frames, peak %.1f km/h"%[save.laps[1].time,save.laps[0].time,length,save.peak])

func stress():
	var rng=RandomNumberGenerator.new()
	rng.seed=39147
	for i in 8:
		var input=Vector4.ZERO
		var cfg={}
		for page in Setup.PAGES.values():
			for row in page:cfg[row[0]]=row[2] if rng.randf()<.5 else row[3]
		var car=Sim.new(track,cfg)
		var ok=true
		for n in 3000:
			if n%115==0:input=Vector4(rng.randf_range(.25,1.),rng.randf() if rng.randf()<.2 else 0.,rng.randf_range(-1.,1.),1. if rng.randf()<.13 else 0.)
			car.tick(input.x,input.y,input.z,input.w)
			if not car.pos.is_finite() or not is_finite(car.rpm) or absf(car.roll)>.37 or absf(car.heave)>.26 or absf(car.road.y)>track.WALL or absf(car.speed_kph)>450.:
				ok=false
				break
		check(ok,"Extreme setup %d stays finite and contained"%i)
