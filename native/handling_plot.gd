extends Control
## The two independent time axes come from the 120 Hz handling trials.
const FONT=preload("res://assets/barlow.woff")
const DATA=preload("res://assets/digits.woff")
const FIRE=Color("#ff6933")
const BLUE=Color("#96defc")
const TEXT=Color("#e1e9f4")
const GRID=Color("#ffffff20")
var records=[]
var units=0
var cursor=Vector2(-1,-1)

func _ready():
	custom_minimum_size=Vector2(380,142)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_CROSS
	mouse_exited.connect(func():
		cursor=Vector2(-1,-1)
		queue_redraw())

func _gui_input(e):
	if e is InputEventMouseMotion:
		cursor=e.position
		queue_redraw()

func caption(point,s,px=14,tint=TEXT,face=FONT,justify=.0):
	var w=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(face,point-Vector2(justify*w,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _draw():
	if records.size()!=2:return
	var width=(size.x-18.)*.5
	draw_line(Vector2(size.x*.5,5),Vector2(size.x*.5,135),GRID,1.)
	for k in 2:
		var x=(width+18.)*k
		var rect=Rect2(x,30,width,84)
		var top=1.15 if k==0 else 45.
		var base=0. if k==0 else -23.
		for rec in records:
			for value in rec.series[k]:
				top=maxf(top,value*1.06)
				base=minf(base,value*1.08)
		var scale=(.039370079 if units else 1.) if k==1 else 1.
		for j in 5:
			draw_line(Vector2(x,30+j*21),Vector2(x+width,30+j*21),GRID)
			draw_line(Vector2(x+j*width*.25,30),Vector2(x+j*width*.25,114),GRID)
		if k==1:
			var mid=114.-84.*inverse_lerp(base,top,0.)
			draw_line(Vector2(x,mid),Vector2(x+width,mid),Color("#ffffff68"),1.)
		var hover=rect.grow(4.).has_point(cursor)
		var ratio=clampf((cursor.x-x)/width,0.,1.) if hover else 0.
		var readouts=[]
		for j in 2:
			var trace=records[j].series[k]
			var points=PackedVector2Array()
			for i in trace.size():
				points.append(Vector2(x+width*i/(trace.size()-1),114.-84.*inverse_lerp(base,top,trace[i])))
			var color=FIRE if j else BLUE
			draw_polyline(points,color,2.1 if j else 1.9,true)
			if hover:
				var index=roundi(ratio*(trace.size()-1))
				var p=points[index]
				draw_circle(p,4.,color,true,-1.,true)
				readouts.append("%.2f"%(trace[index]*scale))
		var unit="g" if not k else ("in" if units else "mm")
		caption(Vector2(x,17),"LATERAL GRIP" if not k else "FRONT RIGHT TRAVEL",13)
		caption(Vector2(x+width,17),unit,14,TEXT,DATA,1.)
		var duration=6. if k==0 else 1.2
		if hover:
			draw_line(Vector2(x+ratio*width,30),Vector2(x+ratio*width,114),Color("#ffffffbc"),1.)
			caption(Vector2(x,135),"%.2f s"%(ratio*duration),13,TEXT,DATA)
			caption(Vector2(x+width*.61,135),readouts[0],14,BLUE,DATA,1.)
			caption(Vector2(x+width,135),readouts[1],14,FIRE,DATA,1.)
		else:
			caption(Vector2(x,135),"0",13,TEXT,DATA)
			caption(Vector2(x+width,135),"%.1f s"%duration,13,TEXT,DATA,1.)
