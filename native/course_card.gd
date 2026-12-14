extends BaseButton
## Poster for one playable circuit. The route, distance and corner count are
## taken from the actual race spline. The image is captured from the same map.
const FACE=preload("res://assets/barlow.woff")
const HEAD=preload("res://assets/race.woff")
const DATA=preload("res://assets/digits.woff")
const WHITE=Color("#f6f7fa")
const DIM=Color("#c4cfda")
const FIRE=Color("#ff6029")
var circuit
var selected:=false
var metric:=""
var picture:Texture2D
var outline=PackedVector2Array()
var panel=StyleBoxFlat.new()
var shade=GradientTexture2D.new()
var track_id:int

func setup(track,units,chosen):
	circuit=track
	track_id=track.course
	selected=chosen
	metric=track.distance_text(units)
	custom_minimum_size=Vector2(290,281)
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	focus_mode=Control.FOCUS_ALL
	var path="res://assets/course%d.jpg"%track_id
	if ResourceLoader.exists(path):picture=load(path)
	var plan=track.plan_transform(Vector2(84,86),0. if track.coastal else .35)
	for i in range(0,track.count,4):outline.append(plan*track.samples[i])
	outline.append(outline[0])
	var g=Gradient.new()
	g.offsets=PackedFloat32Array([0.,.41,.736,1.])
	g.colors=PackedColorArray([Color("#080f1944"),Color("#090f1a00"),Color("#09111ebf"),Color("#0a111aff")])
	shade.gradient=g
	shade.fill_from=Vector2(0,0)
	shade.fill_to=Vector2(0,1)
	panel.bg_color=Color("#0e1723")
	panel.draw_center=false
	tooltip_text=track.SHORT[track_id]
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:event.connect(queue_redraw)

func _draw():
	var rect=Rect2(Vector2.ZERO,size)
	draw_rect(rect,Color("#132231"))
	if picture:
		var region=Rect2(Vector2.ZERO,picture.get_size())
		var crop=minf(region.size.x/size.x,region.size.y/size.y)*size
		region.position=(region.size-crop)*Vector2(.5,.35)
		region.size=crop
		draw_texture_rect_region(picture,rect,region)
	else:
		for i in range(0,int(size.x),26):draw_line(Vector2(i,0),Vector2(i,size.y),Color("#ffffff16"))
		for i in range(0,int(size.y),26):draw_line(Vector2(0,i),Vector2(size.x,i),Color("#ffffff16"))
	draw_texture_rect(shade,rect,false)
	var focus=has_focus()
	panel.set_border_width_all(3 if selected or focus else 2)
	panel.border_color=FIRE if selected else (WHITE if focus or is_hovered() else Color("#ffffff26"))
	draw_style_box(panel,rect)
	draw_rect(Rect2(16,16,55,31),Color("#101822dc"))
	draw_string(DATA,Vector2(26,38),"0%d"%(track_id+1),HORIZONTAL_ALIGNMENT_LEFT,-1,18,WHITE)
	if selected:
		draw_rect(Rect2(size.x-111,16,95,31),FIRE)
		draw_string(FACE,Vector2(size.x-98,37),"SELECTED",HORIZONTAL_ALIGNMENT_LEFT,-1,15,WHITE)
	if focus or is_hovered():draw_line(Vector2(8,5),Vector2(size.x-8,5),WHITE,2.)
	draw_string(FACE,Vector2(24,size.y-83),circuit.TAGS[track_id].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,DIM)
	draw_string(HEAD,Vector2(22,size.y-50),circuit.label,HORIZONTAL_ALIGNMENT_LEFT,-1,29,WHITE)
	draw_string(DATA,Vector2(24,size.y-24),metric+"   /   "+str(circuit.BENDS.size())+" TURNS",HORIZONTAL_ALIGNMENT_LEFT,-1,16,DIM)
	draw_set_transform(Vector2(size.x-61,size.y-156))
	draw_polyline(outline,Color("#06090eaa"),7.,true)
	draw_polyline(outline,WHITE,2.7,true)
	draw_circle(outline[0],6,Color("#0e121a"),true,-1,true)
	draw_circle(outline[0],4.7,FIRE,true,-1,true)
	draw_set_transform(Vector2.ZERO)
