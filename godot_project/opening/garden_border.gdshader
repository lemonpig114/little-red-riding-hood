shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D art: filter_linear_mipmap,repeat_disable;
uniform vec4 region;
void vertex(){
	if(region.y<.4){
		float phase=MODEL_MATRIX[3].x+VERTEX.x;
		VERTEX.x+=.046*pow(1.-UV.y,2.)*(sin(1.6*TIME+phase)+.37*sin(3.4*TIME+phase*2.));
	}
}
void fragment(){
	vec4 patch=texture(art,region.xy+region.zw*UV);
	float margin=min(UV.x,1.-UV.x);
	float feather=smoothstep(0.,.14,margin)*(1.-smoothstep(.70,.995,UV.y));
	float value=dot(patch.rgb,vec3(.27,.61,.12));
	vec3 pigment=mix(vec3(.16,.157,.125),vec3(.58,.59,.30),smoothstep(.12,.62,value));
	pigment=mix(pigment,vec3(.99,.87,.63),smoothstep(.62,.9,value));
	ALBEDO=pow(pigment,vec3(2.2));
	ALPHA=patch.a*feather*.93;
}
