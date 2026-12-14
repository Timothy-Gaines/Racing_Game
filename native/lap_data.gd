extends RefCounted
## Distance, not sample number, is the common axis. The first arrival at a
## station wins even if a car spins and passes it again later in the lap.
const Heat=preload("res://heat.gd")
const Timing=preload("res://timing.gd")
const N=960
var track
var us:=[]
var them:=[]
var a:={}
var b:={}
var focus:=0
var race:=false
var showcase:=false
var imperial:=false
var max_speed:=.0
var max_diff:=.0
var worst:=0
var limits:=[]
var map:=PackedVector2Array()

static func sample(frames:Array,length:float,span:float,lap:int=0,start:float=.0):
	if frames.size()<2 or length<1. or span<=.0 or frames[0].size()<17:return {}
	var time=PackedFloat32Array()
	var speed=PackedFloat32Array()
	var gas=PackedFloat32Array()
	var brake=PackedFloat32Array()
	var gear=PackedInt32Array()
	var first=Timing.lower_frame(frames,0,start)
	var k=first
	var end=frames.size()-1
	# Match the recording's float32 precision at stations. A 0.03 mm
	# discrepancy near an apex must not skip to the next crossing.
	var station=PackedFloat32Array([.0])
	for n in N+1:
		station[0]=(lap+float(n)/N)*length
		var distance=station[0]
		while k<end-1 and frames[k+1][1]<distance:k+=1
		var p=frames[k]
		var q=frames[k+1]
		var ratio=clampf((distance-p[1])/maxf(.000001,q[1]-p[1]),.0,1.)
		var t=clampf(lerpf(p[0],q[0],ratio)-start,.0,span)
		# Use the original timing beam at the line, not a rounded recording tick.
		time.append(span if n==N else t)
		speed.append(Vector2(lerpf(p[10],q[10],ratio),lerpf(p[11],q[11],ratio)).length()*3.6)
		gas.append(lerpf(p[15],q[15],ratio))
		brake.append(lerpf(p[16],q[16],ratio))
		gear.append(roundi(p[13] if ratio<.5 else q[13]))
	return {"time":time,"speed":speed,"gas":gas,"brake":brake,"gear":gear,"span":span,"lap":lap,"start":start,"driver":0}

static func recent(frames:Array,span:float):
	if frames.size()<2 or frames.back().size()<17:return {}
	return sample(frames,float(frames.back()[1]),span)

func _init(path,profile,field=null):
	track=path
	imperial=profile.units==1
	race=field!=null
	var matrix=path.plan_transform(Vector2(245,125))
	for i in range(0,path.count,3):map.append(matrix*path.samples[i])
	map.append(map[0])
	if race:
		showcase=field.showcase
		for entry in field.order:
			var first=.0
			for lap in entry.laps.size():
				var duration=entry.laps[lap]
				if entry.id==0 or duration==entry.best:
					var result=sample(entry.history.frames,path.length,duration,lap,first)
					if result:
						result.driver=entry.id
						result.name="%s    /    Lap %d"%[field.driver_name(entry.id),lap+1]
						if entry.id==0:us.append(result)
						else:them.append(result)
				first+=duration
		us.sort_custom(faster)
		them.sort_custom(faster)
	else:
		var best=recent(profile.best_trace,profile.best)
		if best:
			best.name="Personal best"
			for i in mini(6,profile.laps.size()):
				var lap=profile.laps[i]
				if not lap.get("curve",{}) or absf(lap.time-profile.best)<.00005:continue
				var trace=lap.curve.duplicate()
				trace.name="Latest lap" if i==0 else "%d lap%s ago"%[i,"" if i==1 else "s"]
				us.append(trace)
			if us:them.append(best)
			else:us.append(best)
	if not us:return
	a=us[0]
	if them:b=them[0]
	# Measure the change in gap around each bend. Split neighbouring
	# turns halfway between their apexes, leaving the grid approach out.
	for i in path.BENDS.size():
		var center=apex(i)
		var lo=(apex(i-1)+center)>>1 if i else maxi(0,center-roundi(148.*N/track.length))
		var hi=(center+apex(i+1))>>1 if i+1<path.BENDS.size() else mini(N,center+roundi(148.*N/track.length))
		limits.append(Vector2i(lo,hi))
	refresh()
	visit(worst)

func faster(x,y):
	return x.span<y.span

func refresh():
	max_speed=.0
	for speed in a.speed:max_speed=maxf(max_speed,speed)
	max_diff=.05
	worst=0
	if b:
		for speed in b.speed:max_speed=maxf(max_speed,speed)
		for n in N+1:max_diff=maxf(max_diff,absf(delta(n)))
		for i in limits.size():
			if cost(i)>cost(worst):worst=i

func cycle(rival:bool):
	if rival:b=them[(them.find(b)+1)%them.size()]
	else:a=us[(us.find(a)+1)%us.size()]
	refresh()

func delta(n:int):
	return a.time[n]-b.time[n] if b else .0

func cost(index:int):
	var pair=limits[index]
	return delta(pair.y)-delta(pair.x)

func apex(index:int):
	return roundi(track.BENDS[index][2]*float(N)/track.count)

func nearest():
	var k=0
	for i in limits.size():
		if absi(apex(i)-focus)<absi(apex(k)-focus):k=i
	return k

func visit(index:int):
	focus=apex(posmod(index,limits.size()))

func jump(step:int):
	var i=nearest()
	if (apex(i)-focus)*step>1:visit(i)
	else:visit(i+step)

func units(v:float):
	return roundi(v*.6213712 if imperial else v)

func offset(m:float):
	return "%d ft"%roundi(m*3.28084) if imperial else "%d m"%roundi(m)

func distance(n:int):
	return offset(track.length*n/N)

func brake_on(curve,index):
	var center=apex(index)
	var begin=maxi(0,center-roundi(236.*N/track.length))
	if index:begin=maxi(begin,apex(index-1))
	# Find the last distinct pedal application before the apex.
	for j in range(center,begin,-1):
		if curve.brake[j]>.12 and curve.brake[j-1]<=.12:return j
	return -1

func braking(index:int):
	var x=brake_on(a,index)
	if x<0:return "No brake point in this approach"
	var y=brake_on(b,index) if b else -1
	var step=track.length/N
	if y<0:return "Braked "+offset((apex(index)-x)*step)+" before the apex"
	if x==y:return "Braked at the same marker"
	return "Braked "+offset(absi(x-y)*step)+(" later" if x>y else " earlier")+" than the reference"

func selector(m,which):
	var line=b if which else a
	var row=m.add_row(m.list,11)
	var color=Color("#82d5ff") if which else Color("#ff7644")
	var tag=m.label(row,"REFERENCE" if which else ("K34 LAP" if showcase else "YOUR LAP"),15,color)
	tag.custom_minimum_size.x=115
	var name="Finish a second clean lap for comparison"
	if line:name=line.name+"     /     "+Timing.clock(line.span)
	var multiple=them.size()>1 if which else us.size()>1
	if multiple:
		var choice=m.button(row,name+"     ›",next_line.bind(m,which),false,true,36)
		choice.name="Reference" if which else "MyLap"
		choice.tooltip_text="Select another driver’s best lap" if which else "Select another lap"
		choice.add_theme_color_override("font_color",color)
	else:
		var only=m.label(row,name,17,color if line else m.DIM,m.Face,true)
		only.custom_minimum_size.y=36.
	var caption="Best lap per driver" if which else "Includes start grid" if race and a.lap==0 else ""
	if not race:caption="Saved best" if (which and b) or (not which and not b) else ("Session" if line else "")
	var meta=m.label(row,caption,15,m.DIM)
	meta.custom_minimum_size.x=182.
	meta.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func next_line(m,other:bool):
	cycle(other)
	m.build()
	var chosen=m.holder.find_child("Reference" if other else "MyLap",true,false)
	if chosen:m.focus_if_present.call_deferred(chosen)

func visit_turn(step:int,chart):
	if step==0:visit(worst)
	else:jump(step)
	chart.pin=true
	chart.queue_redraw()

func display(m):
	m.header(track.label+"   /   "+("WET" if m.profile.wet else "DRY")+"    /    "+("RACE" if race else "TIME TRIAL"),"LAP ANALYSIS")
	selector(m,false)
	selector(m,true)
	m.rule(m.list)
	var chart=preload("res://lap_chart.gd").new()
	chart.series=self
	m.list.add_child(chart)
	var tip=m.add_row(m.list,12)
	m.label(tip,"Move across the graph to read values. Click to pin or release.",15,m.DIM,m.Face,true)
	m.label(tip,"The shaded section shows time gained or lost through the turn." if b else "The map highlights the selected turn.",15,m.DIM)
	m.rule(m.list)
	var row=m.add_row(m.list,9)
	m.button(row,"Back",m.close_analysis)
	m.button(row,"‹   Previous turn",visit_turn.bind(-1,chart))
	m.preferred=m.button(row,"Next turn   ›",visit_turn.bind(1,chart))
	if b:m.button(row,"Biggest loss" if cost(worst)>.0 else "Closest split",visit_turn.bind(0,chart))
	if race:m.button(row,"Watch your lap",m.issue.bind("watch_marker"),true)
	if b or not race:m.button(row,"Watch rival" if race else "Watch best lap",m.issue.bind("watch_reference" if b else "watch_marker"),true)
