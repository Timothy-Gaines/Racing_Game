extends RefCounted
## Pure-pursuit test driver. Uses the same four controls as the driver in game.
var pace:=1.
var path
var target_speeds:=PackedFloat32Array()

# The racing line uses the fitted tires. The automated test driver
# retains a separate conservative speed plan.
static func guide(circuit,sim):
	var compound=sim.t.compound
	var lateral:float=([5.55,5.92,4.52,6.55] if sim.wet else [7.2,8.55,14.,7.32])[compound]
	var braking:float=([5.05,5.22,4.0,5.63] if sim.wet else [6.6,7.4,11.8,6.75])[compound]
	return plan(circuit,1.,lateral,braking)

func _init(circuit,scale:float=1.):
	path=circuit
	pace=scale
	target_speeds=plan(path,scale,6.65,5.95)

static func plan(route,scale:float,lateral:float,braking:float)->PackedFloat32Array:
	var speeds=PackedFloat32Array()
	for i in route.count:
		var curve=absf(route.curvature[i])
		speeds.append(clampf(sqrt(lateral/maxf(curve,.0001)),11.,64.)*scale)
	for i in range(route.count+100,-1,-1):
		var j=i%route.count
		var next=speeds[(j+1)%route.count]
		speeds[j]=minf(speeds[j],sqrt(next**2+2.*braking*route.STEP*scale))
	return speeds

func controls(sim) -> Vector3:
	var speed=maxf(sim.u,0.)
	var distance=5.8+speed*.57
	var ahead=sim.road.w/path.STEP+distance/path.STEP
	var idx=floori(ahead)
	var p=path.samples[idx%path.count].lerp(path.samples[(idx+1)%path.count],ahead-idx)
	var v:Vector2=p-sim.pos
	var error=angle_difference(sim.heading,atan2(v.x,-v.y))
	var lock=sim.steering_range(speed)
	var want=(2.66+.00063*speed*speed)*2.*sin(error)/maxf(4.,v.length())
	var steer=clampf(want/lock,-1.,1.)
	var limit=target_speeds[(int(sim.road.x)+3)%path.count]
	var accel=clampf((limit-speed)*.56,0.,1.)
	var brake=clampf((speed-limit)*.6,0.,1.)
	return Vector3(accel,brake,steer)
