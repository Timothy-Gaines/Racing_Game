import bpy, numpy as np, json
from pathlib import Path
root=Path(__file__).parent/'Exchange'
materials=json.loads((root/'materials.json').read_text())
for f in sorted(root.glob('*.bin')):
    if (root/'Lines.bin').exists() and f.stem!='Lines' and '--lines' in __import__('sys').argv:continue
    if f.stem=='Mesa' or f.with_suffix('.fbx').exists() and f.stem.startswith(('Car','Wheel','Hub')):continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pts,tri,ids,keys=[],[],[],{}
    count=0
    with f.open('rb') as data:
        while line:=data.readline():
            name,n,m,mirror=json.loads(line)
            v=np.frombuffer(data.read(n*12),'<f4').reshape(-1,3)
            idx=(np.frombuffer(data.read(m*4),'<i4') if m else np.arange(n,dtype=np.int32)).reshape(-1,3)
            if not mirror:idx=idx[:,::-1]
            pts.append(v[:,[2,0,1]]*np.array([-1,-1,1],np.float32))
            tri.append(idx+count)
            ids.append(np.full(len(idx),keys.setdefault(name,len(keys)),dtype=np.int32))
            count+=n
    if not pts:continue
    print(f.name,count,len(keys),flush=True)
    mesh=bpy.data.meshes.new(f.stem)
    for key in keys:
        hexcolor,metal,rough=materials[key]
        mat=bpy.data.materials.new('AP_'+key)
        mat.diffuse_color=[(v/255)**2.2 for v in bytes.fromhex(hexcolor)]+[1]
        mat.metallic=metal
        mat.roughness=rough
        mesh.materials.append(mat)
    verts=np.concatenate(pts)
    faces=np.concatenate(tri)
    mesh.vertices.add(len(verts))
    mesh.vertices.foreach_set('co',verts.ravel())
    mesh.loops.add(faces.size)
    mesh.loops.foreach_set('vertex_index',faces.ravel())
    mesh.polygons.add(len(faces))
    mesh.polygons.foreach_set('loop_start',np.arange(0,faces.size,3,dtype=np.int32))
    mesh.polygons.foreach_set('material_index',np.concatenate(ids))
    mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    mesh.validate()
    mesh.update()
    ob=bpy.data.objects.new(f.stem,mesh)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    ob.select_set(True)
    mesh.set_sharp_from_angle(angle=.75)
    bpy.ops.export_scene.fbx(filepath=str(f.with_suffix('.fbx')),use_selection=True,axis_forward='-Z',axis_up='Y',bake_anim=False,add_leaf_bones=False)
