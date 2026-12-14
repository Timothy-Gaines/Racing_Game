extends Node3D
## Pleated nylon envelopes with stitched gores and suspended baskets.
## Coordinates are relative to the track so parallax works in any camera.
const PALETTES=[
	["#ed5423","#fff2d9","#172a43"],["#047690","#ffdb81","#132442"],
	["#f3aa2a","#e23724","#fff3cb"],["#1542ab","#edf2fa","#ef3f27"]]
const RINGS=[[0.,1.55],[2.,2.64],[5.,5.3],[8.,8.04],[11.,9.89],[14.,10.53],[16.,10.64],[18.,10.24],[20.,9.3],[22.,7.51],[23.5,5.37],[24.45,2.6],[24.68,0.]]
const N=80

func build(path):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fabric=StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo=true
	fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
	fabric.roughness=.87
	fabric.backlight_enabled=true
	fabric.backlight=Color(.35,.24,.18)
	st.set_material(fabric)
	var station_sets=[[150,708,2170,3020],[260,1490,3670],[114,2090,3910]]
	var idx=0
	for s in station_sets[path.course]:
		var j=roundi(s/path.STEP)
		var direction=(path.point(j+1)-path.point(j)).normalized()
		var right=direction.cross(Vector3.UP).normalized()
		for delta in [0,1,2]:
			var pos=path.point(j)+direction*[474.,640.,845.][delta]+right*[-91.,71.,-37.][delta]
			pos.y+=[78.,118.,137.][delta]+(37. if path.desert else 0.)+sin(s)*24.
			var palette=PALETTES[idx%4]
			for r in range(RINGS.size()-1):
				for a in N:
					var panel=floori(a/4.)
					var dye=0
					if r in [0,1,10]:dye=2
					elif r in [2,9] or (panel+r/2)%5==0:dye=1
					elif panel%5==2 and r in [4,5,6,7]:dye=2
					var col=Color(palette[dye])
					for corner in [0,1,2,0,2,3]:
						var u=a+(1 if corner in [1,2] else 0)
						var v=r+(1 if corner>=2 else 0)
						var axis=Vector3(cos(TAU*u/N),0,sin(TAU*u/N))
						var radius=RINGS[v][1]*(1.-.019*cos(TAU*u/4.))
						var normal=axis if v<6 else axis.lerp(Vector3.UP,pow((v-6)/6.,1.65))
						if v<6:normal.y=-.6
						st.set_normal(normal.normalized())
						st.set_color(col.darkened(.11 if u%4==0 else 0.))
						st.add_vertex(pos+axis*radius+Vector3.UP*RINGS[v][0])
			# Wicker gondola, skirt and steel load lines.
			for k in range(4):
				var a=Vector3(cos(k*PI*.5),0,sin(k*PI*.5))
				var b=a.rotated(Vector3.UP,PI*.5)
				for p in [a,b,b-Vector3.UP,a,b-Vector3.UP,a-Vector3.UP,a,a*1.6+Vector3.UP*3.3,a*1.6+Vector3.UP*3.3+b*.13]:
					st.set_color(Color("#48241c"))
					st.set_normal((a+b).normalized())
					st.add_vertex(pos-Vector3.UP*3.3+p)
			idx+=1
	var batch=MeshInstance3D.new()
	batch.mesh=st.commit()
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

