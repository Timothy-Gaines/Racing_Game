extends SceneTree
## Repeat a complete six-car session, including the countdown. Optional flags
## select the venue, weather and skill level. The player's input is synthesized.
const Race=preload("res://heat.gd")
const Physics=preload("res://simulation.gd")
const Track=preload("res://circuit.gd")
const Profile=preload("res://profile.gd")
const Timing=preload("res://timing.gd")
const Setup=preload("res://setup.gd")
func _init():
	var args=OS.get_cmdline_user_args()
	var wet="--wet" in args
	var path=Track.new(2 if "--mesa" in args else (1 if "--bay" in args else 0))
	var level=2 if "--pro" in args else (0 if "--club" in args else 1)
	var profile=Profile.new(true)
	var laps=2 if "--twice" in args else 1
	var car_id=Setup.SOLIS if "--solis" in args else Setup.K34
	var player=Physics.new(path,Setup.preset(car_id,"Rain" if wet else ("Qualifying" if level==2 else "Factory")),wet)
	var timer=Timing.new(path,profile)
	var grid=4
	var round_id=0
	for flag in args:
		if flag.begins_with("--laps="):laps=clampi(flag.get_slice("=",1).to_int(),1,5)
		if flag.begins_with("--slot="):grid=flag.get_slice("=",1).to_int()-1
		if flag.begins_with("--round="):round_id=flag.get_slice("=",1).to_int()-1
	var race=Race.new(path,player,timer,laps,level,grid,round_id,[],"--mixed" in args)
	race.capture="--capture" in args or "--archive" in args
	var limit=roundi(120.*(425*laps if path.desert or path.coastal else 255*laps))
	if "--short" in args:limit=4800
	var before=Time.get_ticks_msec()
	var changes=0
	var worst=0.
	var crashed=0
	var trace="--incidents" in args
	var previous=[0,0,0,0,0,0]
	var history=[]
	var off_line=[0.,0.,0.,0.,0.,0.]
	var prior=race.order[0].id
	var worst_position=[]
	for k in Race.COUNT:worst_position.append("")
	for i in limit:
		race.step(1.,.0,.0,.0,true)
		if trace:
			if i%12==0 or race.impacts!=crashed:
				history.append(grid_state(race))
				if history.size()>24:history.pop_front()
			if race.impacts!=crashed:
				var affected=[]
				var severity=.0
				for driver in race.entries:
					if driver.contacts>previous[driver.id]:
						affected.append(driver.id)
						severity=maxf(severity,race.cars[driver.id].impact_speed)
						previous[driver.id]=driver.contacts
				print("INCIDENT ",JSON.stringify([race.elapsed,severity,affected,history]))
		for e in race.entries:
			var s=race.cars[e.id]
			if absf(s.road.y)>off_line[e.id]:
				off_line[e.id]=absf(s.road.y)
				worst_position[e.id]="%s at %.0fm, %.0f km/h, %.2f offset, target %.2f, %.0f s"%[Race.NAMES[e.id],e.progress,s.speed_kph,s.road.y,e.pilot.target,race.elapsed]
			if "--observe" in args and i%12==0:
				print("MON %d %.3f %.2f %.2f %.3f %.3f %.3f %.2f %.2f %.2f %.2f %.2f %.2f %.2f"%[e.id,race.elapsed,e.progress,s.speed_kph,s.road.y,s.u,s.v,e.pilot.lane,e.pilot.target,s.steer,e.pilot.desired_speed,s.gas,s.braking,s.impact])
		if i%(120 if "--short" in args else 1800)==0 and "--verbose" in args:
			var positions=[]
			for e in race.order:
				var s=race.cars[e.id]
				positions.append("%d %dm %dk %.1f"%[e.id,e.progress,s.speed_kph,s.road.y])
			print("%d  "%race.elapsed,positions,"  impacts ",race.impacts)
		if prior!=race.order[0].id:
			prior=race.order[0].id
			changes+=1
		if race.phase==Race.FLAG:break
		if race.impacts!=crashed:
			if "--verbose" in args and crashed<15:print("Contact %.3f at %d m "%[race.elapsed,race.order[0].progress],race.impacts)
			crashed=race.impacts
	if race.phase==Race.FLAG:race.settle()
	var valid=race.classified or "--short" in args
	for e in race.order:
		var s=race.cars[e.id]
		if "--require-all" in args:valid=valid and e.finished>0. and e.laps.size()==laps
		var player_time=e.finished if e.finished>0. else e.progress-path.length*laps
		if e.finished<=0.:print("Classified by distance, ",roundi(-player_time)," m to go at post-flag cutoff.")
		print("P%d %11s  %8.3f (%d laps)  %.0f km/h  edge %.2f  limit %d  rec %d  wake %.2fs  hits %d  max %.2f"%( [e.place,Race.NAMES[e.id],player_time,e.laps.size(),e.top,off_line[e.id],e.penalties,e.recoveries,e.assist_time,e.contacts,e.peak_hit] ))
		valid=valid and s.pos.is_finite() and absf(e.progress-s.last_distance)<.01 and is_finite(s.u)
		worst=maxf(worst,e.peak_hit)
		if off_line[e.id]>6.:print("Wide ",worst_position[e.id])
	if race.capture and race.phase==Race.FLAG:valid=valid and race.can_watch()
	print("%s wet=%s %s  %.3fs  leader changes %d  passes %d, contacts %d worst %.2f, frames %d  %.3fs wall, valid %s"%[path.label,wet,Race.LEVELS[level],race.flag_time,changes,race.player_passes,race.impacts,worst,race.entries[0].history.frames.size(),(Time.get_ticks_msec()-before)*.001,valid])
	if "--archive" in args:
		var saved=verify_archive(race,profile,path)
		if not saved:push_error("Race storage or graph verification failed")
		valid=valid and saved
	quit(0 if valid else 1)

# Optional 10 Hz history of the pack leading into real contact. Log exactly
# what each steering controller knew. No instrumentation in production.
func grid_state(race):
	var state=[snappedf(race.elapsed,.001)]
	for driver in race.entries:
		var car=race.cars[driver.id]
		var p=driver.pilot
		var rel=car.heading-car.road.z
		var row=[driver.progress,car.road.y,car.u*cos(rel)-car.v*sin(rel),car.u*sin(rel)+car.v*cos(rel),p.target,p.lane,p.desired_speed,car.braking,car.steer,p.commitment,car.yaw,angle_difference(car.road.z,car.heading)]
		for x in row.size():row[x]=snappedf(row[x],.001)
		state.append(row)
	return state

func verify_archive(race,profile,path):
	var lib=preload("res://race_library.gd")
	var directory=ProjectSettings.globalize_path("res://../output/qa/race_%s_%s"%[OS.get_process_id(),Time.get_ticks_usec()]).simplify_path()
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:return false
	var shelf=lib.new(directory)
	if not shelf.save(0,race,2):return false
	var tape=shelf.read(0)
	if not tape:return false
	var restored=lib.restore(tape,path,Timing.new(path,profile))
	if not restored.can_watch():return false
	var chart=preload("res://lap_data.gd").new(path,profile,restored)
	if chart.us.size()!=race.count_laps or chart.them.size()!=5:return false
	for i in Race.COUNT:
		var a=race.entries[i]
		var b=restored.entries[i]
		if a.laps!=b.laps or a.history.frames!=b.history.frames:return false
	for curve in chart.us+chart.them:
		if absf(curve.time[-1]-curve.span)>.0001 or curve.speed.size()!=chart.N+1:return false
		for j in range(1,curve.time.size()):
			if curve.time[j]<curve.time[j-1]:return false
	var f=FileAccess.open(shelf.path_at(0),FileAccess.READ)
	print("Read back all six recordings, ",f.get_length()," bytes, ",chart.us.size()," player and ",chart.them.size()," rival graphs, ",race.recording_step," physics ticks per frame")
	return true
