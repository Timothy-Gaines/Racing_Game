extends RefCounted
## A single-model or mixed grid. Six four-wheel simulations use the same track,
## clock, contact solver and finish beam. Entries are always indexed by driver.
const Physics=preload("res://simulation.gd")
const Pilot=preload("res://pilot.gd")
const Contact=preload("res://contact_pair.gd")
const Setup=preload("res://setup.gd")
const Timing=preload("res://timing.gd")
const Trial=preload("res://performance.gd")
const DT=Physics.DT
const COUNT=6
const NAMES=["You","K. Arai","I. Costa","M. Vale","A. Seo","N. Reid"]
const NUMBERS=[34,17,86,52,9,71]
const PAINTS=[0,3,2,6,5,7]
const RIMS=[0,2,1,2,3,0]
const LEVELS=["Club","Sport","Pro"]
const LEVEL_PACE=[.823,.969,1.07]
const LEVEL_POWER=[.729,.907,1.]
const COUNT_IN=3.64
const GREEN_FOR=1.41
enum {GRID, LIGHTS, LIVE, FLAG}
class Entry:
	var id:int
	var row:int
	var pilot
	var place:=0
	var grid:=.0
	var progress:=.0
	var sector:=0
	var laps:=[]
	var splits:=[]
	var stamp:=.0
	var best:=.0
	var finished:=.0
	var off_time:=.0
	var cut:=.0
	var return_delay:=.0
	var stopped:=.0
	var penalties:=0
	var recoveries:=0
	var top:=.0
	var contacts:=0
	var peak_hit:=.0
	var car_color:=0
	var rims:=0
	var livery:=0
	var history
	var prior:=.0
	var assist_time:=.0
	var speed:=.0
	var lag:=.0
	var in_wake:=.0
	var cruise:=.0
	var times:=PackedFloat32Array()
	func _init(index:int,slot:int):
		id=index
		row=slot
		place=slot+1
		grid=-5.492-(slot>>1)*6.92-(3.43 if slot%2 else .0)
		progress=grid
		times.append(.0)

var track
var entries:=[]
var order:=[]
var cars:=[]
var skip:=[]
var moves:=[]
var timing
var count_laps:=2
var difficulty:=1
var start_slot:=4
var heat:=0
var flag_time:=.0
var classified:=false
var phase:=GRID
var light_step:=0
var elapsed:=0.
var countdown:=0.
var next_decision:=0
var ticks:=0
var clock_text:=""
var capture:=true
var recording_step:=6
var player_passes:=0
var impacts:=0
var neutralized:=0
var event:=""
var event_time:=.0
var wake:=.0
var team:=false
var thumbnail:=PackedByteArray()
var archive:=false
var showcase:=false
var saved:=-1
var mixed:=false

func driver_name(id:int)->String:
	return "S. Mori" if showcase and id==0 else NAMES[id]

func _init(circuit,player,stats,laps:int=2,skill:int=1,grid_slot:int=4,round_id:int=0,starting_order:Array=[],both:bool=false):
	track=circuit
	mixed=both
	difficulty=clampi(skill,0,2)
	count_laps=clampi(laps,1,5)
	start_slot=clampi(grid_slot,0,COUNT-1)
	heat=clampi(round_id,0,4)
	timing=stats
	var field=[4,5,2,1,3]
	if heat==1:field=[3,1,5,2,4]
	if heat==2:field=[4,2,5,1,3]
	if heat==3:field=[5,3,4,2,1]
	if heat==4:field=[1,4,5,3,2]
	field.insert(start_slot,0)
	if starting_order.size()==COUNT and starting_order.find(0)==start_slot:
		var ids=starting_order.duplicate()
		ids.sort()
		if ids==range(COUNT):field=starting_order.duplicate()
	for id in COUNT:
		var slot=field.find(id)
		var e=Entry.new(id,slot)
		var wet:bool=player.wet
		var model:int=1-player.model if mixed and id%2 else player.model
		var tune=Setup.preset(model,"Rain" if wet else "Factory")
		if id>0:
			if model==Setup.K34:
				tune.boost+=[.0,.05,.10,.0,.05,.10][id]+[.0,.0,.15][difficulty]
				tune.split=[32,33,41,37,35,31][id] if not wet else 42
			else:
				tune.ram=155+id*15
				tune.coast=13+id*2
			tune.locking=[36,34,42,29,44,48][id]
			if difficulty>0:
				tune.splitter=[0,2,1,2,1,2][id]
				tune.tray=int(id in [1,3,5])
				tune.wing=int(id!=4)
				tune.incidence=[8,9,5,11,8,7][id]+(2 if wet else 0)
			if difficulty==2:
				tune.engine=110
				if not wet:tune.compound=2
			if mixed:
				# Match the class on straights without overriding velocity or
				# tire forces. The two cars retain their independent gearing.
				tune.engine+=10 if model==Setup.K34 else -10
		var s=player if id==0 else Physics.new(circuit,tune,wet)
		var side=1. if slot%2 else -1.
		place(s,e.grid,side*3.)
		var lane=side*(.142+.034*id)
		var pace=LEVEL_PACE[difficulty]+[.041,.033,-.001,.026,-.024,.008][id]+.009*sin(float(heat+id*2))
		var accel=LEVEL_POWER[difficulty]+[.046,.021,.012,.032,-.016,.03][id]
		var delay=[.068,.182,.231,.149,.289,.165][id]+.075*(1-difficulty)
		e.pilot=Pilot.new(circuit,pace,wet,lane,minf(1.,accel),maxf(.061,delay))
		e.pilot.lane=side*3.
		e.pilot.target=side*3.
		e.history=Timing.new(circuit,stats.profile)
		e.car_color=6 if id==1 and model==Setup.SOLIS else PAINTS[id]
		e.rims=RIMS[id]
		e.livery=2
		entries.append(e)
		cars.append(s)
		order.append(e)
		moves.append(Vector4.ZERO)
		skip.append(.0)
	update_positions()

func appearance(paint:int,rim:int,livery:int):
	entries[0].car_color=paint
	entries[0].rims=rim
	entries[0].livery=livery
	for i in range(1,COUNT):
		var chosen:int=6 if i==1 and cars[i].model==Setup.SOLIS else PAINTS[i]
		if i==3 and cars[1].model==Setup.SOLIS:chosen=3
		entries[i].car_color=chosen if chosen!=paint else (0 if paint else 4)

func place(s,coordinate:float,offset:float):
	var near=coordinate/track.STEP
	var i=floori(near)
	var left=posmod(i,track.count)
	var right=(left+1)%track.count
	var x:Vector2=track.samples[left].lerp(track.samples[right],near-i)
	var n:Vector2=track.right[left].lerp(track.right[right],near-i).normalized()
	s.pos=x+n*offset
	s.road=track.project(s.pos,left)
	s.heading=n.angle()
	s.update_surface()
	s.last_distance=coordinate

func announce(message:String,duration:float=1.97):
	event=message
	event_time=duration

func recover(id:int=0):
	if phase!=LIVE:return
	var e=entries[id]
	if e.finished>0.:return
	var old=cars[id]
	var spatial:float=old.road.w
	var s=Physics.new(track,old.t,old.wet)
	s.legacy_tires=old.legacy_tires
	var side=-1. if old.road.y<0. else 1.
	# Project directly back to this station, avoiding the racing line.
	place(s,spatial,side*4.69)
	s.last_distance=e.progress
	s.elapsed=old.elapsed
	s.moving=true
	s.temperatures=old.temperatures
	s.disc_temp=old.disc_temp
	cars[id]=s
	e.pilot.lane=side*4.69
	e.pilot.target=e.pilot.lane
	e.pilot.commitment=0.
	e.pilot.decision=0
	e.pilot.lane_rate=.0
	e.stopped=0.
	e.cut=0.
	e.off_time=0.
	e.recoveries+=1
	e.return_delay=1.16
	skip[id]=3.38
	if id==0:announce("REJOINING   /   CONTACT OFF",3.1)

func lights(pedal:float,brake:float):
	# The grid is held by the marshal until all five lamps clear. Simulate
	# throttle and an unloaded launch limiter without spinning the wheels.
	if phase==GRID and pedal>.08:
		phase=LIGHTS
		countdown=COUNT_IN
	if phase!=LIGHTS:return
	countdown=maxf(.0,countdown-DT)
	light_step=mini(5,1+floori((COUNT_IN-countdown)/.584))
	for e in entries:
		var s=cars[e.id]
		var demand=pedal if e.id==0 else smoothstep(-3.43,-.97,-countdown)*(.64+e.id*.042)
		s.gas=lerpf(s.gas,demand,.078)
		s.braking=brake if e.id==0 else 1.
		var hold=4070.+161.*sin(countdown*34.+e.id)+e.id*59.
		if s.model==Setup.SOLIS:hold+=789.
		s.rpm=lerpf(s.rpm,lerpf(Physics.IDLE,hold,s.gas),.071)
		s.boost=lerpf(s.boost,s.gas*.142,.03) if not s.model else .0
	if countdown>.0:return
	phase=LIVE
	light_step=0
	for s in cars:
		s.braking=0.
		s.moving=true
	snapshot()

func snapshot():
	if not capture:return
	for e in entries:
		e.history.sample(cars[e.id],elapsed,e.progress)
	# Bound memory for long races or a car parked on the line. Thin all
	# traces together to preserve matching time stamps across the field.
	if entries[0].history.frames.size()>=18001:
		for e in entries:
			var a=e.history.frames
			for i in range(1,(a.size()+1)>>1):a[i]=a[i*2]
			a.resize((a.size()+1)>>1)
		recording_step*=2

func before(a,b) -> bool:
	if a.finished>0.:
		if b.finished>0.:
			return a.finished<b.finished if a.finished!=b.finished else a.row<b.row
		return true
	if b.finished>0.:return false
	return a.progress>b.progress if a.progress!=b.progress else a.row<b.row

func update_positions():
	order.sort_custom(before)
	for i in COUNT:
		var e=order[i]
		if e.id==0 and e.place>i+1 and elapsed>.25:player_passes+=1
		e.place=i+1
		if i==0:e.lag=0.
		elif e.finished>0.:e.lag=e.finished-order[0].finished
		else:
			var leader=order[0]
			var zone=clampi(floori(e.progress*.1),0,leader.times.size()-1)
			if zone>0 and zone<e.times.size():e.lag=maxf(.0,e.times[zone]-leader.times[zone])
			else:e.lag=maxf(.0,(leader.progress-e.progress)/maxf(10.,leader.speed))

func may_rejoin(id:int) -> bool:
	for i in COUNT:
		if id!=i and cars[id].pos.distance_squared_to(cars[i].pos)<6.12**2:return false
	return true

func commands(pedal:float,brake:float,steer:float,hand:float,cpu:bool):
	for e in entries:
		var i=e.id
		var s=cars[i]
		var v=Vector4(pedal,brake,steer,hand)
		if i!=0 or cpu:
			var drive=e.pilot.controls(s,cars,skip,elapsed)
			v=Vector4(drive.x,drive.y,drive.z,.0)
		if e.return_delay>0.:
			e.return_delay=maxf(.0,e.return_delay-DT)
			v=Vector4.ZERO
		if e.cut>0.:
			e.cut=maxf(.0,e.cut-DT)
			v.x=.0
			v.y=maxf(v.y,smoothstep(8.,24.,s.u)*.436)
		if e.finished>0.:
			v.x=minf(v.x,.49)
			v.y=maxf(v.y,smoothstep(21.,30.,s.u))
		moves[i]=v
		if ticks%5==0:
			var tow=.0
			if skip[i]<=0.:
				for j in COUNT:
					if j!=i and skip[j]<=.0:tow=maxf(tow,Contact.tow(s,cars[j]))
			e.in_wake=tow
		s.draft=lerpf(s.draft,e.in_wake,.05)
		e.assist_time+=s.draft*DT

func contacts():
	for j in COUNT:
		if skip[j]>0.:
			skip[j]=maxf(.0,skip[j]-DT)
			if skip[j]<=.0 and not may_rejoin(j):skip[j]=.164
			continue
		for i in j:
			if skip[i]>0.:continue
			var impulse=Contact.solve(cars[j],cars[i])
			if impulse>.45:
				impacts+=1
				for k in [i,j]:
					entries[k].contacts+=1
					entries[k].peak_hit=maxf(entries[k].peak_hit,impulse)
			if impulse>4.5 and i==0:announce("CONTACT   /   # %02d"%NUMBERS[j],1.1)

func score(e,s):
	var i=e.id
	var previous:float=e.progress
	e.progress+=s.delta_s
	e.speed=s.u
	if e.finished>0.:return
	e.top=maxf(e.top,s.speed_kph)
	if e.progress>=e.times.size()*10.:
		var when=elapsed-DT*clampf((e.progress-e.times.size()*10.)/maxf(.0001,s.delta_s),.0,1.)
		e.times.append(when)
	if absf(s.road.y)>track.HALF_WIDTH+1.74:
		e.off_time+=DT
		if e.off_time>.547 and e.cut<=.0:
			e.cut=2.14
			e.penalties+=1
			e.off_time=0.
			if i==0:announce("TRACK LIMITS   /   POWER CUT",2.1)
	else:e.off_time=maxf(0.,e.off_time-2.*DT)
	if i>0:
		var obstructed=s.u<1.17 or absf(angle_difference(s.road.z,s.heading))>1.055
		e.stopped=e.stopped+DT if obstructed else .0
		if e.stopped>3.6:
			recover(i)
			return
	var checkpoint=(e.laps.size()+(e.sector+1)/3.)*track.length
	if e.progress<checkpoint or previous>=checkpoint or s.delta_s<=0.:return
	var beam=elapsed-DT*clampf((e.progress-checkpoint)/s.delta_s,.0,1.)
	e.sector+=1
	e.splits.append(beam-e.stamp)
	if e.sector<3:return
	var time=beam-e.stamp
	e.laps.append(time)
	e.sector=0
	e.stamp=beam
	e.splits=[]
	e.best=minf(e.best,time) if e.best>0. else time
	if e.laps.size()>=count_laps:
		e.finished=beam
	elif i==0:
		var label="FINAL LAP" if e.laps.size()+1==count_laps else "LAP  %02d"%(e.laps.size()+1)
		announce(label+"    /    "+Timing.clock(time),2.57)

func sync_time():
	var e=entries[0]
	var s=cars[0]
	timing.lap=mini(count_laps,1+e.laps.size())
	timing.completed=e.laps.size()
	timing.splits=e.splits
	timing.time=maxf(.0,elapsed-e.stamp)
	timing.last=e.laps.back() if e.laps else .0
	timing.top=e.top
	timing.distance=e.progress-e.laps.size()*track.length
	var speed=s.speed_kph
	if timing.mph60==0. and speed>=Trial.MPH60:timing.mph60=Trial.crossing(elapsed,timing.previous_speed,speed,Trial.MPH60)
	if timing.kph100==0. and speed>=100.:timing.kph100=Trial.crossing(elapsed,timing.previous_speed,speed,100.)
	if not timing.sprint and e.progress-e.grid>=200.:timing.sprint=Trial.crossing(elapsed,e.progress-e.grid-s.delta_s,e.progress-e.grid,200.)
	timing.previous_speed=speed
	wake=s.draft

func step(pedal:float,brake:float,steer:float,hand:float=.0,cpu:bool=false):
	if phase==FLAG:return
	if phase!=LIVE:
		lights(1. if cpu else pedal,brake)
		return
	advance(pedal,brake,steer,hand,cpu)
	if entries[0].finished>0.:
		if ticks%recording_step:snapshot()
		phase=FLAG
		flag_time=elapsed

func advance(pedal:float,brake:float,steer:float,hand:float,cpu:bool):
	ticks+=1
	elapsed=ticks*DT
	event_time=maxf(0.,event_time-DT)
	commands(pedal,brake,steer,hand,cpu)
	for i in COUNT:
		var v=moves[i]
		cars[i].tick(v.x,v.y,v.z,v.w,i==0 and not cpu)
	contacts()
	for e in entries:score(e,cars[e.id])
	if ticks%4==0 or (phase==LIVE and entries[0].finished>0.):update_positions()
	if phase==LIVE:sync_time()
	if ticks%recording_step==0:snapshot()

# Keep simulating the trailing cars while the finish shot plays. Nobody receives
# an extrapolated time. Cars still on course at the flag limit are ranked by
# distance. The real finishing times are included in the replay.
func settle(budget_usec:int=0):
	if classified or phase!=FLAG:return
	var before=Time.get_ticks_usec()
	while not classified:
		advance(.0,.0,.0,.0,true)
		if elapsed-flag_time>=.72 and (order[-1].finished>.0 or elapsed-flag_time>=38.):
			update_positions()
			if ticks%recording_step:snapshot()
			classified=true
		if budget_usec>0 and Time.get_ticks_usec()-before>=budget_usec:break

func can_watch() -> bool:
	return phase==FLAG and entries[0].history.frames.size()>=2
