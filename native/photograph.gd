extends Control
## On-track still camera. The live and replay drivers are both held outside
## the physics and playback loops, including through a slow PNG write.
const FACE=preload("res://assets/barlow.woff")
const TITLE=preload("res://assets/race.woff")
const FIG=preload("res://assets/digits.woff")
const WHITE=Color("#f6f8fb")
const SILVER=Color("#cbd5df")
const ORANGE=Color("#ff5b27")
const EDGE=Color("#ffffff36")
const POSES=[
	# Name, azimuth from the tail, elevation, distance, lens, body-space aim.
	["Front",2.398,.091,8.0,46.,Vector3(0,.710,-.139)],
	["Side",-1.563,.061,8.33,49.,Vector3(0,.764,.0)],
	["Rear",.73,.127,8.1,49.,Vector3(0,.733,.099)],
	["Wheel",1.855,.077,3.18,61.,Vector3(.784,.386,-1.217)],
	["Headlights",-2.765,.124,3.96,73.,Vector3(-.533,.692,-2.164)],
	["Scenic",-2.4,.394,11.45,36.,Vector3(0,1.36,0)],
	["Overhead",.045,1.513,9.18,30.,Vector3(0,.666,0)]
]
const SETTINGS=[
	["Lens","lens",21.,126.,1.],["Distance","distance",1.05,14.,.01],
	["Focus trim","focus_trim",-4.,14.,.01],["Blur","blur",0.,1.,.01],
	["Wheels","shutter",40.,1000.,5.],["Exposure","exposure",-2.,2.,.05],["Roll","tilt",-22.,22.,.1]]
var app
var active:=false
var saved={}
var optics=CameraAttributesPractical.new()
var pose:=0
var azimuth:=0.
var altitude:=0.
var distance:=0.
var aim:=Vector3.ZERO
var framing:=Vector2.ZERO
var lens:=46.
var shutter:=125.
var tilt:=0.
var blur:=.288
var exposure:=0.
var focus_trim:=0.
var focal_distance:=1.
var local_period:=0
var grid:=false
var clean:=false
var shooting:=false
var drag:=""
var hover:=""
var buttons={}
var sliders={}
var panels={}
var pad_hint:=false

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	hide()

func enter(owner_game):
	if active or owner_game.menus.opened not in ["","pause"]:return
	app=owner_game
	var cam=app.camera
	saved={"transform":cam.transform,"fov":cam.fov,"attributes":cam.attributes,
		"cull":cam.cull_mask,"inside":cam.cockpit,"h":cam.h_offset,"v":cam.v_offset,
		"menu":app.menus.visible,"hud":app.hud.visible}
	active=true
	drag=""
	hover=""
	clean=false
	grid=false
	shooting=false
	pad_hint=app.hud.show_pad
	app.hud.hide()
	app.menus.hide()
	app.album.hide()
	app.aids.update(app.sim,app.timing,app.profile,app.hud,false)
	app.cabin.update_state(false)
	cam.cockpit=false
	cam.set_cull_mask_value(5,true)
	cam.h_offset=0.
	cam.v_offset=0.
	cam.dragging=false
	cam.attributes=optics
	local_period=app.period
	blur=.277
	shutter=125.
	exposure=0.
	select(0)
	show()
	compose(0.)

func leave():
	if shooting or not active:return
	if local_period!=app.period:lighting(app.period)
	var cam=app.camera
	cam.attributes=saved.attributes
	cam.transform=saved.transform
	cam.fov=saved.fov
	cam.h_offset=saved.h
	cam.v_offset=saved.v
	cam.cockpit=saved.inside
	cam.cull_mask=saved.cull
	app.cabin.update_state(saved.inside)
	app.menus.visible=saved.menu
	app.hud.visible=saved.hud
	active=false
	drag=""
	hide()
	app=null

func select(i:int):
	pose=posmod(i,POSES.size())
	var p=POSES[pose]
	azimuth=p[1]
	altitude=p[2]
	distance=p[3]
	lens=p[4]
	aim=p[5]
	tilt=0.
	framing=Vector2.ZERO
	focus_trim=0.
	queue_redraw()

func lighting(index:int):
	local_period=posmod(index,3)
	app.world.set_time(local_period)
	app.car.set_time(local_period)
	app.car.project_lights(app.world.asphalt)
	queue_redraw()

func compose(dt:float):
	var cam=app.camera
	var car=app.car
	var s=app.replay.sim if app.replay.active else app.sim
	if app.focused and not shooting:
		var sensitivity=clampf(53./lens,.42,1.52)
		azimuth+=dt*1.46*(app.axis(JOY_AXIS_RIGHT_X)+app.key(KEY_D)-app.key(KEY_A))*sensitivity
		altitude+=dt*.92*(app.axis(JOY_AXIS_RIGHT_Y)+app.key(KEY_E)-app.key(KEY_Q))*sensitivity
		distance+=dt*4.8*(app.axis(JOY_AXIS_TRIGGER_LEFT,.036)-app.axis(JOY_AXIS_TRIGGER_RIGHT,.036)+app.key(KEY_S)-app.key(KEY_W))
		framing+=Vector2(app.axis(JOY_AXIS_LEFT_X),-app.axis(JOY_AXIS_LEFT_Y))*dt*1.4
		adjust_lens((app.button(JOY_BUTTON_RIGHT_SHOULDER)-app.button(JOY_BUTTON_LEFT_SHOULDER))*dt*41.)
		if drag=="":
			tilt+=(app.key(KEY_X)-app.key(KEY_Z))*dt*15.
	azimuth=wrapf(azimuth,-PI,PI)
	altitude=clampf(altitude,-.34,1.546)
	distance=clampf(distance,1.05,14.)
	tilt=clampf(tilt,-22.,22.)
	framing=framing.clamp(Vector2(-3.8,-2.26),Vector2(3.8,2.26))
	var center=car.body.to_global(aim)
	var delta=car.global_basis*Vector3(sin(azimuth)*cos(altitude),sin(altitude),cos(azimuth)*cos(altitude))
	var pos:Vector3=center+delta*distance
	# Keep the lens off the tarmac. Pull into the track if a low shot would
	# put the photographer on the far side of the retaining wall.
	for i in 3:
		var ground=app.path.height_at(Vector2(pos.x,pos.z))
		pos.y=maxf(pos.y,ground+.148)
		var near=app.path.project(Vector2(pos.x,pos.z),int(s.road.x))
		if absf(near.y)<app.path.WALL-.447 or pos.y-ground>4.8:break
		pos=pos.lerp(center,.198)
	var towards=car.body.to_local(pos)
	# Bound the lens outside the shell. A low detail shot can approach a
	# wheel much closer than a roof or an end-on shot.
	var box=towards-Vector3(0,.685,0)
	var size_factor=maxf(absf(box.x)/1.13,maxf(absf(box.y)/.821,absf(box.z)/2.62))
	if size_factor<1. and size_factor>.018:pos=car.body.to_global(box/size_factor+Vector3(0,.685,0))
	var separation=maxf(.342,pos.distance_to(center))
	var view=(center-pos).normalized()
	var right=view.cross(Vector3.UP).normalized()
	var up=right.cross(view)
	cam.global_position=pos
	cam.fov=rad_to_deg(2.*atan(10.125/lens))
	cam.look_at(center+right*framing.x+up*framing.y,Vector3.UP)
	cam.rotate_object_local(Vector3.BACK,deg_to_rad(tilt))
	focal_distance=maxf(.087,separation+focus_trim-(.27 if pose in [3,4] else .782))
	var zone=.518 if pose in [3,4] else 1.684
	optics.exposure_multiplier=pow(2.,exposure)
	optics.dof_blur_far_enabled=blur>.008
	optics.dof_blur_far_distance=focal_distance+zone
	optics.dof_blur_far_transition=lerpf(9.,2.1,blur)
	optics.dof_blur_near_enabled=blur>.008 and focal_distance>zone+.28
	optics.dof_blur_near_distance=maxf(.13,focal_distance-zone)
	optics.dof_blur_near_transition=lerpf(2.,.75,blur)
	optics.dof_blur_amount=blur*.372
	car.exposure.update(s,1./shutter)
	app.fleet.render(app,s,0.,1./shutter,local_period,true)
	app.rain.refresh(0.,s,car,cam,app.profile,local_period)
	if app.surround.retake>0 or app.surround.period!=local_period or app.surround.current_quality!=2 or not app.surround.enabled:
		app.surround.refresh(car,app.world.env,2,false,local_period,0)
	app.world.water_image.follow(cam,car,s.slope,2,s.wet,false)
	app.sound.update(s,app.profile,dt,true)
	queue_redraw()

func adjust_lens(amount:float):
	lens=clampf(lens+amount,21.,126.)

func save():
	if shooting or app.album.worker or app.album.pending:return
	shooting=true
	drag=""
	app.album.hide()
	queue_redraw()
	# Give the temporal resolve and the reflected scene a few clear frames
	# after a change in focal length or time of day.
	for i in 5:await RenderingServer.frame_post_draw
	if not active or not app.input_ready:return
	await app.album.take()
	shooting=false
	queue_redraw()

func choose(key):
	match key:
		"leave":leave()
		"save":save()
		"photos":app.album.open_folder()
		"angle":select(pose+1)
		"light":lighting(local_period+1)
		"grid":grid=not grid
		"clean":clean=not clean
		"reset":
			blur=.277
			shutter=125.
			exposure=0.
			select(pose)
		"fullscreen":app.action("fullscreen")
	queue_redraw()

func target(mouse:Vector2):
	if clean:return ""
	for key in buttons:
		if buttons[key].has_point(mouse):return key
	for key in sliders:
		if sliders[key].grow(7.).has_point(mouse):return key
	return ""

func slide(mouse:Vector2):
	var rect=sliders[drag]
	var ratio=clampf((mouse.x-rect.position.x)/rect.size.x,0.,1.)
	for row in SETTINGS:
		if row[1]==drag:
			var v=lerpf(row[2],row[3],ratio)
			if drag=="shutter":v=exp(lerpf(log(row[2]),log(row[3]),ratio))
			set(drag,snappedf(v,row[4]))

func handle(e):
	if shooting:return
	if e is InputEventKey and e.pressed and not e.echo:
		pad_hint=false
		var k=e.keycode if e.keycode else e.physical_keycode
		choose({KEY_ESCAPE:"leave",KEY_O:"leave",KEY_C:"angle",KEY_R:"reset",KEY_N:"light",
			KEY_G:"grid",KEY_H:"clean",KEY_F12:"save",KEY_ENTER:"save",KEY_F11:"fullscreen"}.get(k,""))
	elif e is InputEventJoypadButton and e.pressed:
		pad_hint=true
		choose({JOY_BUTTON_A:"save",JOY_BUTTON_B:"leave",JOY_BUTTON_START:"leave",
			JOY_BUTTON_Y:"angle",JOY_BUTTON_X:"clean",JOY_BUTTON_DPAD_RIGHT:"light",
			JOY_BUTTON_DPAD_LEFT:"grid",JOY_BUTTON_DPAD_UP:"reset",JOY_BUTTON_DPAD_DOWN:"leave"}.get(e.button_index,""))
	elif e is InputEventMouseButton:
		pad_hint=false
		if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if not e.pressed:
				drag=""
				return
			var hit=target(e.position)
			if hit in buttons:
				choose(hit)
			elif hit in sliders:
				drag=hit
				slide(e.position)
			else:drag="frame" if e.button_index==MOUSE_BUTTON_RIGHT else "orbit"
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var amount=1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1.
			if e.shift_pressed:distance-=amount*.39
			else:adjust_lens(amount*maxf(1.,.041*lens))
	elif e is InputEventMouseMotion:
		hover=target(e.position)
		if drag=="orbit":
			azimuth+=e.relative.x*.006*clampf(57./lens,.53,1.51)
			altitude+=e.relative.y*.0057*clampf(57./lens,.53,1.51)
		elif drag=="frame":framing-=Vector2(e.relative.x,-e.relative.y)*(20.25*distance/lens/size.y)
		elif drag in sliders:slide(e.position)

func label(p:Vector2,s:String,px=16,color=WHITE,font=FACE,justify=0.):
	var width=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,p-Vector2(width*justify,0.),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func box(rect:Rect2,color=Color("#0c131fec")):
	if not panels.has(color):
		var panel=StyleBoxFlat.new()
		panel.bg_color=color
		panel.set_corner_radius_all(8)
		panel.set_border_width_all(1)
		panel.border_color=EDGE
		panels[color]=panel
	draw_style_box(panels[color],rect)

func button_box(k,rect,s,selected=false):
	buttons[k]=rect
	var over=hover==k
	box(rect,(Color("#ff753c") if over else ORANGE) if selected else (Color("#37475b") if over else Color("#101722ee")))
	label(rect.get_center()+Vector2(0,6),s,16,WHITE,FACE,.5)

func _draw():
	if not active or clean or shooting:return
	buttons.clear()
	sliders.clear()
	if grid:
		for i in [1.,2.]:
			var x=i*size.x/3.
			var y=i*size.y/3.
			draw_line(Vector2(x,0),Vector2(x,size.y),Color("#ffffff51"),1.2)
			draw_line(Vector2(0,y),Vector2(size.x,y),Color("#ffffff51"),1.2)
		for dir in [Vector2.RIGHT,Vector2.UP]:
			draw_line(size*.5-dir*9.,size*.5+dir*9.,Color("#ffffffaf"),1.3)
	box(Rect2(42,36,339,70))
	draw_rect(Rect2(42,52,4,19),ORANGE)
	label(Vector2(61,66),"PHOTO MODE",23,WHITE,TITLE)
	label(Vector2(360,64),"APEX    /    "+("SOLIS V10" if app.car.v10 else "K34"),14,ORANGE,FACE,1.)
	label(Vector2(62,89),app.path.label+"    /    "+POSES[pose][0].to_upper(),14,SILVER)
	label(Vector2(361,89),"%.1f m"%focal_distance,15,SILVER,FIG,1.)
	var x=size.x-42
	for entry in [["leave",119.,"Back",("B" if pad_hint else "Esc")],["photos",91.,"Photos",""],["clean",109.,"Hide",("X" if pad_hint else "H")],["grid",109.,"Grid",("←" if pad_hint else "G")],["light",158.,["Daylight","Sunset","Dusk"][local_period],("→" if pad_hint else "N")],["angle",124.,"View",("Y" if pad_hint else "C")]]:
		x-=entry[1]
		var caption=entry[2]+("   ·   "+entry[3] if entry[3]!="" else "")
		button_box(entry[0],Rect2(x,36,entry[1],44),caption,grid and entry[0]=="grid")
		x-=8.
	var w=minf(size.x-84.,1585.)
	var y=size.y-166.
	var left=(size.x-w)*.5
	box(Rect2(left,y,w,131.))
	var span=(w-32.)/SETTINGS.size()
	for i in SETTINGS.size():
		var row=SETTINGS[i]
		var field=row[1]
		var value:float=get(field)
		var ratio=clampf(inverse_lerp(row[2],row[3],value),0.,1.)
		if field=="shutter":ratio=inverse_lerp(log(row[2]),log(row[3]),log(value))
		var pos=Vector2(left+i*span+32.,y+33.)
		var length=span-32.
		label(pos,row[0],16,SILVER)
		var display=["%d mm"%roundi(value),"%.2f m"%value,"%+.2f m"%value,"%d%%"%roundi(value*100.),"1/%d s"%roundi(value),"%+.2f EV"%value,"%+.1f°"%value][i]
		label(pos+Vector2(length,0),display,16,WHITE,FIG,1.)
		var origin=pos+Vector2(0,20)
		sliders[field]=Rect2(origin-Vector2(0,12),Vector2(length,24.))
		draw_line(origin,origin+Vector2(length,0),Color("#526070"),4.)
		var pointer=origin+Vector2(length*ratio,0)
		draw_line(origin,pointer,ORANGE,4.)
		draw_circle(pointer,6.8 if hover==field or drag==field else 5.,WHITE,true,-1.,true)
	draw_line(Vector2(left+32.,y+74),Vector2(left+w-32.,y+74),EDGE,1.)
	var tip="Left drag   Orbit       Right drag   Frame       Scroll   Lens       W / S   Distance       R   Reset view"
	if pad_hint:tip="Right stick   Orbit       Left stick   Frame       LB / RB   Lens       LT / RT   Distance       Up   Reset view"
	label(Vector2(left+32.,y+107.),tip,16,SILVER)
	button_box("save",Rect2(left+w-241.,y+83.,210.,38.),"Save photo   ·   "+("A" if pad_hint else "F12"),true)
