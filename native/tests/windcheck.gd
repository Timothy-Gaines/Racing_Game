extends SceneTree
## Geometry contract between the editable Blender source and the assembled car.
## This checks actual imported arrays and morph targets, not filename counts.
const Source=preload("res://assets/k34.glb")
const Car=preload("res://vehicle.gd")
var failures=0
var tests=0

func check(valid:bool,why:String):
	tests+=1
	if not valid:
		failures+=1
		push_error(why)

func _init():
	var raw=Source.instantiate()
	var triangles=0
	var points=0
	var parts=0
	var normal_errors=0
	var nonfinite=0
	var extent: AABB
	for mesh in raw.get_children():
		if not mesh is MeshInstance3D:continue
		var geo=mesh.mesh
		var bb=geo.get_aabb()
		extent=bb if parts==0 else extent.merge(bb)
		parts+=1
		for surface in geo.get_surface_count():
			var arrays=geo.surface_get_arrays(surface)
			var vertices=arrays[Mesh.ARRAY_VERTEX]
			var normals=arrays[Mesh.ARRAY_NORMAL]
			points+=vertices.size()
			triangles+=floori((arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] else vertices.size())/3.)
			for i in vertices.size():
				if not vertices[i].is_finite():nonfinite+=1
				if not normals[i].is_finite() or normals[i].length_squared()<.92:normal_errors+=1
			if mesh.name=="Glass__Windscreen":
				var uv=arrays[Mesh.ARRAY_TEX_UV]
				var max_error=.0
				var low=2.
				var high=0.
				for i in vertices.size():
					max_error=maxf(max_error,absf((uv[i].x-.5)*1.6-vertices[i].x))
					low=minf(low,uv[i].y)
					high=maxf(high,uv[i].y)
				check(low<.0002 and high>.95 and max_error<.0006,"Windshield refraction and sweep chart")
			if mesh.name=="Wipers":
				var shapes=geo.surface_get_blend_shape_arrays(surface)
				check(shapes.size()==10,"Ten windscreen sweep poses")
				for k in mesh.get_blend_shape_count():check(mesh.get_blend_shape_value(k)==0.,"Wipers parked on import")
				var reach=0.
				var error=0.
				for shape in shapes:
					var offset=shape[Mesh.ARRAY_VERTEX]
					if offset.size()!=vertices.size():error+=1
					for i in offset.size():
						var delta=offset[i]
						if geo.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:delta-=vertices[i]
						reach=maxf(reach,delta.length())
						if not delta.is_finite():error+=1
				print("Wiper travel ",reach)
				check(error==0 and reach>.61 and reach<1.27,"Blade motion and topology")
	print("Model  ",parts," sections, ",points," vertices, ",triangles," triangles in the runtime source")
	print("Envelope  ",extent,"   short normals ",normal_errors)
	check(parts>85 and triangles>105000,"Detailed imported car")
	check(nonfinite==0 and normal_errors==0,"Finite, normalized geometry")
	check(extent.size.z>4.5 and extent.size.z<5.1 and extent.size.x>2.08 and extent.size.x<2.42,"Car dimensions in metres")
	raw.free()
	var model=Car.new()
	check(model.wheels.size()==4 and model.rotors.size()==4 and model.pivots.size()==4,"Rotor and hub at every corner")
	check(model.lower.size()==2 and model.upper.size()==2 and model.front_window!=null and model.windows!=null,"Articulated cockpit")
	for choice in Car.RIMS.size():
		model.set_wheel_style(choice)
		for design in 2:
			var count=0
			for mesh in model.spoke_sets[design]:
				if mesh.visible:count+=1
			check((count>=4 if design==int(choice>=2) else count==0),"Only selected wheels are visible")
	var film=model.exposure
	var wheels={"wheel_speed":[103.,0.,-28.,11.]}
	film.update(wheels,1./125.)
	check(film.covers[0].visible and not film.covers[1].visible and film.covers[2].visible,"Independent exposure, locked and reversing wheels")
	check(film.strength[0]==1. and film.strength[3]>0. and film.strength[3]<1.,"Continuous transition into wheel motion")
	check(film.castings[0].size()==4 and film.embossed[0].size()==1,"All moving spokes and sidewall script linked")
	for casting in film.castings[0]:
		check(casting.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"Exposure retains shadow casters")
	film.update(wheels,0.)
	check(not film.covers[0].visible and film.strength[2]==0. and film.castings[0][0].transparency==0.,"Sharp wheels with closed shutter")
	model.add_lights()
	model.set_surface(false)
	model.set_time(0)
	check(not model.beams[0].visible and model.output==0.,"No low beams on a dry morning")
	model.update_lights(.0,false,1.)
	check(model.beams[0].visible and model.output>.8,"Tunnel switches on low beams")
	model.update_lights(.0,false,0.)
	check(not model.beams[0].visible,"Tunnel exit returns to daylight")
	model.set_surface(true)
	model.update_lights(.0,false,0.)
	check(model.beams[1].visible and model.output>.2 and model.output<.8,"Reduced output in rain")
	model.set_time(2)
	var dim=model.tails[1].light_energy
	model.update_lights(1.,true,0.)
	check(model.beams.size()==2 and model.output==1. and model.tails[1].light_energy>dim*2.,"Dusk brake lamps")
	check(model.reverse_lens.emission_energy_multiplier>2.,"Reverse lens")
	model.showcase(true)
	check(not model.beams[0].visible and not model.tails[1].visible,"Studio lighting override")
	model.showcase(false)
	check(model.beams[0].visible and model.output==1.,"Return to running lights")
	model.free()
	print("Geometry: %d checks, %d failures"%[tests,failures])
	quit(0 if failures==0 else 1)
