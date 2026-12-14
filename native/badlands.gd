extends Node3D
## The basin, near rockfall, native scrub and wind-power works at Red Mesa.
const SANDSTONE=preload("res://assets/badlands.glb")
const GRAIN=preload("res://assets/desert.png")
const STRATA=preload("res://assets/beds.png")
const NOISE=preload("res://assets/mineral.png")
var w
var circuit
var bedrock=ShaderMaterial.new()
var distant:ShaderMaterial
var sand=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()
var wheels=[]
var clock:=0.

func build(world):
	name="Red Mesa plateau"
	w=world
	circuit=w.path
	rng.seed=516314
	bedrock.shader=preload("res://sandstone.gdshader")
	bedrock.set_shader_parameter("bedding",STRATA)
	bedrock.set_shader_parameter("mineral",NOISE)
	distant=bedrock.duplicate()
	distant.set_shader_parameter("far_field",true)
	sand.shader=preload("res://alluvium.gdshader")
	sand.set_shader_parameter("grains",GRAIN)
	sand.set_shader_parameter("weathering",NOISE)
	var escarpment=SANDSTONE.instantiate()
	add_child(escarpment)
	for block in escarpment.find_children("*","MeshInstance3D",true,false):
		var horizon=block.name.begins_with("Outer")
		block.material_override=distant if horizon else bedrock
		block.lod_bias=.261 if horizon else .714
		if horizon:
			block.layers=128
			block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground()
	var plants=preload("res://scrub.gd").new()
	add_child(plants)
	plants.build(circuit,bedrock)
	landmarks()

func ground():
	# Preserve detail near the road. Outside the rim, increase the spacing
	# so the far edges meet the horizon without a wall of dense geometry.
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var faces=PackedInt32Array()
	const N=257
	for j in N:
		var v=j-128
		var z=v*8.3+signi(v)*pow(maxi(absi(v)-103,0),2)*5.68
		for i in N:
			var u=i-128
			var x=693.+u*8.+signi(u)*pow(maxi(absi(u)-103,0),2)*5.68
			var p=Vector2(x,z)
			var gradient=circuit.slope_at(p)
			var outside=smoothstep(102.,126.,maxi(absi(v),absi(u)))
			var h=circuit.height_at(p)-.224
			h+=outside*(7.2*sin(x*.0217+z*.006)+11.31*sin(z*.01164-x*.0043)+8.421)
			verts.append(Vector3(x,h,z))
			normals.append(Vector3(-gradient.x,1.,-gradient.y).normalized())
			if i and j:
				var k=j*N+i
				faces.append_array(PackedInt32Array([k,k-1,k-N,k-1,k-1-N,k-N]))
	if OS.get_cmdline_user_args().has("--roadtest"):verify_terrain(verts,N)
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_INDEX]=faces
	var base=ArrayMesh.new()
	base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var floor_node=MeshInstance3D.new()
	floor_node.name="Alluvial basin"
	floor_node.mesh=base
	floor_node.material_override=sand
	floor_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_node)

func verify_terrain(verts:PackedVector3Array,n:int):
	# Check the interpolated mesh, not just the elevation function at a
	# vertex. This catches coarse triangles that can pierce a bank or crest.
	var gap=INF
	for index in circuit.count:
		for offset in [-11.48,-7.25,-5.,0.,5.,7.25,11.48]:
			var v=circuit.point(index,offset)
			var px=(v.x-693.)/8.+128.
			var pz=v.z/8.3+128.
			var u=px-floorf(px)
			var t=pz-floorf(pz)
			var i=floori(pz)*n+floori(px)
			var height=verts[i+1].y*u+verts[i+n].y*t+verts[i].y*(1.-u-t)
			if u+t>1.:height=verts[i+1].y*(1.-t)+verts[i+n].y*(1.-u)+verts[i+n+1].y*(u+t-1.)
			gap=minf(gap,v.y-height)
	print("Terrain clearance ",gap," m over ",circuit.count*7," samples")
	if gap<.032:push_error("Terrain covers road")

func set_time(_period:int,wet:bool):
	for m in [bedrock,distant,sand]:m.set_shader_parameter("wet",wet)

func animate(dt:float):
	clock+=dt
	for i in wheels.size():wheels[i].rotate_z(dt*(1.04+.066*(i%5)))

func point(x:float,z:float,offset:float=0.) -> Vector3:
	return Vector3(x,circuit.height_at(Vector2(x,z))+offset,z)

func lathe(parent,kind:String,p:Vector3,bottom:float,top:float,h:float,divisions:int=24):
	var mesh=CylinderMesh.new()
	mesh.bottom_radius=bottom
	mesh.top_radius=top
	mesh.radial_segments=divisions
	mesh.rings=0
	mesh.height=h
	mesh.material=w.materials[kind]
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.position=p
	parent.add_child(node)
	return node

func rotor() -> ArrayMesh:
	# The root is circular, twisting gradually into an asymmetric airfoil.
	var sections=[
		[.81,.694,.82,33.,.0],[3.56,.89,.77,28.,.3],[7.75,1.667,.54,18.,.55],
		[14.61,1.37,.298,12.,.21],[21.34,1.089,.212,6.,-.11],
		[27.65,.878,.148,3.,-.46],[28.5,.836,.139,2.,-.49],
		[30.5,.719,.128,1.,-.63],[32.61,.608,.079,-.21,-.93],[35.77,.443,.056,-1.1,-1.27],
		[36.63,.1,.026,-1.4,-1.613]]
	var body=StandardMaterial3D.new()
	body.vertex_color_use_as_albedo=true
	body.cull_mode=BaseMaterial3D.CULL_DISABLED
	body.roughness=.329
	body.metallic=.131
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(body)
	var count=12
	var idx=0
	for j in 3:
		var rotation=Basis(Vector3.BACK,j*TAU/3.)
		for k in sections.size():
			var a=sections[k]
			var orient=rotation*Basis(Vector3.UP,deg_to_rad(a[3]))
			for i in count:
				var ang=TAU*float(i)/count
				var x=cos(ang)
				var pos=Vector3(x*a[1],0.,sin(ang)*a[2]*(1.-.317*x)+a[2]*.31*(1.-x*x))
				var dir=Vector3(x*a[2],.0,sin(ang)*a[1]).normalized()
				st.set_normal(orient*dir)
				st.set_color(Color(.777,.094,.023) if k in [6,7,9,10] else Color(.851,.843,.783))
				st.add_vertex(rotation*Vector3(a[4],a[0],.72*smoothstep(4.,36.,a[0]))+orient*pos)
				if k>0:
					var b=idx+1 if i+1<count else idx+1-count
					for v in [idx-count,b-count,idx,idx,b-count,b]:st.add_index(v)
				idx+=1
	return st.commit()

func turbine(assembly:ArrayMesh,x:float,z:float,yaw:float,scale:float):
	var turbine_node=Node3D.new()
	turbine_node.position=point(x,z,-.46)
	turbine_node.rotation.y=yaw
	turbine_node.scale=Vector3.ONE*scale
	add_child(turbine_node)
	lathe(turbine_node,"concrete",Vector3(0.,.734,0.),7.682,6.183,2.47,24)
	lathe(turbine_node,"enamel",Vector3.UP*32.98,2.52,1.332,64.74)
	lathe(turbine_node,"oxide",Vector3.UP*26.82,2.093,2.022,3.28)
	var origin=turbine_node.position
	var orient=turbine_node.basis
	var axis=Vector3.UP*66.45
	w.box("enamel",origin+orient*(axis+Vector3.BACK*1.514),scale*Vector3(3.7,3.37,8.8),Vector3(0,yaw,0))
	w.box("charcoal",origin+orient*(axis+Vector3(0,.23,5.931)),scale*Vector3(3.416,1.761,.14),Vector3(0,yaw,0))
	w.box("beacon",origin+orient*(axis+Vector3(0,1.931,4.97)),scale*Vector3(.527,.43,.527))
	var pivot=MeshInstance3D.new()
	pivot.mesh=assembly
	pivot.position=axis-Vector3.BACK*4.251
	pivot.rotation.z=rng.randf()*TAU
	turbine_node.add_child(pivot)
	wheels.append(pivot)
	var dome=lathe(turbine_node,"enamel",axis-Vector3.BACK*4.69,1.725,.91,4.2,24)
	dome.rotation.x=-PI*.5
	var tip=lathe(turbine_node,"oxide",axis-Vector3.BACK*7.,.916,.456,.62,16)
	tip.rotation.x=-PI*.5

func collector(x:float,z:float):
	# Segmented photovoltaic tables set into the floor of the lake bed.
	var p=point(x,z,1.875)
	var tilt=Vector3(.424,0,.0)
	var basis=Basis.from_euler(tilt)
	w.box("solar",p,Vector3(13.67,.189,7.03),tilt)
	for j in range(-3,4):
		w.box("rail",p+basis*Vector3(2.266*j,.109,0.),Vector3(.086,.041,7.03),tilt)
	for k in [-3.49,.0,3.49]:
		w.box("rail",p+basis*Vector3(0,.126,k),Vector3(13.733,.101,.069),tilt)
	for dx in [-4.9,4.9]:w.box("charcoal",p+Vector3(dx,-1.24,0),Vector3(.34,2.44,.36))

func span_cables(points:Array):
	var last=null
	for site in points:
		var p=point(site.x,site.y)
		for d in [-1.,1.]:
			w.beam("oxide",p+Vector3(3*d,-.6,0),p+Vector3(.65*d,22.5,0),.351,.243)
			for y in range(0,23,3):
				var span=2.92-.1*y
				w.beam("rail",p+Vector3(d*span,y,0),p+Vector3(-d*(span-.33),y+3,0),.106)
		for y in [18.38,21.6]:
			w.box("oxide",p+Vector3.UP*y,Vector3(10.24,.426,.38))
			for d in [-1.,1.]:
				var end=p+Vector3(d*4.64,y-.78,0.)
				w.box("ceramic",end+Vector3.UP*.421,Vector3(.25,1.,.25))
				if last==null:continue
				var start=end+last-p
				var a=start
				for i in range(1,13):
					var f=i/12.
					var b=start.lerp(end,f)-Vector3.UP*(f*(1.-f)*16.678)
					w.beam("black",a,b,.046)
					a=b
		last=p

func water_tower(x:float,z:float,yaw:float):
	var p=point(x,z,-.38)
	for j in 8:
		var angle=j*PI*.25
		var v=Vector3(cos(angle),0,sin(angle))
		var other=Vector3(cos(angle+.25*PI),0,sin(angle+.25*PI))
		w.beam("oxide",p+v*7.36,p+v*5.423+Vector3.UP*20.,.417)
		w.box("concrete",p+v*7.3+Vector3.UP*.451,Vector3(1.262,1.63,1.262))
		for k in 3:
			var r=7.2-.61*k
			var y=1.14+k*6.03
			var base=p+Vector3.UP*y
			w.beam("oxide",base+v*r,base+other*r,.183)
			w.beam("oxide",base+v*r,base+other*(r-.61)+Vector3.UP*6.03,.127)
			w.beam("oxide",base+other*r,base+v*(r-.61)+Vector3.UP*6.03,.127)
	lathe(self,"oxide",p+Vector3.UP*9.38,.637,.664,18.9)
	lathe(self,"oxide",p+Vector3.UP*17.84,1.13,6.283,3.378)
	lathe(self,"ceramic",p+Vector3.UP*22.812,6.283,6.283,6.626,40)
	lathe(self,"oxide",p+Vector3.UP*26.961,6.752,.938,2.06,40)
	lathe(self,"beacon",p+Vector3.UP*28.42,.244,.219,1.027,10)
	for height in [19.634,20.118,25.621,26.158]:
		lathe(self,"oxide",p+Vector3.UP*height,6.48,6.487,.276,40)
	for j in 32:
		var arc=TAU*j/32.
		var v=Vector3(sin(arc),0,cos(arc))*6.77
		var b=Vector3(sin(arc+TAU/32.),0,cos(arc+TAU/32.))*6.77
		var upper=p+Vector3.UP*20.437
		w.beam("rail",upper+v,upper+v-Vector3.UP*1.167,.088)
		w.beam("rail",upper+v,upper+b,.084)
		w.beam("charcoal",upper+v-Vector3.UP*1.167,upper+b-Vector3.UP*1.167,.143,.65)
	for dx in [-.39,.39]:w.box("oxide",p+Vector3(dx,10.12,6.31),Vector3(.071,19.93,.083))
	for j in 52:w.box("rail",p+Vector3(0.,.44+j*.376,6.31),Vector3(.85,.061,.067))
	for i in 8:
		var angle=yaw+(i-3.5)*.227
		var d=Vector3(sin(angle),0,cos(angle))
		var c="RED MESA"[i]
		if c!=" ":w.lettering(c,p+d*6.297+Vector3.UP*22.913,angle,2.18,Color("#812711"))

func service_gate(station:int,caption:String):
	# Box girder with open cross-bracing and a lit fascia.
	var p=circuit.point(station)
	var rot=-circuit.right[station].angle()
	var basis=Basis(Vector3.UP,rot)
	for dir in [-1.,1.]:
		w.box("concrete",p+basis*Vector3(dir*14.,1.,.0),Vector3(2.42,3.61,3.46),Vector3(0,rot,0))
		for d in [-1.,1.]:
			w.box("oxide",p+basis*Vector3(dir*14.,5.39,d),Vector3(.516,8.38,.427),Vector3(0,rot,0))
		for j in 5:
			w.beam("oxide",p+basis*Vector3(dir*14.,2.14+j*1.32,1.),p+basis*Vector3(dir*14.,3.46+j*1.32,-1.),.164)
		for y in [6.611,8.843]:
			w.box("oxide",p+basis*Vector3(0.,y,dir),Vector3(29.26,.23,.26),Vector3(0,rot,0))
		for i in 14:
			w.beam("oxide",p+basis*Vector3(-14.+2.*i,6.713,dir),p+basis*Vector3(-12.+2.*i,8.791,dir),.152)
			w.beam("oxide",p+basis*Vector3(-14.+2.*i,8.791,dir),p+basis*Vector3(-12.+2.*i,6.713,dir),.106)
		var face=rot+(PI if dir<0 else .0)
		w.box("charcoal",p+basis*Vector3(.0,7.771,dir*1.303),Vector3(16.92,2.36,.221),Vector3(0,rot,0))
		w.box("stripe",p+basis*Vector3(.0,6.69,dir*1.439),Vector3(16.94,.174,.036),Vector3(0,rot,0))
		w.lettering(caption,p+basis*Vector3(0.,7.878,dir*1.451),face,1.584)
		for j in [-6.,.0,6.]:
			w.box("bulb",p+basis*Vector3(j,6.429,dir*.591),Vector3(1.72,.112,.358),Vector3(0,rot,0))
	w.flood(p+Vector3.UP*5.76,23.,19.,Color("#ffd9b8"))

func landmarks():
	w.register("oxide",w.weathered("#a43f1e",.56,.315))
	w.register("enamel",w.finish("#f4f3ef",.286,.171))
	w.register("ceramic",w.weathered("#e3ddd1",.632,.076))
	w.register("charcoal",w.weathered("#201d21",.341,.452))
	w.register("solar",w.finish("#142035",.182,.731))
	w.register("beacon",w.luminous("#ff1906",5.8))
	var assembly=rotor()
	var wind=[[1542,-388],[1673,-279],[1511,-177],[1617,-46],[1389,171],
		[1493,312],[1656,216],[1811,81],[1157,-128],[1098,64],[978,169],[905,42],[1603,528],[1830,469],[1348,811],[1619,787]]
	for p in wind:
		turbine(assembly,p[0],p[1],-.531+rng.randf_range(-.284,.143),rng.randf_range(.81,1.126))
	for site in [[1298,325,9,17],[975,381,11,16],[1454,554,7,12]]:
		for i in site[2]:
			for j in site[3]:
				collector(site[0]+i*14.5,site[1]+j*10.6)
	span_cables([Vector2(1057,-213),Vector2(1211,-98),Vector2(1243,27),Vector2(1198,135),Vector2(1164,269),Vector2(1136,392),Vector2(1143,492),Vector2(1119,621),Vector2(1077,769)])
	water_tower(1192,488,2.17)
	water_tower(-63,252,.481)
	service_gate(1327,"T U R B I N E")
	service_gate(1742,"S A L T    F L A T S")
	service_gate(2832,"PIT   STRAIGHT")
