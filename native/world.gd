extends Node3D
var path
var light:=DirectionalLight3D.new()
var fill:=DirectionalLight3D.new()
var env:=Environment.new()
var asphalt=ShaderMaterial.new()
var water_image=preload("res://puddle.gd").new()
var kerb_material=ShaderMaterial.new()
var wet:=false
var floods:=[]
var harbor
var harbor_props
const Park=preload("res://ridgepark.gd")
var alpine
var badlands
var dome=ShaderMaterial.new()
var balloons=preload("res://aerostats.gd").new()
var mountains=preload("res://ranges.gd").new()
var materials={}
var boxes={}
var rng=RandomNumberGenerator.new()
var paddock=preload("res://paddock.gd").new()
var control=preload("res://race_control.gd").new()

func finish(tint:String,roughness=.72,metallic=0.0):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.roughness=roughness
	m.metallic=metallic
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func weathered(tint:String,roughness=.72,metallic=0.):
	var m=ShaderMaterial.new()
	m.shader=preload("res://weathered.gdshader")
	m.set_shader_parameter("structure",preload("res://assets/mineral.png"))
	m.set_shader_parameter("tint",Color(tint))
	m.set_shader_parameter("gloss",roughness)
	m.set_shader_parameter("alloy",metallic)
	return m

func build(circuit):
	path=circuit
	rng.seed=9698
	lighting()
	materials={
		"rail":weathered("#99a2ab",.35,.69),"white":finish("#e8e6df"),
		"red":finish("#c4331a"),"dark":finish("#171d24",.47,.35),
		"concrete":weathered("#908681",.89),"bright":weathered("#ebe8da",.55,.35),
		"windows":finish("#34414d",.16,.78),"sign":finish("#14181f"),
		"stripe":finish("#f2501b"),"black":finish("#171617",.95),
		"bulb":finish("#dddcd3",.21,.47)}
	for m in materials:boxes[m]=[]
	if path.desert:
		materials.stripe=weathered("#df8322",.47,.188)
		badlands=preload("res://badlands.gd").new()
		add_child(badlands)
		badlands.build(self)
	if path.coastal:
		materials.stripe=weathered("#10a5af",.48,.278)
		harbor=preload("res://harbor.gd").new()
		add_child(harbor)
		harbor.build(self)
		harbor_props=preload("res://shipyard.gd").new()
		add_child(harbor_props)
		harbor_props.build(self)
	surfaces()
	structures()
	add_child(preload("res://stands.gd").new())
	var details=preload("res://trackside.gd").new()
	add_child(details)
	details.build(self)
	if not path.coastal and not path.desert:
		alpine=Park.new()
		add_child(alpine)
		alpine.build(self)
	batch_boxes()
	if path.coastal or path.desert:return
	var plants=preload("res://forest.gd").new()
	add_child(plants)
	plants.build(path)
	var grass=preload("res://meadow.gd").new()
	add_child(grass)
	grass.build(path)

func lighting():
	var sky=Sky.new()
	dome.shader=preload("res://panorama.gdshader")
	dome.set_shader_parameter("cumulus",preload("res://assets/cumulus.png"))
	dome.set_shader_parameter("cloud",preload("res://assets/clouds.png"))
	dome.set_shader_parameter("coastal",path.coastal)
	dome.set_shader_parameter("desert",path.desert)
	add_child(balloons)
	balloons.build(path)
	add_child(mountains)
	if not path.desert:mountains.build(path.coastal)
	sky.sky_material=dome
	sky.radiance_size=Sky.RADIANCE_SIZE_512
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.sky_rotation.y=0.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=1.27
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=1.025
	env.tonemap_white=8.5
	env.ssao_enabled=true
	env.ssao_radius=.74
	env.ssao_intensity=2.42
	env.ssao_detail=.91
	env.ssil_enabled=true
	env.ssil_radius=1.4
	env.ssil_intensity=.67
	env.ssr_enabled=true
	env.ssr_max_steps=80
	env.glow_enabled=true
	env.glow_intensity=.214
	env.glow_bloom=.003
	env.glow_hdr_threshold=1.87
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled=true
	env.fog_density=.00059
	env.fog_light_color=Color("#95afcb")
	env.fog_sky_affect=.035
	env.adjustment_enabled=true
	env.adjustment_contrast=1.07
	env.adjustment_saturation=.94
	var world=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	light.rotation_degrees=Vector3(-39,41,0)
	light.light_color=Color("#ffe4cd")
	light.light_energy=2.185
	light.light_specular=.38
	light.shadow_enabled=true
	light.directional_shadow_max_distance=128
	light.directional_shadow_blend_splits=true
	light.directional_shadow_fade_start=.82
	light.shadow_bias=.025
	light.shadow_normal_bias=.47
	light.light_angular_distance=.53
	add_child(light)
	fill.light_cull_mask=2|8|16|256
	fill.light_color=Color("#cadbff")
	fill.light_specular=.066
	fill.shadow_enabled=false
	add_child(fill)

func set_wet(value:bool):
	wet=value
	asphalt.set_shader_parameter("wet",wet)
	kerb_material.set_shader_parameter("wet",wet)

func set_time(when:int):
	balloons.visible=when!=2 and not wet
	dome.set_shader_parameter("period",when)
	light.rotation_degrees=[Vector3(-39,41,0),Vector3(-13.8,163.,0),Vector3(-21.,127.,0)][when]
	dome.set_shader_parameter("sun_axis",light.basis.z)
	dome.set_shader_parameter("wet",wet)
	if not path.desert:mountains.set_time(when,wet,light.basis.z)
	light.light_color=Color(["#ffe4cd","#ffb579","#a9c2ee"][when])
	light.light_energy=[2.54,3.45,.296][when]
	fill.rotation_degrees=Vector3(-32,light.rotation_degrees.y+157.,0.)
	fill.light_energy=[.216,.379,.464][when]
	light.light_specular=[.61,.82,.41][when]
	light.shadow_normal_bias=[.47,.68,.59][when]
	env.ambient_light_energy=[.745,.98,1.827][when]
	env.tonemap_exposure=[.935,1.,1.42][when]
	env.fog_density=[.000534,.00091,.001123][when]
	env.fog_light_color=Color(["#90b0cc","#c1805f","#374468"][when])
	env.fog_sun_scatter=[0.,.077,.01][when]
	env.fog_light_energy=[1.02,.83,.59][when]
	env.glow_intensity=[.214,.331,.506][when]
	env.glow_hdr_threshold=[1.87,1.43,1.19][when]
	if path.desert:
		env.fog_density=[.00068,.000814,.00069][when]
		env.fog_light_color=Color(["#abbcd0","#db896d","#5f5278"][when])
		badlands.set_time(when,wet)
	if wet:
		light.light_energy*=.77
		light.light_specular*=.71
		env.fog_density*=1.54
		env.adjustment_saturation=.863
	else:env.adjustment_saturation=1.035 if when==0 else .978
	materials.bulb.emission_enabled=when!=0
	materials.bulb.emission=Color("#e5f4ff")
	materials.bulb.emission_energy_multiplier=6.18 if when==2 else 1.4
	paddock.glass.set_shader_parameter("period",when)
	for lamp in floods:
		lamp.visible=when==2
	if is_instance_valid(harbor):
		harbor.set_time(when,wet)
		harbor_props.set_time(when)
	if is_instance_valid(alpine):alpine.set_time(when)
	water_image.set_time(env)

func flood(pos:Vector3,power:float,distance:float,color=Color("#e2edff")):
	var tower=OmniLight3D.new()
	tower.light_energy=power
	tower.light_color=color
	tower.omni_range=distance
	tower.omni_attenuation=1.16
	tower.light_specular=.195
	tower.light_size=.62
	tower.distance_fade_enabled=true
	tower.distance_fade_begin=154.
	tower.distance_fade_length=64.
	tower.position=pos
	tower.visible=false
	add_child(tower)
	floods.append(tower)

func register(id:String,m):
	materials[id]=m
	boxes[id]=[]

func luminous(tint:String,power:float):
	var m=finish(tint,.271,.15)
	m.emission_enabled=true
	m.emission=Color(tint)
	m.emission_energy_multiplier=power
	return m

func beam(kind:String,a:Vector3,b:Vector3,width:float,depth:float=0.):
	var d=b-a
	if d.length_squared()<.0000001:return
	var y=d.normalized()
	var x=y.cross(Vector3.BACK if absf(y.z)<.972 else Vector3.RIGHT).normalized()
	var z=x.cross(y).normalized()
	boxes[kind].append(Transform3D(Basis(x*width,d,z*(depth if depth>0. else width)),(a+b)*.5))

func box(m:String,p:Vector3,dimensions:Vector3,rot=Vector3.ZERO):
	boxes[m].append(Transform3D(Basis.from_euler(rot).scaled_local(dimensions),p))

func batch_boxes():
	# One draw per finish, including the guard rail posts.
	for key in boxes:
		var list=boxes[key]
		if list.is_empty():continue
		var data=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.mesh=BoxMesh.new()
		data.mesh.material=materials[key]
		data.instance_count=list.size()
		for i in list.size():data.set_instance_transform(i,list[i])
		var node=MultiMeshInstance3D.new()
		node.multimesh=data
		node.name=key
		add_child(node)
	boxes.clear()

func ribbon(m,start:int,end:int,d1:float,d2:float,h1:float,h2:float):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	var width=absf(d2-d1)
	var pieces=6 if width>12. else 1
	for i in range(start,end+1):
		var dir=path.right[posmod(i,path.count)]
		var rise=path.slope_at(path.samples[posmod(i,path.count)])
		var slope=Vector3((d2-d1)*dir.x,h2-h1+(d2-d1)*rise.dot(dir),(d2-d1)*dir.y).normalized()
		var normal=Vector3(-dir.y,rise.y*dir.x-rise.x*dir.y,dir.x).cross(slope).normalized()
		for j in range(pieces+1):
			var f=float(j)/pieces
			var k=posmod(i,path.count)
			st.set_normal(normal)
			var across=path.HALF_WIDTH+lerpf(d1,d2,f) if m==asphalt else maxf(width,absf(h2-h1))*f
			st.set_uv(Vector2(across,i*path.STEP))
			st.set_color(Color(.5+path.line_offset[k]*.125,path.brake_load[k],1. if pieces>1 else 0.) if m is ShaderMaterial else Color.WHITE)
			st.add_vertex(path.point(i,lerpf(d1,d2,f),lerpf(h1,h2,f)))
			if i>start and j>0:
				var q=(i-start)*(pieces+1)+j
				for b in [-1,-pieces-1,-pieces-2,-1,0,-pieces-1]:st.add_index(q+b)
	st.generate_tangents()
	var obj=MeshInstance3D.new()
	obj.mesh=st.commit()
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	return obj

func surfaces():
	asphalt.shader=preload("res://asphalt.gdshader")
	asphalt.set_shader_parameter("aggregate",preload("res://assets/aggregate.png"))
	asphalt.set_shader_parameter("patches",preload("res://assets/patches.png"))
	asphalt.set_shader_parameter("mineral",preload("res://assets/mineral.png"))
	add_child(water_image)
	water_image.build(asphalt)
	asphalt.set_shader_parameter("coastal",path.coastal)
	asphalt.set_shader_parameter("desert",path.desert)
	asphalt.set_shader_parameter("circuit_length",path.length)
	ribbon(asphalt,0,path.count,-7.25,7.25,0,0)
	var turf=ShaderMaterial.new()
	turf.shader=preload("res://turf.gdshader")
	turf.set_shader_parameter("grass",preload("res://assets/verge.png"))
	if path.desert:turf=badlands.sand
	elif not path.coastal:terrain(turf)
	rumble_strips()
	for s in [-1,1]:
		if path.coastal:
			ribbon(asphalt,0,path.count,7.25 if s>0 else -12.47,12.47 if s>0 else -7.25,0,0)
		else:
			ribbon(asphalt,-57,85,7.25 if s>0 else -11.66,11.66 if s>0 else -7.25,0,0)
			ribbon(turf,85,path.count-57,s*7.22,s*11.92,-.014,-.021)
			ribbon(turf,0,path.count,s*11.92,s*13.46,-.021,-.226)
		for j in 3:
			var h=.14+j*.24
			ribbon(materials.rail,0,path.count,s*11.5,s*11.5,h,h+.133)
			ribbon(materials.rail,0,path.count,s*11.5,s*11.58,h+.133,h+.183)
			ribbon(materials.dark,0,path.count,s*11.58,s*11.5,h+.183,h+.238)
		for i in path.count:
			var rotation_y=-path.right[i].angle()
			if i%2==0:
				box("rail",path.point(i,s*11.66,.445),Vector3(.146,.93,.13),Vector3(0,rotation_y,0))


func rumble_strips():
	var m=kerb_material
	m.shader=preload("res://kerbs.gdshader")
	m.set_shader_parameter("road",preload("res://assets/aggregate.png"))
	m.set_shader_parameter("damage",preload("res://assets/patches.png"))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	var offset=0
	for i in path.count:
		for side in [-1.,1.]:
			if not path.kerb(i,side):continue
			var tint=Color(.013,.259,.547) if path.coastal else Color(.664,.029,.015)
			if path.desert:tint=Color(.961,.326,.015) if (i/2)%2 else Color(.043,.036,.031)
			if i%2:tint=Color(.857,.842,.781)
			var normal=path.slope_at(path.samples[i])
			var n=Vector3(-normal.x,1.,-normal.y).normalized()
			var profile=[0.,.064,.936,1.,1.055]
			for a in 5:
				var t=a/4.
				for b in 5:
					var u=profile[b]
					var d=side*(path.HALF_WIDTH+u)
					var p=path.point(i,d).lerp(path.point(i+1,d),t)
					p.y+=path.kerb_height((i+t)*path.STEP,u) if b<4 else -.028
					st.set_normal(n)
					st.set_color(tint)
					st.set_uv(Vector2(u,2.*(i+t)))
					st.add_vertex(p)
					if a and b:
						var order=[-1,-5,-6,-1,0,-5] if side>0. else [-1,-6,-5,-1,-5,0]
						for k in order:st.add_index(offset+k)
					offset+=1
	st.generate_tangents()
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func terrain(turf):
	# A smooth height field beyond the barriers. Closer to the car a separate
	# high-resolution verge shares vertices with the circuit edges.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(turf)
	var cols=225
	for z in cols:
		for x in cols:
			var p=Vector2(292+6*(x-cols/2),-35+6*(z-cols/2))
			var grad=path.slope_at(p)
			var h=Park.ground(path,p)
			var d=maxf(absf(p.x-290.),absf(p.y+32.))
			h-=smoothstep(480.,650.,d)*38.
			st.set_normal(Vector3(-grad.x,1.,-grad.y).normalized())
			st.add_vertex(Vector3(p.x,h,p.y))
			if x>0 and z>0:
				for k in [0,-1,-cols,-1,-cols-1,-cols]:st.add_index(x+z*cols+k)
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func lettering(label,pos,rot,size,tint=Color.WHITE):
	var text=Label3D.new()
	text.text=label
	text.font=preload("res://assets/race.woff")
	text.font_size=128
	text.outline_size=0
	text.pixel_size=size/128.0
	text.modulate=tint
	text.position=pos
	text.rotation.y=rot
	add_child(text)
	return text

func structures():
	add_child(control)
	control.build(self)
	for i in 14:
		var z=3-i*8
		box("concrete",Vector3(24,2.12,z),Vector3(11.1,4.24,7.99))
		box("dark",Vector3(29.71,7.34,z),Vector3(1,8.59,7.96))
		box("bright",Vector3(24,11.63,z),Vector3(15.3,.38,7.98),Vector3(0,0,-.113))
		box("rail",Vector3(23.557,11.31,z+3.922),Vector3(14.94,.31,.155),Vector3(0,0,-.113))
		box("white",Vector3(16.482,12.44,z),Vector3(.25,.95,7.98))
		box("stripe",Vector3(16.34,12.147,z),Vector3(.128,.225,8))
		box("rail",Vector3(28.49,8.26,z),Vector3(.34,8.22,.354),Vector3(0,0,.047))
		box("rail",Vector3(24.19,10.567,z),Vector3(8.921,.173,.187),Vector3(0,0,-.319))
		for j in 14:
			var x=19+j*.672
			var y=2.24+j*.462
			box("concrete",Vector3(x,y,z),Vector3(.679,.567,8))
			box("red" if (i+floori(j/5.0))%4==0 else "dark",Vector3(x,y+.55,z),Vector3(.472,.513,6.9))
			box("white",Vector3(x,y+.124,z+3.6),Vector3(.707,.824,.734))
	add_child(paddock)
	paddock.build(self)
	for i in range(8,path.count,52):
		if i==60:continue
		if path.bridge(i) or path.bridge(i+26) or path.in_tunnel(path.samples[i])>0.:continue
		var p=path.point(i,15 if i%3==0 else -15)
		box("rail",p+Vector3.UP*7,Vector3(.166,14,.166))
		box("dark",p+Vector3.UP*14,Vector3(2.812,1.08,.233))
		for j in 5:box("bulb",p+Vector3((j-2)*.526,14.047,.022),Vector3(.492,.918,.284))
		flood(p+Vector3.UP*13.41,28.,39.8)
		if i>84 and i<path.count-48:
			var q=path.point(i+26,-14.32 if i%3 else 14.32)
			box("rail",q+Vector3.UP*5.43,Vector3(.121,10.92,.124))
			box("bulb",q+Vector3.UP*10.95,Vector3(1.886,.64,.394))
			flood(q+Vector3.UP*10.25,17.81,36.14,Color("#fff1d7"))
