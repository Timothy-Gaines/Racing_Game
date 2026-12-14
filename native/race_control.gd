extends Node3D
## The time trial has a standing start. Lights are linked to actual movement
## and don't force a countdown. Static prints and lamps each use one batch.
const Timing=preload("res://timing.gd")
var w
var route
var print_mesh=SurfaceTool.new()
var print_count=0
var lamps=ShaderMaterial.new()
var under_way=false
var display=[]
var previous_lap=-1
var previous_record=-1.
var previous_splits=[]
var previous_speed=-1
var speed_caption:Label3D

func build(owner_world):
	w=owner_world
	route=w.path
	name="Race control"
	w.register("timing_metal",w.weathered("#38404a",.38,.732))
	w.register("control_lamp",w.luminous("#ffe6ad",2.58))
	w.register("signal_case",w.finish("#1e2225",.31,.32))
	w.register("timing_board",w.finish("#0c1115",.781,.16))
	start_bridge()
	signals()
	pit_wall()
	pylon()

func print_face(st,center:Vector3,span:Vector3,height:float,tile:int,rows:int,index:int):
	var n=span.normalized().cross(Vector3.UP)
	for q in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2.ONE]:
		st.set_normal(n)
		st.set_uv(Vector2(q.x,(tile+.008+q.y*.984)/rows))
		st.add_vertex(center+span*(q.x-.5)+Vector3.UP*(.5-q.y)*height)
	for k in [0,1,2,1,3,2]:st.add_index(index+k)

func apply_prints(st,atlas:Texture2D,id:String):
	var node=MeshInstance3D.new()
	node.name=id
	var m=w.finish("#f6f6f6",.467,.047)
	m.albedo_texture=atlas
	m.emission_enabled=true
	m.emission=Color.BLACK
	m.emission_texture=atlas
	m.emission_energy_multiplier=.313
	st.set_material(m)
	node.mesh=st.commit()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func start_bridge():
	for s in [-1,1]:
		for dz in [-.67,.67]:
			w.box("rail",Vector3(s*12.09,4.382,-48+dz),Vector3(.28,8.76,.269))
			w.box("timing_metal",Vector3(s*12.09,1.80,-48+dz),Vector3(.482,.17,.463))
		for j in 10:
			var nz=1. if j%2 else -1.
			w.beam("rail",Vector3(s*12.09,1.71+j*.651,-48-.64*nz),Vector3(s*12.09,2.367+j*.651,-48+.64*nz),.123)
		w.box("concrete",Vector3(s*12.09,.85,-48),Vector3(.835,1.71,2.0))
		w.box("signal_case",Vector3(s*12.09,6.271,-48),Vector3(.638,.14,1.912))
		w.beam("timing_metal",Vector3(s*12.09,5.04,-48.42),Vector3(s*10.41,6.21,-48.42),.192)
		w.box("stripe",Vector3(s*12.33,7.499,-48.08),Vector3(.102,2.62,1.661))
		w.flood(Vector3(s*7.16,6.08,-46.565),19.21,17.41,Color("#fff1d8"))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	print_face(st,Vector3(0,7.528,-47.164),Vector3(24.542,0,0),2.416,route.course,3,0)
	print_face(st,Vector3(0,7.528,-48.841),Vector3(-24.542,0,0),2.416,route.course,3,4)
	apply_prints(st,preload("res://assets/gantries.png"),"Enamel")
	w.box("sign",Vector3(0,7.534,-48),Vector3(24.56,2.39,1.535))
	for h in [6.253,8.79]:
		w.box("rail",Vector3(0,h,-48),Vector3(24.68,.128,1.786))
		for z in [-47.075,-48.925]:
			w.box("timing_metal",Vector3(0,h,z),Vector3(24.767,.093,.084))
	for x in range(-12,13,2):
		w.box("dark",Vector3(x,8.941,-48),Vector3(.14,.127,.649))
		w.box("rail",Vector3(x,9.445,-48.328),Vector3(.041,1.25,.047))
		w.box("black",Vector3(x,6.118,-48),Vector3(.068,.154,1.621))
		if abs(x)>2:
			w.box("signal_case",Vector3(x,6.169,-47.358),Vector3(1.743,.167,.322))
			w.box("bulb",Vector3(x,6.074,-47.311),Vector3(1.643,.058,.26))
	for h in [9.511,10.034]:
		w.box("rail",Vector3(0,h,-48.328),Vector3(24.01,.051,.053))
	w.box("timing_metal",Vector3(0,8.934,-48),Vector3(24,.094,1.078))
	# Two narrow track cameras just below the timing bridge.
	for x in [-4.89,5.36]:
		w.box("rail",Vector3(x,5.84,-47.716),Vector3(.098,.872,.091))
		w.box("white",Vector3(x,5.434,-47.586),Vector3(.362,.294,.74),Vector3(.399,0,0))
		w.box("black",Vector3(x,5.281,-47.219),Vector3(.271,.191,.121),Vector3(.399,0,0))

func signals():
	lamps.shader=preload("res://start_led.gdshader")
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(lamps)
	var base=0
	w.box("signal_case",Vector3(0,5.567,-47.785),Vector3(4.65,1.178,.232))
	w.box("rail",Vector3(0,5.564,-47.534),Vector3(4.53,1.074,.342))
	for i in 5:
		var x=(i-2)*.891
		w.box("black",Vector3(x,5.563,-47.317),Vector3(.827,1.123,.356))
		for h in 2:
			var p=Vector3(x,5.293+h*.542,-47.121)
			var rad=.236
			var col=Color(1 if h==0 else 0,i*.25,0)
			st.set_normal(Vector3.BACK)
			st.set_color(col)
			st.set_uv(Vector2(.5,.5))
			st.add_vertex(p)
			for j in 29:
				var a=j*TAU/28.
				var d=Vector3(cos(a),sin(a),0)
				st.set_normal(Vector3.BACK)
				st.set_color(col)
				st.set_uv(Vector2(.5+.5*d.x,.5-.5*d.y))
				st.add_vertex(p+d*rad)
				if j>0:
					for k in [0,j+1,j]:st.add_index(base+k)
				if j<=14:
					var point=p+d*(rad+.027)+Vector3.BACK*.097
					w.box("signal_case",point,Vector3(.063,.029,.28),Vector3(0,0,a+PI*.5))
			base+=30
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	node.name="Grid lamps"
	add_child(node)

func panel(center:Vector3,span:Vector3,h:float,row:int):
	print_face(print_mesh,center,span,h,row,8,print_count*4)
	print_count+=1

func pit_wall():
	var brands=[1,1,0,0,2,2,3,3,7,7,1,1,4,4,0,0,6,6,3,3,1,1,0,0,2,2,7]
	if route.desert:brands=[3,3,7,7,1,1,4,4,2,2,3,3,1,1,0,0,4,4,3,3,2,2,7,7,3,3,4]
	if route.coastal:brands=[5,5,1,1,0,0,6,6,4,4,5,5,3,3,1,1,7,7,0,0,5,5,6,6,3,3,0]
	print_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		w.box("concrete",Vector3(s*11.768,.552,-42),Vector3(.52,1.13,214))
		w.box("rail",Vector3(s*11.63,1.157,-42),Vector3(.37,.063,214))
		for i in 54:
			var z=64-i*4
			w.box("rail",Vector3(s*11.829,2.07,z),Vector3(.079,4.16,.105))
			w.box("rail",Vector3(s*11.636,4.537,z),Vector3(.081,.921,.076),Vector3(0,0,s*.485))
			w.box("timing_metal",Vector3(s*11.814,1.215,z),Vector3(.242,.169,.273))
			if i%2==1:
				var row=brands[(i>>1) if s<0 else 26-(i>>1)]
				panel(Vector3(s*11.433,.579,z),Vector3(0,0,s*7.932),.991,row)
		for h in [1.224,3.001,4.101,4.908]:
			w.box("rail",Vector3(s*(11.424 if h>4.86 else 11.813),h,-42),Vector3(.047,.047,214))
	for i in route.BENDS.size():
		var bend=route.BENDS[i]
		var a=int(bend[2])
		var side=-1 if route.curvature[a]>0 else 1
		if route.bridge(a) or route.in_tunnel(route.samples[a])>.0:continue
		var brand=brands[(i*2+4)%brands.size()]
		for j in 4:
			var start=a-8+j*4
			var v=route.point(start,side*13.151,2.975)
			var u=route.point(start+4,side*13.151,2.975)
			var normal=(u-v).normalized().cross(Vector3.UP)*side
			var forward=(v+u)*.5
			w.beam("timing_metal",v,u,.981,.096)
			w.box("rail",v-Vector3.UP*1.3,Vector3(.081,2.85,.086))
			panel(forward-normal*.091,(v-u)*side*.996,.947,brand)
	apply_prints(print_mesh,preload("res://assets/wall-prints.png"),"Printed panels")

func pylon():
	var origin=Vector3(15.735,0,-114.62)
	var rot=-.456
	var turn=Basis(Vector3.UP,rot)
	for x in [-1.91,1.91]:
		w.box("timing_metal",origin+turn*Vector3(x,8.431,0),Vector3(.323,16.86,.738),Vector3(0,rot,0))
		w.box("stripe",origin+turn*Vector3(x,10.21,.363),Vector3(.086,12.685,.121),Vector3(0,rot,0))
		w.box("concrete",origin+turn*Vector3(x,1.08,0),Vector3(.793,2.172,1.251),Vector3(0,rot,0))
	w.box("signal_case",origin+Vector3.UP*10.13,Vector3(3.739,12.671,.436),Vector3(0,rot,0))
	w.box("white",origin+Vector3.UP*16.291,Vector3(4.158,1.238,1.121),Vector3(0,rot,0))
	w.lettering("A P E X",origin+turn*Vector3(0,16.317,.591),rot,1.047,Color("#192025"))
	for i in 5:
		var y=14.722-2.207*i
		w.box("timing_board",origin+turn*Vector3(0,y-.376,.261),Vector3(3.422,2.151,.059),Vector3(0,rot,0))
		var title=w.lettering(["LAP","LAST","BEST","SPLIT","MPH"][i],origin+turn*Vector3(0,y+.124,.315),rot,.635,Color("#bdc9cf"))
		if i==4:speed_caption=title
		var label=w.lettering("--",origin+turn*Vector3(0,y-.815,.315),rot,1.155 if i==0 or i==4 else .665,Color("#ffc444"))
		label.fixed_size=false
		display.append(label)
		w.box("rail",origin+turn*Vector3(0,y-1.48,.337),Vector3(3.654,.039,.121),Vector3(0,rot,0))
	w.flood(origin+turn*Vector3(-1,11,3),5.22,8.39,Color("#fff6d9"))

func update(sim,timing,profile,in_replay:bool,heat=null):
	var moving=in_replay or sim.moving or sim.speed_kph>2.
	var race=heat!=null and not in_replay
	if race:moving=heat.phase>=heat.LIVE
	lamps.set_shader_parameter("sequence",heat.light_step if race else 5)
	if moving!=under_way:
		under_way=moving
		lamps.set_shader_parameter("live",under_way)
	if sim.pos.length_squared()>154000.:return
	var best:float=heat.entries[0].best if race else profile.best
	if previous_lap!=timing.lap or previous_record!=best or previous_splits!=timing.splits:
		previous_lap=timing.lap
		previous_record=best
		previous_splits=timing.splits.duplicate()
		display[0].text="%02d"%timing.lap
		display[1].text=Timing.clock(timing.last) if timing.last>0. else "--:--.---"
		display[2].text=Timing.clock(best) if best>0. else "--:--.---"
		display[3].text=Timing.clock(timing.splits.back()) if timing.splits else "--:--.---"
	if speed_caption.text!=profile.unit_name():speed_caption.text=profile.unit_name()
	var speed=profile.displayed_speed(sim.speed_kph)
	if speed!=previous_speed:
		display[4].text=str(speed)
		previous_speed=speed
