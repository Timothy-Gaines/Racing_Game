extends Node3D
## The guide and reference car are visual aids only. They never write to physics.
const Timing=preload("res://timing.gd")
const Vehicle=preload("res://vehicle.gd")
var path
var planner
var guide_speeds=PackedFloat32Array()
var ghost
var guide=MultiMeshInstance3D.new()
var color=Color("#55def4")
var surface=ShaderMaterial.new()
const STEPS=45

func build(circuit):
	path=circuit
	planner=preload("res://driver.gd").new(path)
	guide_speeds=planner.target_speeds
	var mesh=ArrayMesh.new()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=PackedVector3Array([
		Vector3(-.69,0,.51),Vector3(0,0,-.57),Vector3(0,0,.05),
		Vector3(-.69,0,.51),Vector3(0,0,.05),Vector3(-.69,0,1.09),
		Vector3(.69,0,.51),Vector3(0,0,.05),Vector3(0,0,-.57),
		Vector3(.69,0,.51),Vector3(.69,0,1.09),Vector3(0,0,.05)])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var m=StandardMaterial3D.new()
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo=true
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,m)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=STEPS
	guide.multimesh=mm
	guide.layers=4
	guide.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(guide)
	guide.hide()
	surface.shader=preload("res://ghost.gdshader")

func create_ghost(model:int=0):
	if ghost:ghost.free()
	ghost=Vehicle.new(Vehicle.mesh_for(model,true))
	add_child(ghost)
	ghost.hide()
	for part in ghost.find_children("*","MeshInstance3D",true,false):
		if not String(part.name).get_slice("__",0) in ["Paint","Glass","Tail","WheelRubber","WheelRim","Carbon","Lamp"]:
			part.hide()
			continue
		part.material_override=surface
		part.layers=4
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update(sim,timing,profile,hud,display:bool,solo=true):
	guide.visible=display and profile.line_on
	if guide.visible:
		var data=guide.multimesh
		for k in STEPS:
			var j=posmod((int(sim.road.x)>>1)*2+2+k*2,path.count)
			var p=path.point(j,path.line_offset[j],.044)
			data.set_instance_transform(k,Transform3D(Basis.from_euler(path.orientation(path.samples[j],path.right[j].angle())),p))
			var excess=sim.u-guide_speeds[j]
			var c=Color("#6fe7b9") if excess<.5 else (Color("#ffb236") if excess<3.15 else Color("#ff482c"))
			c.a=.56*(1.-smoothstep(32.,44.,k))
			data.set_instance_color(k,c)
	var trace=profile.best_trace
	hud.ghost_visible=solo and display and profile.ghost_on and trace.size()>1 and timing.time<profile.best
	if not hud.ghost_visible:
		if ghost:ghost.hide()
		return
	if not ghost or ghost.model!=sim.model:create_ghost(sim.model)
	var i=Timing.lower_frame(trace,0,timing.time)
	var a=trace[i]
	var b=trace[i+1]
	var f=clampf((timing.time-a[0])/maxf(.00001,b[0]-a[0]),0.,1.)
	var pos=Vector2(lerpf(a[2],b[2],f),lerpf(a[3],b[3],f))
	var d=pos.distance_to(sim.pos)
	hud.ghost_pos=pos
	ghost.visible=d>3.35 and d<245.
	if not ghost.visible:return
	surface.set_shader_parameter("strength",smoothstep(3.35,9.,d)*(1.-smoothstep(190.,245.,d)))
	ghost.position=Vector3(pos.x,path.height_at(pos),pos.y)
	ghost.rotation=path.orientation(pos,lerp_angle(a[4],b[4],f))
	ghost.body.position.y=lerpf(a[6],b[6],f)+(profile.best_setup.height-115)*.001
	ghost.body.rotation=Vector3(lerpf(a[7],b[7],f),0,lerpf(a[8],b[8],f))
	for k in 4:
		if k<2:ghost.pivots[k].rotation.y=-lerpf(a[5],b[5],f)
		ghost.wheels[k].rotation.x=-lerp_angle(a[9],b[9],f)
