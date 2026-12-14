extends Node3D
## Live cockpit screens share a single reference to the active simulation.
var screens=[]
var mirrors=[]
var v10:=false
var active:=false

func _init(model:int=0):
	v10=model==1
var mirror_frame:=0

func _ready():
	var fill=OmniLight3D.new()
	fill.light_cull_mask=24
	fill.light_color=Color("#e4efff")
	fill.light_energy=.375
	fill.light_specular=.12
	fill.omni_range=1.84
	fill.position=Vector3(.125,1.16,.175)
	add_child(fill)
	if v10:
		fill.position=Vector3(.178,1.016,-.315)
		fill.light_energy=.441
		panel(Vector2i(1200,480),Vector3(.362,.676,-.707),Vector2(.362,.143),false)
		panel(Vector2i(512,187),Vector3(0.,.719,-.841),Vector2(.212,.078),true)
		var m=Vector3(.061,1.05,-.642)+Basis.from_euler(Vector3(.102,.31,0.))*Vector3(0.,0.,.0174)
		mirror(m,Vector2(.221,.052),.31,0.)
	else:
		panel(Vector2i(1200,480),Vector3(.362,.807,-.292),Vector2(.362,.145),false)
		panel(Vector2i(512,187),Vector3(0,.861,-.419),Vector2(.203,.066),true)
		mirror(Vector3(.065,1.208,-.259),Vector2(.221,.056),.196,0.)
	# Glancing across the passenger seat reveals a third working mirror.
	var side=1.041 if v10 else .984
	mirror(Vector3.ZERO,Vector2.ONE,0.,side)
	mirror(Vector3.ZERO,Vector2.ONE,0.,-side)
	visible=false
	update_state(false)

func flat(screen,size_m,pos,rot):
	var surface=MeshInstance3D.new()
	var shader=StandardMaterial3D.new()
	shader.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shader.albedo_texture=screen.get_texture()
	shader.albedo_color=Color(.87,.87,.87)
	shader.cull_mode=BaseMaterial3D.CULL_DISABLED
	shader.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	surface.mesh=QuadMesh.new()
	surface.mesh.size=size_m
	surface.material_override=shader
	surface.position=pos
	surface.rotation=rot
	surface.layers=2
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	return surface

func panel(res,pos,dimensions,aux):
	var viewport=SubViewport.new()
	viewport.size=res
	viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var screen=preload("res://instruments.gd").new()
	screen.size=res
	screen.aux=aux
	viewport.add_child(screen)
	screens.append([viewport,screen])
	flat(viewport,dimensions,pos,Vector3(.0 if aux and v10 else -.107,0,0))

func mirror(pos,dimensions,angle,offset):
	var vp=SubViewport.new()
	vp.mesh_lod_threshold=1.74
	vp.size=Vector2i(320,160) if offset else Vector2i(576,146)
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	vp.positional_shadow_atlas_size=0
	add_child(vp)
	var cam=Camera3D.new()
	cam.cull_mask=1|256
	cam.fov=24.6 if offset else 18.7
	cam.far=210. if offset else 340.
	vp.add_child(cam)
	var mesh=flat(vp,dimensions,pos,Vector3(.102 if v10 and not offset else .0,angle,0))
	if offset:
		mesh.mesh=door_glass(signf(offset))
		mesh.scale.x=signf(offset)
	else:mesh.scale.x=-1.
	mirrors.append([vp,cam,offset])

func door_glass(side:float) -> ArrayMesh:
	# Keep the live camera image inside the superelliptical mirror surround.
	var fan=SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		for k in [-1,i,i+1]:
			var dir=Vector2.ZERO if k<0 else Vector2.from_angle(TAU*k/48.)
			var p=Vector2(signf(dir.x)*pow(absf(dir.x),.793),signf(dir.y)*pow(absf(dir.y),.767))*.956
			fan.set_uv(Vector2(.5-.5*p.x*side,.5-.5*p.y))
			if v10:
				var ux=.13*signf(dir.x)*pow(absf(dir.x),.778)*.835
				var uy=.056*signf(dir.y)*pow(absf(dir.y),.773)*.835
				fan.add_vertex(Vector3(1.041+ux,.844+uy-.038*ux,-.6504-.0048*float(k>=0)-.16*ux))
				continue
			fan.add_vertex(Vector3(.98+.116*p.x+.012*p.y,.947+.061*p.y+.011*p.x-.007*p.x*p.x,-.5805-.03*p.x))
	fan.generate_normals()
	return fan.commit()

func sync_lighting():
	var env=get_world_3d().environment
	if not env:return
	for item in mirrors:
		var cam=item[1]
		cam.environment=env.duplicate()
		cam.environment.ssao_enabled=false
		cam.environment.ssr_enabled=false
		cam.environment.ssil_enabled=false
		cam.environment.glow_enabled=false

func update_state(on):
	active=on
	visible=on
	mirror_frame=0
	for pair in screens:pair[0].render_target_update_mode=SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for item in mirrors:item[0].render_target_update_mode=SubViewport.UPDATE_DISABLED

func timing_page(race,driver:int,seconds:float):
	if not active:return
	var page=screens[1][1]
	page.track_time=-1.
	page.crossed=false
	if not race:return
	# The same arithmetic works when seeking backwards through a replay.
	page.running_lap=1
	page.track_time=maxf(.0,seconds)
	for lap in race.entries[driver].laps:
		if page.track_time<lap:break
		if page.running_lap==race.count_laps:
			page.track_time=lap
			page.crossed=true
			break
		page.track_time-=lap
		page.running_lap+=1

func refresh(sim,profile,car,look:float=.0):
	if not active:return
	for pair in screens:
		pair[1].sim=sim
		pair[1].profile=profile
		pair[1].queue_redraw()
	# All mirrors get a fresh image on entry. Stagger later renders to
	# keep the forward view responsive on hardware with less headroom.
	var interval=[3,2,1][profile.quality]
	for i in mirrors.size():
		if mirror_frame>0 and mirror_frame%interval!=i%interval:continue
		var item=mirrors[i]
		if mirror_frame and i==2 and look>-.036 and profile.seat.fov<70:continue
		if mirror_frame and i==1 and look<-.79:continue
		item[0].render_target_update_mode=SubViewport.UPDATE_ONCE
		var cam=item[1]
		var side=item[2]
		var offset=Vector3(side,1.01,-.54) if side else Vector3(0,1.262,1.73)
		if v10:offset=Vector3(side,.912,-.65) if side else Vector3(0.,1.116,1.56)
		cam.global_position=car.to_global(offset)
		cam.rotation=Vector3(-.058-sim.incline.x,PI-sim.heading+.215*side,-sim.incline.z)
	mirror_frame+=1
