extends Node3D
## Small-scale geometry along the lip of the canyon. Patches are grouped
## spatially so only a short section of stones, scrub and yuccas is drawn.
var circuit
var rng=RandomNumberGenerator.new()
var rocks:=[]
var grasses:=[]
var trees:=[]
var batches:={}
var meshlet:SurfaceTool
var material=StandardMaterial3D.new()
const DUST=Color("#c89b6f")
const SAGE=Color("#8d935c")
const BASAL=Color("#8a5739")

func build(path,rock_material):
	name="Desert scrub"
	circuit=path
	rng.seed=6357
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.863
	for j in 3:
		rocks.append(outcrop(rock_material,j))
		grasses.append(brush(j))
		trees.append(yucca(j))
	for begin in range(95,path.count-64,80):
		for i in range(begin,mini(begin+80,path.count-64)):
			for side in [-1,1]:cluster(i,side)
		flush()

func unit(x=.0,y=1.):
	return rng.randf_range(x,y)

func cluster(i:int,side:int):
	var z=circuit.samples[i]
	var dense=clampf(.77+.53*sin(.057*i+side*11.)+.39*sin(.226*i)-smoothstep(1183.,1611.,z.x)*.38,.11,1.11)
	# Break up abrupt wall-to-floor transitions with deposited fragments.
	if unit()<dense*.391:
		var center=unit(16.42,33.)
		var extent=unit(.45,3.23)
		for k in 6:
			var j=i+rng.randi_range(-4,4)
			var size=extent*pow(unit(.22,1.),2.)
			var d=maxf(13.4+size,center+unit(-3.82,3.82))
			add_item(rocks,circuit.point(j,side*d,-.26),size,unit(.57,1.63),true)
	if unit()<dense*.878:
		var center=unit(12.83,31.3)
		for k in 4:
			var d=maxf(12.71,center+unit(-4.,4.))
			var p=circuit.point(i+rng.randi_range(-3,3),side*d,-.203)
			add_item(grasses,p,unit(.51,1.4),unit(.68,1.14))
	if unit()<dense*.084:
		add_item(trees,circuit.point(i,side*unit(16.34,37.),-.236),unit(.86,1.42),unit(.768,1.31))
	# Isolated grit between the fence and rail. Stay clear of the tires.
	if unit()<.55:
		var p=circuit.point(i,side*unit(11.96,13.4),-.15)
		add_item(grasses,p,unit(.264,.618),unit(.57,.84))

func add_item(meshes:Array,point:Vector3,scale:float,vertical:float,random_pitch=false):
	var mesh=meshes[rng.randi()%meshes.size()]
	if not batches.has(mesh):batches[mesh]=[]
	var rot=Basis(Vector3.UP,unit(-PI,PI))
	if random_pitch:rot=rot.rotated(Vector3.RIGHT,unit(-.364,.32))
	batches[mesh].append(Transform3D(rot.scaled_local(Vector3(scale,vertical*scale,scale)),point))

func flush():
	for m in batches:
		var shapes=batches[m]
		var data=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.mesh=m
		data.instance_count=shapes.size()
		for i in shapes.size():data.set_instance_transform(i,shapes[i])
		var node=MultiMeshInstance3D.new()
		node.multimesh=data
		var stone=m in rocks
		var tall=m in trees
		node.visibility_range_end=646. if stone or tall else 218.
		node.visibility_range_end_margin=23.
		if not tall and not stone:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.layers=128
		add_child(node)
	batches.clear()

func start(m):
	meshlet=SurfaceTool.new()
	meshlet.begin(Mesh.PRIMITIVE_TRIANGLES)
	meshlet.set_material(m)

func tri(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,n:Vector3=Vector3.ZERO):
	if n==Vector3.ZERO:n=(c-a).cross(b-a).normalized()
	if n.length_squared()<.5:return
	meshlet.set_normal(n)
	meshlet.set_color(ca)
	meshlet.add_vertex(a)
	meshlet.set_color(cb)
	meshlet.add_vertex(b)
	meshlet.set_color(cc)
	meshlet.add_vertex(c)

func outcrop(stone,kind:int):
	start(stone)
	var rows=[]
	var count=7+kind
	var phase=unit()
	var length=unit(.66,1.3)
	var skew=unit(-.43,.43)
	for layer in [[-.6,.65],[.11,1.],[.54,.78],[.76,.514],[.86,0.]]:
		var ring=[]
		for j in count:
			var a=phase+float(j)/count*TAU+unit(-.115,.115)
			var size=layer[1]*unit(.756,1.22)
			ring.append(Vector3(size*cos(a)+layer[0]*skew,layer[0]+unit(-.14,.14),length*size*sin(a)) if layer[1]>0. else Vector3(skew*.8,.83,0.))
		rows.append(ring)
	for j in range(1,rows.size()):
		var ca=Color(.42,.31+.152*(j-1),.092)
		var cb=Color(.47,.31+.152*j,.219)
		for k in count:
			var a=rows[j-1][k-1]
			var b=rows[j-1][k]
			var c=rows[j][k-1]
			var d=rows[j][k]
			tri(a,b,c,ca,ca,cb)
			tri(b,d,c,ca,cb,cb)
	return meshlet.commit()

func leaf_ball(center:Vector3,radius:float,total:int,tip:Color,straw=false):
	var angle=unit(-PI,PI)
	for j in total:
		angle+=2.39996
		var side=Vector3(cos(angle),0,sin(angle))
		var u=unit(.017,1.)
		var up=unit(.67,1.44)*(1.-u*.71)
		var delta=side*u*radius+Vector3.UP*up*radius
		var width=side.cross(Vector3.UP)*radius*unit(.024,.089)
		var root=center+side*radius*u*.26
		var halfway=root+delta*.46+Vector3.UP*radius*.083
		var peak=root+delta-Vector3.UP*radius*.114*u
		var tint=tip.lerp(DUST.srgb_to_linear(),unit(.042,.68))*(.772+u*.16)
		var dark=BASAL.lerp(SAGE,unit()).srgb_to_linear()*.388
		var n=(side*.46+Vector3.UP).normalized()
		if not straw:
			tri(root-width*.36,root+width*.36,halfway-width,dark,dark,tint,n)
			tri(root+width*.36,halfway+width,halfway-width,dark,tint,tint,n)
			tri(halfway-width,halfway+width,peak,tint,tint,tip,n)
		else:
			var base=side*unit(.0,.38)*radius
			tri(root+base-width,root+base+width,peak+base,dark,dark,tint,n)

func brush(kind:int):
	start(material)
	var pigment=[Color("#8f9751"),Color("#f2d697"),Color("#abb279")][kind].srgb_to_linear()
	leaf_ball(Vector3(0,-.037,0),[.661,.487,.556][kind],41,pigment,true)
	if kind!=1:
		for j in 3:
			var a=j*TAU/3.
			var p=Vector3(.32*cos(a),-.016,.32*sin(a))
			leaf_ball(p,.38,12,pigment,true)
	return meshlet.commit()

func branch(a:Vector3,b:Vector3,width:float):
	var normal=(b-a).normalized()
	var side=normal.cross(Vector3.FORWARD).normalized()
	for k in 6:
		var dir=side.rotated(normal,k*TAU/6.)
		var next=side.rotated(normal,(k+1)*TAU/6.)
		var ca=Color("#332215").srgb_to_linear()
		var cb=Color("#644429").srgb_to_linear()
		var h=a+dir*width
		var i=a+next*width
		var j=b+dir*width*.74
		var l=b+next*width*.74
		tri(h,i,j,ca,ca,cb,dir)
		tri(i,l,j,ca,cb,cb,dir)

func yucca(kind:int):
	start(material)
	var tip=Color("#969c4e").srgb_to_linear()
	var peak=Vector3(unit(-.29,.23),unit(1.54,2.21),unit(-.21,.146))
	branch(Vector3.DOWN*.26,peak,.224)
	for k in 3+kind:
		var angle=k*2.394+unit(-.4,.4)
		var p=peak*(.526+.37*unit())
		var joint=p+Vector3(cos(angle)*unit(.59,1.24),unit(.33,.89),sin(angle)*unit(.61,.92))
		var edge=joint+(joint-p)*.184+Vector3.UP*unit(.382,.984)
		branch(p,joint,.127)
		branch(joint,edge,.117)
		leaf_ball(edge-Vector3.UP*.1,unit(.387,.57),30,tip)
	var cap=peak+Vector3(0,.761,0)
	branch(peak,cap,.148)
	leaf_ball(cap,.677,44,tip)
	return meshlet.commit()
