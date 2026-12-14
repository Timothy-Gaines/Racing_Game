extends RefCounted

const HALF_WIDTH = 7.25
const WALL = 11.5
const NAMES=["ALPINE RING","SHIOSAI BAY","RED MESA"]
const SHORT=["Alpine Ring","Shiosai Bay","Red Mesa"]
const TAGS=["Mountain course","Harbor course","Desert circuit"]
const FILES=["alpine-v1","shiosai-v1","mesa-v1"]
const COAST=1
const MESA=2
var course:=0
var coastal:=false
var desert:=false
var label:String
var STEP:float
var BENDS:Array
# Entry sample, length of marker zone, apex sample, displayed name.
const ALPINE_BENDS=[
	[159,150,174,"RIDGE"],[288,150,333,"QUARRY"],[391,100,426,"RAVINE"],
	[454,50,461,"RAVINE EXIT"],[492,50,499,"LARCH"],[619,150,642,"SUMMIT"],
	[674,100,685,"CREST"],[829,150,846,"VALLEY"],[882,50,891,"SADDLE"],
	[915,50,948,"PINNACLE"],[1045,150,1066,"LAKESIDE"],[1094,50,1122,"SWITCHBACK"],
	[1249,150,1274,"FOREST"],[1331,100,1351,"HOME"]
]
var samples := PackedVector2Array()
var right := PackedVector2Array()
var curvature := PackedFloat32Array()
var line_offset:=PackedFloat32Array()
var brake_load:=PackedFloat32Array()
var length: float
var count: int

func _init(choice:int=0):
	course=clampi(choice,0,NAMES.size()-1)
	coastal=course==COAST
	desert=course==MESA
	label=NAMES[course]
	var route=preload("res://assets/path.json").data
	if coastal or desert:
		var bay=preload("res://assets/mesa.json").data if desert else preload("res://assets/shiosai.json").data
		route=bay.samples
		BENDS=[]
		for b in bay.bends:
			BENDS.append([int(b[0]),int(b[1]),int(b[2]),b[3]])
	else:BENDS=ALPINE_BENDS
	for pair in route:
		samples.push_back(Vector2(pair[0],pair[1]))
	count=samples.size()
	for i in count:
		length+=samples[i].distance_to(samples[(i+1)%count])
		var tangent=(samples[(i+1)%count]-samples[i-1]).normalized()
		right.push_back(Vector2(-tangent.y,tangent.x))
	STEP=length/count
	for i in count:
		curvature.push_back(right[i-5].angle_to(right[(i+5)%count])/(10*STEP))
	for i in count:
		var turn=0.
		var entry=0.
		for j in range(-8,9):
			turn+=curvature[posmod(i+j,count)]/17.
			entry+=curvature[posmod(i+19+j,count)]/17.
		line_offset.append(clampf(tanh(turn*77.)*3.15-tanh(entry*70.)*2.24,-3.25,3.25))
		brake_load.append(smoothstep(.004,.018,absf(entry)))

func distance_text(units:int=0) -> String:
	return "%.2f  MI"%(length*.00062137119) if units else "%.2f  KM"%(length*.001)

func plan_transform(bounds:Vector2,angle:float=0.) -> Transform2D:
	var transform=Transform2D(angle,Vector2.ZERO)
	var box=Rect2(transform*samples[0],Vector2.ZERO)
	for p in samples:box=box.expand(transform*p)
	var factor=minf(bounds.x/box.size.x,bounds.y/box.size.y)
	transform.origin=-box.get_center()
	return transform.scaled(Vector2.ONE*factor)

func in_tunnel(p:Vector2) -> float:
	if desert:
		if absf(p.x)<17.:return .864*smoothstep(218.,238.,-p.y)*(1.-smoothstep(275.,294.,-p.y))
		return .0
	if not coastal or absf(p.x-540.)>14.:return 0.
	return smoothstep(336.,368.,-p.y)*(1.-smoothstep(455.,481.,-p.y))

func bridge(i:int) -> bool:
	if not coastal:return false
	var p=samples[posmod(i,count)]
	return p.x>904. and p.y> -311. and p.y<210.

func paved(i:int) -> bool:
	i=posmod(i,count)
	return i<=85 or i>=count-57 or coastal

func upcoming_bend(distance:float) -> int:
	for i in BENDS.size():
		if distance<=BENDS[i][2]*length/count:return i
	return 0

func point(i:int, offset:float=0.0, y:float=0.0) -> Vector3:
	i=posmod(i,count)
	var p=samples[i]+right[i]*offset
	return Vector3(p.x,y+height_at(p),p.y)

func height_at(p:Vector2) -> float:
	if desert:
		# Long gradients spread the load over several corners. Avoid
		# abrupt grade changes on the high-speed runs to the timing line.
		var climb=23.7*smoothstep(183.,792.,-p.y)
		var rise=30.6*smoothstep(223.,1124.,p.x)*smoothstep(246.,-542.,p.y)
		var drop=15.9*smoothstep(123.,652.,p.y)*smoothstep(322.,1138.,p.x)
		var saddle=8.4*smoothstep(132.,599.,p.x)*(1.-smoothstep(636.,1077.,p.x))
		return climb+rise-drop+saddle*sin(.0082*p.y-.002*p.x)+5.37*smoothstep(182.,621.,p.y)
	if coastal:
		# Approach ramps climb gently to a crowned span. The inner dock
		# remains flat under the transit shed and alongside the pits.
		var east=smoothstep(736.,894.,p.x)
		var span=smoothstep(-417.,-95.,p.y)*(1.-smoothstep(1.,306.,p.y))
		var causeway=smoothstep(307.,598.,p.x)*smoothstep(85.,244.,p.y)*(1.-smoothstep(270.,466.,p.y))
		return 13.7*east*span+4.86*causeway*(1.-east)
	# The two straights near pit lane stay level. The far half climbs across
	# a rolling hillside, with continuous gradients both along and across it.
	var side=smoothstep(39.,485.,p.x)
	var rise=13.8-5.2*sin(p.y*.013+.24)-4.45*cos(p.x*.016-p.y*.005)
	return side*rise+smoothstep(166.,415.,-p.y)*5.3-smoothstep(137.,314.,p.y)*3.45

func slope_at(p:Vector2) -> Vector2:
	var x=Vector2(.5,0.)
	var y=Vector2(0.,.5)
	return Vector2(height_at(p+x)-height_at(p-x),height_at(p+y)-height_at(p-y))

func orientation(p:Vector2,angle:float) -> Vector3:
	var slope=slope_at(p)
	var across=Vector2.from_angle(angle)
	return Vector3(atan(slope.dot(across.orthogonal())),-angle,atan(slope.dot(across)))

func project(p:Vector2, last:int) -> Vector4:
	# Return segment index, lateral offset, heading, and arc length.
	var best=INF
	var result=Vector4.ZERO
	for j in range(last-5,last+6):
		var i=posmod(j,count)
		var v=samples[(i+1)%count]-samples[i]
		var w=p-samples[i]
		var t=clampf(w.dot(v)/v.length_squared(),0,1)
		var d=(w-v*t).length_squared()
		if d<best:
			best=d
			result=Vector4(i,v.cross(w)/v.length(),atan2(v.x,-v.y),(i+t)*length/count)
	return result

func kerb(i:int, offset:float) -> bool:
	return absf(curvature[i])>.004 and curvature[i]*offset>0

func kerb_height(s:float,outside:float) -> float:
	return .016+.039*clampf(outside,0.,1.055)+.009*cos(s*TAU/STEP)
