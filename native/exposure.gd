extends CompositorEffect
## Finite shutter for the press camera. Resolve into a separate image so
## adjacent invocation groups never sample a partially exposed pixel.
const SOURCE="""
#version 450
layout(local_size_x=8,local_size_y=8,local_size_z=1) in;
layout(set=0,binding=0) uniform sampler2D source;
layout(set=0,binding=1) uniform sampler2D speed;
layout(set=0,binding=2) uniform sampler2D depth;
layout(set=0,binding=3,rgba16f) writeonly uniform image2D out_image;
layout(push_constant,std430) uniform Exposure {
	vec2 size;
	float shutter;
	float resolve;
} p;
void main(){
	ivec2 xy=ivec2(gl_GlobalInvocationID.xy);
	if(any(greaterThanEqual(xy,ivec2(p.size))))return;
	vec4 centre=texelFetch(source,xy,0);
	if(p.resolve!=0.){
		imageStore(out_image,xy,centre);
		return;
	}
	vec2 uv=(vec2(xy)+.5)/p.size;
	vec2 velocity=texelFetch(speed,xy,0).xy;
	float z=texelFetch(depth,xy,0).r;
	// The chassis and dashboard are much closer than the racing surface.
	// Their mechanical motion is visible, with shorter highlights.
	float exposure=mix(p.shutter,p.shutter*.39,smoothstep(.018,.052,z));
	float width=length(velocity*p.size)*exposure;
	if(!(width>.56) || width>p.size.x*.17){
		imageStore(out_image,xy,centre);
		return;
	}
	float length_px=min(width,p.size.x*.0226);
	vec2 extent=velocity*exposure*(length_px/width);
	int samples=clamp(int(ceil(length_px*.565)),1,19);
	vec4 sum=centre;
	float weight=1.;
	for(int i=-samples;i<=samples;i++){
		if(i==0)continue;
		float s=float(i)/(2.*float(samples)+1.);
		vec2 at=uv+extent*s;
		float d=textureLod(depth,at,0.).r;
		// Reverse Z. Reject taps hidden behind the near side of the cockpit,
		// its mirror or a car travelling in the other lane.
		float diff=abs(z-d)/max(.00035,max(z,d));
		float w=(1.-smoothstep(.115,.315,diff))*(1.-s*s*.883);
		sum+=textureLod(source,at,0.)*w;
		weight+=w;
	}
	imageStore(out_image,xy,mix(centre,sum/weight,smoothstep(.56,1.86,width)));
}
"""
var rd:RenderingDevice
var program:=RID()
var pipeline:=RID()
var linear_sampler:=RID()
var nearest_sampler:=RID()
var shutter:=.45

func _init():
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color=true
	access_resolved_depth=true
	needs_motion_vectors=true
	RenderingServer.call_on_render_thread(setup)

func setup():
	rd=RenderingServer.get_rendering_device()
	if not rd:return
	var source=RDShaderSource.new()
	source.source_compute=SOURCE
	var spv=rd.shader_compile_spirv_from_source(source)
	if not spv.compile_error_compute.is_empty():
		push_error(spv.compile_error_compute)
		return
	program=rd.shader_create_from_spirv(spv)
	pipeline=rd.compute_pipeline_create(program)
	var config=RDSamplerState.new()
	config.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	config.repeat_v=RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	nearest_sampler=rd.sampler_create(config)
	config.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	config.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	linear_sampler=rd.sampler_create(config)

func _notification(what):
	if what==NOTIFICATION_PREDELETE and rd:
		for handle in [program,linear_sampler,nearest_sampler]:
			if handle.is_valid():rd.free_rid(handle)

func bind_texture(slot:int,tex:RID,interpolation:RID) -> RDUniform:
	var u=RDUniform.new()
	u.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding=slot
	u.add_id(interpolation)
	u.add_id(tex)
	return u

func expose(dim:Vector2i,src:RID,dst:RID,velocity:RID,depth:RID,copy:bool):
	var out=RDUniform.new()
	out.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE
	out.binding=3
	out.add_id(dst)
	var params=PackedFloat32Array([dim.x,dim.y,shutter,1. if copy else .0]).to_byte_array()
	var uniforms:Array[RDUniform]=[bind_texture(0,src,linear_sampler),bind_texture(1,velocity,nearest_sampler),bind_texture(2,depth,nearest_sampler),out]
	var group=UniformSetCacheRD.get_cache(program,0,uniforms)
	var list=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,group,0)
	rd.compute_list_set_push_constant(list,params,params.size())
	rd.compute_list_dispatch(list,ceili(dim.x/8.),ceili(dim.y/8.),1)
	rd.compute_list_end()

func _render_callback(kind:int,data:RenderData) -> void:
	if kind!=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or not rd or not pipeline.is_valid():return
	var buffers=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers:return
	var dim=buffers.get_internal_size()
	if dim.x<=0 or dim.y<=0:return
	var usage=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var scratch=buffers.create_texture(&"apex", &"gate",RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,usage,RenderingDevice.TEXTURE_SAMPLES_1,dim,1,1,false,false)
	for eye in buffers.get_view_count():
		var rgb=buffers.get_color_layer(eye)
		var velocity=buffers.get_velocity_layer(eye)
		var depth=buffers.get_depth_layer(eye)
		if not velocity.is_valid() or not depth.is_valid():continue
		expose(dim,rgb,scratch,velocity,depth,false)
		expose(dim,scratch,rgb,velocity,depth,true)
