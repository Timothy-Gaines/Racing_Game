extends Node3D
## A stand of pines. Boughs are curved strips, each with its own inclination,
## length and tip colour. Trees share one mesh and are culled by grid sector.
var random=RandomNumberGenerator.new()
var bark=StandardMaterial3D.new()
var foliage=ShaderMaterial.new()
var lod=[]
var cells={}
var blocked={}
const TILE=62
const GRID=6
const HEIGHT=12.0

func build(circuit):
	random.seed=82731
	bark.albedo_texture=preload("res://assets/spruce-bark.png")
	bark.albedo_color=Color("#aba595")
	bark.roughness=.95
	bark.cull_mode=BaseMaterial3D.CULL_DISABLED
	foliage.shader=preload("res://needles.gdshader")
	foliage.set_shader_parameter("atlas",preload("res://assets/spruce-tips.png"))
	lod=[tree_mesh(24,8,2),tree_mesh(15,6,1),distant()]
	for i in range(0,circuit.count,3):
		var key=Vector2i((circuit.samples[i]/GRID).floor())
		for x in range(-4,5):
			for z in range(-4,5):
				if x*x+z*z>17:continue
				var slot=key+Vector2i(x,z)
				if not blocked.has(slot):blocked[slot]=[]
				blocked[slot].append(circuit.samples[i])
	var noise=FastNoiseLite.new()
	noise.seed=347
	noise.frequency=.012
	noise.fractal_octaves=3
	for x in range(-24,126):
		for z in range(-86,75):
			var key=Vector2i(x,z)
			var p=(Vector2(key)+Vector2(random.randf_range(.043,.952),random.randf_range(.04,.967)))*GRID
			if preload("res://ridgepark.gd").reserved(p):continue
			if p.x>-44 and p.x<41 and p.y>-162 and p.y<75:continue
			if p.x>-35 and p.x<421 and p.y>-22 and p.y<15:continue
			var n=noise.get_noise_2dv(p)
			var dense=1. if p.x<-35 or p.y<-395 or p.x>614 or p.y>326 else .0
			if n+random.randf_range(-.46,.13)+dense*.33<-.035:continue
			var clear=true
			if blocked.has(key):
				for sample in blocked[key]:
					if sample.distance_squared_to(p)<(16.+4.*maxf(0.,-n))**2:
						clear=false
						break
			if not clear:continue
			var zone=Vector2i((p/TILE).floor())
			var y=circuit.height_at(p)-.224
			var h=random.randf_range(.59,1.43)*clampf(.966+n*.58,.51,1.51)
			if random.randf()<.102:h*=.47
			var radius=h*random.randf_range(.68,1.43)
			var origin=Vector3(p.x,y,p.y)
			var pose=Basis.from_euler(Vector3(random.randf_range(-.054,.054),random.randf()*TAU,random.randf_range(-.084,.084)))
			var tf=Transform3D(pose.scaled_local(Vector3(radius,h,radius)),origin)
			if not cells.has(zone):cells[zone]=[]
			cells[zone].append([tf,Color(random.randf_range(.79,1.24),random.randf_range(.81,1.19),random.randf_range(.73,1.16))])
	for zone in cells:
		var batch=cells[zone]
		for k in 3:
			var data=MultiMesh.new()
			data.transform_format=MultiMesh.TRANSFORM_3D
			data.use_colors=true
			data.mesh=lod[k]
			data.instance_count=batch.size()
			for j in batch.size():
				data.set_instance_transform(j,batch[j][0])
				data.set_instance_color(j,batch[j][1])
			var node=MultiMeshInstance3D.new()
			node.multimesh=data
			node.visibility_range_begin=[0.,126.,249.][k]
			node.visibility_range_end=[126.,249.,1180.][k]
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if k else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if k==2:node.layers=128
			node.visibility_range_begin_margin=2.
			node.visibility_range_end_margin=2.
			add_child(node)
	cells.clear()
	blocked.clear()

func tree_mesh(levels:int,arms:int,sections:int):
	var trunk=SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	trunk.set_material(bark)
	var count=10 if sections>1 else 6
	for i in 5:
		var y=HEIGHT*i*.25
		var r=.209*(1.-.232*i)
		for j in range(count+1):
			var a=TAU*j/count
			var outward=Vector3(cos(a),0,sin(a))
			trunk.set_normal(outward)
			trunk.set_uv(Vector2(float(j)/count,y*.63))
			trunk.add_vertex(outward*r+Vector3.UP*y)
			if i>0 and j>0:
				var idx=i*(count+1)+j
				for d in [0,-count-1,-1,-1,-count-1,-count-2]:trunk.add_index(idx+d)
	var mesh=trunk.commit()
	var leaves=SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.set_material(foliage)
	var base=0
	for level in levels:
		var t=float(level)/levels
		var y=1.17+t*(HEIGHT-1.21)
		var r=(.18+2.89*(1.-t)**.845)*(.78+smoothstep(.0,.26,t)*.22)
		for j in arms:
			var a=(TAU*j/arms)+level*2.401+random.randf_range(-.216,.24)
			var dir=Vector3(cos(a),0,sin(a))
			var side=Vector3(-dir.z,0,dir.x)
			var root_y=y+random.randf_range(-.29,.28)
			var size=r*random.randf_range(.67,1.24)
			var lift=random.randf_range(-.46,.12)+.14*t+.53*t*t*t
			var width=size*(.298 if sections>1 else .454)
			var slope=random.randf_range(-.69,.73)
			var lum=random.randf_range(.55,1.19)*(.68+.52*t)
			for i in range(sections+1):
				var u=float(i)/sections
				var b=size*u
				var h=root_y+b*lift-.105*size*sin(u*PI)
				for s in [-1.,1.]:
					var branch=dir*b+side*s*width
					branch.y=h+slope*width*s
					var bright=lum*lerpf(.43,1.55,u)
					leaves.set_normal((dir*.89+Vector3.UP*.65+side*(s*.31-slope)).normalized())
					leaves.set_color(Color(bright,bright*.965,bright*.92))
					leaves.set_uv(Vector2(u,((level+j*2)%3+.5+s*.489)/3.))
					leaves.add_vertex(branch)
				if i:
					var idx=base+i*2
					for d in [0,-2,-1,0,-1,1]:leaves.add_index(idx+d)
			base+=2*(sections+1)
	return leaves.commit(mesh)

func distant():
	var st=SurfaceTool.new()
	var material=ShaderMaterial.new()
	material.shader=preload("res://grove.gdshader")
	material.set_shader_parameter("spruce",preload("res://assets/spruce-far.png"))
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for j in 3:
		var a=PI*j/3.
		var side=Vector3(cos(a),0,sin(a))
		var forward=side.cross(Vector3.UP)
		var i=0
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2(0,1),Vector2.ONE]:
			st.set_normal(forward)
			st.set_uv(uv)
			st.add_vertex(side*((uv.x-.5)*7.68)+Vector3.UP*((1.-uv.y)*12.785))
			i+=1
		for index in [0,1,2,1,3,2]:st.add_index(index+j*4)
	return st.commit()
