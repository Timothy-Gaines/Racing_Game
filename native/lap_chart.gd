extends Control
## Four synchronized plots with one cursor. A click pins the sample so
## moving to the replay button leaves the selected braking zone in view.
const Timing=preload("res://timing.gd")
const FACE=preload("res://assets/barlow.woff")
const DATA=preload("res://assets/digits.woff")
const BOLD=preload("res://assets/race.woff")
const HOT=Color("#ff7644")
const SKY=Color("#82d5ff")
const PAPER=Color("#f4f7fc")
const SILVER=Color("#afbdcf")
const GRID=Color("#ffffff1e")
const GREEN=Color("#78ebac")
const L=49.
const R=750.
const SIDE=786.
const EDGE=1060.
const N=960
var series
var paths:=[]
var cap:=.0
var pin:=false
var pressed:=false
var area=Rect2(L-5.,26.,R-L+10.,402.)

func _ready():
	custom_minimum_size=Vector2(1066.,457.)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_CROSS
	rebuild()

func rebuild():
	var s=series
	cap=ceilf(float(s.units(s.max_speed)+1)/20.)*20.
	if s.imperial:cap/=.6213712
	paths.clear()
	for curve in [s.a,s.b]:
		if curve.is_empty():continue
		var lines=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
		for i in N+1:
			var x=axis(i)
			lines[0].append(Vector2(x,162.-curve.speed[i]*130./cap))
			lines[1].append(Vector2(x,240.-curve.gas[i]*46.))
			lines[2].append(Vector2(x,318.-curve.brake[i]*46.))
			lines[3].append(Vector2(x,390.-s.delta(i)*36./s.max_diff))
		paths.append(lines)
	queue_redraw()

func axis(n:int):
	return lerpf(L,R,float(n)/N)

func _gui_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		pressed=e.pressed and area.has_point(e.position)
		if pressed:pin=not pin
	elif not e is InputEventMouseMotion or (pin and not pressed):return
	if area.has_point(e.position):
		series.focus=clampi(roundi((e.position.x-L)*N/(R-L)),0,N)
		queue_redraw()

func label(x,y,s,px=15,tint=PAPER,face=FACE,align=.0):
	var w=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(face,Vector2(round(x-w*align),y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func rule(x,y,u,v,tint=GRID):
	draw_line(Vector2(x,y),Vector2(u,v),tint,1.)

func dot(p,hue):
	draw_circle(p,5.,Color("#111823"),true,-1.,true)
	draw_circle(p,3.35,hue,true,-1.,true)

func plots():
	var s=series
	var idx=s.focus
	var turn=s.nearest()
	var band=s.limits[turn]
	draw_rect(Rect2(axis(band.x),29,axis(band.y)-axis(band.x),397),Color("#ffbe9214"))
	for n in 13:
		var x=axis(n*80)
		rule(x,29,x,426,Color("#ffffff38") if n%4==0 else Color("#ffffff0e"))
		if n%3==0:label(x,450,s.distance(n*80),13,SILVER,DATA,.5)
	for bounds in [[32,162],[194,240],[272,318],[354,426]]:
		for y in bounds:rule(L,y,R,y)
	for j in 3:
		var y=162.-(j+1)*32.5
		rule(L,y,R,y)
	for j in 3:label(L-8,167-65*j,str(s.units(cap*j*.5)),13,SILVER,DATA,1.)
	for y in [194,272]:
		label(L-8,y+5,"100",13,SILVER,DATA,1.)
		label(L-8,y+51,"0",13,SILVER,DATA,1.)
	label(0,17,"SPEED    /    "+("MPH" if s.imperial else "KM/H"),15)
	label(0,184,"THROTTLE    /    %",15)
	label(0,262,"BRAKE    /    %",15)
	label(0,342,"TIME GAP    /    SEC",15)
	for j in range(paths.size()-1,-1,-1):
		var curve=s.a if not j else s.b
		var color=HOT if not j else SKY
		var x=R-107*j
		var g=curve.gear[idx]
		label(x,17,"%d    G%s"%[s.units(curve.speed[idx]),str(g) if g else "R"],16,color,DATA,1.)
		label(x,184,str(roundi(curve.gas[idx]*100.)),15,color,DATA,1.)
		label(x,262,str(roundi(curve.brake[idx]*100.)),15,color,DATA,1.)
		for k in 3:
			draw_polyline(paths[j][k],color,1.92 if j==0 else 1.67,true)
			dot(paths[j][k][idx],color)
	if s.b:
		var diff=s.delta(idx)
		label(R,342,Timing.signed(diff),16,GREEN if diff<=.0 else HOT,DATA,1.)
		var dp=1 if s.max_diff<10. else 0
		label(L-6,359,String.num(s.max_diff,dp),13,SILVER,DATA,1.)
		label(L-6,395,"0",13,SILVER,DATA,1.)
		label(L-6,431,String.num(-s.max_diff,dp),13,SILVER,DATA,1.)
		rule(L,390,R,390,Color("#ffffff78"))
		draw_polyline(paths[0][3],PAPER,1.84,true)
		dot(paths[0][3][idx],GREEN if diff<=.0 else HOT)
	else:label((L+R)*.5,395,"Complete a second clean lap to see your time gap.",17,SILVER,FACE,.5)
	rule(axis(idx),27,axis(idx),426,Color("#ffbe92" if pin else "#ffffffab"))
	label(378,17,("PINNED    " if pin else "")+s.distance(idx),15,SILVER,DATA,.5)

func details():
	var s=series
	var i=s.nearest()
	var center=Vector2((SIDE+EDGE)*.5,115.)
	var bounds=s.limits[i]
	var bend=s.map.slice(floori(bounds.x*(s.map.size()-1.)/N),ceili(bounds.y*(s.map.size()-1.)/N)+1)
	rule(SIDE-18.,0.,SIDE-18.,453.)
	label(SIDE,18,"T%02d    /    %s"%[i+1,s.track.BENDS[i][3]],21,PAPER,BOLD)
	draw_polyline(shift_points(s.map,center),Color("#697789"),2.76,true)
	if bend.size()>1:draw_polyline(shift_points(bend,center),HOT,3.67,true)
	var idx=clampi(roundi(s.focus*(s.map.size()-1.)/N),0,s.map.size()-1)
	dot(center+s.map[0],PAPER)
	dot(center+s.map[idx],HOT)
	label(SIDE,209,"APEX    /    "+s.distance(s.apex(i)),15,SILVER)
	label(EDGE,209,"KM/H" if not s.imperial else "MPH",14,SILVER,FACE,1.)
	var apex=s.apex(i)
	label(SIDE,243,str(s.units(s.a.speed[apex])),28,HOT,DATA)
	if s.b:
		label(SIDE+89.,243,str(s.units(s.b.speed[apex])),28,SKY,DATA)
		var cost=s.cost(i)
		label(EDGE,241,Timing.signed(cost)+" s",17,GREEN if cost<=.0 else HOT,DATA,1.)
	label(SIDE,268,s.braking(i),15,SILVER)
	rule(SIDE,282,EDGE,282)
	label(SIDE,303,"SECTOR",14,SILVER)
	label(SIDE+118.,303,"K34" if series.showcase else "YOU",14,HOT,FACE,1.)
	if s.b:
		label(SIDE+198.,303,"REF",14,SKY,FACE,1.)
		label(EDGE,303,"GAP",14,SILVER,FACE,1.)
	for j in 3:
		var x=j*320
		var stop=x+320
		var t=s.a.time[stop]-(s.a.time[x] if j else .0)
		var y=329+j*27
		label(SIDE,y,"S%d"%(j+1),16,PAPER if mini(2,floori(s.focus/320.))==j else SILVER,BOLD)
		label(SIDE+118.,y,"%.3f"%t,15,HOT,DATA,1.)
		if s.b:
			var other=s.b.time[stop]-(s.b.time[x] if j else .0)
			label(SIDE+198.,y,"%.3f"%other,15,SKY,DATA,1.)
			label(EDGE,y,Timing.signed(t-other),14,GREEN if t<=other else HOT,DATA,1.)
	rule(SIDE,396.,EDGE,396.)
	label(SIDE,419,"ELAPSED",14,SILVER)
	label(EDGE,419,Timing.clock(s.a.time[s.focus]),16,HOT,DATA,1.)
	if s.b:label(EDGE,445,Timing.clock(s.b.time[s.focus]),16,SKY,DATA,1.)

func shift_points(source,offset):
	return Transform2D(.0,offset)*source

func _draw():
	if not series or not series.a:return
	plots()
	details()
