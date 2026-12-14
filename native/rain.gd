extends MultiMeshInstance3D
## World-space rain streaks and the two wiper mechanisms share a rain clock.
## The outer and driver's views sample the same swept intervals.
const COUNT=13440
var clock:=0.
var cycle:=.813
var moisture:=1.
var drops=ShaderMaterial.new()
var pane=ShaderMaterial.new()
var active:=false
var freeze:=false

func _ready():
	drops.shader=preload("res://rainfall.gdshader")
	pane.shader=preload("res://wet_pane.gdshader")
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers=32
	visible=false

func build():
	if multimesh!=null:return
	var rng=RandomNumberGenerator.new()
	rng.seed=853
	var data=MultiMesh.new()
	data.transform_format=MultiMesh.TRANSFORM_3D
	data.use_custom_data=true
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE
	quad.material=drops
	data.mesh=quad
	data.instance_count=COUNT
	for i in COUNT:
		data.set_instance_transform(i,Transform3D.IDENTITY)
		data.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	# The shader wraps drops around the camera. Bounds in node space follow it.
	data.custom_aabb=AABB(Vector3(-24,-12,-24),Vector3(48,24,48))
	multimesh=data

func stroke(car,phase:float):
	var keys=car.blades.get_blend_shape_count()
	var f=(.5-.5*cos(minf(1.,phase/.72)*TAU))*keys
	# Adjacent constrained poses keep the lip on the compound curve.
	for i in keys:
		car.blades.set_blend_shape_value(i,maxf(0.,1.-absf(i+1.-f)))

func park(car):
	visible=false
	if active:
		stroke(car,.87)
		active=false
	car.front_window.material_override=car.front_glass
	car.front_window.show()

func refresh(dt:float,sim,car,cam,profile,light_override:int=-1):
	var inside=cam.cockpit
	var raining=sim.wet and profile.rain
	var show_pane=inside and raining
	var glass=pane if show_pane else car.front_glass
	if car.front_window.material_override!=glass:
		car.front_window.material_override=glass
	car.front_window.visible=not inside or raining
	car.windows.visible=not inside
	for face in car.mirror_faces:face.visible=not (inside and car.v10)
	if not raining:
		if active:
			stroke(car,.81)
			car.front_glass.set_shader_parameter("moving_blades",false)
			active=false
		visible=false
		return
	active=true
	build()
	global_position=cam.global_position
	var speed=smoothstep(2.,51.,absf(sim.u))
	var coverage=1.-sim.track.in_tunnel(sim.pos)
	var ambient:float=[1.,.68,.134][profile.daylight if light_override<0 else light_override]
	if freeze:dt=0.
	clock+=dt
	moisture=lerpf(moisture,coverage,1.-exp(-dt*1.84))
	if coverage>.12 or cycle<.72:
		cycle=fposmod(cycle+dt*(.454+.267*speed),1.)
	stroke(car,cycle)
	car.front_glass.set_shader_parameter("moving_blades",true)
	car.front_glass.set_shader_parameter("sweep_cycle",cycle)
	car.front_glass.set_shader_parameter("moisture",moisture)
	if show_pane:
		pane.set_shader_parameter("air",speed)
		pane.set_shader_parameter("gust",clampf(sim.ay*.081,-1.,1.))
		pane.set_shader_parameter("sweep_cycle",cycle)
		pane.set_shader_parameter("moisture",moisture)
		pane.set_shader_parameter("night",ambient)
		pane.set_shader_parameter("rain_clock",clock)
	multimesh.visible_instance_count=[5270,9900,COUNT][profile.quality]
	visible=coverage>.008
	var v=car.global_basis*Vector3(sim.v,0.,-sim.u)
	drops.set_shader_parameter("movement",v if (global_position-car.global_position).length()<12. else Vector3.ZERO)
	drops.set_shader_parameter("night",ambient)
	drops.set_shader_parameter("rain_clock",clock)
	drops.set_shader_parameter("rain_level",coverage)
	drops.set_shader_parameter("harbor",sim.track.coastal)
	drops.set_shader_parameter("desert",sim.track.desert)
