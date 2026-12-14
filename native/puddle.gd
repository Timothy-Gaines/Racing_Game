extends SubViewport
## Render the actual moving car below the local road plane. The environment
## and distant objects continue to use the main camera's reflections.
var camera=Camera3D.new()
var material:ShaderMaterial
var active=false
var configured=-1
var elapsed=0
var old_transform=Transform3D.IDENTITY
var old_car=Transform3D.IDENTITY
var env=Environment.new()

func build(surface:ShaderMaterial):
	material=surface
	name="Standing water"
	size=Vector2i(448,252)
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	transparent_bg=true
	screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	positional_shadow_atlas_size=0
	camera.cull_mask=2|8|16
	camera.near=.045
	camera.far=101.
	add_child(camera)
	material.set_shader_parameter("mirror_car",get_texture())

func set_time(source:Environment):
	env=source.duplicate()
	env.glow_enabled=false
	env.ssil_enabled=false
	env.ssr_enabled=false
	env.ssao_enabled=false
	env.fog_enabled=false
	camera.environment=env
	configured=-1

func follow(cam:Camera3D,car:Node3D,gradient:Vector2,quality:int,wet:bool,interior:bool,field:bool=false):
	camera.cull_mask=256 if interior else 2|8|16|256
	var at=car.global_position
	var t=cam.get_camera_transform()
	var draw=wet and quality>0 and (field or not interior) and at.distance_squared_to(t.origin)<4665.
	if active!=draw:
		active=draw
		material.set_shader_parameter("planar",draw)
		configured=-1
	if not active:return
	elapsed+=1
	var resize=configured!=quality or elapsed%17==0
	if resize:
		mesh_lod_threshold=2.08 if quality==1 else 1.
		var h=356 if quality==1 else 572
		var aspect=cam.get_viewport().get_visible_rect().size.aspect()
		var wanted=Vector2i(roundi(h*aspect),h)
		if size!=wanted:size=wanted
	var n=Vector3(-gradient.x,1.,-gradient.y).normalized()
	var mirror=Transform3D(Basis(t.basis.x.bounce(n),-t.basis.y.bounce(n),t.basis.z.bounce(n)),at+(t.origin-at).bounce(n))
	material.set_shader_parameter("mirror_source",t.origin)
	camera.global_transform=mirror
	camera.fov=cam.fov
	camera.keep_aspect=cam.keep_aspect
	if not resize and mirror.is_equal_approx(old_transform) and old_car.is_equal_approx(car.global_transform) and elapsed%3!=0:return
	old_transform=mirror
	old_car=car.global_transform
	configured=quality
	render_target_update_mode=SubViewport.UPDATE_ONCE
