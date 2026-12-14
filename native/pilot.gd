extends RefCounted
## On-track tactic and control loop. Lane planning is intentionally slower
## than steering. This driver can only feed the pedals, brake and steering.
const DT=1./120.
var path
var pace:=1.
var power:=1.
var bias:=0.
var lane:=0.
var lane_rate:=0.
var target:=0.
var commitment:=0.
var overtake_side:=0.
var desired_speed:=0.
var speed_limit:=PackedFloat32Array()
var decel:=PackedFloat32Array()
var ideal:=PackedFloat32Array()
var pass_attempts:=0
var yielding:=false
var decision:=0
var recover_for:=.0
var delay:=0.
var anticipate:=true

func _init(track,skill:float,wet:bool,preference:float,acceleration:float,reaction:float):
	path=track
	pace=skill
	bias=preference
	power=acceleration
	delay=reaction
	# Smooth the entry/apex transitions in space. A car with room on exit
	# can carry more speed than one that has to share the turn.
	var max_lat:float=skill*skill*(5.015 if wet else 7.327)
	var max_brake:float=skill*(4.604 if wet else 6.211)
	for i in path.count:
		var turning=absf(path.curvature[i])
		var normal=path.right[i]
		var slope=path.slope_at(path.samples[i])
		var grade=slope.dot(Vector2(normal.y,-normal.x))
		var adverse=slope.dot(normal)*signf(path.curvature[i])
		var hill=clampf(grade*10.,-.89,.74)
		# Light braking and negative camber reduce the available corner
		# force. Leave a margin for the approach to very fast sweepers.
		decel.append(max_brake+hill*.822)
		var high_speed=1.-smoothstep(.003,.007,turning)
		var lateral=max_lat-7.86*maxf(.0,adverse)+minf(.0,hill)*.84
		lateral*=1.-high_speed*(.13 if wet else .087)*smoothstep(.9,1.11,skill)
		var v=clampf(sqrt(maxf(1.6,lateral)/maxf(turning,.00012)),8.5,68.4*skill)
		speed_limit.append(v)
		var ref=0.
		for k in range(-12,13,2):
			ref+=path.line_offset[posmod(i+k,path.count)]*(13.-absf(k))
		ideal.append(ref/85.*.391)
	# Brake backwards from all apexes with a small safety margin, across the seam.
	for i in range(path.count+260,-1,-1):
		var j=i%path.count
		var next=speed_limit[(j+1)%path.count]
		speed_limit[j]=minf(speed_limit[j],sqrt(next*next+2.*decel[j]*path.STEP))

func plan(self_car,cars:Array,skip:Array,clock:float):
	var speed=maxf(.0,self_car.u)
	var station=int(self_car.road.x)
	var lateral:float=self_car.road.y
	var heading=self_car.road.z
	var lateral_rate=self_car.u*sin(self_car.heading-heading)+self_car.v*cos(self_car.heading-heading)
	var aim=(station+roundi((6.+speed*.623)/path.STEP))%path.count
	var natural=ideal[aim]+bias
	var opening=1.-smoothstep(12.,104.,self_car.last_distance)
	natural=lerpf(natural,signf(bias)*2.86,opening)
	var desired=natural
	desired_speed=speed_limit[(station+3)%path.count]
	var front=INF
	var leader
	var leading_x=0.
	var need=0.
	var safe_left=-4.26
	var safe_right=4.26
	var left_score=0.
	var right_score=0.
	yielding=false
	for i in cars.size():
		var other=cars[i]
		if self_car==other or skip[i]>0.:continue
		if self_car.pos.distance_squared_to(other.pos)>2652.25:continue
		var distance=wrapf(other.road.w-self_car.road.w,-path.length*.5,path.length*.5)
		if distance< -15. or distance>50.:continue
		var rel=angle_difference(other.road.z,other.heading)
		var dx=other.road.y-lateral
		var side_speed=other.u*sin(rel)+other.v*cos(rel)
		var lateral_prediction=other.road.y+clampf(side_speed*.226,-1.46,1.46)
		var closing=speed-other.u*cos(rel)+other.v*sin(rel)
		var width=2.54+minf(1.19,1.91*absf(sin(rel)))
		# Never squeeze a car already alongside. Retain room for its nose
		# until both rear corners have cleared the overlap.
		var alongside=distance>=-6.9 and distance<7.1
		var catching=distance<0. and distance-closing*.78> -6.7
		if (alongside or catching) and (absf(dx)>1.66 or distance<-.1):
			var padding=(width+.401)*(1.-.314*smoothstep(4.94,6.93,absf(distance)))
			# Two drivers can both see space in the middle. Share the gap
			# while abreast and allow for the time it takes the front tires
			# to arrest an existing lateral velocity. Withdraw the extra
			# buffer smoothly once a bumper has passed the other car.
			if anticipate and absf(dx)>1.59:
				var approach=signf(dx)*(lateral_rate-side_speed)
				var near=absf(distance)-clampf(signf(distance)*closing*.51,.0,1.64)
				var overlap=1.-smoothstep(5.25,7.08,near)
				var shared=maxf(.0,(absf(dx)-padding)*.50)
				var reserve=clampf(approach*.139,.0,.741)
				padding+=overlap*(shared+reserve)
			if dx<0.:
				safe_left=maxf(safe_left,lateral_prediction+padding)
			else:
				safe_right=minf(safe_right,lateral_prediction-padding)
		var obstruction=1.-smoothstep(4.,30.,absf(distance))
		if dx< -1.19:left_score+=obstruction
		if dx>1.19:right_score+=obstruction
		if distance<=.15:continue
		var margin=absf(lateral_prediction-lateral)
		var following=margin<width+.38 or absf(lateral_prediction-natural)<width+.19
		if following and distance<front and distance<clampf(14.+speed*.315+closing*.93,13.,49.):
			leader=other
			leading_x=lateral_prediction
			need=width
			front=distance
	commitment=maxf(.0,commitment-DT*6.)
	if leader!=null:
		var normal_gap=clampf(8.7+speed*.226,9.,22.)
		var may_pass=(leader.u<speed+.69 or front<normal_gap or absf(leader.u)<2.) and (absf(path.curvature[aim])<.016 or front<6.6 or leader.u<8.)
		if clock<4.6 and (clock<1.6 or leader.u>2.):may_pass=false
		if may_pass and (commitment<=0. or overtake_side==0.):
			var preference=lateral-leading_x
			if absf(preference)<1.77:
				var future=(aim+11)%path.count
				preference=signf(path.curvature[future])*.53+bias+left_score-right_score
			var side=-1. if preference<.0 else 1.
			if (side>0. and leading_x+need+.376>safe_right) or (side<0. and leading_x-need-.376<safe_left):
				side=-side
			if side!=overtake_side:pass_attempts+=1
			overtake_side=side
			commitment=1.29
		if commitment>0.:
			desired=leading_x+overtake_side*(need+.632)
			if overtake_side>0.:desired=maxf(natural,desired)
			else:desired=minf(natural,desired)
	elif commitment>0.:
		desired=lane
	else:
		overtake_side=.0
	if safe_right<safe_left:
		desired=clampf((safe_left+safe_right)*.5,-5.5,5.5)
	else:desired=clampf(desired,safe_left,safe_right)
	var commitment_curve=maxf(absf(path.curvature[aim]),absf(path.curvature[(aim+9)%path.count]))
	var shoulder=4.39-1.62*smoothstep(.003,.024,commitment_curve)
	# Ration the width of the entry without squeezing a car on the inside.
	target=clampf(desired,minf(-shoulder,safe_right),maxf(shoulder,safe_left))
	target=clampf(target,-4.83,4.83)
	# Following speed is based on relative stopping distance, including
	# response time. A clear side-by-side route lifts this cap.
	for i in cars.size():
		var other=cars[i]
		if other==self_car or skip[i]>0.:continue
		if self_car.pos.distance_squared_to(other.pos)>3058.:continue
		var d=wrapf(other.road.w-self_car.road.w,-path.length*.5,path.length*.5)
		if d<.25 or d>54.:continue
		var rel=other.heading-other.road.z
		var dx=other.road.y-lateral
		var fwd=maxf(.0,other.u*cos(rel)-other.v*sin(rel))
		var lat=other.u*sin(rel)+other.v*cos(rel)
		var width=2.426+absf(sin(rel))*1.816
		var margin=absf(dx+clampf(lat*.317,-1.37,1.37))
		# A nominal passing lane may already be disappearing. Project both
		# patches through the steering response window before committing to
		# full throttle. Back out while still behind, never brake-check a
		# rival who has already pulled even.
		var merging=false
		if anticipate and d>3.7 and d<15.:
			var side_closing=signf(dx)*(lateral_rate-lat)
			var ttc=clampf(.54+.012*speed,.57,1.019)
			var entering=absf(dx)-clampf(side_closing*ttc,.0,4.71)
			var projection=d-maxf(.0,speed-fwd)*ttc
			merging=side_closing>1.58 and entering<width+.13 and projection<6.28
		if not merging and margin>width and absf(dx)>width-.12 and absf(other.road.y-target)>width-.18:continue
		var decline=6.17 if self_car.wet else 8.56
		# Release the grid as a pack. At launch the car ahead is also
		# accelerating, so using motorway separation here causes a stall.
		var start=1.-smoothstep(1.88,4.31,clock)
		var space=d-5.89-speed*.189+start*(.87+speed*.14)
		var coast=sqrt(maxf(0.,fwd*fwd+2.*decline*space))
		if space<0.:coast=minf(coast,maxf(1.,fwd+.92*space))
		# Don't race into the back of a car which has just hit a wall.
		if absf(dx)<width and d<7.32-start*1.78:coast=minf(coast,maxf(.0,fwd-1.72))
		if coast<desired_speed:
			desired_speed=coast
			yielding=true
	# On a very tight inside line, the smaller radius costs corner speed.
	var turn:float=path.curvature[aim]
	desired_speed*=clampf(1.-.59*maxf(0.,turn*lane),.811,1.)
	# Leave enough friction reserve for a change of line. Committing to
	# a pass at the braking point cannot assume a full-width exit.
	var demand=maxf(absf(lateral-target),absf(lateral)-1.)
	desired_speed*=1.-.139*smoothstep(.94,3.81,demand)*smoothstep(.002,.016,commitment_curve)
	# Ease off before crossing the paint when a pass runs out of room.
	var excursion=absf(lateral+clampf(lateral_rate*.64,-4.8,4.8))
	if excursion>4.12:desired_speed*=clampf(1.-.104*(excursion-4.12),.44,1.)
	if absf(angle_difference(self_car.heading,heading))>.678:
		desired_speed=minf(7.4,desired_speed)
	if clock<delay:desired_speed=0.

func controls(s,cars:Array,skip:Array,clock:float) -> Vector3:
	if clock<delay:return Vector3.ZERO
	if decision<=0:
		plan(s,cars,skip,clock)
		decision=6
	decision-=1
	var speed=maxf(.0,s.u)
	var switching=smoothstep(.47,2.72,absf(lane-target))
	# Smooth late changes of line. A full sideways lunge at an apex
	# would use up the grip needed to remain on the road at corner exit.
	var bend=absf(path.curvature[(int(s.road.x)+7)%path.count])
	var rate=(3.+switching*1.016)*(1.-.48*smoothstep(.003,.015,bend))
	lane_rate=move_toward(lane_rate,clampf((target-lane)*5.22,-rate,rate),18.1*DT)
	lane+=lane_rate*DT
	var ahead=5.8+speed*.59
	var f=(s.road.w+ahead)/path.STEP
	var j=floori(f)
	var p:Vector2=path.samples[j%path.count].lerp(path.samples[(j+1)%path.count],f-j)
	var side:Vector2=path.right[j%path.count].lerp(path.right[(j+1)%path.count],f-j)
	var v=p+lane*side-s.pos
	var error=angle_difference(s.heading,atan2(v.x,-v.y))
	var lock=s.steering_range(speed)
	var goal=(s.wheelbase+.000601*speed*speed)*2.*sin(error)/maxf(4.45,v.length())
	var steer=clampf(goal/lock,-1.,1.)
	var delta=desired_speed-speed
	var throttle=clampf(delta*.611,0.,power)
	var brake=clampf(-delta*(.653 if yielding else .514),0.,1.)
	if speed<.9 and yielding and desired_speed<.7:
		throttle=.0
		brake=.0
	if speed<2. and absf(error)>1.8:steer=signf(error)
	return Vector3(throttle,brake,steer)
