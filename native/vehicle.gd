extends Node3D

const Spec=preload("res://setup.gd")
const SOURCE=preload("res://assets/k34.glb")
const SOLIS=preload("res://assets/solis.glb")
const FIELD=preload("res://assets/field.glb")
const SOLIS_FIELD=preload("res://assets/solis_field.glb")
const SEAT_V=Vector3(0.,-.136,-.418)
const WORKS=[preload("res://assets/works_kaisei.png"),preload("res://assets/works_solis.png")]
const DECK=preload("res://assets/works_grid.png")
var model:=0
var v10:=false
var sister:MeshInstance3D
var running:StandardMaterial3D
var lid:ShaderMaterial
var mirror_faces=[]
var service={}
var indicators={}
var v_motor:Node3D
var v_drive:Node3D
var v_inlets:Node3D

static func mesh_for(which:int,field:bool=false)->PackedScene:
	if which==Spec.SOLIS:return SOLIS_FIELD if field else SOLIS
	return FIELD if field else SOURCE

const COLORS = ["#1852ae","#abadb1","#e6e6df","#cf151b","#26282d","#15534e","#da8014","#532a63"]
const NAMES = ["Cobalt","Titanium","Pearl","Crimson","Graphite","Pine","Amber","Plum"]
const CUP=preload("res://assets/cup.png")
const ACCENT=["#ff5827","#f9d88f","#ff5128","#fff3dc","#dce84e","#86e8ec"]
const RIMS=["Split silver","Split graphite","Six black","Six bronze"]
const GRAPHICS=["Clean","Club","Grid 34"]
const V_GRAPHICS=["Clean","Club","Works 17"]
const V_RIMS=["Y silver","Y titanium","Six black","Six bronze"]

static func color_name(which:int,index:int):
	return "Tangerine" if which==Spec.SOLIS and index==6 else NAMES[index]

static func pigment(which:int,index:int) -> Color:
	return Color("#fa7a0b" if which==Spec.SOLIS and index==6 else COLORS[index])

var spoke_sets:Array=[[],[]]
var rotors:Array[MeshInstance3D]=[]
var alloy:ShaderMaterial
var machined:ShaderMaterial
var reflective=[]
var rim_index:=-1
var aeroparts={"RoadWing":[],"GT":[],"Blade":[],"Splitter":[],"Strakes":[],"Floor":[]}
var aero_key:=-1
var main_casters=[]
var road_casters=[]
var road_shadows:=false
var hood=[]
var paint: ShaderMaterial
var glass:=ShaderMaterial.new()
var lamps: StandardMaterial3D
var middle: StandardMaterial3D
var body:=Node3D.new()
var exhaust=MeshInstance3D.new()
var combustion=ShaderMaterial.new()
var flash=OmniLight3D.new()
var column:=Node3D.new()
var wheel_hub:=Node3D.new()
var hands:=Node3D.new()
var upper=[]
var lower=[]
const DRIVER=["Helmet","HelmetRim","VisorBolt","Visor","Boot","Suit","Harness","HelmetCarbon","HelmetPrint","HelmetRed","HarnessBuckle","HarnessEdge","HarnessLabel"]
var windows:MeshInstance3D
var front_window:MeshInstance3D
var front_glass:ShaderMaterial
var blades:MeshInstance3D
var beams:=[]
var tails:=[]
var headlights:StandardMaterial3D
var brake_bowls:StandardMaterial3D
var reverse_lens:StandardMaterial3D
var elements:StandardMaterial3D
var covers:=ShaderMaterial.new()
var exposure=preload("res://wheel_exposure.gd").new()
var period:=0
var output:=0.
var wet_body:=false
var inside:=0.
var rear_pedal:=-1.
var reversing:=false
var studio:=false
var lamp_state:=-1.
var wheels:Array[Node3D]=[]
var pivots:Array[Node3D]=[]
var wheels_fwd=[1.22,1.22,-1.44,-1.44]
var wheel_x=[-.78,.78,-.78,.78]

func finish(color:String,metal:float,roughness:float,light:float=0.0) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.metallic=metal
	m.roughness=roughness
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	if light>0:
		m.emission_enabled=true
		m.emission=Color(color)
		m.emission_energy_multiplier=light
	return m

func composite(code:int,shade:String):
	var m=ShaderMaterial.new()
	m.shader=preload("res://composites.gdshader")
	m.set_shader_parameter("mineral",preload("res://assets/mineral.png"))
	m.set_shader_parameter("finish",code)
	m.set_shader_parameter("base_color",Color(shade))
	if code==0:reflective.append(m)
	return m

func precision(color:String,metal:float,roughness:float,turned:bool=false):
	var m=ShaderMaterial.new()
	m.shader=preload("res://precision.gdshader")
	m.set_shader_parameter("tint",Color(color))
	m.set_shader_parameter("roughness",roughness)
	m.set_shader_parameter("metal",metal)
	m.set_shader_parameter("turned",turned)
	reflective.append(m)
	return m

func set_surface(wet:bool):
	paint.set_shader_parameter("water",wet)
	glass.set_shader_parameter("water",wet)
	if lid:lid.set_shader_parameter("water",wet)
	front_glass.set_shader_parameter("water",wet)
	covers.set_shader_parameter("water",wet)
	wet_body=wet
	lamp_state=-1.

func _init(source:PackedScene=SOURCE):
	v10=source==SOLIS or source==SOLIS_FIELD
	model=Spec.SOLIS if v10 else Spec.K34
	if v10:
		wheels_fwd=[1.53,1.53,-1.15,-1.15]
		wheel_x=[-.814,.814,-.829,.829]
		v_motor=Node3D.new()
		v_drive=Node3D.new()
		v_inlets=Node3D.new()
		body.add_child(v_motor)
		v_motor.add_child(v_drive)
		v_motor.add_child(v_inlets)
	add_child(body)
	body.name="Body"
	combustion.shader=preload("res://afterfire.gdshader")
	exhaust.mesh=BoxMesh.new()
	exhaust.name="ExhaustPulse"
	exhaust.material_override=combustion
	exhaust.layers=2
	exhaust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(exhaust)
	flash.omni_range=1.36
	flash.omni_attenuation=1.74
	flash.light_specular=.401
	flash.light_cull_mask=1|2|32|256
	flash.light_color=Color("#ff803b")
	body.add_child(flash)
	exhaust.hide()
	if v10:
		sister=exhaust.duplicate()
		sister.name="SecondPulse"
		body.add_child(sister)
	flash.hide()
	body.add_child(column)
	column.position=Vector3(.362,.792,-.122)+(SEAT_V if v10 else Vector3.ZERO)
	column.rotation.x=-.238
	column.add_child(wheel_hub)
	column.add_child(hands)
	paint=ShaderMaterial.new()
	paint.shader=preload("res://paint.gdshader")
	paint.set_shader_parameter("graphics",preload("res://assets/graphics.png"))
	paint.set_shader_parameter("solis",v10)
	paint.set_shader_parameter("flank_atlas",WORKS[model])
	paint.set_shader_parameter("plate_atlas",DECK)
	set_paint(6 if v10 else 0)
	lamps=finish("#ff0802",.22,.19,2.8)
	middle=finish("#b40c06",.31,.13,.36)
	reflective=[paint,glass]
	var metal=precision("#b9bfc6",.86,.213)
	var trim=finish("#090b0e",.14,.48)
	glass.shader=preload("res://glazing.gdshader")
	glass.set_shader_parameter("solis",v10)
	if v10:
		lid=glass.duplicate()
		lid.set_shader_parameter("engine_lid",true)
		reflective.append(lid)
	front_glass=glass.duplicate()
	reflective.append(front_glass)
	covers.shader=preload("res://lamp_lens.gdshader")
	covers.set_shader_parameter("solis",v10)
	covers.render_priority=1
	reflective.append(covers)
	headlights=finish("#badeff",.61,.092,3.2)
	headlights.albedo_color=Color("#2c3545")
	brake_bowls=finish("#97060a",.12,.16,.15)
	elements=finish("#ea2e1b",.22,.16,.91)
	reverse_lens=finish("#dcdee1",.42,.136,.03)
	alloy=precision("#a7a9ae",.823,.221)
	machined=precision("#d6dde1",.864,.175,true)
	var side_mirror=precision("#c9d2dc",.952,.051)
	side_mirror.set_shader_parameter("door_mirror",true)
	side_mirror.set_shader_parameter("solis",v10)
	running=finish("#d4edff",.18,.116,2.94)
	var finishes={
		"HelmetPrint":finish("#f7f5eb",.241,.187),"HelmetCarbon":precision("#0c1321",.572,.201),
		"HelmetRed":finish("#ed2b0e",.23,.167),"HarnessEdge":finish("#7e140f",.02,.74),
		"HarnessLabel":finish("#ebeee6",.12,.72),"HarnessBuckle":metal,
		"Running":running,"EngineGlass":lid,"Soot":finish("#020101",.01,.92),
		"Gold":precision("#feaa31",.739,.245),"Cam":precision("#e13c17",.61,.263),
		"Coil":finish("#435d82",.43,.337),"Hot":precision("#967552",.728,.338),
		"Stop":brake_bowls,"Reverse":reverse_lens,
		"GlassTrim":precision("#222629",.456,.173),"Heat":precision("#33568d",.78,.22),
		"ClearFlute":finish("#9ca7ae",.64,.178,.042),"Fin":finish("#292f37",.49,.46),
		"GrilleWire":finish("#343a45",.52,.41),"Cherry":finish("#560306",.16,.18),
		"BadgeRed":finish("#ec261a",.38,.19),
		"Paint":paint,"Glass":glass,"Tail":lamps,"Brake":middle,"Bright":metal,
		"Diode":elements,"Lamp":headlights,
		"Red":finish("#600300",.35,.19,.18),"Lens":finish("#bf0501",.43,.15,.46),
		"Reflector":precision("#c7c6c1",.83,.184),"Pillars":finish("#090c10",.35,.22),
		"Grille":finish("#07090e",.09,.76),"Gunmetal":finish("#55575a",.84,.3),
		"Steel":finish("#868a8f",.699,.349),"Amber":finish("#db6e16",.49,.22,.07),
		"Crystal":covers,"Mirror":side_mirror,"Acrylic":covers,
		"Projector":precision("#273755",.621,.099),
		"Dash":composite(3,"#34373b"),"Leather":composite(3,"#22252b"),
		"Cabin":finish("#16191f",.06,.725),"Fabric":composite(4,"#3f454b"),
		"Stitch":finish("#aa3429",.0,.74),"SteerRim":composite(3,"#171a1d"),
		"SteerStitch":finish("#942718",0.,.63),"SteerMetal":finish("#66696e",.71,.33),
		"SteerBright":metal,"SteerInset":trim,"SteerMark":finish("#ea4b2b",.03,.49),
		"Gauge":finish("#e08b46",.03,.36,.76),"Heater":finish("#553c22",.43,.38),
		"Carbon":composite(0,"#28292f"),"Seals":trim,"Trim":trim,
		"Plate":finish("#131821",.23,.38),"Number":finish("#e5e8e9",.11,.38,.18),
		"Badge":finish("#f4f7ff",.51,.27),"Brushed":precision("#9698a4",.85,.297),
		"Titanium":precision("#808498",.87,.245),"WheelWells":trim,"Undertray":trim,
		"WheelRubber":composite(1,"#242427"),"WheelRim":alloy,
		"WheelHub":precision("#39414a",.75,.243),"WheelEdge":machined,
		"WheelNut":machined,"CaliperTrim":finish("#860c09",.4,.24),
		"CaliperScript":finish("#f2eeeb",.51,.24),
		"WheelScript":finish("#37393b",.03,.63),
		"WheelLip":machined,"WheelBore":trim,"WheelBarrel":trim,
		"WheelRotor":composite(2,"#8b8d8e"),"Caliper":finish("#d91f02",.42,.26),
		"Suit":finish("#202637",.03,.8),"Helmet":finish("#dbe0e5",.37,.19),
		"Harness":finish("#df431d",.04,.76),"Visor":finish("#152c43",.71,.078),
		"Boot":trim,"HelmetRim":trim,"VisorBolt":metal,
		"Grip":composite(3,"#1c1f28"),"GripPanel":finish("#3b424e",.09,.59),
		"GripMark":finish("#ebeced",.07,.51),"GripAccent":finish("#f13e15",.02,.52),
		"UpperArm":finish("#1c2031",.02,.767),"Forearm":finish("#242939",.03,.74)}
	if v10:
		finishes["SteerCarbon"]=composite(0,"#303138")
		finishes["SteerLetter"]=finish("#e2e2e3",.073,.52,.287)
		finishes["KeyInk"]=finish("#d3dee8",.097,.521,.294)
		finishes["SteerRim"]=composite(7,"#19191f")
		finishes["Grip"]=composite(6,"#222536")
		finishes["GripPanel"]=composite(6,"#343d4c")
		finishes["Forearm"]=composite(5,"#242b3b")
		finishes["UpperArm"]=composite(4,"#202538")
		finishes["Dash"]=composite(3,"#303037")
		finishes["Helmet"]=finish("#ff870a",.32,.18)
		finishes["Harness"]=finish("#f64f11",.04,.72)
		finishes["Caliper"]=finish("#ffaa11",.46,.315)
		finishes["CaliperTrim"]=finish("#be5104",.42,.27)
		finishes["WheelScript"]=finish("#7e7a71",.051,.541)
		finishes["GripAccent"]=finish("#ff8a02",.041,.43)
		finishes["Stitch"]=finish("#c6601b",.0,.71)
		finishes["SteerStitch"]=finish("#b66514",.0,.6)
		finishes["SteerMark"]=finish("#f78119",.0,.61)
	for i in 4:
		var pivot=Node3D.new()
		var wheel=Node3D.new()
		add_child(pivot)
		pivot.position=Vector3(wheel_x[i],.333,-wheels_fwd[i])
		if v10:pivot.scale.x=1.035 if i<2 else 1.16
		pivot.add_child(wheel)
		pivots.append(pivot)
		wheels.append(wheel)
	set_entry(-1)
	var raw=source.instantiate()
	for obj in raw.get_children():
		if not obj is MeshInstance3D:continue
		var key=String(obj.name).get_slice("__",0)
		var group=String(obj.name).get_slice("__",1)
		if group in aeroparts:aeroparts[group].append(obj)
		if group in ["Bonnet","Pins"]:hood.append(obj)
		if group=="Pins":aeroparts.Strakes.append(obj)
		if group in ["RodL","RodR","LiftL","LiftR"]:service[group]=obj
		if key=="Mirror":mirror_faces.append(obj)
		obj.material_override=finishes.get(key,trim)
		if key=="LampKey":
			indicators[group]=finish("#372016",.17,.302,.075)
			indicators[group].emission=Color("#ff9b29")
			obj.material_override=indicators[group]
		if key=="Glass":
			if "Windscreen" in String(obj.name):
				front_window=obj
				obj.material_override=front_glass
			elif group!="Quarter":windows=obj
		elif key=="Wipers":
			blades=obj
			for key_id in blades.get_blend_shape_count():blades.set_blend_shape_value(key_id,0.)
			obj.extra_cull_margin=1.
		obj.layers=8 if key in ["Cabin","Stitch","Leather","Dash","Fabric","Gauge","KeyInk","LampKey"] or key.begins_with("Steer") else 2
		if key.begins_with("Grip"):obj.layers=8
		if key in DRIVER:obj.layers=16
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if key in ["UpperArm","Forearm"]:
			for side in 2:
				var sleeve=obj.duplicate()
				sleeve.layers=8
				body.add_child(sleeve)
				if key=="UpperArm":upper.append(sleeve)
				else:lower.append(sleeve)
		elif key.begins_with("Caliper") or key.begins_with("Wheel") and key!="WheelWells":
			for i in 4:
				var clone=obj.duplicate()
				var target=pivots[i] if key.begins_with("Caliper") else wheels[i]
				target.add_child(clone)
				if key=="WheelRotor":rotors.append(clone)
				if "__" in String(obj.name):
					spoke_sets[1 if String(obj.name).ends_with("__Track") else 0].append(clone)
				if i%2==0:
					clone.scale.x=-1.
					if key=="WheelScript":clone.scale.z=-1.
		else:
			obj.owner=null
			raw.remove_child(obj)
			if key.begins_with("Steer"):wheel_hub.add_child(obj)
			elif key.begins_with("Grip"):hands.add_child(obj)
			elif v10 and group=="Drive":v_drive.add_child(obj)
			elif v10 and group=="Motor":v_motor.add_child(obj)
			elif v10 and group=="Stack":v_inlets.add_child(obj)
			else:body.add_child(obj)
	raw.free()
	set_aero({})
	exposure.install(self)
	set_wheel_style(1 if v10 else 0)
	var shadow=MeshInstance3D.new()
	shadow.mesh=PlaneMesh.new()
	shadow.mesh.size=Vector2(3.1,6.15)
	shadow.layers=64
	shadow.position.y=.023
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var contact=ShaderMaterial.new()
	contact.shader=preload("res://contact.gdshader")
	if v10:shadow.position.z=-.257
	shadow.material_override=contact
	add_child(shadow)

func detail_shadows(simple:bool):
	if simple==road_shadows:return
	road_shadows=simple
	if main_casters.is_empty():
		# Directional shadows are rendered for every cascade and every live
		# mirror. Project the same body and rolling tires through a lighter
		# version of the closed car. The visible, articulated rig never swaps.
		for part in find_children("*","MeshInstance3D",true,false):
			if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED:
				var group=String(part.name).get_slice("__",1)
				if not group in aeroparts:main_casters.append(part)
		var outline=mesh_for(model,true).instantiate()
		var shade=StandardMaterial3D.new()
		shade.cull_mode=BaseMaterial3D.CULL_DISABLED
		for part in outline.get_children():
			if not part is MeshInstance3D:continue
			if not String(part.name) in ["Paint","Trim","WheelRubber","Cabin"]:continue
			for link in (wheels if String(part.name)=="WheelRubber" else [body]):
				var caster=MeshInstance3D.new()
				caster.mesh=part.mesh
				caster.layers=2
				caster.material_override=shade
				caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				if link!=body and wheels.find(link)%2==0:caster.scale.x=-1.
				link.add_child(caster)
				road_casters.append(caster)
		outline.free()
		if road_casters.size()!=7:
			push_error("Shadow rig count %d, expected 7"%road_casters.size())
			simple=false
	for obj in main_casters:
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if simple else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for obj in road_casters:obj.visible=simple

func add_lights():
	for s in [-1.,1.]:
		var light=SpotLight3D.new()
		light.position=Vector3(.739*s,.538,-2.417) if v10 else Vector3(.61*s,.625,-2.377)
		light.rotation=Vector3(-.073,-.034*s,0.)
		light.spot_range=84.
		light.spot_angle=30.6
		light.spot_angle_attenuation=1.818
		light.spot_attenuation=.911
		light.light_color=Color("#d9e7ff")
		light.light_energy=8.2
		light.light_specular=.48
		light.light_cull_mask=1|256
		body.add_child(light)
		beams.append(light)
		var rear=OmniLight3D.new()
		rear.position=Vector3(s*.54,.639,2.092) if v10 else Vector3(s*.56,.714,2.493)
		rear.omni_range=2.48
		rear.omni_attenuation=1.27
		rear.light_cull_mask=1|256
		rear.light_color=Color("#ff1205")
		rear.light_specular=.71
		body.add_child(rear)
		tails.append(rear)

func set_time(index:int):
	period=index
	lamp_state=-1.
	update_lights(rear_pedal,reversing,inside)
	for m in reflective:
		if m!=glass and m!=front_glass and m!=lid:m.set_shader_parameter("light_scale",[1.,.942,.487][period])
	if lid:lid.set_shader_parameter("night_fade",[1.,.75,.09][period])
	glass.set_shader_parameter("night_fade",[1.,.75,.09][period])
	front_glass.set_shader_parameter("night_fade",[1.,.75,.09][period])

func showcase(on:bool):
	for m in reflective:m.set_shader_parameter("studio",on)
	for sleeve in upper+lower:sleeve.visible=not on
	hands.visible=not on
	studio=on
	if on:
		windows.show()
		for face in mirror_faces:face.show()
	lamp_state=-1.
	update_lights(rear_pedal,reversing,inside)

func update_lights(braking:float,reverse:bool,covered:float):
	var level=maxf([.0,.468,1.][period],maxf(.574 if wet_body else 0.,covered*.93)) if not studio else .0
	var pedal=clampf(braking,0.,1.)
	if lamp_state==level and rear_pedal==pedal and reversing==reverse:
		inside=covered
		return
	inside=covered
	lamp_state=level
	rear_pedal=pedal
	reversing=reverse
	output=level*level
	covers.set_shader_parameter("beam",level)
	covers.set_shader_parameter("pedal",pedal)
	covers.set_shader_parameter("backing",1. if reversing and not studio else 0.)
	for lamp in beams:
		lamp.visible=level>.01
		lamp.light_energy=8.2*output
	for lamp in tails:
		lamp.visible=level>.01
		lamp.light_energy=output*(.264+pedal*1.035)
	headlights.emission_energy_multiplier=(1.345 if v10 else .067)+15.1*output
	running.emission_energy_multiplier=(2.83 if studio else 3.2)-1.478*level
	lamps.emission_energy_multiplier=(2.18 if v10 else .394)+1.018*level+pedal*5.42
	brake_bowls.emission_energy_multiplier=.046+.234*level+pedal*6.18
	elements.emission_energy_multiplier=(1.67 if v10 else .53)+1.613*level+pedal*8.1
	reverse_lens.emission_energy_multiplier=4.3 if reversing else .025
	middle.emission_energy_multiplier=.01+pedal*9.0

func project_lights(asphalt:ShaderMaterial):
	asphalt.set_shader_parameter("dipped",output)
	asphalt.set_shader_parameter("housing",Vector3(.739,.538,-2.326) if v10 else Vector3(.613,.623,-2.296))
	if output>.0001:asphalt.set_shader_parameter("lamp_frame",body.global_transform.affine_inverse())

func set_aero(t:Dictionary):
	if v10:v_inlets.position.y=(float(t.get("ram",205))-205.)*.00029
	var nose=int(t.get("splitter",0))
	var floor_kit=int(t.get("tray",0))
	var wing=int(t.get("wing",0))
	var incidence=int(t.get("incidence",8))
	var key=nose+floor_kit*4+wing*8+incidence*16
	if aero_key==key:return
	aero_key=key
	var pivot=Vector3(0.,1.164,2.075) if v10 else Vector3(0.,1.341,2.122)
	for group in aeroparts:
		var enabled=false
		match group:
			"RoadWing":enabled=wing==0
			"GT","Blade":enabled=wing>0
			"Splitter":enabled=nose>0
			"Strakes":enabled=nose==2
			"Floor":enabled=floor_kit>0
		for part in aeroparts[group]:
			part.visible=enabled
			if group=="Blade":
				part.rotation.x=-deg_to_rad(incidence)
				part.position=pivot-part.basis*pivot

func set_paint(index:int):
	paint.set_shader_parameter("pigment",pigment(model,index))
	paint.set_shader_parameter("livery_palette",[0,1,1,2,0,0,2,0][index])
	paint.set_shader_parameter("metal",.629 if v10 and index==6 else [.637,.72,.416,.458,.693,.607,.584,.648][index])

func set_entry(id:int):
	for material in [paint,glass,front_glass]:
		material.set_shader_parameter("cup_atlas",CUP)
		material.set_shader_parameter("entrant",id)
		material.set_shader_parameter("race_accent",Color("#e81e07" if v10 and id<=1 else ACCENT[maxi(0,id)]))

func set_graphics(index:int):
	paint.set_shader_parameter("livery",index)

func set_wheel_style(index:int):
	if rim_index==index:return
	rim_index=index
	for i in 2:
		for mesh in spoke_sets[i]:mesh.visible=(i==int(index>=2))
	alloy.set_shader_parameter("tint",Color(["#afb0b5","#63656e","#252629","#b38c62"][index]))
	alloy.set_shader_parameter("roughness",[.226,.254,.272,.245][index])
	machined.set_shader_parameter("tint",Color(["#c7cdd2","#bbc0c7","#676970","#d9b483"][index]))
	if v10 and index==1:
		alloy.set_shader_parameter("tint",Color("#716962"))
		alloy.set_shader_parameter("roughness",.201)
		machined.set_shader_parameter("tint",Color("#cebca1"))
	exposure.change(index>=2,alloy)

func sleeve_pose(joint:Vector3,aim:Vector3) -> Transform3D:
	var delta=aim-joint
	var turn=Basis(Quaternion(Vector3.UP,delta.normalized()))
	return Transform3D(turn.scaled_local(Vector3(1.,delta.length()/.3,1.)),joint)

func articulate(angle:float):
	# The hands slide along the rim at very large parking angles. A projected
	# elbow pole keeps each arm outside the chest and below its shoulder.
	hands.rotation.z=clampf(angle,-1.19,1.19)
	for i in 2:
		var s=-1. if i==0 else 1.
		var shoulder=Vector3(.362+.169*s,.888,.339)+(SEAT_V if v10 else Vector3.ZERO)
		var wrist=column.transform*hands.transform*Vector3(.202*s,-.031,.094)
		var axis=(wrist-shoulder).normalized()
		var bend=Vector3(.372*s,-1.,.38).slide(axis).normalized()
		var half=(wrist-shoulder)*.5
		var elbow=shoulder+half+bend*sqrt(maxf(.0006,.294*.294-half.length_squared()))
		upper[i].transform=sleeve_pose(elbow,shoulder)
		lower[i].transform=sleeve_pose(elbow,wrist)

func afterfire(sim):
	var peak=sim.exhaust_peak
	var age=sim.exhaust_age
	var influence=smoothstep(.14,1.19,peak)
	var phase=(age-.007)/(.052+influence*.092)
	if phase<=.0 or phase>=1. or peak<.147:
		if exhaust.visible:
			exhaust.hide()
			if sister:sister.hide()
			flash.hide()
		return
	exhaust.show()
	flash.show()
	var decay=smoothstep(.0,.14,phase)*(1.-smoothstep(.24,.93,phase))
	var power=peak*decay*(.81+.162*sin(28.21*phase)+.061*cos(13.5*phase))
	var length=.104+.052*influence+(.12+.31*influence)*smoothstep(0.,.33,phase)*(1.-.71*smoothstep(.403,.91,phase))
	# Start 64 mm inboard of the slash-cut rim. Local +Z points aft.
	exhaust.scale=Vector3(.222+.046*influence,.224+.05*influence,length)
	exhaust.position=Vector3(-.568,.207,2.364+length*.5)
	combustion.set_shader_parameter("phase",phase)
	combustion.set_shader_parameter("power",power)
	flash.position=Vector3(-.60,.237,2.487+length*.32)
	if v10:
		exhaust.position=Vector3(-.104,.421,1.968+length*.5)
		exhaust.scale=Vector3(.242,.242,length)
		sister.show()
		sister.transform=exhaust.transform
		sister.position.x=.104
		flash.position=Vector3(0.,.444,2.083+length*.32)
	flash.light_energy=power*(1.72 if v10 else 1.23)

func indicate(sim):
	if indicators.is_empty():return
	for key in indicators:
		var level=.02
		match key:
			"LIGHT":level=1.4 if lamp_state>.1 else .02
			"MAP":level=1.2 if sim.t.engine>100 else .24
			"TC":level=3.8 if sim.tc_active else .76 if sim.t.tc else .02
			"ABS":level=3.8 if sim.abs_active else .76 if sim.t.abs_on else .02
			"IGN":level=.96 if sim.rpm>500. else .02
			"ESC":level=3.52 if sim.esc_active else .76 if sim.t.esc else .02
			"RAIN":level=1.27 if sim.t.compound==3 else .02
			"WIPER":level=1.41 if wet_body else .02
		var status_light=indicators[key]
		if not is_equal_approx(status_light.emission_energy_multiplier,level):status_light.emission_energy_multiplier=level

func sync(sim,shutter:float=0.):
	afterfire(sim)
	set_aero(sim.t)
	exposure.update(sim,shutter)
	position=Vector3(sim.pos.x,sim.height,sim.pos.y)
	rotation=sim.incline
	body.position.y=(sim.t.height-115)*.001+sim.heave
	body.rotation=Vector3(sim.pitch,0,sim.roll)
	wheel_hub.rotation.z=-sim.steer*13.4
	articulate(-sim.steer*13.4)
	update_lights(sim.braking,sim.gear==0,sim.track.in_tunnel(sim.pos))
	if v10:indicate(sim)
	for i in 4:
		pivots[i].position.y=.333+sim.wheel_height(i)
		pivots[i].rotation.y=-sim.alignment[i]
		pivots[i].rotation.z=-signf(wheel_x[i])*sim.camber[i]+sim.roll
		wheels[i].rotation.x=-sim.wheel_angle[i]
		rotors[i].set_instance_shader_parameter("disc_celsius",sim.disc_temp[i])
