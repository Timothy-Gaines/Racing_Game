extends Node3D
## Shiosai Bay. The quay is a watertight grid of connected aprons. Its edge
## follows the docks into the inlet under the cable-stayed bridge.
var world
var path
var water=ShaderMaterial.new()
var pavement=ShaderMaterial.new()
var dock_rng=RandomNumberGenerator.new()
var dock_cells={}
var docked={}
var sea_lamps=[]
var tunnel_lamps=[]
var span=[0,0]
var shed=[0,0]
const SPACING=6
const SHORE=-3.74
const DECK=-.171
const FACE=[Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]
const CORNER=[Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]

func build(parent):
	world=parent
	path=world.path
	dock_rng.seed=1651
	for mat in [["bay","#285065",.447,.515],["aqua","#06828a",.45,.343],["cable","#cdc9c0",.429,.53],["zinc","#5e7280",.38,.58],["yellow","#efb03b",.492,.231],["shadow","#151b23",.728,.176],["brass","#bb7a34",.426,.582],["slate","#4a5260",.717,.137],["coral","#c83b29",.529,.337],["port","#8c918e",.666,.27]]:
		world.register(mat[0],world.weathered(mat[1],mat[2],mat[3]))
	for c in [["lamp","#f9d5af",2.73],["cool","#c5e4ff",2.67],["beacon","#ff2424",5.35],["aqua_lamp","#26f0ef",2.9]]:
		world.register(c[0],world.luminous(c[1],c[2]))
	ocean()
	quay()
	bridge()
	underpass()

func ocean():
	water.shader=preload("res://water.gdshader")
	water.set_shader_parameter("field",preload("res://assets/mineral.png"))
	water.set_shader_parameter("ripple",preload("res://assets/aggregate.png"))
	var node=MeshInstance3D.new()
	node.mesh=PlaneMesh.new()
	node.mesh.size=Vector2(4410.,4300.)
	node.mesh.subdivide_width=281
	node.mesh.subdivide_depth=281
	node.mesh.material=water
	node.position=Vector3(425,SHORE,0.)
	node.name="Inner sea"
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func set_time(period:int,wet:bool):
	water.set_shader_parameter("period",period)
	water.set_shader_parameter("sun_axis",world.light.basis.z)
	pavement.set_shader_parameter("wet",wet)
	for lamp in tunnel_lamps:
		lamp.light_energy=[12.73,10.6,6.7][period]
	world.materials.lamp.emission_energy_multiplier=[1.04,2.75,5.74][period]
	world.materials.cool.emission_energy_multiplier=[1.92,3.24,6.13][period]

static func solid(x:float,z:float):
	# Leave actual open water on both sides of the span, between the
	# container stacks and the east pier, and in the two inner slips.
	if x< -126 or z< -618 or z>510 or x>996:return false
	if x<384 and z> -462:
		if z>360 and x<46:return false
		if z>420 and x<104:return false
		if x< -42 and z>69 and z<174:return false
		if x>204 and x<324 and z> -172 and z<116:return false
		return true
	if x>456 and z< -276:return true
	if x>=384 and x<636 and z> -354 and z< -213:return true
	if x>=384 and x<726 and z> -94 and z<432:
		if x>618 and z>363:return false
		return true
	if x>714 and z>174 and z<414:
		if x<816 and z<267:return false
		return true
	return false

func quay_top(c:Vector2i) -> Vector3:
	var p=Vector2(c)*SPACING
	return Vector3(p.x,DECK+path.height_at(p),p.y)

func quay():
	pavement.shader=preload("res://quay.gdshader")
	pavement.set_shader_parameter("aggregate",preload("res://assets/aggregate.png"))
	pavement.set_shader_parameter("mineral",preload("res://assets/mineral.png"))
	pavement.set_shader_parameter("patches",preload("res://assets/patches.png"))
	for iz in range(-103,85):
		for ix in range(-21,166):
			if solid(SPACING*ix+3,SPACING*iz+3):dock_cells[Vector2i(ix,iz)]=true
	var slab=SurfaceTool.new()
	slab.begin(Mesh.PRIMITIVE_TRIANGLES)
	slab.set_material(pavement)
	var idx=0
	var levels={}
	for cell in dock_cells:
		for q in CORNER:
			var id=cell+q
			if levels.has(id):continue
			var p=quay_top(id)
			var slope=path.slope_at(Vector2(p.x,p.z))
			slab.set_normal(Vector3(-slope.x,1.,-slope.y).normalized())
			slab.set_uv(Vector2(p.x,p.z))
			slab.add_vertex(p)
			levels[id]=idx
			idx+=1
		for k in [0,1,2,2,3,0]:
			slab.add_index(levels[cell+CORNER[k]])
		for k in 4:
			if not dock_cells.has(cell+FACE[k]):edge(cell,k)
	slab.generate_tangents()
	var surface=MeshInstance3D.new()
	surface.mesh=slab.commit()
	surface.name="Quays and aprons"
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	# The prism beneath each apron closes the gap to the sea.
	for id in path.count:
		var p=path.samples[id]
		if not path.bridge(id) and not solid(p.x,p.y):
			push_error("Raceway outside dock at "+str(p))
			break

func edge(cell,k):
	var a=quay_top(cell+CORNER[k])
	var b=quay_top(cell+CORNER[(k+1)%4])
	var v=FACE[k]
	var normal=Vector3(v.x,0,v.y)
	var center=(a+b)*.5
	var rot=Vector3(0,PI*.5*k,0)
	var top=maxf(a.y,b.y)
	var height=top-SHORE+2.
	world.box("concrete",Vector3(center.x,top-height*.5,center.z)-normal*.263,Vector3(SPACING+.032,height,.54),rot)
	world.beam("port",a+Vector3.UP*.065,b+Vector3.UP*.065,.26,.65)
	if absf(center.x-915.)<19. and (center.z< -190 or center.z<226):return
	var interval=int(absf(center.x+center.z)/6.)
	var c=center+Vector3.UP*.213
	world.box("shadow",center+normal*.157-Vector3.UP*1.53,Vector3(.383,3.28,.366),rot)
	if not interval%3:
		world.box("yellow",c+Vector3.UP*.132,Vector3(.309,.372,.316),rot)
		world.box("yellow",c+Vector3.UP*.324,Vector3(.536,.147,.308),rot)
	for j in 4:
		var q=a.lerp(b,(j+.5)/4.)+Vector3.UP*.126
		world.box("yellow" if j%2==0 else "shadow",q,Vector3(1.493,.139,.53),rot)
	if not interval%12 and center.y<1.:
		world.box("shadow",c+Vector3.UP*1.2,Vector3(.192,2.53,.192))
		world.box("beacon",c+Vector3.UP*2.55,Vector3(.223,.194,.223))

func span_point(z:float,x:=0.,y:=0.):
	var pos=Vector2(915.+x,z)
	return Vector3(pos.x,path.height_at(pos)+y,pos.y)

func bridge():
	for i in path.count:
		if path.bridge(i):
			if not span[0]:span[0]=i
			span[1]=i
	var start=span[0]+1
	var end=span[1]-1
	# Pre-stressed longitudinal beams, concrete deck, articulated expansion
	# joints, closed parapet and an independently suspended maintenance walk.
	world.ribbon(world.materials.concrete,start,end,-13.37,13.37,-.36,-.36)
	world.ribbon(world.materials.bay,start,end,-13.31,13.31,-1.244,-1.244)
	for s in [-1,1]:
		world.ribbon(world.materials.zinc,start,end,s*13.3,s*13.3,-1.28,.055)
		world.ribbon(world.materials.bright,start,end,s*11.79,s*11.79,-.24,.993)
		world.ribbon(world.materials.white,start,end,s*11.63,s*12.09,1.,1.)
		world.ribbon(world.materials.bay,start,end,s*11.593,s*11.593,.719,.886)
		for x in [4.3,9.77]:
			world.ribbon(world.materials.bay,start,end,s*x,s*x,-2.186,-1.14)
			world.ribbon(world.materials.bay,start,end,s*(x-.272),s*(x+.272),-2.14,-2.14)
		for k in range(-300,206,7):
			world.box("zinc",span_point(k,s*11.79,1.288),Vector3(.068,.636,.073))
			for h in [1.189,1.514]:
				world.beam("rail",span_point(k,s*11.79,h),span_point(k+7,s*11.79,h),.061)
		for k in range(-281,206,38):
			var foot=span_point(k,s*12.32)
			world.beam("zinc",foot,foot+Vector3.UP*8.85,.138)
			world.beam("zinc",foot+Vector3.UP*8.782,foot+Vector3(-s*1.71,9.29,0),.102)
			world.box("bulb",foot+Vector3(-s*1.83,9.247,0),Vector3(1.09,.141,.53))
			world.flood(foot+Vector3(-s*1.85,9.1,0),16.1,26.)
	for k in range(-287,205,21):
		world.box("zinc",span_point(k,0,-2.05),Vector3(24.04,.715,.85))
		if absi(k+119)>11 and absi(k-74)>11 and (k< -190 or k>124):
			for side in [-1,1]:
				var p=span_point(k,side*7.1,-2.1)
				world.beam("concrete",p,Vector3(p.x,SHORE-3.,p.z),1.871,2.612)
		for side in [-1,1]:
			var p=span_point(k,side*11.56,1.23)
			world.box("aqua_lamp",p,Vector3(.073,.12,.43))
	for z in [-136.,61.]:
		var tower=span_point(z)
		# Wide portal legs lean inward. The top saddle is hollow between legs.
		for s in [-1.,1.]:
			var foot=tower+Vector3(16.42*s,0,0)
			var joint=tower+Vector3(13.66*s,19.78,0)
			var cap=tower+Vector3(9.34*s,58.83,0)
			var anchor=Vector3(foot.x,SHORE-2.08,z)
			world.box("concrete",anchor,Vector3(9.014,6.743,11.41))
			world.beam("concrete",anchor,foot+Vector3.UP*.192,4.15,6.172)
			world.beam("bright",foot,joint,3.18,4.766)
			world.beam("bright",joint,cap,2.738,3.93)
			world.beam("bay",foot+Vector3(0,.3,2.37),joint+Vector3(0,0,2.37),.971,.209)
			world.beam("bay",foot+Vector3(0,.3,-2.37),joint-Vector3(0,0,2.37),.971,.209)
			world.beam("zinc",joint+Vector3(0,.6,1.973),cap+Vector3(0,0,1.973),.526,.147)
			world.box("coral",cap,Vector3(3.1,2.46,4.11))
			world.box("beacon",cap+Vector3.UP*1.498,Vector3(.52,.57,.521))
			world.box("cool",joint+Vector3(0,.48,2.484),Vector3(1.136,.973,.28))
			# An individual anchorage, ferrule and tendon at every station.
			for tip in [-1.,1.]:
				for i in range(1,13):
					var a=joint.lerp(cap,.134+i*.064)+Vector3(0,0,tip*1.923)
					var b=span_point(z+tip*(6.+i*7.2),s*13.03,.08)
					world.beam("cable",a,b,.143)
					world.beam("zinc",b,b.lerp(a,.045),.286)
					world.beam("slate",a,a.lerp(b,.038),.264)
					world.box("bay",b,Vector3(.788,1.541,1.843))
		world.box("bright",tower+Vector3.UP*19.91,Vector3(29.78,2.57,4.73))
		world.box("bright",tower+Vector3.UP*57.38,Vector3(20.216,2.493,3.73))
		world.box("bay",tower+Vector3.UP*19.86,Vector3(27.24,.96,4.825))
		world.box("zinc",tower+Vector3.UP*18.41,Vector3(26.972,.436,4.815))
		for i in [-1.,1.]:
			world.box("cool",tower+Vector3(0,18.13,i*2.107),Vector3(26.199,.214,.179))

func underpass():
	# Freight crossing over the north leg. Concrete walls and structural beams
	# occlude the sun, with work lamps staying on in all three light presets.
	var roof=Vector3(540,9.11,-411.)
	world.box("concrete",roof,Vector3(39.,1.081,112.))
	world.box("port",roof+Vector3.UP*.91,Vector3(44.65,.89,111.5))
	for s in [-1,1]:
		world.box("concrete",roof+Vector3(13.87*s,-4.84,0),Vector3(2.516,9.907,112.))
		world.box("bay",roof+Vector3(12.551*s,-6.71,0),Vector3(.16,.74,111.894))
		world.box("aqua",roof+Vector3(12.526*s,-6.126,0),Vector3(.143,.24,111.97))
		for h in [4.391,4.724,5.056,5.415]:
			world.box("slate",Vector3(12.508*s+540.,h,-411),Vector3(.275,.186,112.))
		for k in 14:
			var p=Vector3(540,0,-359.-8*k)
			world.box("shadow",p+Vector3(11.948*s,7.21,0),Vector3(.626,1.761,.49))
			world.box("bay",p+Vector3(8.39*s,8.139,0),Vector3(.954,.659,8.))
			world.box("lamp" if k%3 else "cool",p+Vector3(8.39*s,7.784,0),Vector3(.586,.155,6.83))
			world.box("bright",p+Vector3(12.439*s,3.772,0),Vector3(.347,7.54,.313))
			world.box("aqua_lamp",p+Vector3(12.189*s,2.539,0),Vector3(.16,1.062,.138))
			world.box("shadow",p+Vector3(3.55*s,8.22,0),Vector3(6.99,.686,.442))
			world.box("slate",p+Vector3(12.63*s,10.834,0),Vector3(.107,1.57,.107))
			world.box("rail",p+Vector3(12.63*s,11.57,0),Vector3(.107,.114,8.))
			if (k+(1 if s>0 else 0))%2==0:
				var lamp=OmniLight3D.new()
				lamp.light_color=Color("#ffdcab" if k%3 else "#bcdcff")
				lamp.light_energy=13.
				lamp.omni_range=19.1
				lamp.omni_attenuation=1.695
				lamp.light_specular=.344
				lamp.position=p+Vector3(6.391*s,6.48,0)
				lamp.light_size=.487
				lamp.distance_fade_enabled=true
				lamp.distance_fade_begin=76.
				lamp.distance_fade_length=31.
				add_child(lamp)
				tunnel_lamps.append(lamp)
	for z in [-355.,-467.]:
		world.box("bay",Vector3(540,8.84,z),Vector3(31.82,2.05,1.18))
		world.box("bright",Vector3(540,10.02,z),Vector3(34.718,.371,1.226))
		world.box("lamp",Vector3(540,7.748,z),Vector3(24.47,.183,1.017))
		for s in [-1.,1.]:
			world.box("sign",Vector3(540+s*13.351,4.538,z),Vector3(1.99,8.04,1.308))
			for j in 10:
				world.box("yellow",Vector3(540+s*13.328,.916+j*.719,z+.66),Vector3(1.437,.347,.14),Vector3(0,0,s*.335))
		world.lettering("S H I O S A I    /    T E R M I N A L      0  4",Vector3(540,8.891,z+.607),0,1.154)
