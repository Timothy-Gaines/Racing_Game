extends SceneTree
const Car=preload("res://vehicle.gd")
const Setup=preload("res://setup.gd")
const World=preload("res://world.gd")
const Circuit=preload("res://circuit.gd")
var dest=get_script().resource_path.get_base_dir()+"/Exchange/"
var file
var materials={}
func _init():
	run.call_deferred()
func begin(label):
	file=FileAccess.open(dest+label+".bin",FileAccess.WRITE)
func emit(mesh,transform,mat,i,node):
	if mesh is ArrayMesh and mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return
	var a=mesh.surface_get_arrays(i)
	var kind="Solid"
	var color=Color("#464447")
	var metal=0.
	var rough=.76
	if mat is StandardMaterial3D:
		color=mat.albedo_color
		metal=mat.metallic
		rough=mat.roughness
	elif mat is ShaderMaterial:
		if not mat.shader:return
		kind=mat.shader.resource_path.get_file().get_basename()
		if kind in ["puffs","ghost","afterfire","contact","wheel_exposure","crowd","fence","rainfall","needles","grove","blade","crags"]:return
		for key in ["pigment","base_color","tint"]:
			var v=mat.get_shader_parameter(key)
			if v is Color:color=v
		if kind=="paint":
			rough=.18
			metal=.58
	if node.begins_with("Glass") or kind=="glazing":
		kind="Window"
		color=Color("#23303a")
		rough=.085
		metal=.52
	if kind in ["asphalt","sandstone","turf","alluvium","kerbs","water"]:
		color=Color({"asphalt":"#41434b","sandstone":"#b56742","turf":"#617336","alluvium":"#c89367","kerbs":"#e94427","water":"#237282"}[kind])
	var id=kind+"_"+color.to_html(false)+"_"+str(roundi(metal*100))+"_"+str(roundi(rough*100))
	materials[id]=[color.to_html(false),metal,rough]
	var ix=PackedInt32Array()
	if a[Mesh.ARRAY_INDEX]!=null:ix=a[Mesh.ARRAY_INDEX]
	var verts=transform*a[Mesh.ARRAY_VERTEX]
	file.store_line(JSON.stringify([id,verts.size(),ix.size(),transform.basis.determinant()<0.]))
	file.store_buffer(verts.to_byte_array())
	file.store_buffer(ix.to_byte_array())
func collect(n,base):
	if n is Node3D and not n.visible:return
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			emit(n.mesh,base*n.global_transform,n.get_active_material(i),i,String(n.name))
	if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
		var m=n.multimesh
		if m.instance_count*m.mesh.get_faces().size()<600000 and m.instance_count<8000:
			for j in m.instance_count:
				for i in m.mesh.get_surface_count():
					emit(m.mesh,base*n.global_transform*m.get_instance_transform(j),n.material_override if n.material_override else m.mesh.surface_get_material(i),i,String(n.name))
	for c in n.get_children():collect(c,base)
func run():
	for model in 2:
		var car=Car.new(Car.mesh_for(model))
		root.add_child(car)
		car.set_paint(0)
		car.set_aero(Setup.preset(model,"Track"))
		car.set_wheel_style(0)
		begin("Car"+str(model))
		collect(car.body,Transform3D.IDENTITY)
		file.close()
		for i in 4:
			begin("Wheel%d%d"%[model,i])
			collect(car.wheels[i],Transform3D(Basis.IDENTITY,-car.pivots[i].position))
			file.close()
			begin("Hub%d%d"%[model,i])
			for p in car.pivots[i].get_children():
				if p!=car.wheels[i]:collect(p,Transform3D(Basis.IDENTITY,-car.pivots[i].position))
			file.close()
		car.free()
	var world=World.new()
	root.add_child(world)
	world.build(Circuit.new(2))
	begin("Mesa")
	collect(world,Transform3D.IDENTITY)
	file.close()
	FileAccess.open(dest+"materials.json",FileAccess.WRITE).store_string(JSON.stringify(materials))
	print("Materials ",materials.size())
	quit()
