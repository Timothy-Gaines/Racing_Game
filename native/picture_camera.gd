extends RefCounted
## Interactive cut of the recorded heat. All mounts are keyed on the same
## race clock used by the shader, suspension, mirrors and six playback cars.
const SOURCE="res://assets/last_light.angles"
const STEP=13
const FPS=60.
const SAMPLES=9662
const MODE=6
var frames=PackedFloat32Array()
var last:=-1

func available()->bool:
	return frames.size()==SAMPLES*STEP

func load_cameras()->bool:
	last=-1
	if available():return true
	if not FileAccess.file_exists(SOURCE):return false
	var table=FileAccess.get_file_as_bytes(SOURCE)
	if table.size()!=SAMPLES*STEP*4:return false
	var f=table.to_float32_array()
	if f[0]!=0. or absf(f[f.size()-STEP]-149.337)>.072:return false
	var previous=-1.
	for i in range(0,f.size(),STEP):
		if f[i]<=previous or f[i+1]<8. or f[i+1]>74. or f[i+12]<3. or f[i+12]>500.:return false
		previous=f[i]
		for j in STEP:
			if not is_finite(f[i+j]):return false
	frames=f
	return true

func bracket(at:float)->int:
	var lo=0
	var hi=SAMPLES-1
	while lo+1<hi:
		var middle=(lo+hi)>>1
		if frames[middle*STEP]<=at:lo=middle
		else:hi=middle
	return lo*STEP

func advance(at:float,dt:float)->float:
	# Invert the same time ramp used for the slow-motion exhaust views
	# and the photo finish. A seek always lands on the requested race time.
	if at>=frames[frames.size()-STEP]:return at+dt
	var i=bracket(at)
	var span=frames[i+STEP]-frames[i]
	var u=(at-frames[i])/span+dt*FPS
	var cursor=float(i)/float(STEP)+u
	if cursor>=SAMPLES-1:
		return frames[(SAMPLES-1)*STEP]+(cursor-SAMPLES+1)/FPS
	i+=floori(u)*STEP
	u-=floorf(u)
	return lerpf(frames[i],frames[i+STEP],u)

func velocity(at:float)->float:
	var i=bracket(at)
	return clampf((frames[i+STEP]-frames[i])*FPS,.04,1.)

func point(i:int,u:float)->Vector3:
	return Vector3(frames[i],frames[i+1],frames[i+2]).lerp(Vector3(frames[i+STEP],frames[i+STEP+1],frames[i+STEP+2]),u)

func shoot(camera,sim,car,dt:float,at:float):
	var i=bracket(at)
	var cut=int(frames[i+1]) if at<=frames[frames.size()-STEP] else 75
	var u=clampf((at-frames[i])/(frames[i+STEP]-frames[i]),.0,1.)
	# Extrapolate by at most one presentation sample to the cut. Never
	# interpolate from a bumper camera to a tripod on the far side.
	if frames[i+1]!=frames[i+1+STEP] and i>0:
		i-=STEP
		u=clampf((at-frames[i])/(frames[i+STEP]-frames[i]),1.,2.05)
	if cut!=last:
		camera.snap=true
		camera.glance=Vector2.ZERO
		last=cut
	if cut in [13,46,63,68]:
		# Use the actual driver's seat here, with the working instruments.
		camera.back=false
		camera.update(dt,sim,car,3,false,Vector2.ZERO,true)
		return
	camera.cockpit=false
	camera.h_offset=.0
	camera.v_offset=.0
	if cut==75:
		camera.position=Vector3(9.34,3.7,-12.84)
		camera.look_at(Vector3(.0,.78,4.31))
		camera.fov=34.
		return
	var mm=lerpf(frames[i+12],frames[i+STEP+12],u)
	var viewport:Vector2=camera.get_viewport().get_visible_rect().size
	var aspect=clampf(viewport.aspect(),1.,2.387)
	var roll=lerpf(frames[i+11],frames[i+STEP+11],u)
	camera.position=point(i+2,u)
	camera.look_at(point(i+5,u),point(i+8,u).normalized())
	camera.rotate_object_local(Vector3.BACK,roll)
	camera.fov=clampf(rad_to_deg(2.*atan2(18.,mm*aspect)),4.5,115.)
	camera.snap=false
