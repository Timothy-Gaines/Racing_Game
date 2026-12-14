extends RefCounted
## A finite shutter for wheels. The static 3D spokes are used until their
## tips cross a noticeable arc during an exposure. Above that, a surface
## revolved through the spoke section integrates coverage over the exposure.
## Dimensions follow the two castings in tools/alloys.py (metres).
const SPLIT=[
	[.057,0.,.009,.104,.016],[.07,0.,.014,.107,.021],
	[.085,0.,.014,.112,.024],[.099,0.,.013,.117,.024],
	[.105,.007,.00705,.1192,.022],[.115,.009,.00655,.123,.022],
	[.145,.0154,.0058,.133,.026],[.187,.023,.0059,.141,.031],
	[.202,.0256,.0064,.142,.032],[.214,.0286,.0072,.14,.033],
	[.222,.03,.008,.137,.035],[.228,.031,.0099,.13,.031],[.233,.031,.012,.12,.025]]
# Tangential displacement and width of the seven asymmetric pairs.
# Sixth coordinate is the centre of the swept arc in wheel space.
const Y7=[
	[.058,.0,.018,.113,.019,.0],[.069,.0,.022,.116,.027,.0],
	[.082,.0,.022,.12,.031,.0018],[.097,.0,.0196,.125,.031,.0043],
	[.102,.0081,.0113,.127,.027,.005],[.121,.0119,.0104,.132,.029,.009],
	[.162,.023,.008,.142,.031,.013],[.197,.032,.0076,.144,.03,.015],
	[.216,.04,.0086,.141,.029,.016],[.224,.044,.012,.135,.032,.016],
	[.231,.045,.015,.122,.034,.016]]
const SIX=[
	[.05,0.,.016,.105,.018],[.071,0.,.021,.107,.021],
	[.087,0.,.022,.112,.021],[.118,0.,.018,.124,.024],
	[.148,0.,.017,.133,.026],[.188,0.,.017,.14,.029],
	[.214,0.,.018,.142,.034],[.223,0.,.021,.138,.034],[.236,0.,.027,.123,.028]]
const N=96
var skin=[null,null]
var surface=ShaderMaterial.new()
var covers=[]
var castings=[[],[],[],[]]
var embossed=[[],[],[],[]]
var design=-1
var solis=false
var strength=[0.,0.,0.,0.]

static func profile(rows:Array) -> ArrayMesh:
	var vertices=PackedVector3Array()
	var normals=PackedVector3Array()
	var uv=PackedVector2Array()
	var uv2=PackedVector2Array()
	var triangles=PackedInt32Array()
	for j in rows.size():
		var a=rows[maxi(0,j-1)]
		var b=rows[mini(rows.size()-1,j+1)]
		var slope=(b[3]-a[3])/(b[0]-a[0])
		var line=rows[j]
		var radius=Vector2(line[0],line[1]).length()
		var edge=atan((line[1]+line[2])/line[0])
		var gap=atan(maxf(0.,line[1]-line[2])/line[0])
		for i in N:
			var t=TAU*i/N+(atan2(line[5],line[0]) if line.size()>5 else .0)
			vertices.append(Vector3(line[3]+.00043,radius*cos(t),radius*sin(t)))
			normals.append(Vector3(1.,-slope*cos(t),-slope*sin(t)).normalized())
			uv.append(Vector2(edge,gap))
			uv2.append(Vector2(line[4],radius))
			if j>0:
				var k=N*j+i
				var next=N*j+(i+1)%N
				triangles.append_array([k-N,next-N,k,k,next-N,next])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_INDEX]=triangles
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func install(vehicle):
	solis=vehicle.v10
	skin=[profile(Y7 if solis else SPLIT),profile(SIX)]
	surface.shader=preload("res://wheel_exposure.gdshader")
	vehicle.reflective.append(surface)
	for i in 4:
		var wheel=vehicle.wheels[i]
		for object in wheel.get_children():
			if "__" in object.name:castings[i].append(object)
			if object.name=="WheelScript":embossed[i].append(object)
		var cover=MeshInstance3D.new()
		cover.name="Exposure"
		cover.layers=2
		cover.visible=false
		cover.material_override=surface
		cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i%2==0:cover.scale.x=-1.
		wheel.add_child(cover)
		covers.append(cover)

func change(six:bool,alloy:ShaderMaterial):
	design=int(six)
	for cover in covers:cover.mesh=skin[design]
	surface.set_shader_parameter("six",six)
	surface.set_shader_parameter("pairs",solis)
	surface.set_shader_parameter("tint",alloy.get_shader_parameter("tint"))
	surface.set_shader_parameter("finish",alloy.get_shader_parameter("roughness"))

func update(sim,duration:float):
	for i in 4:
		var angle=absf(sim.wheel_speed[i])*duration
		var alpha=smoothstep(.057,.183,angle)
		if alpha!=strength[i]:
			strength[i]=alpha
			covers[i].visible=alpha>0.
			for part in castings[i]+embossed[i]:
				part.transparency=alpha if alpha<1. else 0.
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if alpha>=1. else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if alpha>0.:covers[i].set_instance_shader_parameter("sweep",angle)
