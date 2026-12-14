import unreal as u
from pathlib import Path
lib=u.MaterialEditingLibrary
assets=u.EditorAssetLibrary

def make(kind):
    name='AP_'+kind
    if assets.does_asset_exist('/Game/'+name):return assets.load_asset('/Game/'+name)
    m=u.AssetToolsHelpers.get_asset_tools().create_asset(name,'/Game',u.Material,u.MaterialFactoryNew())
    def create(cls,x,y):
        return lib.create_material_expression(m,getattr(u,'MaterialExpression'+cls),x,y)
    def prop(node,p):
        lib.connect_material_property(node,'',getattr(u.MaterialProperty,'MP_'+p))
    def val(n,p):
        a=create('Constant',-330,300+int(n*310))
        a.set_editor_property('r',n)
        prop(a,p)
    tint=create('VectorParameter',-970,0)
    tint.set_editor_property('parameter_name','Tint')
    if kind=='Land':
        m.set_editor_property('two_sided',True)
        custom=create('Custom',-460,0)
        params=[]
        for key in ['Tint','Pos','Mode']:
            p=u.CustomInput()
            p.set_editor_property('input_name',key)
            params.append(p)
        custom.set_editor_property('inputs',params)
        custom.set_editor_property('code',(Path(__file__).parent/'strata.hlsl').read_text())
        custom.set_editor_property('output_type',u.CustomMaterialOutputType.CMOT_FLOAT3)
        mode=create('ScalarParameter',-970,450)
        mode.set_editor_property('parameter_name','Mode')
        pos=create('WorldPosition',-970,270)
        for node,key in [(tint,'Tint'),(pos,'Pos'),(mode,'Mode')]:
            assert lib.connect_material_expressions(node,'',custom,key)
        prop(custom,'BASE_COLOR')
        r=create('ScalarParameter',-490,310)
        r.set_editor_property('parameter_name','Rough')
        prop(r,'ROUGHNESS')
    elif kind=='Enamel':
        m.set_editor_property('shading_model',u.MaterialShadingModel.MSM_CLEAR_COAT)
        prop(tint,'BASE_COLOR')
        val(.65,'METALLIC')
        val(.23,'ROUGHNESS')
        val(1.,'CUSTOM_DATA0')
        val(.073,'CUSTOM_DATA1')
    else:
        m.set_editor_property('blend_mode',u.BlendMode.BLEND_TRANSLUCENT)
        m.set_editor_property('translucency_lighting_mode',u.TranslucencyLightingMode.TLM_SURFACE_PER_PIXEL_LIGHTING)
        m.set_editor_property('two_sided',True)
        prop(tint,'BASE_COLOR')
        opacity=create('ScalarParameter',-510,-50)
        opacity.set_editor_property('parameter_name','Opacity')
        prop(opacity,'OPACITY')
        val(.077,'ROUGHNESS')
        val(.63,'SPECULAR')
    lib.recompile_material(m)
    assets.save_loaded_asset(m)
    return m
