extends RefCounted
## Calculate contacts in horizontal world coordinates. The geometric
## centre of the body and its mass centre need not be in the same place.
## A short rounded corner on each hull keeps overlapping wheel arches from
## locking during a glancing pass. Rates and impulse arms use SI units.
const CORNER=.091
const BROAD=5.72*5.72

static func velocity(s) -> Vector2:
	var right=Vector2.from_angle(s.heading)
	return right*s.v+right.orthogonal()*s.u

static func support(s,right:Vector2,axis:Vector2) -> float:
	var half=Vector2(.917,2.234) if s.model else Vector2(.858,2.263)
	return absf(right.dot(axis))*half.x+absf(right.cross(axis))*half.y+CORNER

static func respond(s,right:Vector2,point:Vector2,force:Vector2,closing:float):
	s.v+=force.dot(right)/s.mass
	s.u+=force.dot(right.orthogonal())/s.mass
	s.yaw=clampf(s.yaw+point.cross(force)/s.inertia,-3.8,3.8)
	s.impact_speed=maxf(s.impact_speed,closing)
	s.impact=maxf(s.impact,smoothstep(.18,9.,closing))

static func displace(s,offset:Vector2):
	# Reproject the move now, so a speed trap, split or finish crossed in
	# the contact sees the exact same distance as the following physics tick.
	var r=s.road
	var move:Vector2=s.pos+offset
	var q:Vector4=s.track.project(move,int(r.x))
	var a=s.heading-q.z
	var edge=s.track.WALL-absf(sin(a))*s.half_length-absf(cos(a))*s.half_width-signf(q.y)*sin(a)*s.nose_offset
	if absf(q.y)>edge:
		move+=Vector2.from_angle(q.z)*(signf(q.y)*edge-q.y)
		q.y=signf(q.y)*edge
	var step=wrapf(q.w-r.w,-s.track.length*.5,s.track.length*.5)
	s.pos=move
	s.road=q
	s.last_distance+=step
	s.delta_s+=step
	s.update_surface()

static func solve(a,b) -> float:
	var ab:Vector2=b.pos-a.pos
	if ab.length_squared()>BROAD:return -1.
	if absf(a.height-b.height)>1.8:return -1.
	var ra=Vector2.from_angle(a.heading)
	var rb=Vector2.from_angle(b.heading)
	var dc_a:Vector2=ra.orthogonal()*a.nose_offset
	var dc_b:Vector2=rb.orthogonal()*b.nose_offset
	var centers=ab+dc_b-dc_a
	var normal=Vector2.ZERO
	var depth=INF
	# Separating axes of the two chassis, followed by clipping the contact
	# tangent to the overlap. Center hits then have no artificial yaw torque.
	for axis in [ra,rb,ra.orthogonal(),rb.orthogonal()]:
		var d=centers.dot(axis)
		var overlap=support(a,ra,axis)+support(b,rb,axis)-absf(d)
		if overlap<=0.:return -1.
		if overlap<depth:
			depth=overlap
			normal=axis if d>=0. else -axis
	var tangent=normal.orthogonal()
	var span_a=support(a,ra,tangent)
	var span_b=support(b,rb,tangent)
	var offset=centers.dot(tangent)
	var hit=.5*(maxf(-span_a,offset-span_b)+minf(span_a,offset+span_b))
	var arm_a=dc_a+normal*(support(a,ra,normal)-.5*depth)+hit*tangent
	var arm_b=arm_a-ab
	var relative=velocity(a)-arm_a.orthogonal()*a.yaw-velocity(b)+arm_b.orthogonal()*b.yaw
	var closing=maxf(.0,relative.dot(normal))
	if closing>.0:
		var mass_term=1./a.mass+1./b.mass
		var angular=arm_a.cross(normal)**2/a.inertia+arm_b.cross(normal)**2/b.inertia
		var j=closing*(1.+.153*smoothstep(.36,4.,closing))/(mass_term+angular)
		var compliance=arm_a.cross(tangent)**2/a.inertia+arm_b.cross(tangent)**2/b.inertia
		var scrub=clampf(relative.dot(tangent)/(mass_term+compliance),-j*.234,j*.234)
		var impulse=normal*j+tangent*scrub
		respond(a,ra,arm_a,-impulse,closing)
		respond(b,rb,arm_b,impulse,closing)
	var separation=normal*(minf(.72,depth*.501+.0003))
	displace(a,-separation*(2.*b.mass/(a.mass+b.mass)))
	displace(b,separation*(2.*a.mass/(a.mass+b.mass)))
	return closing

static func tow(follower,leader) -> float:
	if follower.u<10. or leader.u<10.:return .0
	var delta:Vector2=leader.pos-follower.pos
	if delta.length_squared()>68.*68.:return .0
	var across=Vector2.from_angle(leader.heading)
	var forward=across.orthogonal()
	var distance=forward.dot(delta)
	if distance<4.4 or distance>68.:return .0
	var alignment=cos(follower.heading-leader.heading)
	var width=1.09+distance*.031
	var side=absf(across.dot(delta))
	if side>width*1.68:return .0
	return smoothstep(.923,.998,alignment)*smoothstep(10.,32.,leader.u)*(1.-smoothstep(.36,1.68,side/width))*(1.-smoothstep(6.,68.,distance))
