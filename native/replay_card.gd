extends Button
## One race recording. Draw the actual finish camera frame if it was captured.
const Heat=preload("res://heat.gd")
const Circuit=preload("res://circuit.gd")
const Timing=preload("res://timing.gd")
const FACE=preload("res://assets/barlow.woff")
const HEAD=preload("res://assets/race.woff")
const DATA=preload("res://assets/digits.woff")
const WHITE=Color("#f6f7fa")
const DIM=Color("#aebfd1")
const FIRE=Color("#ff6029")
const PANEL=Color("#121c2a")
var chosen:bool
var shot:Texture2D
var index:int
var meta
var line=StyleBoxFlat.new()
var saving:bool

func setup(id:int,info:Dictionary,selected:bool,storing:bool):
	index=id
	meta=info
	chosen=selected
	saving=storing
	flat=true
	focus_mode=Control.FOCUS_ALL
	custom_minimum_size=Vector2(248,300)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tooltip_text="Replay slot %d"%(index+1)
	for e in [mouse_entered,mouse_exited,focus_entered,focus_exited]:e.connect(queue_redraw)
	line.draw_center=false
	if not info or info.has("unavailable"):
		disabled=not storing
		if disabled:mouse_default_cursor_shape=Control.CURSOR_ARROW
		return
	if info.image:
		var img=Image.new()
		if img.load_jpg_from_buffer(info.image)==OK:
			shot=ImageTexture.create_from_image(img)
	if not shot:shot=load("res://assets/course%d.jpg"%info.course)

func write(face,p,s,px,tint=WHITE,center=0):
	draw_string(face,p,s,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,center,px,tint)

func _draw():
	var rect=Rect2(Vector2.ZERO,size)
	draw_rect(rect,PANEL)
	var over=has_focus() or (not disabled and is_hovered())
	if shot:
		var image=Rect2(0,0,size.x,155)
		var v=shot.get_size()
		var factor=minf(v.x/image.size.x,v.y/image.size.y)
		var src=Rect2((v-image.size*factor)*.5,image.size*factor)
		draw_texture_rect_region(shot,image,src)
		draw_rect(Rect2(size.x-73.,111.,58.,32.),FIRE if meta.place==1 else Color("#09101cdc"))
		write(DATA,Vector2(size.x-73.,135.),"P%d"%meta.place,21,WHITE,58)
		var kind="APEX CUP    /    R%d"%(meta.round+1) if meta.cup else "QUICK RACE"
		write(FACE,Vector2(18,181),kind+"     /     "+Heat.LEVELS[meta.level].to_upper(),14,FIRE)
		write(HEAD,Vector2(17,215),Circuit.NAMES[meta.course],25)
		var specs="%s     /     %d LAP%s     /     %s"%["WET" if meta.wet else "DRY",meta.laps,"S" if meta.laps>1 else "",Timing.clock(meta.time)]
		write(DATA,Vector2(18,245),specs,15,DIM)
		write(FACE,Vector2(18,277),meta.date,16,DIM)
	else:
		for k in range(0,int(size.x),17):
			draw_line(Vector2(k,52),Vector2(k,130),Color("#ffffff09"))
		write(HEAD,Vector2(0,167),"NO RECORDING" if not meta else "UNAVAILABLE",21,WHITE if saving else DIM,size.x)
		write(FACE,Vector2(0,199),"Choose to save here" if saving else "Save a race from Results",16,DIM,size.x)
	draw_rect(Rect2(15,15,50,29),FIRE if chosen else Color("#09101cdd"))
	write(DATA,Vector2(15,36),"%02d"%(index+1),17,WHITE,50)
	line.set_border_width_all(3 if chosen or over else 1)
	line.border_color=FIRE if chosen else (WHITE if over else Color("#ffffff2c"))
	draw_style_box(line,rect)
	if over:draw_line(Vector2(6,5),Vector2(size.x-6,5),WHITE,2.)
