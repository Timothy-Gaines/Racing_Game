extends Node3D
## Marshalling areas, flag poles, catch fencing and corner-specific reference points.
var world
var path
var rng=RandomNumberGenerator.new()
var wire=ShaderMaterial.new()
var flags=[]
var flag_mesh=PlaneMesh.new()
var BENDS:Array

func build(parent):
	world=parent
	path=world.path
	BENDS=path.BENDS
	rng.seed=2218
	wire.shader=preload("res://fence.gdshader")
	for side in [-1.,1.]:
		world.ribbon(wire,-32,74,side*11.806,side*11.806,1.175,4.11)
		world.ribbon(wire,-32,74,side*11.806,side*11.421,4.11,4.936)
	var zones=[[124,194,-1],[269,354,-1],[395,450,1],[588,652,-1],[817,881,1],[918,973,-1],[1082,1160,1],[1238,1321,-1]]
	if path.coastal or path.desert:
		zones=[]
		for b in BENDS:
			zones.append([maxi(80,b[0]-15),b[2]+17,-1 if path.curvature[b[2]]>0 else 1])
	for row in zones:
		catch_net(row[0],row[1],row[2])
	for i in BENDS.size():
		var data=BENDS[i]
		var side=-1 if path.curvature[data[2]]>0 else 1
		for dist in range(50,data[1]+1,50):
			board(data[0]-roundi(dist/path.STEP),side,str(dist))
		for j in range(-3,4,2):chevron(data[2]+j*4,side)
		if i%2==0:marshal_post(data[2]+10,side)
	flag_mesh.size=Vector2(2.91,1.706)
	flag_mesh.orientation=PlaneMesh.FACE_Z
	flag_mesh.subdivide_width=26
	flag_mesh.subdivide_depth=5
	for tint in [("#0e9caf" if path.coastal else "#e74115"),"#161d28","#eee9e3"]:
		var m=ShaderMaterial.new()
		m.shader=preload("res://flag.gdshader")
		m.set_shader_parameter("cloth",Color(tint))
		if flags.size()==2:m.set_shader_parameter("logo",Color("#08626a" if path.coastal else "#eb4619"))
		flags.append(m)
	for id in 9:
		flag(Vector3(-15.,0.,21-id*4.514),id%3,8.21+(id%2)*.32)
	for id in 13:flag(Vector3(16.778,12.37,3-id*8.0),id%3,3.43)
	for b in BENDS:
		var i=b[2]-7
		for j in 3:flag(path.point(i+j*4,-15 if path.curvature[i]>0 else 15),j,6.35)

func catch_net(a,b,side):
	world.ribbon(wire,a,b,side*11.929,side*11.929,.713,3.663)
	world.ribbon(wire,a,b,side*11.929,side*11.521,3.663,4.26)
	for h in [.995,2.68,3.625,4.21]:
		var x=11.932 if h<4. else 11.55
		world.ribbon(world.materials.rail,a,b,x*side,x*side,h,h+.031)
	for i in range(a,b+1,3):
		var yaw=-path.right[i].angle()
		world.box("rail",path.point(i,side*11.924,1.86),Vector3(.085,3.74,.088),Vector3(0,yaw,0))
		world.box("rail",path.point(i,side*11.722,3.954),Vector3(.073,.762,.075),Vector3(0,yaw,side*.59))

func board(i,side,number):
	var p=path.point(i,12.17*side,1.665)
	var yaw=-path.right[i].angle()
	world.box("dark",p,Vector3(1.74,1.041,.117),Vector3(0,yaw,0))
	var forward=Vector3(sin(yaw),0,cos(yaw))
	world.box("white",p+forward*.062,Vector3(1.67,.97,.027),Vector3(0,yaw,0))
	world.box("rail",p-Vector3.UP*.827,Vector3(.099,1.72,.079))
	var text=world.lettering(number,p+forward*.093,yaw,.828,Color("#15171a"))
	text.visibility_range_end=252.

func chevron(i,side):
	var p=path.point(i,side*12.34,1.561)
	var yaw=-path.right[i].angle()-side*.71
	var offset=Vector3(sin(yaw),0,cos(yaw))
	world.box("rail",p-Vector3.UP*.677,Vector3(.082,1.8,.083))
	world.box("sign",p,Vector3(1.341,1.174,.1),Vector3(0,yaw,0))
	for d in [-1,1]:
		world.box("stripe",p+offset*.059+Vector3.UP*d*.205,Vector3(.68,.196,.025),Vector3(0,yaw,side*d*.72))

func flag(origin,index,height):
	var pole=CylinderMesh.new()
	pole.height=height
	pole.top_radius=.026
	pole.bottom_radius=.047
	pole.radial_segments=7
	pole.rings=1
	pole.material=world.materials.rail
	var post=MeshInstance3D.new()
	post.mesh=pole
	post.position=origin+Vector3.UP*height*.5
	add_child(post)
	var node=MeshInstance3D.new()
	node.mesh=flag_mesh
	node.material_override=flags[index]
	node.rotation.y=.631
	node.position=origin+Vector3(1.215,height-1.02,-.886)
	node.visibility_range_end=217.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(node)

func marshal_post(i,side):
	var pos=path.point(i,side*16.5)
	var rot=-path.right[i].angle()-side*PI*.5
	var turn=Basis(Vector3.UP,rot)
	for x in [-1,1]:
		for z in [-1,1]:
			world.box("bright",pos+turn*Vector3(1.117*x,2.227,1.014*z),Vector3(.111,4.683,.111),Vector3(0,rot,0))
	world.box("stripe",pos+Vector3.UP*4.647,Vector3(2.957,.217,2.863),Vector3(0,rot,0))
	world.box("white",pos+Vector3.UP*1.977,Vector3(2.316,1.385,2.17),Vector3(0,rot,0))
	world.box("windows",pos+Vector3.UP*3.632,Vector3(2.143,1.967,2.032),Vector3(0,rot,0))
	world.box("dark",pos+Vector3.UP*1.283,Vector3(2.791,.19,2.61),Vector3(0,rot,0))
	world.lettering("POST "+str(i).pad_zeros(3),pos+turn*Vector3(0,2.074,1.112),rot,.39,Color("#242832"))
