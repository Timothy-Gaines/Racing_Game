extends Node3D
## Alpine infield. The lake is inset into the distant terrain only. The
## race surface still uses the physical gradients in Circuit.height_at().
const LAKE=Vector2(390.,106.)
const BASIN=Vector2(54.,75.)
const LEVEL=3.287
const START=Vector2(112.,171.)
const END=Vector2(1134.96,-398.358)
const PORTS=[0.,.14116,.28752,.41308,.54383,.64859,.741,.8796,1.]
const HEIGHTS=[15.97,28.8,35.531,44.747,58.34,68.,85.,115.,149.2]
const LODGES=[Vector2(112,171),Vector2(172,-308),Vector2(451,-318),Vector2(383,19),Vector2(112,85),Vector2(131,83)]
var w
var road
var water=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()
var cabs=[]
var elapsed=0.
var boulders=[[],[],[],[]]
var rock=ShaderMaterial.new()
var lift_axis=(END-START).normalized()
var cross_axis=Vector3(-lift_axis.y,0,lift_axis.x)
var forward=Vector3(lift_axis.x,0,lift_axis.y)

static func shore(p:Vector2) -> float:
	var q=(p-LAKE)/BASIN
	if q.length_squared()>2.65:return 2.
	var a=q.angle()
	return q.length()+.034*sin(a*7.)+.022*sin(a*9.33)+.017*sin(a*13.+1.2)

static func ground(path,p:Vector2) -> float:
	var h=path.height_at(p)-.141
	var d=shore(p)
	if d>1.214:return h
	var cut=lerpf(LEVEL-2.821,LEVEL+.628,smoothstep(.78,1.045,d))
	return lerpf(cut,h,smoothstep(1.003,1.214,d))

static func reserved(p:Vector2) -> bool:
	if shore(p)<1.195:return true
	for k in LODGES:
		if (p-k).abs().x<20. and absf(p.y-k.y)<13.:return true
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p,START,END))<7.1:return true
	if p.x>300. and p.x<458. and p.y>16. and p.y<197.:return true
	return false

func build(world):
	w=world
	road=w.path
	name="Alpine infield"
	rng.seed=345938
	for row in [["granite","#7e7c77",.889,.085],["spruce_beam","#744e39",.79,.017],["tar","#2a2827",.573,.13],["roof_edge","#413a35",.514,.486],["whitewash","#dccdb9",.816,.02],["slate_roof","#48434a",.629,.51],["pine_paint","#164039",.491,.341]]:
		w.register(row[0],w.weathered(row[1],row[2],row[3]))
	w.register("chalet_lamp",w.luminous("#ffd496",1.78))
	w.register("lift_tail",w.luminous("#ed1f16",1.19))
	tarn()
	gondola()
	for k in LODGES.size():lodge(k)
	embankments()

func tarn():
	water.shader=preload("res://water.gdshader")
	water.set_shader_parameter("field",preload("res://assets/mineral.png"))
	water.set_shader_parameter("ripple",preload("res://assets/aggregate.png"))
	water.set_shader_parameter("lake",true)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(water)
	for i in range(30):
		for j in range(144):
			var q=Vector2.from_angle(j*TAU/144.)
			var v=LAKE+q*BASIN*1.126*i/29.
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x,LEVEL,v.y))
			if i:
				var a=i*144+j
				var b=i*144+(j+1)%144
				for k in [a-144,b-144,a,a,b-144,b]:st.add_index(k)
	var mesh=MeshInstance3D.new()
	mesh.name="Reservoir"
	mesh.mesh=st.commit()
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	# Timber jetty and punt. The hull and seating are assembled separately.
	for i in 31:
		var z=31.27+.368*i
		w.box("spruce_beam",Vector3(390,3.881,z),Vector3(2.97,.127,.355))
		if i%4==0:
			for side in [-1.,1.]:
				w.box("tar",Vector3(390+side*1.329,3.016,z),Vector3(.173,2.644,.168))
				w.box("whitewash",Vector3(390+side*1.329,4.322,z),Vector3(.192,.153,.188))
	for side in [-1.,1.]:
		w.box("whitewash",Vector3(393.+side*.946,3.62,40.24),Vector3(.14,.727,3.723),Vector3(0,0,-side*.231))
		w.box("pine_paint",Vector3(393.+side*.979,3.89,40.24),Vector3(.138,.188,3.766))
		w.beam("whitewash",Vector3(393.+side*.949,3.626,42.046),Vector3(393.,3.686,43.862),.17,.671)
	w.box("tar",Vector3(393.,3.4,40.213),Vector3(1.919,.226,3.794))
	for j in 4:w.box("spruce_beam",Vector3(393.,3.78,38.414+j*1.002),Vector3(1.911,.107,.333))
	for j in 195:
		var dir=Vector2.from_angle(rng.randf()*TAU)
		var p=LAKE+dir*BASIN*rng.randf_range(.939,1.098)
		var at=Vector3(p.x,maxf(ground(road,p)-.212,LEVEL-.53),p.y)
		rock_at(at,rng.randf_range(.31,2.71))

func set_time(period:int):
	water.set_shader_parameter("period",period)
	water.set_shader_parameter("sun_axis",w.light.basis.z)
	w.materials.chalet_lamp.emission_energy_multiplier=[.276,1.96,3.225][period]

func lodge(index:int):
	var pos=LODGES[index]
	var center=Vector3(pos.x,road.height_at(pos),pos.y)
	var width=[26.,20.62,23.86,15.641,11.42,14.832][index]
	var levels=[3,2,3,2,1,2][index]
	var peak=levels*3.2+1.291
	var trim="pine_paint" if index%2 else "spruce_beam"
	w.box("granite",center+Vector3.UP*.031,Vector3(width+1.5,2.422,12.44))
	for i in levels:
		var y=1.27+i*3.2
		var last=i==levels-1
		var key=trim if last else "whitewash"
		w.box(key,center+Vector3.UP*(y+1.62),Vector3(width,3.262,11.))
		var n=roundi(width/3.246)
		for side in [-1.,1.]:
			w.box("tar",center+Vector3(0,y,5.968*side),Vector3(width+.37,.236,1.943))
			w.box("spruce_beam",center+Vector3(0,y+1.118,6.772*side),Vector3(width+.23,.155,.089))
			for k in range(n):
				var x=width*((k+.5)/n-.5)
				var box=center+Vector3(x,y+1.571,5.519*side)
				w.box("roof_edge",box,Vector3(2.186,2.059,.316))
				w.box("suite_glass",box+Vector3(0,0,.173*side),Vector3(1.936,1.884,.057))
				w.box("tar",box+Vector3(0,0,.211*side),Vector3(.089,1.899,.075))
				w.box("tar",box+Vector3(0,.452,.222*side),Vector3(1.978,.094,.081))
				for j in range(6):
					w.box(trim,center+Vector3(x+width*(j-2.55)/(n*6.),y+.576,side*6.745),Vector3(width*.133/n,1.144,.136))
			for k in [0,1]:
				var x=side*(width*.5-.028)
				var z=-2.421+k*4.842
				var box=center+Vector3(x,y+1.581,z)
				w.box("tar",box,Vector3(.231,2.021,2.39))
				w.box("suite_glass",box+Vector3(side*.118,0,0),Vector3(.123,1.858,2.172))
				w.box("whitewash",box+Vector3(side*.204,.071,0),Vector3(.066,1.899,.091))
			if last:
				for j in range(7):
					var depth=10.9-j*1.542
					w.box(trim,center+Vector3(side*(width*.5-.297),peak+.248+j*.454,0),Vector3(.597,.497,depth))
				w.box("chalet_lamp",center+Vector3((width*.5+.058)*side,peak+1.216,0),Vector3(.158,.717,1.463))
	for side in [-1.,1.]:
		w.box("slate_roof",center+Vector3(0,peak+1.318,side*3.593),Vector3(width+3.253,.392,8.533),Vector3(.476*side,0,0))
		w.box("roof_edge",center+Vector3(0,peak-.471,side*7.297),Vector3(width+3.364,.243,.23))
		for i in range(0,roundi(width+2.),2):
			var x=i-width*.5-.87
			w.box("roof_edge",center+Vector3(x,peak+1.528,side*3.613),Vector3(.071,.147,8.477),Vector3(.476*side,0,0))
	w.box("roof_edge",center+Vector3.UP*(peak+3.353),Vector3(width+3.486,.378,.541))
	w.box("granite",center+Vector3(-width*.324,peak+3.421,-1.712),Vector3(1.335,3.65,1.077))
	w.box("tar",center+Vector3(-width*.324,peak+5.279,-1.712),Vector3(1.58,.268,1.278))
	if index in [0,1]:
		var nameplate="SUMMIT    EXPRESS" if index==0 else "R I D G E    L O D G E"
		w.box("pine_paint",center+Vector3(0,peak-2.51,6.872),Vector3(12.47,1.474,.236))
		w.lettering(nameplate,center+Vector3(0,peak-2.518,7.01),0,.914)

# Lift path in plan, with parabolic sag between each support. The mesh and
# traveling hangers use this same function so a grip follows the rope.
func cable(t:float,side:float) -> Vector3:
	var a=0
	for k in PORTS.size()-2:
		if t<=PORTS[a+1]:break
		a+=1
	var f=(t-PORTS[a])/(PORTS[a+1]-PORTS[a])
	var length=(PORTS[a+1]-PORTS[a])*START.distance_to(END)
	var sag=f*(1.-f)*length*.096
	var p=START.lerp(END,t)
	return Vector3(p.x,lerpf(HEIGHTS[a],HEIGHTS[a+1],f)-sag,p.y)+cross_axis*(side*3.41)

func gondola():
	var rot=Vector3(0.,-lift_axis.angle(),0.)
	for i in PORTS.size():
		var p=cable(PORTS[i],0.)
		var foot=Vector3(p.x,road.height_at(Vector2(p.x,p.z)),p.z)
		if i==7:foot.y=39.
		if i==0 or i==PORTS.size()-1:
			var base=p-Vector3.UP*2.646
			w.box("pit_beam",base,Vector3(11.,.419,10.252),rot)
			w.box("spruce_beam",base-forward*5.+Vector3.UP*1.632,Vector3(.84,4.033,9.91),rot)
			w.box("pine_paint",base+Vector3.UP*3.91,Vector3(12.73,1.21,11.04),rot)
			w.box("bright",base+Vector3.UP*3.491,Vector3(12.98,.181,11.18),rot)
			if i:
				w.box("granite",p-Vector3.UP*16.278,Vector3(14.67,26.91,13.61),rot)
				w.box("spruce_beam",p-Vector3.UP*5.4,Vector3(15.52,4.95,14.6),rot)
				w.box("windows",p-Vector3.UP*5.32,Vector3(15.73,2.972,14.84),rot)
			continue
		var mid=p-Vector3.UP*1.324
		w.box("granite",foot+Vector3.UP*.544,Vector3(5.87,2.429,5.87),rot)
		for s in [-1.,1.]:
			for z in [-1.,1.]:
				var bottom=foot+(cross_axis*s+forward*z)*2.396
				var top=mid+(cross_axis*s+forward*z)*.926
				var to=foot+(cross_axis*s-forward*z)*2.396
				var to_top=mid+(cross_axis*s-forward*z)*.926
				w.beam("rail",bottom,top,.316)
				w.box("pit_beam",bottom+Vector3.UP*1.779,Vector3(.82,.494,.82),rot)
				for j in 8:
					var f=j/8.
					var u=bottom.lerp(top,f)
					var r=to.lerp(to_top,f+.125)
					w.beam("rail",u,r,.095)
					var q=mid.lerp(foot,1.-f)*2.-to.lerp(to_top,f)
					var d=mid.lerp(foot,.875-f)*2.-r
					w.beam("rail",u,d,.095)
					w.beam("timing_metal",u,q,.118)
		w.box("rail",mid,Vector3(2.791,.621,9.846),rot)
		for s in [-1.,1.]:
			w.beam("timing_metal",mid+cross_axis*4.41*s,mid-Vector3.UP*3.616,.276)
			w.box("pit_beam",mid+cross_axis*3.431*s+Vector3.UP*.759,Vector3(6.1,.463,1.012),rot)
			w.box("lift_tail",mid+cross_axis*4.641*s+Vector3.UP*.58,Vector3(.202,.404,.202))
			for k in 7:
				var wheel=mid+cross_axis*3.419*s+Vector3.UP*1.058+forward*(k-3.)*.822
				w.box("dark",wheel,Vector3(.573,.448,.539),rot)
				w.box("bright",wheel,Vector3(.229,.231,.58),rot)
		w.box("pit_beam",mid+Vector3.UP*.521,Vector3(2.492,.354,2.28),rot)
		w.box("stripe",mid+Vector3.UP*1.103,Vector3(1.809,.811,1.79),rot)
	for s in [-1.,1.]:
		var prev=cable(0,s)
		for j in range(1,185):
			var p=cable(j/184.,s)
			w.beam("timing_metal",prev,p,.075)
			w.beam("dark",prev+Vector3.UP*.12,p+Vector3.UP*.12,.032)
			prev=p
	var shared=[cab_mesh("stripe"),cab_mesh("pit_banner"),cab_mesh("white")]
	for i in 28:
		var node=MeshInstance3D.new()
		node.name="Carrier %02d"%(i+1)
		node.mesh=shared[i%3]
		node.visibility_range_end=810.
		add_child(node)
		cabs.append(node)
	animate(0.)

func cab_mesh(key:String) -> ArrayMesh:
	var points=[Vector2(-.76,-1.27),Vector2(.76,-1.27),Vector2(1.15,-.87),Vector2(1.15,.87),Vector2(.76,1.27),Vector2(-.76,1.27),Vector2(-1.15,.87),Vector2(-1.15,-.87)]
	var mesh=ArrayMesh.new()
	var shape=[[-4.23,.706,"dark"],[-4.,.914,key],[-3.58,1.,key],[-3.35,1.049,"bright"],[-3.286,1.05,"windows"],[-2.022,1.005,"pit_beam"],[-1.931,1.084,"bright"],[-1.71,.93,key],[-1.61,.39,"dark"],[-1.61,.089,"rail"],[-.082,.083,"dark"],[.127,.24,"dark"]]
	var passes={}
	for k in shape.size()-1:
		var code=shape[k][2]
		if not passes.has(code):
			var st=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(w.materials[code])
			passes[code]=st
		var a=shape[k]
		var b=shape[k+1]
		var st=passes[code]
		for j in points.size():
			var verts=[]
			for r in [a,b]:
				for q in [points[j],points[(j+1)%points.size()]]:
					verts.append(Vector3(q.x*r[1],r[0],q.y*r[1]))
			var normal=(verts[2]-verts[0]).cross(verts[1]-verts[0]).normalized()
			for idx in [0,1,2,2,1,3]:
				st.set_normal(normal)
				st.add_vertex(verts[idx])
	if not passes.has("dark"):return mesh
	var fascia=passes["dark"]
	for j in points.size():
		var p=points[j]
		var d=Vector3(p.x,0,p.y)
		var axis=d.normalized().cross(Vector3.UP)*.065
		var corners=[d*1.064-axis-Vector3.UP*3.34,d*1.064+axis-Vector3.UP*3.34,d*1.021-axis-Vector3.UP*2.003,d*1.021+axis-Vector3.UP*2.003]
		for k in [0,1,2,2,1,3]:
			fascia.set_normal(d.normalized())
			fascia.add_vertex(corners[k])
		for q in [Vector2.ZERO,points[(j+1)%points.size()],p]:
			fascia.set_normal(Vector3.DOWN)
			fascia.add_vertex(Vector3(q.x*.706,-4.226,q.y*.706))
	for st in passes.values():st.commit(mesh)
	return mesh

func animate(dt:float):
	elapsed+=dt
	for i in cabs.size():
		var f=fposmod(i/14.+elapsed*.00427,2.)
		var t=f if f<1. else 2.-f
		var s=1. if f<1. else -1.
		cabs[i].position=cable(t,s)
		cabs[i].rotation=Vector3(sin(elapsed*1.19+i)*.032,-lift_axis.angle(),cos(elapsed*.738+i)*.024)
		cabs[i].visible=t>.0058 and t<.994

func rock_at(pos:Vector3,scale_r:float):
	var basis=Basis.from_euler(Vector3(rng.randf_range(-.45,.33),rng.randf()*TAU,rng.randf_range(-.44,.479)))
	var scale_size=Vector3(rng.randf_range(.813,1.23),rng.randf_range(.59,1.12),rng.randf_range(.61,1.09))*scale_r
	var shade=rng.randf_range(.592,1.271)
	var pose=Transform3D(basis.scaled_local(scale_size),pos)
	boulders[rng.randi()%4].append([pose,Color(shade*.99,shade,shade*rng.randf_range(.89,1.089))])

func slab_mesh() -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(rock)
	var points=[]
	var rings=[[-1.,.32],[-.61,.893],[-.071,1.],[.381,.937],[.766,.661],[.87,.281],[.927,0.]]
	var twist=rng.randf_range(-.198,.386)
	for j in rings.size():
		for i in 11:
			var a=TAU*i/11.+twist*j+rng.randf_range(-.112,.122)
			var radius=rings[j][1]*rng.randf_range(.767,1.216)
			var p=Vector3(cos(a)*radius,rings[j][0]+rng.randf_range(-.126,.146),sin(a)*radius)
			if j==rings.size()-1:p=Vector3(.14,1.031,0.)
			points.append(p)
	for j in range(1,rings.size()):
		for i in 11:
			var a=j*11+i
			var b=j*11+(i+1)%11
			for tri in [[a-11,b-11,a],[a,b-11,b]]:
				var n=(points[tri[2]]-points[tri[0]]).cross(points[tri[1]]-points[tri[0]]).normalized()
				if n.length_squared()<.5:continue
				for t in tri:
					st.set_normal(n.lerp(points[t].normalized(),.271).normalized())
					st.add_vertex(points[t])
	return st.commit()

func embankments():
	rock.shader=preload("res://outcrop.gdshader")
	rock.set_shader_parameter("mineral",preload("res://assets/mineral.png"))
	rock.set_shader_parameter("earth",preload("res://assets/verge.png"))
	for section in [[89,141,-1],[229,331,-1],[390,432,-1],[578,639,-1],[686,753,-1],[785,815,1],[921,957,-1],[1240,1283,-1],[1340,1381,-1]]:
		var length=section[1]-section[0]
		for i in range(length):
			var height=.264+sin(PI*i/length)**2
			for j in 3:
				var radius=rng.randf_range(1.36,3.68)*height*(1.+j*.371)
				var offset=15.92+j*4.571+rng.randf_range(.179,2.671)
				var p=road.point(section[0]+i,offset*section[2],-radius*.26+height*j*.818)
				p+=Vector3(rng.randf_range(-.34,.34),-.241,rng.randf_range(-.39,.39))
				if reserved(Vector2(p.x,p.z)):continue
				rock_at(p,radius)
	for batch in boulders:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=slab_mesh()
		mm.instance_count=batch.size()
		for j in batch.size():
			mm.set_instance_transform(j,batch[j][0])
			mm.set_instance_color(j,batch[j][1])
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.layers=128
		add_child(node)
	boulders.clear()
