extends Node3D
## Short, mown grass inside the rail, taller tufts and seed heads outside it.
## Cull in blocks so only a small section is submitted for each camera.
var rng:=RandomNumberGenerator.new()
const BLOCK=19
const CLUSTERS=21
var material:=ShaderMaterial.new()

func build(path):
	rng.seed=82147
	material.shader=preload("res://blade.gdshader")
	var clump=tuft()
	for start in range(86,path.count-58,BLOCK):
		var count=mini(path.count-58-start,BLOCK)
		var data=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.use_colors=true
		data.mesh=clump
		data.instance_count=count*CLUSTERS*2
		var k=0
		for side in [-1.,1.]:
			for i in range(start,start+count):
				var beyond=8.52 if path.kerb(i,side) or path.kerb(i-1,side) or path.kerb(i+1,side) else 7.51
				var hue=sin(float(i)*.123+side)
				for j in CLUSTERS:
					var outer=j>=16
					var offset=side*(rng.randf_range(13.69,17.17) if outer else rng.randf_range(beyond,11.49))
					var along=rng.randf()
					var axis=path.right[i].lerp(path.right[i+1],along)
					var p=path.samples[i].lerp(path.samples[i+1],along)+axis*offset
					var root=path.height_at(p)-(.163 if outer else .029)
					var at=Vector3(p.x,root,p.y)
					var grad=path.slope_at(p)
					var up=Vector3(-grad.x,1.,-grad.y).normalized()
					var pose=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng.randf()*TAU)
					var width=rng.randf_range(.72,1.72)
					var tall=rng.randf_range(.51,1.22)+.14*hue
					if outer:
						tall*=4.34
						width*=2.33
					else:tall*=.61+.57*smoothstep(7.74,11.42,absf(offset))
					pose=pose.scaled_local(Vector3(width,tall,width))
					data.set_instance_transform(k,Transform3D(pose,at))
					var shade=rng.randf_range(.72,1.13)
					var dry=rng.randf_range(0.,.66)+.17*hue
					data.set_instance_color(k,Color(.77+dry*.79,1.-dry*.12,.73+dry*.37)*shade)
					k+=1
		var batch=MultiMeshInstance3D.new()
		batch.multimesh=data
		batch.visibility_range_end=78.
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)

func tuft() -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for j in 27:
		var a=rng.randf()*TAU
		var outward=Vector3(cos(a),0,sin(a))
		var flank=Vector3(-outward.z,0,outward.x)
		var o=outward*rng.randf_range(.001,.286)
		var l=rng.randf_range(.044,.153)
		var w=rng.randf_range(.004,.012)
		var bend=outward*rng.randf_range(.011,.08)
		var mid=o+Vector3.UP*l*.62+bend*.26
		var tip=o+Vector3.UP*l+bend
		var points=[o-flank*w,o+flank*w,mid-flank*w*.6,mid+flank*w*.6,tip]
		var color=Color("#8a9c43") if j%9 else Color("#b4a455")
		var shade=rng.randf_range(.72,1.21)
		for i in [0,1,2,1,3,2,2,3,4]:
			var f=clampf(points[i].y/l,0.,1.)
			st.set_uv(Vector2(0,f))
			st.set_normal((Vector3.UP+outward*.36).normalized())
			st.set_color(color.srgb_to_linear()*(shade*(.14+.86*f)))
			st.add_vertex(points[i])
	st.index()
	return st.commit()
