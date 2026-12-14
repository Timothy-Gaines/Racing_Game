extends Control
## Calculated setup preview. All curves read the same draft as the garage.
const Setup=preload("res://setup.gd")
const Physics=preload("res://simulation.gd")
const Face=preload("res://assets/barlow.woff")
const Digits=preload("res://assets/digits.woff")
const Title=preload("res://assets/race.woff")
const WHITE=Color("#f6f7fb")
const DIM=Color("#bbc6ce")
const FIRE=Color("#ff6933")
const BLUE=Color("#88daf8")
const GRID=Color("#ffffff25")
var menu

func _ready():
	position=Vector2(42,40)
	size=Vector2(386,219)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func text(x,y,s,px=15,color=WHITE,font=Face,right=false):
	if right:x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	var t=menu.draft
	var style=menu.style(Color("#090f19e8"),10,GRID)
	draw_style_box(style,Rect2(Vector2.ZERO,size))
	draw_rect(Rect2(0,17,4,23),FIRE)
	if menu.rev_rpm>0:
		text(363,36,"%d RPM"%roundi(menu.rev_rpm),16,FIRE if menu.rev_cut or menu.rev_rpm>Setup.ENGINE_LIMIT[t.model]*.912 else WHITE,Digits,true)
		draw_rect(Rect2(23,45,340,3),GRID)
		draw_rect(Rect2(23,45,340*minf(1.,menu.rev_rpm/Setup.ENGINE_LIMIT[t.model]),3),FIRE if menu.rev_rpm>Setup.ENGINE_LIMIT[t.model]*.88 else BLUE)
	else:text(363,36,"WET TRACK" if menu.profile.wet else "DRY TRACK",14,BLUE if menu.profile.wet else DIM,Face,true)
	draw_line(Vector2(22,174),Vector2(363,174),GRID,1.)
	if menu.saved_panel:
		text(22,36,"CURRENT SETUP",22,WHITE,Title)
		var vals=["%d HP"%Setup.power(t),"%d mm"%t.ram if t.model else "%.2f bar"%t.boost,"%d N/mm"%t.spring,["Street","Sport","Slick","Rain"][t.compound]]
		for i in 4:
			text(22,73+i*27,["Power","Inlet length" if t.model else "Peak boost","Springs","Tires"][i],17,DIM)
			text(363,73+i*27,vals[i],17,WHITE,Digits,true)
		text(22,201,"Changing slots leaves the current run paused.",15,DIM)
		return
	match menu.tab:
		"Suspension":suspension(t)
		"Alignment":alignment(t)
		"Powertrain":dyno(t)
		"Gearing":gears(t)
		"Aero":airflow(t)
		_:tires(t)

func airflow(t):
	text(22,36,"AERO BALANCE",22,WHITE,Title)
	var data=Setup.aero(t)
	var v=200./3.6
	var front=data.y/(data.y+data.z)
	var weight=(data.y+data.z)*v*v
	text(22,73,"Front  %.1f%%"%(front*100.),16,BLUE,Face)
	text(363,73,"%.1f%%  Rear"%((1.-front)*100.),16,FIRE,Face,true)
	draw_rect(Rect2(22,87,340,12),FIRE)
	draw_rect(Rect2(22,87,340*front,12),BLUE)
	draw_rect(Rect2(22+340*front-2,84,4,18),WHITE)
	text(22,127,"Downforce",17,DIM)
	text(363,127,"%d N"%roundi(weight),18,WHITE,Digits,true)
	text(22,155,"Aerodynamic drag",17,DIM)
	text(363,155,"%d N"%roundi(data.x*v*v),18,WHITE,Digits,true)
	text(22,201,"At 124 mph in clean air" if menu.profile.units else "At 200 km/h in clean air",16,DIM)

func grid():
	for k in 5:
		draw_line(Vector2(24,69+19*k),Vector2(361,69+19*k),GRID)
		draw_line(Vector2(24+84.25*k,69),Vector2(24+84.25*k,145),GRID)

func suspension(t):
	text(22,36,"DAMPER RESPONSE",22,WHITE,Title)
	grid()
	var mass=Setup.WEIGHT[t.model]*Setup.AXLE_R[t.model]/(2.*(Setup.AXLE_F[t.model]+Setup.AXLE_R[t.model]))
	var curves=[Setup.preset(t.model),t]
	var freq=0.
	var ratio=0.
	for j in 2:
		var a=curves[j]
		var k=a.spring*1000.
		var c=a.damping*1000.
		freq=sqrt(k/mass)/TAU
		ratio=c/(2.*sqrt(k*mass))
		var z=.04
		var speed=0.
		var points=PackedVector2Array()
		# Free decay of one front corner released from 40 mm compression.
		for i in 181:
			points.append(Vector2(24.+337.*i/180.,112.-z*1050.))
			var damper=c*(a.rebound*.01 if speed<0. else .88)
			speed-=(k*z+damper*speed)/mass/180.
			z+=speed/180.
		draw_polyline(points,DIM if j==0 else FIRE,1.7 if j==0 else 2.7,true)
	text(25,62,"40 mm",13,DIM)
	text(361,62,"Factory",13,DIM,Face,true)
	text(24,164,"Front corner",13,FIRE)
	text(361,164,"1.0 s",13,DIM,Digits,true)
	text(22,201,"%.2f Hz    /    %.0f%% nominal damping"%[freq,ratio*100.],16,WHITE,Digits)

func alignment(t):
	text(22,36,"WHEEL ALIGNMENT",22,WHITE,Title)
	for k in 2:
		var x=99.+k*187.
		var camber=t.camber_f if k==0 else t.camber_r
		var toe=t.toe_f if k==0 else t.toe_r
		var color=FIRE if not k else BLUE
		text(x-18,65,"FRONT" if not k else "REAR",13,color)
		draw_line(Vector2(x-53,106),Vector2(x+53,106),DIM,4.)
		for s in [-1.,1.]:
			var p=Vector2(x+s*46,106)
			draw_set_transform(p,s*deg_to_rad(camber)*4.)
			draw_rect(Rect2(-8,-25,16,50),color)
			draw_line(Vector2(0,-22),Vector2(0,22),Color("#090f19"),2.)
			draw_set_transform(Vector2.ZERO)
			draw_line(p+Vector2(0,-29),p+Vector2(0,29),Color("#ffffffbf"),1.)
		text(x-64,159,"%+.1f°   /   %+.2f°"%[camber,toe],15,WHITE,Digits)
	text(22,201,"Camber shown at 4× scale   /   Toe per side",15,DIM)

func dyno(t):
	text(22,36,"ENGINE CURVES",22,WHITE,Title)
	grid()
	var hp=PackedVector2Array()
	var nm=PackedVector2Array()
	var max_nm=0.
	var max_hp=0.
	for k in 151:
		var rpm=lerpf(920.,Setup.ENGINE_LIMIT[t.model],k/150.)
		var torque=Setup.torque(rpm,t.boost*smoothstep(1520.,4170.,rpm),t)
		var power=torque*rpm/7120.91
		hp.append(Vector2(24.+337.*k/150.,power))
		nm.append(Vector2(24.+337.*k/150.,torque))
		max_nm=maxf(max_nm,torque)
		max_hp=maxf(max_hp,power)
	for line in [hp,nm]:
		for k in line.size():line[k].y=145.-line[k].y*73./maxf(max_nm,max_hp)
	draw_polyline(nm,BLUE,2.4,true)
	draw_polyline(hp,FIRE,2.5,true)
	text(25,62,"%d HP"%Setup.power(t),14,FIRE,Digits)
	text(361,62,"%d N·m"%max_nm,14,BLUE,Digits,true)
	text(24,164,"920",13,DIM,Digits)
	text(361,164,"%d RPM"%Setup.ENGINE_LIMIT[t.model],13,DIM,Digits,true)
	if menu.rev_rpm>0.:
		var ratio=clampf(inverse_lerp(920.,Setup.ENGINE_LIMIT[t.model],menu.rev_rpm),0.,1.)
		var x=24.+337.*ratio
		draw_line(Vector2(x,68.),Vector2(x,146.),WHITE,1.5,true)
		for line in [hp,nm]:
			var knot=line[roundi(ratio*150.)]
			draw_circle(knot,5.,Color("#11161f"),true,-1.,true)
			draw_circle(knot,3.,WHITE,true,-1.,true)
		text(22,201,"NEUTRAL    /    V10" if t.model else "NEUTRAL    /    %.2f bar"%menu.rev_boost,15,WHITE,Digits)
		text(362,201,("MUTED   ·   M" if menu.profile.muted else ("LIMITER" if menu.rev_cut else "FULL LOAD CURVES")),14,FIRE if menu.rev_cut else DIM,Face,true)
	else:text(22,201,"Peak curves    /    Hold W or RT to rev in neutral",15,DIM)

func gears(t):
	text(22,36,"GEAR SPACING",22,WHITE,Title)
	grid()
	var last=Vector2(24,145)
	for k in range(1,7):
		var ratio=t["gear%d"%k]
		var top=Vector2(24.+337.*t.gear6/ratio,69)
		var start=Vector2(last.x,145.-76.*(last.x-24.)/(top.x-24.))
		if k>1:draw_line(last,start,GRID,2,true)
		draw_line(start,top,FIRE,2.75,true)
		draw_circle(top,3.,WHITE)
		text(top.x-4,61,str(k),14,WHITE,Digits)
		last=top
	text(25,164,"0",13,DIM,Digits)
	var v=menu.profile.displayed_speed(Setup.ENGINE_LIMIT[t.model]*TAU*.333*.06/(t.final_drive*t.gear6))
	text(361,164,"%d %s"%[v,menu.profile.unit_name()],13,DIM,Digits,true)
	text(22,201,"Redline speeds assume zero tire slip.",15,DIM)

func tires(t):
	text(22,36,"TIRES & BRAKES",22,WHITE,Title)
	text(22,72,"Operating target",16,DIM)
	text(363,72,"%d °C"%Physics.TEMP_OPT[t.compound],17,WHITE,Digits,true)
	text(22,101,"Tire pressure",16,DIM)
	text(363,101,"%d   /   %d psi"%[t.pressure_f,t.pressure_r],17,WHITE,Digits,true)
	draw_rect(Rect2(22,121,341*t.bias*.01,8),FIRE)
	draw_rect(Rect2(22+341*t.bias*.01,121,341*(100-t.bias)*.01,8),BLUE)
	text(22,156,"FRONT    %d %%"%t.bias,14,FIRE,Digits)
	text(363,156,"REAR    %d %%"%(100-t.bias),14,BLUE,Digits,true)
	if menu.profile.wet:
		text(22,201,"Slicks have low wet grip. Try rain tires." if t.compound==2 else "Rain tires shed water at higher speeds.",15,DIM)
	else:text(22,201,["Street pads bite cold and fade sooner.","Sport pads resist fade up to 467 °C.","Race pads need heat for full bite."][t.pad],15,DIM)
