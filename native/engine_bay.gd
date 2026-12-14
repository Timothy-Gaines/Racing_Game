extends Node3D
## Workshop model. Open the same external body panels used on track and
## pair the two hydraulic supports with the bonnet's transform.
const HINGE=Vector3(0.,.836,-1.067)
const ANGLE=62.
const PULLEY=Vector3(0.,.449,-1.936)
var panel=[]
var motor:Node3D
var drive:Node3D
var v10:=false
var pivot:=HINGE
var swing:=ANGLE
var crank:=PULLEY
var rams=[]
var lift:=.0
var opened:=false
var spinning:=.0
var color
var lamp=SpotLight3D.new()

func install(vehicle):
	v10=vehicle.v10
	name="V10" if v10 else "K26"
	vehicle.body.add_child(self)
	hide()
	panel=vehicle.hood.duplicate()
	if v10:
		# Already visible through the road car's glass hatch. Reuse the
		# assembled engine with its ten telescopic intake stacks.
		motor=vehicle.v_motor
		drive=vehicle.v_drive
		crank=Vector3(0.,.484,1.378)
		pivot=Vector3(0.,1.128,.404)
		swing=-51.
		for s in [-1.,1.]:
			var tag="L" if s<0. else "R"
			rams.append([Vector3(s*.447,.783,.569),Vector3(s*.454,.96,.928),
				vehicle.service["Lift"+tag],vehicle.service["Rod"+tag]])
	else:install_six(vehicle)
	add_child(lamp)
	lamp.position=Vector3(.238,1.98,1.66) if v10 else Vector3(-.287,1.882,-2.023)
	var target=Vector3(0.,.762,1.019) if v10 else Vector3(0.,.623,-1.563)
	lamp.look_at_from_position(lamp.global_position,to_global(target))
	lamp.spot_range=2.68
	lamp.light_color=Color("#f7fafc")
	lamp.spot_angle=34.
	lamp.light_specular=.31
	lamp.light_cull_mask=2
	lamp.light_energy=1.32

func install_six(vehicle):
	motor=Node3D.new()
	drive=Node3D.new()
	add_child(motor)
	motor.add_child(drive)
	var raw=load("res://assets/six.glb").instantiate()
	var materials={}
	# Reuse the studio reflection maps already bound to the wheel metal.
	# Workshop surfaces differ in roughness, specularity and tint.
	for obj in raw.get_children():
		if not obj is MeshInstance3D:continue
		var key=String(obj.name).get_slice("__",0)
		var group=String(obj.name).get_slice("__",1).get_slice(".",0)
		var m=obj.mesh.surface_get_material(0)
		if not materials.has(key) and m:
			if m.metallic>=.41 or key in ["CamRed","BayPaint"]:
				var mat=vehicle.machined.duplicate()
				mat.set_shader_parameter("turned",false)
				mat.set_shader_parameter("engine",true)
				mat.set_shader_parameter("cast_grain",.91 if key in ["Cast","CamRed","Hot","Core"] else .198)
				mat.set_shader_parameter("studio",true)
				mat.set_shader_parameter("metal",m.metallic)
				mat.set_shader_parameter("roughness",m.roughness)
				mat.set_shader_parameter("tint",m.albedo_color)
				if key=="BayPaint":color=mat
				materials[key]=mat
			elif key=="Insulator":materials[key]=vehicle.composite(4,"#303034")
			elif key=="Braid":materials[key]=vehicle.composite(0,"#414245")
			else:
				m.cull_mode=BaseMaterial3D.CULL_DISABLED
				m.vertex_color_use_as_albedo=true
				materials[key]=m
		if materials.has(key):obj.material_override=materials[key]
		obj.layers=2
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		obj.owner=null
		raw.remove_child(obj)
		match group:
			"Inner":
				panel.append(obj)
				add_child(obj)
			"Motor":motor.add_child(obj)
			"Drive":drive.add_child(obj)
			_:add_child(obj)
	raw.free()
	for side in [-1.,1.]:
		var hinge=Vector3(side*.65,.764,-1.345)
		var catch=Vector3(side*.642,.769,-1.868)
		var rod=ram(materials.Polish,.005)
		var tube=ram(materials.CaseBlack,.0097)
		rams.append([hinge,catch,tube,rod])

func ram(material,radius:float):
	var m=MeshInstance3D.new()
	var c=CylinderMesh.new()
	c.top_radius=radius
	c.bottom_radius=radius
	c.height=1.
	c.radial_segments=16
	c.rings=1
	m.layers=2
	m.mesh=c
	m.material_override=material
	add_child(m)
	return m

func beam(part,a,b):
	var up=(b-a).normalized()
	var right=up.cross(Vector3.RIGHT).normalized()
	part.transform=Transform3D(Basis(right,b-a,right.cross(up)),(a+b)*.5)

func rotate_panel(progress:float):
	var t=smoothstep(.0,1.,progress)
	var basis_x=Basis(Vector3.RIGHT,deg_to_rad(swing)*t)
	var anchor=pivot if v10 else pivot+Vector3(.0,.022,.013)*smoothstep(.0,.293,progress)
	var pose=Transform3D(basis_x,anchor-basis_x*pivot)
	for obj in panel:obj.transform=pose
	for ram_pair in rams:
		var a=ram_pair[0]
		var b=pose*ram_pair[1]
		if v10:
			# Both sockets travel with their respective anchors. The two
			# sleeves slide concentrically without scaling the modeled caps.
			var cast=Basis(Quaternion((ram_pair[1]-a).normalized(),(b-a).normalized()))
			ram_pair[2].transform=Transform3D(cast,a-cast*a)
			ram_pair[3].transform=Transform3D(cast,b-cast*ram_pair[1])
			continue
		var joint=a+(b-a).normalized()*.376
		beam(ram_pair[2],a,joint)
		beam(ram_pair[3],joint,b)
	lamp.light_energy=.61*t

func close():
	opened=false
	lift=.0
	rotate_panel(.0)
	motor.transform=Transform3D.IDENTITY
	hide()

func advance(vehicle,display,on:bool,shake:float,dt:float):
	if not opened and lift<=.0 and not v10:return
	visible=opened or lift>.0
	var previous=lift
	lift=move_toward(lift,1. if opened else 0.,dt*(1.13 if opened else 1.46))
	if previous!=lift:rotate_panel(lift)
	if color:color.set_shader_parameter("tint",vehicle.paint.get_shader_parameter("pigment"))
	if lift==0.:hide()
	if on:
		spinning=fposmod(spinning+display.rpm*(TAU/60.)*dt,TAU)
		var rot=Basis(Vector3.BACK,spinning)
		drive.transform=Transform3D(rot,crank-rot*crank)
		var order=spinning*(5. if v10 else 3.)
		var p=sin(order)*.00069
		motor.position=Vector3(p*.571,p,0.)
		motor.rotation.z=shake*.0068+.00118*cos(order)
	else:motor.transform=Transform3D.IDENTITY
