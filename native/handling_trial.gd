extends RefCounted
## Repeatable comparisons on a virtual level apron. Only the controls, starting
## speed, chosen gear and road profile are specified. Forces, chassis response,
## temperature, longitudinal coupling and the driver's assists remain live.
const Physics=preload("res://simulation.gd")
const DURATION=6.
const RATE=120
const SPEED=96.
const KERB_SPEED=62.
const KERB_HEIGHT=.048
const WINDOW=30

class Surface:
	const WALL=10000.
	const count=8000
	const length=40000.
	const STEP=5.
	var HALF_WIDTH:=1000.
	var coastal=false
	var desert=false
	var obstacle:=false

	func paved(_index):return true
	func kerb(_index,_offset):return obstacle
	func kerb_height(s,_offset):
		return KERB_HEIGHT*sin(PI*clampf((s-5012.)/1.54,0.,1.))**2
	func height_at(_p):return 0.
	func slope_at(_p):return Vector2.ZERO
	func project(p,_index):
		var s=fposmod(-p.y+5000.,length)
		return Vector4(floorf(s/STEP),p.x,0.,s)

static func launch(settings:Dictionary,wet:bool,kerb:bool):
	var site=Surface.new()
	var tune=settings.duplicate()
	tune.manual=1
	site.obstacle=kerb
	if kerb:site.HALF_WIDTH=7.25
	var car=Physics.new(site,tune,wet)
	car.pos.x=6.89 if kerb else .0
	car.road=site.project(car.pos,0)
	car.gear=2 if kerb else 3
	car.u=(KERB_SPEED if kerb else SPEED)/3.6
	car.wheel_speed.fill(car.u/car.RADIUS)
	car.rpm=car.driveline_rpm(car.gear)
	car.update_surface()
	return car

static func evaluate(settings:Dictionary,wet:bool):
	var car=launch(settings,wet,false)
	var recent=PackedFloat64Array()
	recent.resize(WINDOW)
	var traces=[PackedFloat32Array(),PackedFloat32Array()]
	var g_sum=.0
	var peak=.0
	var roll=.0
	var steer=.0
	var speed_at_peak=.0
	var demand=.097
	# Six seconds. Allow initial transients, then ramp to full right lock,
	# holding speed with the accelerator, never writing a target velocity.
	for i in int(DURATION*RATE):
		var input=clampf((i/float(RATE)-.52)/4.,0.,1.)
		var difference=SPEED/3.6-car.u
		demand=clampf(demand+difference*.37*Physics.DT,.0,.79)
		var throttle=clampf(demand+.344*difference,0.,1.)
		car.tick(throttle,0.,input,0.,true)
		g_sum-=recent[i%WINDOW]
		recent[i%WINDOW]=absf(car.ay)/Physics.G
		g_sum+=recent[i%WINDOW]
		var g=g_sum/WINDOW
		if g>peak:
			peak=g
			speed_at_peak=car.speed_kph
		if g>=.4 and steer==.0:
			roll=absf(rad_to_deg(car.roll))
			steer=absf(rad_to_deg(car.steer))
		if i%2==0:traces[0].append(g)
	# The second car crosses a single smooth right-side kerb. Its length
	# and height are fixed, independent of markings or the player's location.
	car=launch(settings,wet,true)
	var travel=.0
	var contact=.0
	var rebound=.0
	var last_unsettled=-1
	var hit=-1
	var max_force=.0
	for i in 432:
		car.tick(clampf(.109+.31*(KERB_SPEED/3.6-car.u),0.,1.),0.,0.)
		if hit<0 and car.road_y[1]>.003:hit=i
		if hit<0:continue
		var age=i-hit
		var spring=car.compression[1]
		travel=maxf(travel,spring)
		rebound=minf(rebound,spring)
		max_force=maxf(max_force,car.loads[1])
		if car.loads[1]<car.rest_loads[1]*.10:contact+=Physics.DT
		if absf(spring)>.003:last_unsettled=age
		if age<144:traces[1].append(spring*1000.)
	return {"grip":peak,"speed":speed_at_peak,"roll":roll,"steer":steer,
		"travel":travel,"extension":-rebound,"force":max_force,"light":contact,
		"settle":(last_unsettled+1)*Physics.DT,"series":traces}
