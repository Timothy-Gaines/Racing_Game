extends Node3D
## A walk-in pit building with individually shuttered garages, a glass
## hospitality gallery, race control and a roof deck. Coordinates use the
## common starting straight shared by the two track plans.
var w
var coast
var glass=ShaderMaterial.new()
var wheel_locations=[]
var rng=RandomNumberGenerator.new()

func build(world):
	w=world
	name="Paddock"
	coast=w.path.coastal
	rng.seed=8189+w.path.course
	glass.shader=preload("res://pavilion.gdshader")
	glass.set_shader_parameter("mineral",preload("res://assets/mineral.png"))
	w.register("suite_glass",glass)
	w.register("pit_floor",w.weathered("#655f5d",.563,.11))
	w.register("pit_stone",w.weathered("#b9b7b2",.74,.081))
	w.register("pit_tarmac",w.weathered("#46474b",.81,.063))
	w.register("pit_ceiling",w.weathered("#646565",.581,.382))
	w.register("pit_beam",w.weathered("#3e4348",.326,.691))
	w.register("pit_steel",w.weathered("#d3d6da",.36,.524))
	w.register("pit_boot",w.finish("#222323",.714))
	w.register("pit_mark",w.weathered("#f4b233",.621,.22))
	w.register("pit_banner",w.finish("#a95013" if w.path.desert else ("#08626a" if coast else "#c93816"),.491,.118))
	w.register("pit_neon",w.luminous("#d3ebfc",1.791))
	w.register("pit_blue",w.luminous("#5297be",.883))
	w.register("pit_relay",w.luminous("#f99c0f",1.182))
	w.box("pit_tarmac",Vector3(-21.027,-.185,-62.211),Vector3(18.4,.362,132.))
	w.box("white",Vector3(-12.87,.001,-61.297),Vector3(.141,.014,132.))
	w.box("pit_stone",Vector3(-25.98,3.366,-65.),Vector3(.776,6.73,80.))
	w.box("pit_floor",Vector3(-20.513,-.061,-65.),Vector3(10.874,.174,80.))
	w.box("pit_ceiling",Vector3(-20.616,4.214,-65.),Vector3(11.418,.486,80.))
	for i in range(11):
		var z=-25.-i*8.
		w.box("pit_stone",Vector3(-20.776,2.081,z),Vector3(10.819,4.171,.239))
		w.box("pit_steel",Vector3(-15.203,2.181,z),Vector3(.496,4.347,.312))
		w.box("pit_beam",Vector3(-14.922,1.012,z),Vector3(.114,1.997,.186))
		w.box("pit_mark",Vector3(-14.879,1.777,z),Vector3(.066,.142,.184))
		w.box("pit_beam",Vector3(-20.933,5.47,z),Vector3(11.422,2.262,.194))
		w.box("bright",Vector3(-14.77,5.447,z),Vector3(.157,2.277,.157))
		if i<10:module(i,z-4.)
	tire_stacks()
	endcap(-24.822,1.)
	endcap(-105.175,-1.)
	roof()
	command()
	stands()

func module(i,z):
	var opened=i in ([0,1,3,6,7,9] if coast else [0,2,3,5,8,9])
	var door=(.73 if i%3 else 2.14) if opened else 3.41
	for side in [-1.,1.]:
		w.box("pit_beam",Vector3(-15.361,1.859,z+3.615*side),Vector3(.346,3.805,.21))
		w.box("pit_mark",Vector3(-14.121,.007,z+3.434*side),Vector3(2.178,.014,.061))
	w.box("pit_beam",Vector3(-15.415,3.539-door*.5,z),Vector3(.116,door,7.263))
	for k in floori(door*6.127):
		w.box("pit_ceiling",Vector3(-15.327,3.432-.16*k,z),Vector3(.072,.044,7.264))
	w.box("pit_boot",Vector3(-15.342,3.517-door,z),Vector3(.154,.076,7.331))
	if opened:workshop(i,z)
	for x in [-22.676,-18.333,-15.363]:
		w.box("signal_case",Vector3(x,3.876,z),Vector3(.469,.172,5.892))
		w.box("pit_neon",Vector3(x,3.769,z),Vector3(.296,.059,5.718))
	w.box("signal_case",Vector3(-14.867,3.809,z),Vector3(.877,.67,7.842))
	w.box("pit_banner",Vector3(-14.408,3.813,z+3.231),Vector3(.093,.641,.971))
	w.lettering("%02d"%(i+1),Vector3(-14.331,3.799,z+3.244),PI*.5,.541)
	var teams=["K A I S E I","C R U X","V O R T E X","K A Z E   R A C I N G","T O M O R I","A P E X    W O R K S"]
	w.lettering(teams[(i+3*int(coast))%6],Vector3(-14.397,3.813,z-.414),PI*.5,.364)
	w.box("white",Vector3(-15.56,4.282,z),Vector3(2.841,.259,7.997))
	w.box("stripe",Vector3(-14.124,4.251,z),Vector3(.089,.137,7.99))
	w.box("suite_glass",Vector3(-15.099,5.48,z),Vector3(.62,2.139,7.821))
	for k in 5:w.box("pit_beam",Vector3(-14.731,5.481,z-3.953+k*1.9765),Vector3(.172,2.226,.083))
	for y in [4.528,5.789,6.471]:w.box("pit_beam",Vector3(-14.714,y,z),Vector3(.183,.082,7.96))
	w.box("pit_stone",Vector3(-20.212,6.829,z),Vector3(13.86,.449,7.993))
	w.box("pit_beam",Vector3(-13.321,6.843,z),Vector3(.147,.403,7.998))
	w.box("pit_neon",Vector3(-13.366,6.594,z),Vector3(.161,.051,7.815))
	if i%2==0:w.flood(Vector3(-10,7.12,z),9.38,21.,Color("#fff0d4"))

func workshop(i,z):
	var b="stripe" if i%3 else "red"
	w.box("dark",Vector3(-25.533,1.449,z),Vector3(.177,2.84,7.537))
	w.box(b,Vector3(-25.41,2.5,z),Vector3(.102,.217,7.414))
	w.box("pit_steel",Vector3(-25.233,1.021,z),Vector3(1.135,.123,6.563))
	w.box("pit_beam",Vector3(-24.79,.512,z),Vector3(.744,1.024,5.843))
	for j in range(-2,3):
		w.box("pit_boot",Vector3(-25.378,1.795,z+j*1.135),Vector3(.275,.717,1.025))
		w.box("pit_blue",Vector3(-25.231,1.795,z+j*1.135),Vector3(.056,.582,.952))
	for j in 2:
		var signz=-1 if j else 1
		var cart=Vector3(-16.671-rng.randf_range(.05,2.134),.512,z+2.674*signz)
		w.box(b,cart,Vector3(1.359,.865,.826))
		w.box("pit_boot",cart+Vector3.UP*.476,Vector3(1.426,.097,.882))
		for k in 5:w.box("pit_steel",cart+Vector3(0,-.309+k*.141,-signz*.421),Vector3(1.25,.036,.076))
		for x in [-.56,.56]:
			for s in [-.31,.31]:w.box("pit_boot",cart+Vector3(x,-.465,s),Vector3(.13,.132,.095))
		w.box("pit_beam",cart+Vector3(0,.914,.22*signz),Vector3(.04,.891,.04))
		w.box("dark",cart+Vector3(0,1.272,.228*signz),Vector3(.884,.551,.09))
		w.box("pit_blue",cart+Vector3(0,1.272,.181*signz),Vector3(.765,.466,.021))
		for k in 2:
			xpile(-15.991-k*1.012-j*3.376,z-signz*2.178,(i+k)%3+2)
	w.box("pit_floor",Vector3(-19.772,.034,z),Vector3(5.684,.024,3.801))
	for side in [-1,1]:
		w.box("white",Vector3(-19.731,.05,z+side*1.52),Vector3(5.322,.01,.081))
	for k in 3:
		w.box("pit_beam",Vector3(-17.361-k*3.41,3.745,z),Vector3(.134,.271,7.811))
		w.box(b,Vector3(-17.32-k*3.41,2.019,z-3.85),Vector3(2.78,.686,.075))

func xpile(x,z,count):
	for j in count:
		wheel_locations.append(Vector3(x,.156+j*.26,z))

func tire_stacks():
	if wheel_locations.is_empty():return
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(w.materials.pit_boot)
	var profile=[Vector2(.205,-.121),Vector2(.31,-.13),Vector2(.337,-.099),Vector2(.339,.103),Vector2(.309,.127),Vector2(.193,.115),Vector2(.205,-.121)]
	for k in 17:
		var a=k*PI*.125
		var n=Vector3(cos(a),0,sin(a))
		for j in profile.size():
			var d=profile[(j+1)%profile.size()]-profile[j-1]
			st.set_normal((n*d.y-Vector3.UP*d.x).normalized())
			st.add_vertex(n*profile[j].x+Vector3.UP*profile[j].y)
			if k and j:
				var t=k*7+j
				for idx in [0,-7,-1,-1,-7,-8]:st.add_index(t+idx)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=st.commit()
	mm.instance_count=wheel_locations.size()
	for i in mm.instance_count:mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,wheel_locations[i]))
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.visibility_range_end=146.
	add_child(node)
	wheel_locations.clear()

func endcap(z,s):
	var rot=0. if s>0. else PI
	w.box("pit_stone",Vector3(-20.868,3.322,z),Vector3(11.448,6.601,.284))
	for k in 12:
		var x=-26.12+k*.953
		w.box("pit_beam",Vector3(x,3.245,z+s*.17),Vector3(.058,6.329,.156))
	for k in 3:
		var x=-24.412+k*3.689
		w.box("suite_glass",Vector3(x,5.52,z+s*.231),Vector3(3.597,1.934,.101))
		w.box("pit_beam",Vector3(x,5.513,z+s*.321),Vector3(.062,1.976,.091))
	w.box("sign",Vector3(-20.936,3.486,z+s*.274),Vector3(11.379,1.746,.225))
	w.lettering("S H I O S A I    /    PIT LANE" if coast else "K A I S E I    /    MOTORSPORT",Vector3(-20.93,3.5,z+s*.436),rot,.764)
	w.box("stripe",Vector3(-20.912,2.578,z+s*.334),Vector3(11.354,.183,.119))
	for k in range(6):
		w.box("pit_beam",Vector3(-25.532+k*1.847,2.139,z+s*.286),Vector3(1.655,.612,.095))
		w.box("suite_glass",Vector3(-25.532+k*1.847,2.139,z+s*.361),Vector3(1.5,.474,.1))
	w.box("pit_steel",Vector3(-20.916,1.117,z+s*.327),Vector3(2.942,2.237,.112))
	for s2 in [-1,1]:
		w.box("pit_beam",Vector3(-20.916+s2*.73,1.17,z+s*.435),Vector3(1.381,2.206,.139))
		w.box("windows",Vector3(-20.916+s2*.73,1.485,z+s*.51),Vector3(1.124,1.186,.092))
		w.box("rail",Vector3(-20.916+s2*.73,1.014,z+s*.62),Vector3(1.068,.043,.13))
	for j in 3:
		w.box("pit_stone",Vector3(-20.913,.096+j*.097,z+s*(1.251-j*.293)),Vector3(3.26,.191,.341))

func roof():
	w.box("pit_ceiling",Vector3(-20.692,7.049,-65.),Vector3(12.35,.152,79.868))
	for x in [-26.552,-13.578]:
		for j in range(33):
			w.box("rail",Vector3(x,7.758,-25.-2.492*j),Vector3(.052,1.407,.052))
		for h in [7.61,7.986,8.417]:
			w.box("rail",Vector3(x,h,-65.),Vector3(.057,.063,80.04))
	for j in 8:
		var z=-28.712-j*10.317
		if z> -69. and z< -44.:continue
		w.box("pit_steel",Vector3(-23.347,7.751,z),Vector3(3.647,1.25,2.923))
		w.box("pit_beam",Vector3(-23.347,8.399,z),Vector3(3.262,.092,2.687))
		for y in range(8):
			w.box("pit_beam",Vector3(-21.511,7.263+.131*y,z),Vector3(.113,.078,2.63))
	for i in range(12):
		var z=-29.68-i*6.37
		if coast:
			w.box("stripe",Vector3(-14.097,7.418,z),Vector3(.644,.411,6.311))
			w.beam("pit_steel",Vector3(-15.73,7.167,z),Vector3(-14.117,9.628,z),.123)
			w.box("pit_beam",Vector3(-15.062,9.587,z),Vector3(2.391,.249,6.311),Vector3(0,0,.116))
		elif i<3 or i>6:
			w.box("pit_banner",Vector3(-15.418,7.109,z),Vector3(2.818,.061,6.272))
			for j in 3:
				w.box("bright",Vector3(-15.496,7.301,z+1.627*(j-1)),Vector3(.71,.363,1.463))
	for s in [-1,1]:
		w.box("pit_beam",Vector3(-20.03,7.361,-65+s*39.81),Vector3(13.34,.692,.15))
		w.box("rail",Vector3(-20.031,8.387,-65+s*39.81),Vector3(12.982,.082,.087))

func command():
	var z=-57.
	var floor_count=3 if coast else 2
	for i in floor_count:
		var h=7.128+i*3.017
		var depth=13.54+i*.379
		var middle=-21.153+i*.486
		w.box("pit_beam",Vector3(middle,h+.273,z),Vector3(12.481,.573,depth+.372))
		w.box("pit_banner",Vector3(middle,h+.401,z),Vector3(12.578,.169,depth+.424))
		w.box("pit_stone",Vector3(middle-.723,h+1.617,z),Vector3(9.94,2.814,depth-.86))
		for s in [-1,1]:
			for k in 2:
				w.box("suite_glass",Vector3(middle+s*5.694,h+1.721,z+depth*(.5*k-.25)),Vector3(.88,2.296,depth*.497))
			w.box("suite_glass",Vector3(middle,h+1.716,z+s*(depth*.5-.174)),Vector3(12.218,2.319,.359))
			for k in 7:
				w.box("pit_beam",Vector3(middle+s*6.143,h+1.719,z+(k/6.-.5)*depth),Vector3(.129,2.362,.121),Vector3(0,0,-.083*s))
				w.box("pit_beam",Vector3(middle+(k-3.)*2.029,h+1.728,z+s*depth*.5),Vector3(.106,2.352,.121),Vector3(.074*s,0,0))
			w.box("pit_beam",Vector3(middle+s*6.178,h+2.386,z),Vector3(.127,.077,depth))
		w.box("pit_steel",Vector3(middle,h+2.967,z),Vector3(13.361,.265,depth+.914))
	for k in range(8):
		var y=7.352+floor_count*3.017+k*.063
		w.box("pit_steel" if k<4 else "pit_beam",Vector3(-20.682,y,z),Vector3(13.512+k*.237,.069,15.361+k*.132))
	var ytop=7.872+floor_count*3.017
	w.box("signal_case",Vector3(-20.671,ytop+.829,z),Vector3(8.922,1.759,11.437))
	w.lettering("R E D    M E S A" if w.path.desert else ("S H I O S A I" if coast else "A L P I N E"),Vector3(-20.582,ytop+.902,z+5.741),0,.972)
	w.lettering("RACE    CONTROL",Vector3(-16.178,ytop+.872,z),PI*.5,1.027)
	for i in range(3):
		var x=-23.111+1.731*i
		var h=4.117+(i%2)*3.832
		w.box("pit_beam",Vector3(x,ytop+h*.5,z),Vector3(.113,h,.122))
		w.box("rail",Vector3(x,ytop+h-.234,z),Vector3(1.271,.054,.053))
		w.box("pit_relay",Vector3(x,ytop+h+.171,z),Vector3(.144,.277,.147))
		if i==1:
			for s in [-1,1]:
				w.beam("rail",Vector3(x+2.94*s,ytop+1.71,z-1.879*s),Vector3(x,ytop+h-1.,z),.033)
	for s in [-1,1]:
		var mast=Vector3(-13.798,ytop-.742,z+s*6.839)
		w.beam("pit_steel",mast,Vector3(-14.774,7.195,z+s*6.884),.244)
		w.beam("pit_beam",mast,Vector3(-14.84,7.195,z+s*4.211),.14)

func stands():
	# Small breaks between concrete sections and cantilevered trusses.
	for i in 14:
		var z=3.-8.*i
		w.box("pit_beam",Vector3(18.421,2.11,z-3.965),Vector3(.159,4.223,.161))
		w.box("pit_stone",Vector3(18.289,3.762,z),Vector3(.236,.637,7.891))
		w.box("pit_banner" if (i/3)%2 else "sign",Vector3(18.183,3.264,z),Vector3(.093,1.779,7.854))
		if i%3==0:w.lettering("G R A N D S T A N D     %02d"%(i/3+1),Vector3(18.104,3.246,z),-PI*.5,.45)
		for y in [4.36,4.882,5.26]:w.box("rail",Vector3(18.549,y,z),Vector3(.058,.059,8.))
		for k in 4:w.box("rail",Vector3(18.57,4.75,z+2.*k-3.985),Vector3(.053,1.104,.061))
		var root=Vector3(29.055,11.02,z-3.71)
		var tip=Vector3(16.646,12.143,z-3.71)
		w.beam("pit_steel",root-Vector3.UP*1.497,tip,.181)
		for k in 9:
			var a=k/9.
			var b=(k+1)/9.
			var start=root.lerp(tip,a)-Vector3.UP*(1.497*(1.-a) if k%2 else .0)
			var end=root.lerp(tip,b)-Vector3.UP*(1.497*(1.-b) if k%2==0 else .0)
			w.beam("rail",start,end,.086)
		w.box("signal_case",Vector3(16.984,12.013,z),Vector3(.494,.211,7.793))
		w.box("bulb",Vector3(16.817,11.917,z),Vector3(.21,.156,6.972))
		if coast:
			w.beam("pit_beam",Vector3(29.72,8.022,z),Vector3(29.79,16.123,z),.295)
			w.beam("pit_steel",Vector3(29.79,16.123,z),Vector3(16.708,12.644,z),.081)
			w.beam("pit_steel",Vector3(29.79,16.123,z),Vector3(23.321,11.998,z),.073)
			w.box("pit_banner",Vector3(29.79,16.117,z),Vector3(.471,.751,.417))
		else:
			w.box("pit_beam",Vector3(30.158,5.471,z),Vector3(.414,10.816,.39))
			w.beam("rail",Vector3(30.158,1.967,z),Vector3(30.158,10.772,z-7.822),.129)
