extends Node
## Five world-facing cameras capture the surroundings for the paint and glass.
## The underside uses an analytic ground return. This deliberately excludes
## the car itself, its contact shadow, and the instruments on other layers.
const DIRECTIONS=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.UP]
const NAMES=["east","west","south","north","zenith"]
const FORMAT=[192,284,448]
var faces=[]
var frame=0
var current_quality=-1
var last_env:Environment
var in_studio=false
var period=-1
var last_position=Vector3(0.,-1000.,0.)
var retake=3
var local_env:Environment
var enabled=false

func build(car):
	name="Reflected environment"
	for i in DIRECTIONS.size():
		var face=SubViewport.new()
		face.name=NAMES[i].capitalize()
		face.render_target_update_mode=SubViewport.UPDATE_DISABLED
		face.size=Vector2i(288,288)
		face.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
		face.positional_shadow_atlas_size=0
		add_child(face)
		var cam=Camera3D.new()
		cam.cull_mask=1|256
		cam.fov=92.5
		cam.near=.109
		cam.far=146.
		face.add_child(cam)
		cam.basis=Basis.looking_at(DIRECTIONS[i],Vector3.BACK if i==4 else Vector3.UP)
		faces.append([face,cam])
	bind_model(car)

func bind_model(car):
	current_quality=-1
	retake=3
	for i in faces.size():
		for m in car.reflective:
			m.set_shader_parameter("scene_"+NAMES[i],faces[i][0].get_texture())

func refresh(vehicle,source:Environment,quality:int,studio:bool,time:int,view:int):
	var at=vehicle.global_position+Vector3.UP*.964
	var changed=period!=time or source!=last_env or in_studio!=studio or current_quality!=quality
	var show=(quality!=0 or studio) and (view!=3 or studio)
	if show!=enabled or changed:
		for m in vehicle.reflective:
			m.set_shader_parameter("has_scene",show)
		enabled=show
		retake=3
	if changed:
		period=time
		current_quality=quality
		last_env=source
		in_studio=studio
		local_env=source.duplicate()
		local_env.ssil_enabled=false
		local_env.ssao_enabled=false
		local_env.ssr_enabled=false
		local_env.glow_enabled=false
		local_env.adjustment_enabled=false
		var dim=maxi(FORMAT[quality],456) if studio else FORMAT[quality]
		for pair in faces:
			pair[0].size=Vector2i(dim,dim)
			pair[0].mesh_lod_threshold=1. if studio or quality==2 else 2.35
			pair[1].environment=local_env
			pair[1].far=32. if studio else (449. if quality==2 else 165.)
	if not enabled:return
	if last_position.distance_squared_to(at)>12.:retake=2
	last_position=at
	if studio and retake<=0:return
	for m in vehicle.reflective:
		m.set_shader_parameter("scene_center",at)
	frame+=1
	for j in faces.size():
		if retake<=0 and quality==1 and ((frame+j)%2!=0 if j<4 else frame%7!=0):continue
		faces[j][1].global_position=at
		faces[j][0].render_target_update_mode=SubViewport.UPDATE_ONCE
	retake=maxi(0,retake-1)
