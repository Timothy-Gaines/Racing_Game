extends Camera3D
## Damped chase arm. Heading is tracked continuously across the -pi / pi seam.
const VIEWS=["Chase","Far chase","Hood","Cockpit"]
var cockpit:=false
var orbit:=0.
var elevation:=0.
var zoom:=1.
var follow:=0.
var showcase:=1.
var garage:=0.
var shake:=0.
var back:=false
var dragging:=false
var snap:=true
var angle:=0.
var clock:=0.
var pitch:=0.
var sway:=0.
var seat:Dictionary={"fov":65,"up":0,"forward":0,"pitch":-9,"apex":54,"motion":65,"instruments":0}
var apex:=.0
var neck:=.0
var ride:=.0
var glance:=Vector2.ZERO

func _ready():
	far=6180.
	near=.062
	current=true

func reset():
	orbit=0.
	elevation=0.
	zoom=1.
	showcase=1.
	garage=0.
	follow=0.
	dragging=false
	snap=true
	back=false
	shake=0.
	sway=0.
	apex=.0
	neck=.0
	ride=.0
	glance=Vector2.ZERO

func drag(d:Vector2):
	if cockpit:
		glance.x=clampf(glance.x+d.x*.0057,-1.496,1.496)
		glance.y=clampf(glance.y+d.y*.0041,-.35,.58)
		return
	orbit=wrapf(orbit+d.x*.006,-PI,PI)
	elevation=clampf(elevation+d.y*.004,-.101,.83)

func update(dt:float,sim,car,view:int,preview:bool,stick:Vector2,racing=false):
	clock+=dt
	var inside=view==3 and not preview and not back
	if not inside and stick.length()>.19:drag(stick*dt*398.)
	var snap_turn=snap or back
	var blend=1.-exp(-dt*5.)
	var entering=preview or (not racing and not sim.moving and view==0)
	showcase=lerpf(showcase,1. if entering else 0.,1.-exp(-dt*3.6))
	garage=lerpf(garage,1. if preview else 0.,blend)
	var freely=dragging or stick.length()>.19
	if not entering and not freely:
		orbit=lerp_angle(orbit,0.,blend)
		elevation=lerpf(elevation,0.,blend)
		zoom=lerpf(zoom,1.,blend)
	var slip=atan2(sim.v,maxf(4.,sim.u))
	var want=sim.heading+clampf(slip*.28,-.19,.19)
	follow=want if snap_turn or preview else lerp_angle(follow,want,1.-exp(-dt*9.0))
	snap=false
	shake=maxf(sim.impact*.07,shake*exp(-dt*12.0))
	sway=lerpf(sway,sim.ay*.011,blend)
	var jostle=Vector3(sin(clock*58.),sin(clock*73.),0)*shake
	var speed=smoothstep(0.,62.,absf(sim.u))
	h_offset=0.
	v_offset=0.
	cockpit=inside
	if cockpit:
		if not dragging:
			var wish=Vector2(1.478*stick.x,stick.y*(.329 if stick.y<0. else .554))
			glance=glance.lerp(wish,1.-exp(-dt*11.7))
		var strength=seat.motion*.01
		# Keep the gaze tangent to the upcoming bend without turning the
		# camera into a track guide. Reduce the effect if the car slides.
		var circuit=sim.track
		var lead=clampi(roundi(absf(sim.u)*.38/circuit.STEP),1,19)
		var curvature=angle_difference(sim.road.z,circuit.right[(int(sim.road.x)+lead)%circuit.count].angle())
		var turning=clampf(.52*curvature+.167*sim.yaw+.042*sim.steer_wheel,-.215,.215)
		turning*=smoothstep(1.,9.,sim.u)*(1.-smoothstep(.18,.552,absf(slip)))*seat.apex*.01
		apex=turning if snap_turn else lerpf(apex,turning,1.-exp(-dt*6.6))
		neck=lerpf(neck,clampf(sim.ax,-13.,13.)*.00198,1.-exp(-dt*7.5))
		ride=lerpf(ride,clampf(sim.heave,-.045,.052),1.-exp(-dt*11.))
		var lean=Vector3(-sway*.13+.024*glance.x,ride-sim.heave,neck)*strength
		var offset=Vector3(.362,1.072+seat.up*.001,.336-seat.forward*.001)+lean
		if car.v10:offset+=Vector3(-.035,-.126,-.601)
		position=car.body.to_global(offset)+jostle*.41*strength
		rotation=sim.incline+Vector3(deg_to_rad(float(seat.pitch))-glance.y+strength*(sim.pitch+.63*neck),-apex-glance.x,sim.roll*.81*strength)
		fov=seat.fov+3.7*speed*strength
		return
	if view==2 and not preview and not back and not freely and absf(orbit)<.035:
		# Mounted just forward of the windscreen, high enough to clear the wipers.
		var cowl=Vector3(0.,.94,-1.508) if car.v10 else Vector3(.0,1.137,-1.073)
		position=car.to_global(cowl+Vector3.UP*car.body.position.y)+jostle*.45
		rotation=sim.incline+Vector3(-.119+sim.pitch*.55,0.,sim.roll*.36)
		fov=65.+5.*speed
		return
	var far_view=view==1
	var base=lerpf(8.86 if far_view else 6.54,6.78,showcase)
	var height=lerpf(3.25 if far_view else 2.165,1.412,showcase)
	var focus=lerpf(1.762 if far_view else 1.31,1.027,showcase)-garage*.145
	var yaw=follow-orbit-.228*showcase-.403*garage
	if back:yaw=sim.heading+PI
	var behind=Vector3(-sin(yaw),0,cos(yaw))
	var right=Vector3(cos(yaw),0,sin(yaw))
	if car.v10:
		base-=.337
		height-=.117
		focus-=.127
	var target=car.position+Vector3.UP*focus
	var aspect=get_viewport().get_visible_rect().size.aspect()
	var r=base*zoom+speed*.41+garage*(1.26+maxf(0.,1.69-aspect)*6.)
	var h=maxf(.33,height+r*sin(elevation))
	h+=sim.slope.dot(Vector2(behind.x,behind.z))*r*cos(elevation)
	var lateral=sway*(1.-showcase)
	position=car.position+behind*r*cos(elevation)+Vector3.UP*h+right*lateral+jostle
	look_at(target+right*(-.097*showcase),Vector3.UP)
	rotate_object_local(Vector3.BACK,sim.roll*.12*(1.-showcase))
	fov=lerpf(49.2+speed*9.,37.0,showcase)+garage*1.95
	h_offset=garage*1.462*clampf(1.77/aspect,.84,1.09)

func rolling(dt:float,sim,car,stick:Vector2):
	# The dolly follows the recorded heading. Its angle is a function of lap
	# time, making even paused wheel details repeatable after a seek.
	cockpit=false
	h_offset=0.
	v_offset=0.
	snap=false
	if stick.length()>.19:drag(stick*dt*294.)
	var a=2.682-sim.elapsed*.227+orbit
	var side=absf(sin(a))
	var rise=1.127+.271*sin(sim.elapsed*.77-.28)+.271*sin(sim.elapsed*.307+.42)
	var anchor=car.to_global(Vector3(0.,.603,-.238) if car.v10 else Vector3(0,.707,-.038))
	var relative=Vector3(sin(a),0,cos(a))
	var distance=(6.945+.411*cos(sim.elapsed*.48))*clampf(zoom,.81,1.4)
	var point=car.to_global(relative*distance*cos(elevation)+Vector3.UP*(rise+sin(elevation)*distance))
	var circuit=sim.track
	# An outer camera arm on a tight bend must not cross a concrete wall.
	for i in 5:
		var at=Vector2(point.x,point.z)
		var ground=circuit.height_at(at)
		point.y=maxf(point.y,ground+.334)
		if circuit.in_tunnel(at)>.0:point.y=minf(point.y,ground+6.33)
		var lane=circuit.project(at,int(sim.road.x))
		if absf(lane.y)<circuit.WALL-.593:break
		point=anchor.lerp(point,.81)
	var arm=point-anchor
	if arm.length()<3.317:
		var normal=Vector3(cos(sim.road.z),0,sin(sim.road.z))
		point=anchor+(arm.normalized()+normal*.52*(-signf(sim.road.y))).normalized()*3.32+Vector3.UP*1.52
	position=point
	look_at(anchor,Vector3.UP)
	var aspect=get_viewport().get_visible_rect().size.aspect()
	# More space at the flanks, a little extra lead at each three-quarter view.
	var width=4.32+2.389*smoothstep(.0,.878,side)+.427*absf(sin(a*2.))
	var vertical=maxf(width/aspect,3.133+3.387*absf(sin(elevation)))
	fov=clampf(rad_to_deg(2.*atan2(vertical*.5,position.distance_to(anchor)))*clampf(zoom,.853,1.319),16.2,68.4)
