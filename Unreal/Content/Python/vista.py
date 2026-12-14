import json, socket, math, traceback
from pathlib import Path
import unreal as u
V=u.Vector
R=u.Rotator
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
data=root/'Exchange'
catalog=json.loads((data/'materials.json').read_text())
assets=u.EditorAssetLibrary
ed=u.get_editor_subsystem(u.UnrealEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
tools=u.AssetToolsHelpers.get_asset_tools()
lib=u.MaterialEditingLibrary
pool={}
coats={}
cars=[]
age=0
last_model=-1
received=0
active_test='-ApexTest' in u.SystemLibrary.get_command_line()
def flag(name):return name in u.SystemLibrary.get_command_line()
def color(s):
    return u.LinearColor(*[(c/255)**2.2 for c in bytes.fromhex(s)],1.)

def master():
    if assets.does_asset_exist('/Game/Surface'):return assets.load_asset('/Game/Surface')
    mat=tools.create_asset('Surface','/Game',u.Material,u.MaterialFactoryNew())
    mat.set_editor_property('two_sided',True)
    for i,(name,prop) in enumerate([('Tint','BASE_COLOR'),('Metal','METALLIC'),('Rough','ROUGHNESS'),('Glow','EMISSIVE_COLOR')]):
        node=lib.create_material_expression(mat,u.MaterialExpressionVectorParameter if i in (0,3) else u.MaterialExpressionScalarParameter,-400,200*i)
        node.set_editor_property('parameter_name',name)
        lib.connect_material_property(node,'',getattr(u.MaterialProperty,'MP_'+prop))
    lib.recompile_material(mat)
    assets.save_loaded_asset(mat)
    return mat

def finish(slot,model):
    key=str(slot).removeprefix('AP_')
    if key not in catalog:return None
    rgb,metal,rough=catalog[key]
    if key.startswith('paint'):rgb='ef590b' if model else '0855dc'
    if key=='Solid_ffffff_0_86':rgb='68602f'
    if key.startswith('asphalt'):rough=.55
    ident=(key,rgb)
    if ident not in pool:
        kind='Land' if key.startswith(('asphalt','sandstone','alluvium')) else 'Enamel' if key.startswith('paint') else 'Glass' if key.startswith(('lamp_lens','Window')) else 'default'
        m=u.MaterialLibrary.create_dynamic_material_instance(ed.get_editor_world(),coats.get(kind,base))
        if kind=='Land':m.set_scalar_parameter_value('Mode',1 if key.startswith('asphalt') else 2 if key.startswith('sandstone') else 3)
        if kind=='Glass':m.set_scalar_parameter_value('Opacity',.10 if key.startswith('lamp_lens') else .39)
        if rgb=='2c3545' or rgb=='d4edff':m.set_vector_parameter_value('Glow',u.LinearColor(4,6,9,1))
        m.set_vector_parameter_value('Tint',color(rgb))
        m.set_scalar_parameter_value('Metal',metal)
        m.set_scalar_parameter_value('Rough',rough)
        if rgb not in ('2c3545','d4edff'):m.set_vector_parameter_value('Glow',color('fd1a05' if rgb[:2]>'90' and rgb[2:4]<'34' and model>=0 else '000000'))
        pool[ident]=m
    return pool[ident]

def spawn(cls):
    actor=actors.spawn_actor_from_class(cls,V(0,0,0),R(),False)
    actor.set_actor_location_and_rotation(V(0,0,0),R(),False,True)
    return actor
def mesh(name,model=-1):
    obj=assets.load_asset('/Game/Mesh/'+name)
    assert obj,name
    a=spawn(u.StaticMeshActor)
    a.set_actor_label(name)
    c=a.static_mesh_component
    if model>=0:c.set_mobility(u.ComponentMobility.MOVABLE)
    c.set_static_mesh(obj)
    for i,slot in enumerate(obj.static_materials):
        mat=finish(slot.material_slot_name,model)
        if mat:c.set_material(i,mat)
    return a

def transform(t):
    return V(*t[0]),u.MathLibrary.make_rot_from_xz(V(*t[1]),V(*t[2]))
def set_pose(state):
    global last_model,light_key
    if state['course']!=2:return
    model=state['model']
    key=(state['period'],state['wet'])
    if key!=light_key:
        p,rain=key
        sun.set_actor_rotation(R(roll=0,pitch=[-47,-17,-7][p],yaw=[65,156,118][p]),False)
        sun.light_component.set_intensity([27,9,1.2][p]*(.52 if rain else 1))
        sun.light_component.set_light_color([u.LinearColor(1,.91,.81,1),u.LinearColor(1,.66,.39,1),u.LinearColor(.29,.42,.87,1)][p])
        fog.set_fog_density(.027 if rain else [.0037,.0055,.011][p])
        for (material_id,_),mi in pool.items():
            if material_id.startswith('asphalt'):mi.set_scalar_parameter_value('Rough',.185 if rain else .49)
        light_key=key
    for key,mi in brake_materials:
        mi.set_vector_parameter_value('Glow',u.LinearColor(.74+state['brake']*5,.024,.009,1))
    if last_model!=model:
        for j,rig in enumerate(cars):
            for part in rig:part.set_is_temporarily_hidden_in_editor(j!=model)
        last_model=model
    for actor,t in zip(cars[model],[state['body']]+state['wheels']+state['hubs']):
        actor.set_actor_location_and_rotation(*transform(t),False,True)
    loc,rot=transform(state['camera'])
    ed.set_level_viewport_camera_info(loc,rot)
    camera.set_actor_location_and_rotation(loc,rot,False,True)
    camera.camera_component.set_field_of_view(math.degrees(2*math.atan(math.tan(math.radians(state['vfov']/2))*16/9)))

def setup():
    global base,camera,udp,sun,fog,light_key,brake_materials
    light_key=None
    base=master()
    import coatings
    for kind in ['Land','Enamel','Glass']:
        try:coats[kind]=coatings.make(kind)
        except Exception:u.log_warning(traceback.format_exc())
    tiles=[f.stem for f in (root/'Content'/'Mesh').glob('*.uasset') if f.stem.startswith(('Road','Shrub','Ridge','Lines'))]
    if len(tiles)!=21:raise RuntimeError('Red Mesa requires 21 geometry assets')
    if tiles:
        for part in tiles:mesh(part)
    else:
        ground=spawn(u.StaticMeshActor)
        ground.static_mesh_component.set_static_mesh(assets.load_asset('/Engine/BasicShapes/Plane'))
        ground.set_actor_scale3d(V(1600,1600,1))
        ground.set_actor_location(V(0,0,-8),False,True)
        ground.static_mesh_component.set_material(0,finish('asphalt_41434b_0_76',-1))
    for i in range(2):
        cars.append([mesh('Car'+str(i),i)]+[mesh(f'{part}{i}{j}',i) for part in ['Wheel','Hub'] for j in range(4)])
    brake_materials=[(key,mi) for (key,_),mi in pool.items() if key.startswith(('Solid_97060a','Solid_ea2e1b','Solid_bf0501'))]
    sun=spawn(u.DirectionalLight)
    sun.set_actor_rotation(R(roll=0,pitch=-17,yaw=156),False)
    sun.light_component.set_mobility(u.ComponentMobility.MOVABLE)
    sun.light_component.set_intensity(9)
    sun.light_component.set_light_color(u.LinearColor(1,.66,.39,1))
    sun.light_component.set_editor_property('atmosphere_sun_light',True)
    spawn(u.SkyAtmosphere)
    sky=spawn(u.SkyLight).light_component
    sky.set_mobility(u.ComponentMobility.MOVABLE)
    sky.set_editor_property('real_time_capture',True)
    sky.set_intensity(1.2)
    fog=spawn(u.ExponentialHeightFog).component
    fog.set_fog_density(.0055)
    if hasattr(fog,'set_volumetric_fog'):fog.set_volumetric_fog(True)
    if hasattr(u,'VolumetricCloud'):spawn(u.VolumetricCloud)
    camera=spawn(u.CameraActor)
    pp=camera.camera_component.get_editor_property('post_process_settings')
    for name,value in [('auto_exposure_bias',-.28),('bloom_intensity',.36),('motion_blur_amount',.22),('vignette_intensity',.27)]:
        pp.set_editor_property('override_'+name,True)
        pp.set_editor_property(name,value)
    camera.camera_component.set_editor_property('post_process_settings',pp)
    u.SystemLibrary.execute_console_command(ed.get_editor_world(),'t.IdleWhenNotForeground 0')
    set_pose(json.loads((data/'snapshot1_3.json').read_text()))
    udp=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
    udp.bind(('127.0.0.1',47341))
    udp.setblocking(False)
    if '-ApexCapture' not in u.SystemLibrary.get_command_line():
        level=u.get_editor_subsystem(u.LevelEditorSubsystem)
        level.pilot_level_actor(camera)
        if hasattr(level,'editor_set_game_view'):level.editor_set_game_view(True)
    u.log('APEX READY')
    if flag('-ApexDrive') or active_test:
        import subprocess
        exe=root.parent/'output'/'engine'/'Godot_v4.6.3-stable_win64.exe'
        args=[str(exe),'--path',str(root.parent/'native'),'--script',str(root/'bridge.gd'),'--log-file',str(root/'User'/'sim.log')]
        if flag('-ApexMenuTest'):args+=['--','--compare','--menu-proof']
        elif active_test:args+=['--fixed-fps','60','--','--grid','--mesa','--sun=1','--solis','--render=800x450']
        else:args+=['--','--compare']
        global game
        game=subprocess.Popen(args,cwd=root.parent)

frames=[]
next_shot=0
due=90
pending=None
def movie():
    global due,next_shot,pending
    folder=root/'Captures'/'Sequence'
    if age==16:
        folder.mkdir(exist_ok=True)
        raw=[json.loads(line) for line in (data/'run.jsonl').read_text().splitlines()]
        assert len(raw)==1344,len(raw)
        for rig in (1,2,4):
            frames.extend(raw[rig*224+20:rig*224+200:2])
    if age<due:return
    if pending is not None:
        if not pending.exists():
            if age>due+800:raise RuntimeError('Capture timeout')
            return
        pending=None
        next_shot+=1
        if next_shot==len(frames):
            u.log('APEX sequence complete')
            u.unregister_slate_post_tick_callback(handle)
            u.SystemLibrary.quit_editor()
            return
    if due>0:
        set_pose(frames[next_shot])
        due=-(age+(22 if next_shot%90==0 else 2))
    elif age>=-due:
        pending=folder/f'race{next_shot:04d}.png'
        u.AutomationLibrary.take_high_res_screenshot(1280,720,str(pending),camera)
        due=age+3

def tick(dt):
    global age,received
    age+=1
    try:
        if age<15:return
        if age==15:setup()
        if flag('-ApexFilm'):
            movie()
            return
        packet=None
        try:
            for i in range(128):packet=udp.recv(8192)
        except BlockingIOError:pass
        if packet:
            state=json.loads(packet)
            set_pose(state)
            received+=1
            if active_test and received%50==0:u.log(f"APEX sample {received} mph {state['mph']:.1f} Z {state['body'][0][2]:.1f} wheel {state['wheels'][0][1]} ")
        if (active_test or flag('-ApexDrive')) and game.poll() is not None:
            u.log(f'APEX TEST completed {received} rendered poses')
            u.unregister_slate_post_tick_callback(handle)
            u.SystemLibrary.quit_editor()
            return
        if '-ApexCapture' in u.SystemLibrary.get_command_line():
            if age in (145,235,325,415,505):
                shot={145:'Solis',235:'Chase',325:'K34',415:'Canyon',505:'Solis-HDR'}[age]
                hdr=age==505
                u.AutomationLibrary.take_high_res_screenshot(1920,1080,str(root/'Captures'/(shot+('.exr' if hdr else '.png'))),camera,capture_hdr=hdr)
            if age in (175,265,355,445):
                code={175:'1_1',265:'0_3',355:'0_30',445:'1_3'}[age]
                set_pose(json.loads((data/('snapshot'+code+'.json')).read_text()))
            if age==560:u.SystemLibrary.quit_editor()
    except Exception:
        u.log_error(traceback.format_exc())
        u.unregister_slate_post_tick_callback(handle)
        if active_test or flag('-ApexCapture') or flag('-ApexFilm'):u.SystemLibrary.quit_editor()
def boot():
    global handle
    handle=u.register_slate_post_tick_callback(tick)
