// Signed projected travel, measured on the skinned model at mid-exposure.
// Align the two surfaces before changing pigment. Use one displacement for
// the whole ink kernel to preserve its original width on thin outlines.
uniform sampler2D motion_map : filter_linear, repeat_disable;
uniform sampler2D motion_next : source_color, filter_linear, repeat_disable;
uniform vec4 motion_tile;
uniform float motion_phase = 0.;
uniform float motion_direction = 1.;

vec2 model_travel(vec2 uv){
	if(motion_phase<=0.)return vec2(0.);
	// Coordinates were rasterized at twice the stored field resolution.
	vec2 unit=.5/(motion_tile.zw*vec2(textureSize(motion_map,0)));
	vec2 sample_pos=motion_tile.xy+clamp(uv,unit,1.-unit)*motion_tile.zw;
	vec2 v=(texture(motion_map,sample_pos).rg*255.-128.)/16.;
	return v*abs(v)*unit*motion_direction;
}

vec4 animal_sample(vec4 a, vec2 source_uv, vec2 travel){
	if(motion_phase<=0.)return a;
	vec4 b=texture(motion_next,source_uv+travel);
	// Prefer the nearer pose where a surface disappears behind another.
	float occluded=smoothstep(.16,.76,abs(a.a-b.a));
	float t=mix(motion_phase,smoothstep(.33,.67,motion_phase),occluded);
	float alpha=mix(a.a,b.a,t);
	vec3 c=mix(a.rgb*a.a,b.rgb*b.a,t)/max(.0001,alpha);
	return vec4(c,alpha);
}
