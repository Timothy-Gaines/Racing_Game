extends Node3D
## A small crowd in the main grandstand. The spectators are built once per
## pose and instanced in groups. Their shirt colour and motion are per seat.
var rng=RandomNumberGenerator.new()
var shader=ShaderMaterial.new()
var st:SurfaceTool
var vertex_count:=0
const SHIRTS=["#d14725","#e06533","#f3eee3","#bfc2bc","#e9e9e5","#313843",
	"#202833","#323846","#202630","#435e84","#1f4775","#28739a","#3c7664",
	"#a19374","#b53737","#9e9a91","#ebbf56","#c2d4d9","#425164","#762446"]
const SKIN=["#c4815b","#cd9672","#e1b498","#a7694f","#744834","#deab85"]

func _ready():
	rng.seed=16917
	shader.shader=preload("res://crowd.gdshader")
	var poses=[]
	for i in 8:poses.append(person(i))
	var people=[[],[],[],[],[],[],[],[]]
	for section in 14:
		var attendance=rng.randf_range(.25,.76)
		for row in range(4,14):
			for seat in 12:
				if rng.randf()>attendance:continue
				var origin=Vector3(19.+row*.672-.074,2.24+row*.462+.831,3.-section*8.-3.03+seat*.548)
				var height=rng.randf_range(.891,1.114)
				var scale_person=Vector3(1.,height,rng.randf_range(.829,1.091))
				var turn=rng.randf_range(-.329,.357)
				var tf=Transform3D(Basis(Vector3.UP,turn).scaled_local(scale_person),origin)
				var variant=rng.randi_range(0,7)
				var color=Color(SHIRTS[rng.randi_range(0,SHIRTS.size()-1)]).srgb_to_linear()
				color.a=rng.randf()
				people[variant].append([tf,color])
	for i in poses.size():
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=poses[i]
		mm.instance_count=people[i].size()
		for k in people[i].size():
			mm.set_instance_transform(k,people[i][k][0])
			mm.set_instance_custom_data(k,people[i][k][1])
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.visibility_range_end=152.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func form(o:Vector3,r:Vector3,tint:Color,shirt=false,tilt=0.,wave=0.,detail=6):
	var basis=Basis(Vector3.BACK,tilt)
	var col=tint.srgb_to_linear()
	var n=vertex_count
	vertex_count+=detail*5
	for j in 5:
		var a=(j-2.)*PI*.25
		for k in detail:
			var b=k*TAU/detail
			var dir=Vector3(cos(a)*cos(b),sin(a),cos(a)*sin(b))
			st.set_normal((basis*(dir/r)).normalized())
			st.set_uv(Vector2(1. if shirt else 0.,wave))
			st.set_color(col)
			st.add_vertex(o+basis*(dir*r))
			if j==0:continue
			var p=n+(j-1)*detail
			var x=p+k
			var y=p+(k+1)%detail
			if j!=1:
				for q in [x,y,x+detail]:st.add_index(q)
			if j!=4:
				for q in [x+detail,y,y+detail]:st.add_index(q)

func person(variant:int) -> ArrayMesh:
	vertex_count=0
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(shader)
	var skin=Color(SKIN[(variant*5)%SKIN.size()])
	var hair=Color(["#261b16","#34241b","#716252","#18171a","#a67d47"][variant%5])
	var trousers=Color("#43536c" if variant%3 else "#232936")
	var casual=variant%2==0
	var shirt=Color.WHITE
	var lean=(variant%3)*.117
	var hx=-.057-lean*.317
	form(Vector3(-.014,.094,0),Vector3(.168,.112,.181),trousers)
	form(Vector3(hx*.63,.369,0),Vector3(.129,.322,.218),shirt,true,lean,0.,8)
	form(Vector3(hx,.649,0),Vector3(.075,.122,.081),skin)
	form(Vector3(hx-.02,.791,0),Vector3(.128,.152,.105),skin,false,0.,0.,8)
	form(Vector3(hx+.004,.859,0),Vector3(.138,.112,.118),hair)
	if casual:
		form(Vector3(hx-.02,.889,0),Vector3(.144,.098,.125),shirt,true)
		form(Vector3(hx-.141,.855,0),Vector3(.091,.014,.101),shirt,true)
	for side in [-1.,1.]:
		form(Vector3(-.207,.111,side*.114),Vector3(.22,.079,.079),trousers)
		form(Vector3(-.377,-.075,side*.122),Vector3(.069,.232,.067),trousers,false,-.106)
		form(Vector3(-.428,-.276,side*.12),Vector3(.131,.062,.069),Color("#ababab" if casual else "#16181c"))
		if side>0 and variant in [2,5]:
			form(Vector3(hx-.096,.688,.233),Vector3(.057,.181,.064),shirt,true,.45,.23)
			form(Vector3(hx-.17,.978,.243),Vector3(.049,.202,.048),skin,false,.02,.73)
			form(Vector3(hx-.18,1.187,.259),Vector3(.04,.083,.052),skin,false,-.13,1.)
		else:
			form(Vector3(hx-.045,.423,side*.209),Vector3(.065,.187,.058),shirt,true,-.43)
			form(Vector3(hx-.206,.265,side*.182),Vector3(.148,.053,.048),skin if casual else shirt,not casual,.049)
			form(Vector3(hx-.334,.264,side*.155),Vector3(.071,.043,.056),skin)
	return st.commit()
