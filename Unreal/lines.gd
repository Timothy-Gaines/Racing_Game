extends SceneTree
const Circuit=preload("res://circuit.gd")
var c=Circuit.new(2)
var colors={}
var f
func strip(x,w,first,end,code):
	var v=PackedVector3Array()
	for i in range(first,end):
		var a=c.point(i,x-w,.013)
		var b=c.point(i,x+w,.013)
		var d=c.point(i+1,x+w,.013)
		var e=c.point(i+1,x-w,.013)
		v.append_array(PackedVector3Array([a,b,d,a,d,e]))
	var key="Solid_"+code+"_0_61"
	colors[key]=[code,0.,.61]
	f.store_line(JSON.stringify([key,v.size(),0,false]))
	f.store_buffer(v.to_byte_array())
func _init():
	var root_dir=get_script().resource_path.get_base_dir()+"/Exchange/"
	colors=JSON.parse_string(FileAccess.get_file_as_string(root_dir+"materials.json"))
	f=FileAccess.open(root_dir+"Lines.bin",FileAccess.WRITE)
	for signum in [-1.,1.]:
		strip(signum*7.01,.088,0,c.count,"e8e2d8")
		strip(signum*7.19,.05,0,c.count,"f08b13")

	f.close()
	FileAccess.open(root_dir+"materials.json",FileAccess.WRITE).store_string(JSON.stringify(colors))
	quit()
