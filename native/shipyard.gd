extends Node3D
## Structures are built to scale from beams, slabs, curved hulls and railings.
## All instanced objects use coordinates in the same physical world as the car.
var w
var path
var rng=RandomNumberGenerator.new()
var fronts=[]
var beacon
var blades=[]
var sweep=0.
var current_hour=0
const TAR=-.171
const SEA=-3.74
const CARGO=["navy","coral","clay","port","navy","aqua","ochre","slate","clay","aqua","port","slate"]

func facade(key,color,style):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://facade.gdshader")
	mat.set_shader_parameter("mineral",preload("res://assets/mineral.png"))
	mat.set_shader_parameter("tint",Color(color))
	mat.set_shader_parameter("skin",style)
	fronts.append(mat)
	w.register(key,mat)

func build(parent):
	w=parent
	path=w.path
	rng.seed=46234
	for data in [["glass","#5b7886",0],["sand","#adb1ad",1],["midnight","#445263",0],["limestone","#b7aba0",1],["hangar","#c4c7c6",2],["clay","#aa412e",2],["navy","#254967",2],["ochre","#c28d3d",2],["painted","#6596ac",2]]:
		facade(data[0],data[1],data[2])
	city()
	stackyards()
	industry()
	shipping()
	horizon()

func set_time(period:int):
	current_hour=period
	for mat in fronts:mat.set_shader_parameter("period",period)
	if is_instance_valid(beacon):beacon.visible=period>0

func animate(dt):
	sweep+=dt
	if is_instance_valid(beacon):beacon.rotation.y=sweep*.945
	for i in blades.size():
		var rotor=blades[i]
		rotor.rotation.z+=dt*(.763+.097*(i%4))

func tie(m,a,b,r,d=0.):
	w.beam(m,a,b,r,d)

func box(m,c,s,v=Vector3.ZERO):
	w.box(m,c,s,v)

func top(x,z):
	return path.height_at(Vector2(x,z))+TAR

func cylinder(key,c,height,base,cap=-1.,count=32):
	var m=CylinderMesh.new()
	m.top_radius=base if cap<0. else cap
	m.bottom_radius=base
	m.height=height
	m.radial_segments=count
	m.rings=1
	m.material=w.materials[key]
	var obj=MeshInstance3D.new()
	obj.position=c
	obj.mesh=m
	add_child(obj)
	return obj

func city():
	# The tall business district sits across the strait. Wide gaps between
	# the groups preserve the open eastern horizon from the high bridge.
	district(Vector2(-453,-132),Vector2(339,1521),5,19,0)
	district(Vector2(279,-924),Vector2(1270,393),18,6,1)
	district(Vector2(685,813),Vector2(1632,351),20,5,2)
	for pos in [Vector3(-242,0,-67),Vector3(50,0,-716),Vector3(623,0,628)]:
		mast(pos,1. if pos.x>0 else .87)

func district(center,extent,nx,nz,band):
	box("port",Vector3(center.x,-5.4,center.y),Vector3(extent.x+13.,8.82,extent.y+13.))
	var mass=["glass","sand","midnight","limestone"]
	for i in nx:
		for j in nz:
			var slot=Vector2((i+.5)/nx-.5,(j+.5)/nz-.5)
			var p=slot*extent+center+Vector2(rng.randf_range(-8.,8.),rng.randf_range(-7.,7.))
			var fall=1.-smoothstep(.098,.56,absf(slot.y if not band else slot.x))
			var high=.639+.523*fall
			if band==1:high*=.86
			if band==2:high*=.893
			var near_row=(i==nx-1 if not band else (j==nz-1 if band==1 else j==0))
			var h=rng.randf_range(29.,127.)*high
			if near_row:h*=.573
			if rng.randf()<.089 and not near_row:h*=1.56
			var a=rng.randf_range(21.,44.)
			var b=rng.randf_range(22.,43.)
			var pos=Vector3(p.x,0,p.y)
			var key=mass[rng.randi()%mass.size()]
			box(key,pos+Vector3.UP*(h*.5-1.),Vector3(a,h+2.,b))
			box("zinc",pos+Vector3.UP*h,Vector3(a+.733,1.625,b+.773))
			box("slate",pos+Vector3.UP*(h+2.15),Vector3(a*.644,4.41,b*.59))
			if h>74.:
				var crown=rng.randf_range(.08,.25)*h
				box(key,pos+Vector3.UP*(h+crown*.5),Vector3(a*.808,crown,b*.862))
				box("zinc",pos+Vector3.UP*(h+crown),Vector3(a*.839,1.161,b*.884))
				box("dark",pos+Vector3.UP*(h+crown+1.1),Vector3(a*.48,2.21,b*.39))
				if rng.randf()<.41:
					var peak=h+crown
					box("bright",pos+Vector3.UP*(peak+8.),Vector3(.97,15.94,.91))
					box("beacon",pos+Vector3.UP*(peak+16.43),Vector3(1.38,1.474,1.31))
				for sign_ in [-1.,1.]:
					box("zinc",pos+Vector3(sign_*a*.418,h*.494,b*.513),Vector3(1.12,h,.913))
			elif h>48.:
				box("concrete",pos+Vector3(a*.181,h+5.48,-b*.226),Vector3(4.22,9.61,6.11))
			if near_row:
				for k in range(-2,3):
					var d=pos+(Vector3(22,0,13*k) if band==0 else Vector3(11*k,0,22 if band==1 else -22))
					box("lamp",d+Vector3.UP*2.38,Vector3(.44,3.81,.44))

func mast(pos,scale):
	var origin=Vector3(pos.x,SEA,pos.z)
	cylinder("concrete",origin+Vector3.UP*2.8,9.5,20.,18.,18)
	var p=[]
	for k in 10:
		var y=k*16.
		var r=2.69+16.31*pow(1.-k/9.,2.5)
		var layer=[]
		for i in 4:
			var coord=Vector3(r*[-1,1,1,-1][i],y,r*[-1,-1,1,1][i])
			layer.append(origin+coord*scale)
		p.append(layer)
		if k:
			for i in 4:
				var a=p[k-1][i]
				var b=layer[i]
				var m="coral" if k%2 else "bright"
				tie(m,a,b,1.54)
				tie(m,a,layer[(i+1)%4],.468)
				tie(m,layer[i],p[k-1][(i+1)%4],.477)
				tie(m,layer[i],layer[(i+1)%4],.57)
		if k in [3,6]:
			var hub=origin+Vector3.UP*y*scale
			cylinder("midnight",hub,6.*scale,r*scale+4.,r*scale+5.,14)
			cylinder("coral",hub+Vector3.UP*3.*scale,1.74,r*scale+5.3,-1.,14)
			cylinder("lamp",hub+Vector3.UP*1.39*scale,.536,r*scale+5.23,-1.,14)
	cylinder("cable",origin+Vector3.UP*165.*scale,49.*scale,1.99,.71,10)
	for y in [149,166,181]:
		cylinder("coral",origin+Vector3.UP*y*scale,7.73*scale,2.015,1.615,10)
	box("beacon",origin+Vector3.UP*190.*scale,Vector3(1.89,1.634,1.891))

func stackyards():
	# Nominal 40-foot ISO cargo units, assembled in varied 1–4 high blocks.
	for a in [[47,-289,4,9,4],[-91,-336,4,7,3],[89,-266,3,10,5],[147,-349,4,9,3],
		[259,-437,5,4,3],[293,-159,3,5,2],[363,-316,5,4,3],[499,-509,6,5,5],
		[579,-506,5,5,4],[754,-605,4,5,3],[802,-375,3,6,3],[854,-284,4,5,2],
		[956,-431,4,4,4],[947,246,3,6,3],[734,383,5,5,4],[618,183,3,4,3],
		[598,-76,4,4,2],[373,89,5,6,3],[320,191,3,6,4],[289,326,4,5,2],
		[77,153,6,9,4],[-74,222,4,4,2]]:
		var nx=int(a[2])
		var nz=int(a[3])
		for ix in nx:
			for iz in nz:
				var x=a[0]+(ix-(nx-1)*.5)*13.168
				var z=a[1]+(iz-(nz-1)*.5)*3.1
				if not clear(Vector2(x,z),23.):continue
				if not w.harbor.solid(x,z):continue
				var h=rng.randi_range(1,a[4])
				for k in h:
					var at=Vector3(x,top(x,z)+1.311+2.612*k,z)
					container(at,ix==nx-1 or ix==0,ix==0,iz==0 or iz==nz-1)

func clear(point,radius):
	for i in range(0,path.count,4):
		if point.distance_squared_to(path.samples[i])<radius*radius:return false
	return true

func container(p,ends,left,false_side):
	var key=CARGO[rng.randi()%CARGO.size()]
	box(key,p,Vector3(12.18,2.559,2.452))
	if ends:
		var face=p+Vector3((-1. if left else 1.)*6.124,0,0)
		box("slate",face,Vector3(.073,2.47,2.365))
		for s in [-1.,1.]:
			var end=face+Vector3((-.061 if left else .061),0,s*.586)
			box(key,end,Vector3(.061,2.411,1.117))
			for j in [-1.,1.]:
				box("rail",end+Vector3((-.041 if left else .041),0,j*.324),Vector3(.044,2.35,.039))
	if false_side:
		for y in [-1.223,1.232]:
			box("zinc",p+Vector3.UP*y,Vector3(12.22,.122,2.501))
		box("bright",p+Vector3(-4.89,.737,0),Vector3(1.325,.663,2.49))
		for j in [-1.,1.]:
			box(key,p+Vector3(j*5.991,0,0),Vector3(.217,2.585,2.509))

func shed(x,z,length,width,height,rotation,accent,number):
	var base=Vector3(x,top(x,z),z)
	var rot=Vector3(0,rotation,0)
	var basis=Basis(Vector3.UP,rotation)
	box("hangar",base+Vector3.UP*(height*.494),Vector3(width,height,length),rot)
	box("concrete",base+Vector3.UP*1.161,Vector3(width+.42,2.52,length+.43),rot)
	box(accent,base+Vector3.UP*(height-.424),Vector3(width+.614,1.163,length+.62),rot)
	box("rail",base+Vector3.UP*(height+.245),Vector3(width+1.261,.322,length+1.19),rot)
	var bays=maxi(1,roundi(length/11.71))
	var pitch=length/bays
	for i in bays:
		var dz=(i-(bays-1)*.5)*pitch
		var p=base+basis*Vector3(width*.5,0,dz)
		box("dark",p+basis*Vector3(.163,2.751,0),Vector3(.487,5.923,7.677),rot)
		box("slate",p+basis*Vector3(.422,2.733,0),Vector3(.121,5.472,6.899),rot)
		for j in 11:box("port",p+basis*Vector3(.51,.323+j*.467,0),Vector3(.043,.071,6.88),rot)
		box(accent,p+basis*Vector3(.317,6.152,0),Vector3(1.89,.42,8.28),rot)
		box("lamp",p+basis*Vector3(.969,5.891,0),Vector3(.422,.111,4.94),rot)
		box("zinc",p+basis*Vector3(.31,height*.5,pitch*.49),Vector3(.322,height,.313),rot)
		if height>9.:
			box("midnight",p+basis*Vector3(.104,height-2.471,0),Vector3(.321,1.64,pitch-.54),rot)
			for j in 5:box("zinc",p+basis*Vector3(.241,height-2.471,(j-2)*pitch*.164),Vector3(.071,1.707,.139),rot)
		for dir in [-1.,1.]:
			box("yellow",p+basis*Vector3(1.,.549,dir*3.763),Vector3(.196,1.21,.23),rot)
		if i%2==0:
			box("slate",base+basis*Vector3(-2.,height+1.141,dz),Vector3(6.32,2.543,3.412),rot)
			box("port",base+basis*Vector3(-2.,height+2.467,dz),Vector3(6.414,.154,3.561),rot)
	for sign_ in [-1.,1.]:
		var face=base+basis*Vector3(0,height*.556,sign_*(length*.5+.375))
		box(accent,face,Vector3(width-.376,4.24,.372),rot)
		var tag=w.lettering("T E R M I N A L     "+str(number).pad_zeros(2),face+basis*Vector3(0,0,sign_*.201),rotation+(PI if sign_<0 else 0.),minf(2.641,width*.109))
		tag.visibility_range_end=407.

func crane(pos,yaw,key,hoist=14.):
	# A shore crane is a triangulated portal carrying a moving trolley.
	# Each diagonal and cable has actual thickness at low viewing angles.
	var turn=Basis(Vector3.UP,yaw)
	var angle=Vector3(0,yaw,0)
	var ground=Vector3(pos.x,top(pos.x,pos.y),pos.y)
	for sign_ in [-1.,1.]:
		var truck=ground+turn*Vector3(sign_*9.51,.81,0)
		box("shadow",truck-Vector3.UP*.718,Vector3(.81,.261,53.),angle)
		for j in [-1.,1.]:
			var foot=truck+turn*Vector3(0.,0,j*10.44)
			var knee=ground+turn*Vector3(sign_*5.21,23.29,j*7.86)
			box("slate",foot,Vector3(2.73,1.626,6.7),angle)
			box(key,foot+Vector3.UP*1.311,Vector3(3.018,1.,7.36),angle)
			for i in [-2,-1,1,2]:
				box("shadow",foot+turn*Vector3(0,-.33,i*1.173),Vector3(2.918,1.161,.621),angle)
			tie(key,foot+Vector3.UP*1.21,knee,1.471,1.769)
			tie("cable",foot+Vector3.UP*3.94,knee,1.507,.421)
			tie(key,knee,ground+turn*Vector3(sign_*4.762,38.716,j*7.91),1.21)
			tie(key,knee,ground+turn*Vector3(-sign_*5.21,23.294,j*7.86),2.03,1.89)
			tie(key,knee,ground+turn*Vector3(sign_*4.78,37.88,-j*7.88),.673)
			if j>0:
				tie("yellow",foot+turn*Vector3(.86,2.18,0),knee+turn*Vector3(.84,0,0),.138)
		var side=ground+turn*Vector3(sign_*4.69,38.55,0)
		box(key,side+turn*Vector3(0,0,-7.89),Vector3(1.454,1.523,92.15),angle)
		box(key,side+turn*Vector3(0,3.46,-7.89),Vector3(.876,1.18,92.11),angle)
		tie(key,side+turn*Vector3(0,1.45,5.91),side+Vector3.UP*25.6,.967)
		tie(key,side+turn*Vector3(0,1.45,-7.96),side+Vector3.UP*25.6,.967)
		tie("bright",side+Vector3.UP*23.42,side+Vector3.UP*26.69,1.159)
		box("beacon",side+Vector3.UP*27.21,Vector3(.536,.48,.529))
		for v in [-53.,-36.,-23.,24.,37.]:
			tie("cable",side+Vector3.UP*25.41,side+turn*Vector3(0,4.,v),.221)
		for k in 23:
			var a=side+turn*Vector3(0,0,-53.781+4*k)
			tie(key,a+Vector3.UP*(3.46 if k%2 else 0.),a+turn*Vector3(0,0 if k%2 else 3.46,4.),.355)
			if k%4==0:
				box("bright",a+turn*Vector3(-4.678*sign_,0,0),Vector3(8.984,.812,.719),angle)
				box("lamp",a+Vector3.DOWN*.899,Vector3(.862,.337,1.277),angle)
		var machine=side+turn*Vector3(-sign_*4.61,3.691,31.76)
		box("hangar",machine,Vector3(9.519,7.031,10.871),angle)
		box(key,machine+Vector3.UP*3.226,Vector3(10.638,.945,11.22),angle)
	var lift=ground+turn*Vector3(0,37.28,-30.54)
	box("zinc",lift,Vector3(10.55,2.42,9.67),angle)
	var cabin=lift+turn*Vector3(3.171,-3.18,1.117)
	box("yellow",cabin,Vector3(2.863,4.148,3.451),angle)
	box("windows",cabin-Vector3.UP*.165,Vector3(2.953,2.331,3.603),angle)
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var p=lift+turn*Vector3(x*1.339,0,z*4.31)
			tie("shadow",p,p-Vector3.UP*hoist,.092)
	box("yellow",lift-Vector3.UP*hoist,Vector3(3.617,.89,12.26),angle)
	if hoist>16.:box("clay",lift-Vector3.UP*(hoist+1.651),Vector3(2.483,2.54,12.184),angle)

func silo(x,z,r,h,belt):
	var p=Vector3(x,top(x,z),z)
	cylinder("hangar",p+Vector3.UP*h*.5,h,r,-1.,24)
	cylinder("concrete",p+Vector3.UP*.413,1.56,r+.326,-1.,24)
	cylinder("zinc",p+Vector3.UP*(h+.131),.69,r+.368,-1.,24)
	for q in [h*.72,h*.84]:
		cylinder(belt,p+Vector3.UP*q,h*.079,r+.134,-1.,24)
	cylinder("port",p+Vector3.UP*(h+.837),1.14,r,.721,24)
	cylinder("zinc",p+Vector3.UP*(h+1.789),1.436,.776,-1.,12)
	for v in [-1.,1.]:
		tie("rail",p+Vector3(v*.588,0,r+.33),p+Vector3(v*.588,h+2.,r+.33),.091)
	for k in range(1,roundi(h/.534)+4):
		box("yellow",p+Vector3(0,.534*k,r+.381),Vector3(1.382,.091,.091))

func industry():
	for args in [[-54,-238,142,33,12.64,0,"bay",1],[202,-301,69,44,16.1,-PI*.5,"coral",2],
			[318,-202,97,35,11.75,-PI*.5,"aqua",3],[601,-419,86,49,15.82,PI,"bay",4],
			[504,-431,76,29,13.1,0.,"coral",5],[698,-463,132,43,14.72,-PI*.5,"bay",6],
			[846,-343,69,24,9.71,.0,"aqua",7],[944,346,99,38,14.2,PI,"coral",8],
			[359,173,94,47,12.673,0.,"bay",9],[111,53,111,61,17.9,PI,"aqua",10],
			[202,311,122,46,12.2,PI*.5,"bay",11]]:
		shed.callv(args)
	for def in [[-94,-422,-.55,"coral",10.],[-49,-428,0.,"aqua",16.9],[102,-444,0.,"coral",18.42],[190,-441,0.,"coral",13.248],
			[403,-324,.143,"aqua",18.89],[602,-592,0.,"coral",22.16],[678,-592,0.,"coral",15.41],
			[761,-592,0.,"coral",24.],[509,-64,-.183,"aqua",9.61],[594,-64,.0,"coral",17.26],
			[701,121,-1.571,"aqua",16.],[697,208,-1.571,"coral",13.],[321,486,PI,"aqua",17.],
			[211,483,PI,"coral",16.],[216,139,.0,"coral",23.]]:
		crane(Vector2(def[0],def[1]),def[2],def[3],def[4])
	for p in [Vector2(112,-190),Vector2(671,-349),Vector2(538,101),Vector2(119,231),Vector2(287,213),Vector2(24,-437)]:
		for s in [-1.,1.]:
			silo(p.x+12*s,p.y,9.218,21.337,"coral" if s<0 else "bay")
		tie("slate",Vector3(p.x+12,22.01,p.y),Vector3(p.x-12,22.01,p.y),.583,2.21)
	for z in range(-455,-361,18):
		box("clay" if z%3 else "navy",Vector3(540,11.271,z),Vector3(12.14,2.539,2.534))
	for i in range(3):
		var p=Vector3(97+i*36,0,-86)
		cylinder("bright",p+Vector3.UP*27.5,55,3.746,2.39)
		for y in [31,41,51]:cylinder("coral",p+Vector3.UP*y,4.81,3.19-.033*(y-31),-1.,14)
		cylinder("shadow",p+Vector3.UP*55.,1.64,2.665,-1.,14)
		box("beacon",p+Vector3.UP*56.14,Vector3(.641,.6,.653))

func shipping():
	freighter(Vector3(633,SEA,-655),1.075,"bay")
	freighter(Vector3(634,SEA,-123),.797,"clay")
	freighter(Vector3(1112,SEA,2),1.291,"navy")
	freighter(Vector3(179,SEA,-526),.768,"clay")
	freighter(Vector3(348,SEA,563),.814,"bay")
	freighter(Vector3(-195,SEA,-344),.773,"navy")
	lighthouse(Vector3(1003,SEA,323.))
	lighthouse(Vector3(459,SEA,-588.))

func freighter(p,s,key):
	# Loft a plumb stern into a raised, flared bow around a flat working deck.
	var stations=[[-86.,4.71,1.39],[-80.,11.83,1.23],[-64.,14.34,.41],[-49.,14.38,0.],[33.,14.38,0.],[59.,13.84,.417],[72.,10.53,1.82],[83.,6.36,3.67],[89.,.082,4.23]]
	for finish in ["coral",key,"bright"]:
		var ledge=[-.36,1.8] if finish=="coral" else ([1.8,9.156] if finish==key else [9.156,9.61])
		var part=SurfaceTool.new()
		part.begin(Mesh.PRIMITIVE_TRIANGLES)
		part.set_material(w.materials[finish])
		for side in [-1.,1.]:
			for i in range(1,stations.size()):
				for order in [0,1,2,1,3,2]:
					var d=stations[i-1+order%2]
					var h=ledge[0 if order<2 else 1]
					var v=h/9.61
					part.add_vertex(p+Vector3(d[0]-(1.-v)*maxf(0.,d[0]-45.)*.221,h+d[2]*v,d[1]*side*(.925+.075*v))*s)
		part.generate_normals()
		var node=MeshInstance3D.new()
		node.mesh=part.commit()
		add_child(node)
	box("shadow",p+Vector3(-6,5,0)*s,Vector3(136.,8.77,26.737)*s)
	box("hangar",p+Vector3(-57,15.,0)*s,Vector3(17.362,14.71,22.73)*s)
	for k in 4:
		box("zinc",p+Vector3(-55.4,12.48+2.47*k,0)*s,Vector3(15.,1.22,23.)*s)
	box("bright",p+Vector3(-56,24,0)*s,Vector3(12.31,5.,32.412)*s)
	box("windows",p+Vector3(-56,24.795,0)*s,Vector3(12.521,1.698,32.772)*s)
	box("coral",p+Vector3(-56,26.71,0)*s,Vector3(13.39,.79,33.05)*s)
	box("shadow",p+Vector3(-69,17.67,0)*s,Vector3(6.73,17.924,9.11)*s)
	box(key,p+Vector3(-69,21.,0)*s,Vector3(6.764,5.488,9.163)*s)
	for i in range(-3,5):
		for j in range(-4,5):
			for k in rng.randi_range(2,5):
				var at=p+Vector3(12.63*i,10.686+k*2.694,j*2.781)*s
				box(CARGO[rng.randi()%CARGO.size()],at,Vector3(12.209,2.61,2.548)*s)
	for i in [-56,73]:
		var start=p+Vector3(i,12.,0)*s
		tie("bright",start,start+Vector3.UP*29.*s,.467*s)
		for j in range(3):
			var arm=start+Vector3.UP*(19.+2.71*j)*s
			tie("cable",arm+Vector3.BACK*4.341*s,arm-Vector3.BACK*4.341*s,.237*s)
		box("beacon",start+Vector3.UP*29.*s,Vector3(.83,.91,.84))

func lighthouse(pos):
	cylinder("concrete",pos+Vector3.UP*1.1,7.74,13.51,11.41)
	cylinder("shadow",pos+Vector3.UP*5.16,1.91,9.31)
	for i in 6:
		cylinder("bright" if i%2 else "coral",pos+Vector3.UP*(7.81+3.55*i),3.575,5.472-.331*i,5.472-.331*(i+1))
	cylinder("dark",pos+Vector3.UP*27.756,1.816,5.731)
	cylinder("lamp",pos+Vector3.UP*30.641,4.344,2.861)
	cylinder("coral",pos+Vector3.UP*34.221,3.121,4.161,.171)
	for k in 16:
		var a=TAU*k/16.
		box("zinc",pos+Vector3(cos(a)*3.,30.6,sin(a)*3.),Vector3(.229,4.871,.229))
	if not beacon:
		beacon=SpotLight3D.new()
		beacon.position=pos+Vector3.UP*30.631
		beacon.light_color=Color("#ffdfb0")
		beacon.spot_angle=8.4
		beacon.spot_range=217.
		beacon.light_energy=11.6
		beacon.light_specular=.24
		beacon.spot_attenuation=.539
		add_child(beacon)

func horizon():
	# Offshore turbines have articulated three-bladed rotors and tapered towers.
	for idx in range(11):
		var p=Vector3(1291+66*(idx%3),SEA,-587.+idx*107.)
		cylinder("concrete",p,9.75,6.1)
		cylinder("cable",p+Vector3.UP*39.,79.,3.342,1.654,13)
		box("bright",p+Vector3.UP*79.,Vector3(11.6,4.927,4.86),Vector3(0,-.151,0))
		box("beacon",p+Vector3.UP*82.346,Vector3(.94,.949,.931))
		var rotor=Node3D.new()
		rotor.position=p+Vector3(-6.37,79.,-.832)
		rotor.rotation.y=-1.362
		rotor.rotation.z=rng.randf_range(0.,TAU)
		add_child(rotor)
		blades.append(rotor)
		var shape=SurfaceTool.new()
		shape.begin(Mesh.PRIMITIVE_TRIANGLES)
		shape.set_material(w.materials.bright)
		for arm in 3:
			var turn=Basis(Vector3.BACK,TAU*arm/3.)
			var profile=[[.0,.0,.96],[6.,.15,1.73],[14.,.0,1.36],[26.,-.55,.817],[37.,-2.15,.232]]
			for k in range(1,profile.size()):
				for o in [0,1,2,1,3,2]:
					var row=profile[k-1+o%2]
					shape.add_vertex(turn*Vector3(row[1]+row[2]*(1 if o<2 else -1),row[0],.107*row[1]))
		shape.generate_normals()
		var obj=MeshInstance3D.new()
		obj.mesh=shape.commit()
		rotor.add_child(obj)
