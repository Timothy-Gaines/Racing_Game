extends Node3D
## Pooled skid marks and tyre dust. Emission is based on each wheel's slip
## and surface type, not on the handbrake button or on the camera frame rate.
const CAP=5200
const PARTICLES=155
var marks=MultiMesh.new()
var clouds=MultiMesh.new()
var next:=0
var count:=0
var last=[null,null,null,null]
var accum=[0.,0.,0.,0.]
var spray=[0.,0.,0.,0.]
var puffs=[]
var rng=RandomNumberGenerator.new()
var track
var age:=0.
var period:=0

func _ready():
	rng.seed=1175
	var m=ShaderMaterial.new()
	m.shader=preload("res://skid.gdshader")
	m.set_shader_parameter("texture_road",preload("res://assets/aggregate.png"))
	var section=PlaneMesh.new()
	section.size=Vector2.ONE
	section.material=m
	create(marks,section,CAP,false)
	var noise=FastNoiseLite.new()
	noise.frequency=.041
	noise.fractal_octaves=5
	var tex=NoiseTexture2D.new()
	tex.width=128
	tex.height=128
	tex.seamless=true
	tex.noise=noise
	var material=ShaderMaterial.new()
	material.shader=preload("res://puffs.gdshader")
	material.set_shader_parameter("noise_tex",tex)
	var face=QuadMesh.new()
	face.material=material
	create(clouds,face,PARTICLES,true)

func create(data,mesh,total,custom):
	data.transform_format=MultiMesh.TRANSFORM_3D
	data.use_colors=true
	data.use_custom_data=custom
	data.mesh=mesh
	data.instance_count=total
	data.visible_instance_count=0
	var node=MultiMeshInstance3D.new()
	node.layers=4
	node.multimesh=data
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func restart(clear:bool=false):
	last.fill(null)
	accum.fill(0.)
	spray.fill(0.)
	puffs.clear()
	clouds.visible_instance_count=0
	if clear:
		count=0
		next=0
		marks.visible_instance_count=0

func tick(sim):
	age+=sim.DT
	var right=Vector2.from_angle(sim.heading)
	var forward=right.orthogonal()
	var speed=sim.speed_kph
	for i in 4:
		var road=sim.tire_kind[i]==0 or sim.tire_kind[i]==3
		var dirt=sim.tire_kind[i]==2
		var slide:float=sim.slip_level[i]
		if sim.wet and not dirt and speed>19.:
			var film=smoothstep(18.,122.,speed)
			spray[i]+=sim.DT*(7.+film*43.)*(.53 if i<2 else 1.)
			if spray[i]>=1.:
				spray[i]-=1.
				var contact=sim.pos+right*sim.sides[i]+forward*(sim.axles[i]-.21)
				var mist=Vector3(contact.x,track.height_at(contact)+.071,contact.y)
				var wind=right*signf(sim.sides[i])*rng.randf_range(.18,1.43)-forward*rng.randf_range(.6,2.51)
				if puffs.size()<PARTICLES:water(mist,wind,film)
		if sim.wet and not dirt:
			last[i]=null
			continue
		if not road or slide<.126 or speed<5.:
			last[i]=null
			if not dirt or speed<10.:continue
		var p=sim.pos+right*sim.sides[i]+forward*sim.axles[i]
		var world=Vector3(p.x,track.height_at(p)+.018,p.y)
		if road:
			if last[i]==null:last[i]=world
			elif world.distance_squared_to(last[i])>.061:
				streak(last[i],world,.21+minf(.59,slide*.58),sim.slope)
				last[i]=world
		var strength=smoothstep(.28,.95,slide) if road else smoothstep(10.,64.,speed)
		accum[i]+=sim.DT*strength*(22. if dirt else 17.)
		if accum[i]>1.:
			accum[i]-=1.
			if puffs.size()<PARTICLES:emit(world,dirt,strength)
	for i in range(puffs.size()-1,-1,-1):
		var puff=puffs[i]
		puff.life+=sim.DT
		puff.center+=sim.DT*puff.drift
		if puff.life>=puff.duration:puffs.remove_at(i)

func streak(a:Vector3,b:Vector3,strength:float,slope:Vector2):
	var d=b-a
	var y=Vector3(-slope.x,1.,-slope.y).normalized()
	var x=y.cross(d.normalized()).normalized()
	marks.set_instance_transform(next,Transform3D(Basis(x*.272,y,d*1.071),(a+b)*.5))
	marks.set_instance_color(next,Color(1,1,1,strength))
	next=(next+1)%CAP
	count=mini(count+1,CAP)
	marks.visible_instance_count=count

func emit(p:Vector3,dust:bool,strength:float):
	var drift=Vector3(rng.randf_range(-.72,.72),rng.randf_range(.53,1.37),rng.randf_range(-.5,.5))
	var color=Color("#aa854d") if dust else Color("#c0c5c8")
	color.a=(.32 if dust else .22)*strength
	puffs.append({"center":p+Vector3.UP*.163,"drift":drift,"life":0.,"duration":rng.randf_range(.72,1.53),"size":rng.randf_range(1.37,2.5),"offset":Color(rng.randf(),rng.randf(),0),"tint":color})

func water(p:Vector3,wind:Vector2,film:float):
	var tint=Color(["#a6adb3","#d59e72","#455269"][period])
	tint.a=.028+.082*film
	puffs.append({"center":p,"drift":Vector3(wind.x,.51+.37*film,wind.y),
		"life":0.,"duration":rng.randf_range(.46,.73),"size":rng.randf_range(1.36,2.15),
		"offset":Color(rng.randf(),rng.randf(),0),"tint":tint})

func render_puffs():
	clouds.visible_instance_count=puffs.size()
	for i in puffs.size():
		var puff=puffs[i]
		var t=puff.life/puff.duration
		var size=.449+puff.size*t
		var c=puff.tint
		c.a*=1.-smoothstep(.067,.98,t)
		clouds.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),puff.center))
		clouds.set_instance_color(i,c)
		clouds.set_instance_custom_data(i,puff.offset)
