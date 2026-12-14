extends Control
## Emissive surfaces on the dashboard. Only rendered while the driver is inside.
const FontRace=preload("res://assets/race.woff")
const FontNum=preload("res://assets/digits.woff")
const DIM=Color("#9faab0")
const WHITE=Color("#f5fafd")
const ACCENT=Color("#ff4b21")
const WARM=Color("#ffbea3")
var aux:=false
var sim
var profile
var track_time:=-1.
var running_lap:=1
var crossed:=false

func label(p:Vector2,s:String,px:int,color=WHITE,face=FontNum):
	var w=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(face,Vector2(p.x-w*.5,p.y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func dial(c:Vector2,r:float,value:float,steps:int,mult:int,caption:String,red_from:float=1.2):
	draw_circle(c,r+7,Color("#575960"))
	draw_circle(c,r+3,Color("#06090d"))
	draw_circle(c,r-11,Color("#0e1116"))
	var start=PI*.73
	var sweep=PI*1.54
	draw_arc(c,r-15,start,start+sweep,104,DIM,2.5,true)
	if red_from<1.:
		draw_arc(c,r-21,start+sweep*red_from,start+sweep,22,ACCENT,17,true)
	for i in range(steps*5+1):
		var fraction=float(i)/(steps*5)
		var ray=Vector2.from_angle(start+sweep*fraction)
		var color=ACCENT if fraction>=red_from else WHITE
		var key=i%5==0
		draw_line(c+ray*(r-16),c+ray*(r-(41 if key else 28)),color,6 if key else 3,true)
		if key:label(c+ray*(r-66)+Vector2(0,12),str(floori(float(i)/5)*mult),33,color,FontRace)
	label(c+Vector2(0,70),caption,23,DIM)
	var ray=Vector2.from_angle(start+sweep*clampf(value,0.,1.))
	var perp=ray.orthogonal()
	draw_colored_polygon(PackedVector2Array([c+ray*(r-13),c+perp*7,c-ray*39+perp*5,c-ray*39-perp*5,c-perp*7]),ACCENT)
	draw_circle(c,21,Color("#313336"))
	draw_circle(c,15,Color("#15171b"))

# The auxiliary display stays legible when a paddle or a gloved hand
# crosses the main instrument binnacle.
func timing_screen():
	var accent=Color("#ffb242") if sim.model==1 else ACCENT
	var ink=Color("#58eac7") if crossed else WHITE
	var stamp=preload("res://timing.gd").clock(track_time)
	if stamp.begins_with("0"):stamp=stamp.substr(1)
	label(Vector2(97.,102.),str(profile.displayed_speed(sim.speed_kph)),86,WHITE,FontRace)
	label(Vector2(97.,145.),profile.unit_name(),31,accent)
	draw_line(Vector2(187,24),Vector2(187,149),Color("#40454b"),4.)
	label(Vector2(345,56),"FINISH" if crossed else "LAP   %02d"%running_lap,34,ink if crossed else accent,FontRace)
	label(Vector2(345,126),stamp,51,ink)
	draw_line(Vector2(21,169),Vector2(491,169),Color("#31373b"),10.)
	draw_line(Vector2(256,169),Vector2(256.+235.*clampf(sim.ay/15.,-1.,1.),169),accent,10.)
	draw_line(Vector2(256,156),Vector2(256,182),WHITE,4.)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#06080b"))
	if not sim:return
	if aux and track_time>=.0:
		timing_screen()
		return
	if sim.model==1:
		solis()
		return
	if aux:
		label(Vector2(112,49),"TURBO",28,DIM)
		label(Vector2(369,49),"%.2f BAR"%sim.boost,37,WARM)
		for i in 29:
			var x=29.+i*15.8
			draw_rect(Rect2(x,72,12,31),ACCENT if sim.boost>i*.062 else Color("#363c40"))
		label(Vector2(139,155),"%d RPM"%roundi(sim.rpm),31,WHITE)
		label(Vector2(385,155),"%+.2f G"%(sim.ay/9.81),31,WHITE)
		return
	var speed=profile.displayed_speed(sim.speed_kph)
	dial(Vector2(327,237),215,sim.rpm/9000.,9,1,"x1000 rpm",.85)
	dial(Vector2(878,237),215,speed/(200. if profile.units else 300.),10,20 if profile.units else 30,profile.unit_name())
	label(Vector2(600,114),"K 3 4",30,WARM,FontRace)
	draw_rect(Rect2(557,162,86,97),Color("#c72515") if sim.rpm>7640 else Color("#322622"))
	label(Vector2(600,240),str(sim.gear) if sim.gear else "R",79,WHITE,FontRace)
	label(Vector2(603,322),str(speed),46,WARM)
	label(Vector2(603,359),profile.unit_name(),19,DIM)
	for i in 8:draw_circle(Vector2(544+i*16,141),5,ACCENT if sim.rpm>5050.+400.*i else Color("#362622"))
	for i in 4:
		draw_rect(Rect2(23,123+i*48,54,24),Color("#28292b"))
		draw_rect(Rect2(23,123+i*48,54.*clampf(sim.temperatures[i]/125.,0.,1.),24),WARM)
	label(Vector2(54,344),"TIRE",18,DIM)
	label(Vector2(1153,188),"ABS",24,WARM if sim.abs_active else Color("#343537"))
	label(Vector2(1153,232),"TCS",24,WARM if sim.tc_active else Color("#343537"))
	label(Vector2(1153,276),"ESC",24,WARM if sim.esc_active else Color("#343537"))

func solis():
	# High contrast is intentional. At the driver's eye this display is
	# only a few hundred pixels across. Put gear and speed in the wheel gap.
	var fire=Color("#ff8a25")
	var iron=Color("#313d47")
	var hot=Color("#ff391a")
	var cool=Color("#41dac8")
	if aux:
		label(Vector2(93,52),"INTAKE",25,DIM)
		label(Vector2(359,54),"%d MM"%sim.t.ram,37,fire)
		label(Vector2(104,142),"LATERAL",25,DIM)
		label(Vector2(356,146),"%+.2f G"%(sim.ay/9.81),39,WHITE)
		draw_line(Vector2(26,88),Vector2(489,88),iron,7.)
		draw_line(Vector2(256,88),Vector2(256.+218.*clampf(sim.ay/15.,-1.,1.),88),fire,7.)
		draw_line(Vector2(256,77),Vector2(256,99),WHITE,3.)
		return
	var speed=profile.displayed_speed(sim.speed_kph)
	var center=Vector2(600,276)
	var start=PI*.834
	var sweep=PI*1.332
	draw_arc(center,187.,start,start+sweep,96,iron,4.,true)
	for j in 51:
		var v=j/50.
		var ray=Vector2.from_angle(start+sweep*v)
		var tint=hot if j>=43 else fire if j>=34 else WHITE
		var illuminated=sim.rpm>=(j-.2)*200.
		draw_line(center+ray*155.,center+ray*179.,tint if illuminated else iron,12.,true)
		if j%5==0:label(center+ray*131.+Vector2(0.,10.),str(roundi(j/5.)),27,tint,FontRace)
	if sim.rpm>=8510.:
		draw_circle(center,101.,hot if sim.rpm>8900 else fire)
	else:draw_circle(center,101.,Color("#141c24"))
	label(Vector2(600,292),str(sim.gear) if sim.gear else "R",124,WHITE,FontRace)
	label(Vector2(601,346),"%d"%roundi(sim.rpm),41,WHITE)
	label(Vector2(308,169),"SOLIS",31,fire,FontRace)
	label(Vector2(294,260),"%d"%speed,98,WHITE)
	label(Vector2(294,301),profile.unit_name(),32,DIM)
	label(Vector2(923,159),"T I R E",25,DIM,FontRace)
	for i in 4:
		var a=Vector2(874+98*(i%2),202+64*floori(i/2.))
		var t=sim.temperatures[i]
		draw_rect(Rect2(a-Vector2(41,33),Vector2(82,55)),Color("#141c24"))
		label(a+Vector2(.0,7.),"%d"%roundi(t),35,cool if t<66. else WARM if t<109. else hot)
	var signals=[sim.abs_active,sim.tc_active,sim.esc_active]
	for j in 3:
		label(Vector2(842+80*j,322),["ABS","TC","ESC"][j],27,fire if signals[j] else DIM)
	for j in 14:
		var lit=sim.rpm>5850.+231.*j
		var color=cool if j<6 else fire if j<11 else hot
		draw_rect(Rect2(359.+34.75*j,441.,28.,12.),color if lit else iron)
