import unreal as u
from pathlib import Path
root=Path(__file__).resolve().parent
tools=u.AssetToolsHelpers.get_asset_tools()
for file in sorted((root/'Exchange').glob('*.fbx'),key=lambda x:x.stat().st_size):
    name=file.stem
    if name=='Mesa':continue
    if u.EditorAssetLibrary.does_asset_exist('/Game/Mesh/'+name):continue
    task=u.AssetImportTask()
    ui=u.FbxImportUI()
    ui.automated_import_should_detect_type=False
    ui.mesh_type_to_import=u.FBXImportType.FBXIT_STATIC_MESH
    ui.import_mesh=True
    ui.import_materials=False
    ui.import_textures=False
    ui.import_as_skeletal=False
    mesh=ui.static_mesh_import_data
    mesh.combine_meshes=True
    mesh.generate_lightmap_u_vs=False
    mesh.auto_generate_collision=False
    mesh.normal_import_method=u.FBXNormalImportMethod.FBXNIM_IMPORT_NORMALS
    mesh.build_nanite=name.startswith(('Shrub','Ridge'))
    task.filename=str(file)
    task.destination_path='/Game/Mesh'
    task.destination_name=name
    task.automated=True
    task.options=ui
    task.save=True
    task.factory=u.FbxFactory()
    tools.import_asset_tasks([task])
    for obj in task.get_objects():
        if isinstance(obj,u.StaticMesh):
            u.log('APEX loaded '+str(obj.get_path_name())+' '+str(obj.get_bounds().box_extent)+' '+str([str(m.material_slot_name) for m in obj.static_materials])[:150])
u.EditorAssetLibrary.save_directory('/Game/Mesh')
