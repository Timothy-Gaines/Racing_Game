extends Node3D
## Isolated workshop for previewing setups and examining the finished car.
## The live lap stays suspended. A reflected camera shares the same room and
## mirrors the view across the polished floor without drawing the floor again.
const MINERAL=preload("res://assets/mineral.png")
const Race=preload("res://assets/race.woff")
const Numbers=preload("res://assets/digits.woff")
const POSES=[
	["Front",2.407,.981,8.93,.75],["Profile",1.55,1.055,9.64,.74],
	["Rear",.734,1.275,9.06,.77],["Overhead",2.457,4.11,9.054,.678],
	["Wheel",1.944,.512,3.18,.388],
	["Engine",3.498,2.52,3.199,.767],
	["Detail",2.749,1.956,1.928,.69]]
const VIEWS_V=[
	["Front",2.336,1.185,8.38,.616],["Profile",1.509,.982,9.334,.601],
	["Rear",.789,1.29,8.61,.664],["Overhead",2.477,4.11,8.759,.51],
	["Wheel",1.822,.473,2.991,.356],
	["Engine",-.678,2.781,2.497,.914],["Detail",.739,2.124,1.653,.821]]
var v10=false
var marque:Label3D
var plaques=[]
var engine
var return_pose:=0
var finishes={}
var group={}
var floor_shader=ShaderMaterial.new()
var env=Environment.new()
var capture=SubViewport.new()
var reflected=Camera3D.new()
var pose=0
var layout_dirty=true
var photo=false
var spin=false
var angle=0.
var distance=0.
var height=0.
var target=Vector3.ZERO
var frame=0
var update_pending:=4
var current_quality:=-1

func _ready():
	visible=false
	name="Atelier"
	setup_finish()
	architecture()
	fitout()
	flush()
	lighting()
	slab()

func material(hex:String,rough=.5,metal=0.,glow=0.):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(hex)
	m.metallic=metal
	m.roughness=rough
	if glow>0:
		m.emission_enabled=true
		m.emission=m.albedo_color
		m.emission_energy_multiplier=glow
	return m

func setup_finish():
	var cast=ShaderMaterial.new()
	cast.shader=preload("res://bay_concrete.gdshader")
	cast.set_shader_parameter("mineral",MINERAL)
	finishes={"cast":cast,"steel":material("#323b47",.365,.574),
		"black":material("#202431",.474,.315),"pale":material("#afa99d",.499,.213),
		"silver":material("#878c91",.26,.712),"trim":material("#4b4e53",.39,.466),
		"gate":material("#585858",.373,.33),"teak":material("#ad6847",.532,.074),
		"red":material("#dc3b0c",.379,.312),"white":material("#e5f0ff",.173,.04,4.53),
		"warm":material("#ffe1bb",.18,.04,3.35),"orange":material("#ff6419",.21,.08,3.67),
		"glass":material("#344356",.12,.67,.124),"frost":material("#adb7c4",.226,.167,.157),
		"canopy":material("#202630",.73,.089)}
	for key in finishes:group[key]=[]

func box(kind,p,dims,rot=Vector3.ZERO):
	group[kind].append(Transform3D(Basis.from_euler(rot).scaled_local(dims),p))

func label3(caption,pos,rot,size,tint,numeric=false):
	var txt=Label3D.new()
	txt.text=caption
	txt.font=Numbers if numeric else Race
	txt.font_size=144
	txt.outline_size=0
	txt.pixel_size=size/144.
	txt.modulate=Color(tint)
	txt.position=pos
	txt.rotation.y=rot
	txt.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	txt.alpha_scissor_threshold=.61
	add_child(txt)
	return txt

func flush():
	for key in group:
		var batch=group[key]
		if batch.is_empty():continue
		var data=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.mesh=BoxMesh.new()
		data.mesh.material=finishes[key]
		data.instance_count=batch.size()
		for i in batch.size():data.set_instance_transform(i,batch[i])
		var node=MultiMeshInstance3D.new()
		node.name=key
		node.multimesh=data
		if key in ["white","warm","orange","glass","frost"]:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	group.clear()

func architecture():
	# Concrete shell, continuous lower protection rails and a recessed ceiling.
	for side in [-1,1]:
		box("cast",Vector3(11.1*side,2.78,0),Vector3(.24,5.56,25.4))
		box("cast",Vector3(0,2.78,12.69*side),Vector3(22.33,5.56,.262))
		box("black",Vector3(10.927*side,.228,0),Vector3(.146,.458,25.3))
		box("black",Vector3(0,.228,side*12.426),Vector3(21.95,.458,.31))
		for y in [.122,.402]:
			box("trim",Vector3(10.821*side,y,0),Vector3(.089,.044,25.25))
			box("trim",Vector3(0,y,side*12.224),Vector3(21.65,.044,.088))
		for j in range(-3,4):
			var z=3.57*j
			box("cast",Vector3(side*10.742,2.693,z),Vector3(.486,5.384,.472))
			box("trim",Vector3(side*10.476,1.722,z),Vector3(.044,3.447,.37))
			box("black",Vector3(side*10.425,1.727,z),Vector3(.066,3.435,.204))
			box("warm" if j%2==0 else "white",Vector3(side*10.376,1.905,z),Vector3(.041,2.875,.067))
			for y in [.237,.367,.516]:
				box("black",Vector3(side*10.386,y,z),Vector3(.072,.075,.36))
			# A clerestory and its seals sit above the concrete piers.
			if j<3:
				box("black",Vector3(side*10.693,4.435,z+1.78),Vector3(.512,1.156,3.31))
				for k in 5:
					box("frost" if k!=1 else "glass",Vector3(side*10.413,4.436,z+.546+k*.621),Vector3(.043,1.013,.58))
				for k in 4:
					box("steel",Vector3(side*10.364,4.023+k*.274,z+1.78),Vector3(.052,.036,3.407))
		# One end is the roller door, the other faces an observation room.
		var yaw=PI if side>0 else 0.
		for x in [-9.14,-4.31,4.31,9.14]:
			box("cast",Vector3(x,2.7,12.264*side),Vector3(.371,5.4,.64))
			box("black",Vector3(x,2.22,11.901*side),Vector3(.14,4.39,.187))
			box("white",Vector3(x,2.31,11.795*side),Vector3(.049,3.66,.05))
		if side>0:
			box("black",Vector3(0,2.004,12.23),Vector3(7.71,4.01,.592))
			for k in 33:
				box("gate",Vector3(0,.064+k*.115,11.88),Vector3(7.342,.108,.157))
				box("trim",Vector3(0,.015+k*.115,11.788),Vector3(7.332,.008,.016))
			for x in [-3.76,3.76]:
				box("steel",Vector3(x,2.,11.79),Vector3(.17,4.,.231))
				box("red",Vector3(x,.607,11.655),Vector3(.127,1.214,.05))
			box("black",Vector3(0,3.956,11.764),Vector3(7.78,.47,.407))
			box("warm",Vector3(0,3.747,11.535),Vector3(6.719,.037,.043))
			marque=label3("K A I S E I",Vector3(0,1.998,11.737),yaw,.52,"#989895")
		else:
			box("black",Vector3(0,2.155,-12.051),Vector3(8.012,4.31,.816))
			for k in 9:
				box("glass",Vector3((k-4)*.842,2.281,-11.633),Vector3(.812,2.762,.076))
			for y in [1.21,2.96,3.558]:
				box("steel",Vector3(0,y,-11.566),Vector3(7.712,.046,.056))
			box("orange",Vector3(0,1.214,-11.521),Vector3(7.61,.026,.03))
			label3("A P E X",Vector3(0,2.26,-11.511),yaw,.638,"#ddd9ce")
		plaques.append(label3("34",Vector3(6.767,2.043,12.506*side),yaw,2.25,"#393c40",true))
		label3("M O T O R S P O R T",Vector3(6.781,1.,12.489*side),yaw,.2,"#292c33")
	box("canopy",Vector3(0,5.609,0),Vector3(22.2,.27,25.3))
	for k in range(-6,7):
		var z=k*1.816
		box("black",Vector3(0,5.327,z),Vector3(22.07,.297,.069))
		box("steel",Vector3(0,5.171,z),Vector3(22.12,.058,.236))
	for side in [-1.,1.]:
		for x in [3.912,4.128,9.017]:
			box("trim",Vector3(x*side,5.037,.0),Vector3(.095,.083,24.983))
		# Paired overhead lines with folded returns. Their real shapes are
		# also traced in the clear coat at sub-pixel screen sizes.
		for x in [1.24,3.89,7.644]:
			var p=Vector3(side*x,4.657,.0)
			box("black",p,Vector3(.268,.103,17.71))
			box("white",p-Vector3.UP*.067,Vector3(.129,.034,17.629))
			for z in [-8.,0.,8.]:box("steel",p+Vector3(0,.267,z),Vector3(.023,.486,.024))
		for z in [4.02,8.786]:
			var p=Vector3(0,4.666,z*side)
			box("black",p,Vector3(7.88,.093,.223))
			box("white",p-Vector3.UP*.072,Vector3(7.83,.041,.109))

func fitout():
	# Tool chests, worktop, drawers and a legible emergency exit.
	for s in [-1.,1.]:
		for j in 3:
			var p=Vector3(-9.878,.49,4.89*s+j*1.241*s)
			box("black",p,Vector3(.754,.94,1.222))
			for k in 5:
				var q=p+Vector3(.39,(k-2)*.159,0)
				box("trim" if j==1 else "gate",q,Vector3(.056,.147,1.113))
				box("silver",q+Vector3(.039,.041,0),Vector3(.036,.021,.934))
			box("teak",p+Vector3(0,.499,0),Vector3(.829,.074,1.248))
		box("steel",Vector3(-10.107,1.926,6.134*s),Vector3(.419,.616,3.676))
		box("warm",Vector3(-9.932,1.619,6.134*s),Vector3(.151,.029,3.574))
		# Rolling tool cabinets with recessed pulls under the inspection strip.
		for k in 6:
			var z=(4.589+k*.614)*s
			box("gate",Vector3(-9.877,1.934,z),Vector3(.066,.54,.589))
			box("black",Vector3(-9.828,1.731,z),Vector3(.044,.061,.429))
			box("silver",Vector3(-9.798,1.742,z),Vector3(.024,.019,.392))
			box("trim",Vector3(-10.298,1.311,z),Vector3(.079,.589,.597))
		for y in [1.26,1.39]:
			box("black",Vector3(-10.232,y,6.134*s),Vector3(.044,.035,3.576))
		for k in 8:
			var z=(4.677+k*.127)*s
			box("silver",Vector3(-10.186,1.222,z),Vector3(.028,.215+.01*k,.031))
			for dy in [-1.,1.]:
				box("trim",Vector3(-10.179,1.222+dy*(.105+.005*k),z),Vector3(.039,.048,.059))
		for k in 3:
			var z=(7.001+k*.145)*s
			box("red" if k==1 else "silver",Vector3(-9.738,1.097,z),Vector3(.099,.143,.099))
			box("black",Vector3(-9.738,1.184,z),Vector3(.062,.032,.062))
		for k in 2:
			box("steel",Vector3(-10.396,2.648,(4.833+k*2.637)*s),Vector3(.59,.079,.078))
			box("trim",Vector3(-10.107,2.429,(4.833+k*2.637)*s),Vector3(.053,.448,.056))
		box("black",Vector3(-7.274,1.23,-12.229*s),Vector3(2.133,2.46,.328))
		box("gate",Vector3(-7.274,1.183,-12.042*s),Vector3(1.934,2.364,.065))
		box("silver",Vector3(-7.274,.944,-11.977*s),Vector3(1.714,.073,.061))
		box("frost",Vector3(-7.274,1.78,-11.988*s),Vector3(1.612,.527,.067))
		box("black",Vector3(-7.274,2.731,-12.324*s),Vector3(.661,.237,.465))
		box("warm",Vector3(-7.274,2.731,-12.073*s),Vector3(.594,.175,.055))
		label3("E X I T",Vector3(-7.274,2.729,-12.031*s),0. if s>0 else PI,.118,"#1e292b")
		# Sill and window frame on both personnel doors.
		for dy in [-.28,.28]:box("trim",Vector3(-7.274,1.78+dy,-11.944*s),Vector3(1.688,.039,.063))
		for dx in [-.817,.817]:box("trim",Vector3(-7.274+dx,1.78,-11.944*s),Vector3(.041,.558,.063))
		for dx in [-.888,.888]:box("silver",Vector3(-7.274+dx,.944,-11.917*s),Vector3(.1,.158,.073))

func softbox(at,target,color,power,angle,shadow):
	var l=SpotLight3D.new()
	l.light_color=Color(color)
	l.light_energy=power
	l.light_size=.79 if shadow else .0
	l.light_specular=0.
	l.spot_range=19.
	l.spot_angle=angle
	l.spot_angle_attenuation=.553
	l.spot_attenuation=1.246
	l.shadow_enabled=shadow
	l.shadow_normal_bias=.515
	add_child(l)
	l.position=at
	l.look_at(target)
	return l

func lighting():
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#11151b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#dae6ff")
	env.ambient_light_energy=.247
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.98
	env.adjustment_enabled=true
	env.adjustment_contrast=1.038
	env.adjustment_saturation=.957
	env.ssao_enabled=true
	env.ssao_intensity=2.44
	env.ssao_radius=.47
	env.ssao_detail=.92
	env.glow_enabled=true
	env.glow_hdr_threshold=1.94
	env.glow_intensity=.212
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	softbox(Vector3(3.11,4.378,-2.73),Vector3(-.12,.521,-.34),"#f9f4ed",9.32,49.,true)
	softbox(Vector3(-2.928,4.29,2.467),Vector3(-.03,.69,.24),"#b9d6ff",9.54,51.,false)
	softbox(Vector3(-2.632,3.39,-4.901),Vector3(.21,.483,-.549),"#cad8fb",5.94,47.,false)
	softbox(Vector3(4.547,1.859,1.632),Vector3(.16,.531,-.522),"#c2defa",1.723,47.,false)
	softbox(Vector3(-6.131,2.947,1.95),Vector3(-10.,1.193,4.553),"#fff0d9",2.57,52.,false)
	softbox(Vector3(4.82,2.739,3.067),Vector3(.0,.65,.84),"#fff2d9",4.23,43.,false)
	for s in [-1,1]:
		for x in [-6.6,0,6.6]:
			softbox(Vector3(x,4.21,10.5*s),Vector3(x,1.422,12.51*s),"#ffdbc0",2.36,53.,false)
			softbox(Vector3(8.815*s,3.01,x),Vector3(11.03*s,1.52,x),"#e6ddcc",2.08,56.,false)

func slab():
	capture.size=Vector2i(960,540)
	capture.render_target_update_mode=SubViewport.UPDATE_DISABLED
	capture.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	capture.positional_shadow_atlas_size=0
	add_child(capture)
	reflected.cull_mask=1|2|8
	reflected.environment=env.duplicate()
	reflected.environment.glow_enabled=false
	reflected.environment.ssao_enabled=false
	capture.add_child(reflected)
	var floor_mesh=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.mesh.size=Vector2(23.,27.)
	floor_shader.shader=preload("res://bay_floor.gdshader")
	floor_shader.set_shader_parameter("mineral",MINERAL)
	floor_shader.set_shader_parameter("reflected",capture.get_texture())
	floor_mesh.material_override=floor_shader
	floor_mesh.layers=32
	floor_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)

func release_model():
	if is_instance_valid(engine):
		engine.close()
		engine.free()
	engine=null
	if pose>=5:pose=0
	return_pose=0
	update_pending=9

func fit(car):
	v10=car.v10
	marque.text="S O L I S" if v10 else "K A I S E I"
	for plaque in plaques:plaque.text="17" if v10 else "34"
	car.showcase(true)
	if v10 and not engine:
		engine=preload("res://engine_bay.gd").new()
		engine.install(car)
		engine.rotate_panel(.0)
	update_pending=9

func enter(cam,world,car):
	visible=true
	world.hide()
	get_world_3d().environment=env
	cam.environment=env
	cam.cockpit=false
	cam.set_cull_mask_value(5,false)
	cam.h_offset=0.
	cam.v_offset=0.
	cam.far=58.
	fit(car)
	pose=0
	spin=false
	photo=false
	angle=POSES[0][1]
	frame=0
	set_pose(0,cam,true)

func leave(cam,world,car):
	if not visible:return
	capture.render_target_update_mode=SubViewport.UPDATE_DISABLED
	hide()
	get_world_3d().environment=world.env
	world.show()
	cam.environment=null
	cam.set_cull_mask_value(5,true)
	cam.far=6180.
	cam.snap=true
	cam.zoom=1.
	cam.orbit=0.
	cam.elevation=0.
	cam.h_offset=0.
	cam.dragging=false
	if engine:engine.close()
	car.showcase(false)
	photo=false

func open_hood(car,cam):
	if not engine:
		engine=preload("res://engine_bay.gd").new()
		engine.install(car)
	engine.opened=not engine.opened
	if engine.opened:
		return_pose=pose
		set_pose(5,cam)
	else:set_pose(return_pose if return_pose<5 else 0,cam)

func set_pose(i,cam,snap=false):
	pose=posmod(i,POSES.size() if engine and engine.opened else 5)
	cam.orbit=0.
	cam.elevation=0.
	cam.zoom=1.
	spin=false
	layout_dirty=snap
	update_pending=9

func move(cam,dt,quality,stick):
	if current_quality!=quality or frame%34==0:
		current_quality=quality
		var h=[312,464,660][quality]
		var render_size=Vector2i(roundi(get_viewport().get_visible_rect().size.aspect()*h),h)
		if capture.size!=render_size:
			capture.size=render_size
			update_pending=8
		env.ssao_enabled=quality>0
	if stick.length()>.19:cam.drag(stick*dt*371.)
	if spin:cam.orbit-=dt*.215
	var p=VIEWS_V[pose] if v10 else POSES[pose]
	var step=1. if layout_dirty else 1.-exp(-dt*9.3)
	var focus=Vector3(.774,.338,-1.22) if pose==4 else Vector3(0,p[4],-.08)
	if v10:focus=Vector3(.819,.333,-1.53) if pose==4 else Vector3(0.,p[4],-.237)
	var aspect=get_viewport().get_visible_rect().size.aspect()
	var fov=27.72
	var radius=1.1*p[3]*cam.zoom*((.748 if pose>0 else .689) if photo else 1.)*(1.77778/aspect if aspect<1.77778 else 1.)
	var span=radius*2.*tan(deg_to_rad(fov*.5))
	# The physical camera stays inside the workshop. Only widen the lens
	# beyond this point, including on narrow displays and while zooming out.
	radius=minf(radius,9.469)
	fov=rad_to_deg(2.*atan(.5*span/radius))
	var offset=0. if photo else minf(2.036,.198*span*aspect)
	if pose>=5:
		focus=Vector3(0.,p[4],1.043 if v10 else -1.619)
		var side=wrapf(p[1]-cam.orbit-(0. if v10 else PI),-PI,PI)
		var hidden=smoothstep(1.16,2.211,absf(side))
		var raise=maxf(.0,sin(cam.elevation))
		# Keep the close inspection lens ahead of the open panel. Orbit
		# farther and the camera pulls back for a view of the whole car.
		focus=focus.lerp(Vector3(0.,.897,-.271),hidden)
		radius=maxf(1.276,radius)+hidden*2.949
		fov=lerpf(33.2 if v10 else 35.4,39.3,hidden)
		if not photo:radius+=.25
		offset=0. if photo else .171*radius*aspect
		p=[p[0],p[1],p[2]+.253*raise,p[3],p[4]]
	if v10 and pose<4:
		focus.z=-.216
		offset+=.18*smoothstep(.21,.706,absf(sin(p[1]-cam.orbit))) if photo and pose==0 else .0
	if pose==4:
		cam.orbit=wrapf(cam.orbit,-PI,PI)
		var ease=smoothstep(.48,1.57,absf(cam.orbit))
		focus=focus.lerp(Vector3(0,.53,-.11),ease)
		radius=maxf(radius,lerpf(1.42,3.396,ease))
		if cos(p[1]-cam.orbit)<-.53:radius=maxf(radius,2.49)
	angle=lerp_angle(angle,p[1]-cam.orbit,step)
	if pose<4:radius=maxf(radius,3.369)
	distance=lerpf(distance,radius,step)
	height=lerpf(height,clampf(p[2]+radius*sin(cam.elevation),.235,4.477),step)
	target=target.lerp(focus,step)
	layout_dirty=false
	cam.position=target+Vector3(sin(angle)*distance,0,cos(angle)*distance)
	cam.position.y=height
	cam.look_at(target)
	cam.fov=lerpf(cam.fov,fov,step)
	cam.h_offset=lerpf(cam.h_offset,offset,step)
	var t=cam.get_camera_transform()
	var reflected_t=Transform3D(Basis(t.basis.x.bounce(Vector3.UP),-t.basis.y.bounce(Vector3.UP),t.basis.z.bounce(Vector3.UP)),t.origin.bounce(Vector3.UP))
	if not reflected.global_transform.is_equal_approx(reflected_t):update_pending=2
	reflected.global_transform=reflected_t
	reflected.fov=cam.fov
	reflected.near=.047
	reflected.far=51.
	if update_pending>0 or frame<22:
		capture.render_target_update_mode=SubViewport.UPDATE_ONCE
		update_pending-=1
	frame+=1
