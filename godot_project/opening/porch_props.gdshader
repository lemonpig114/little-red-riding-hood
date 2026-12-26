shader_type spatial;
render_mode ambient_light_disabled,specular_disabled;
uniform bool masonry=false;
uniform sampler2D stone : source_color,filter_linear_mipmap;
varying vec3 pos;
uniform bool foliage=false;
void vertex(){
	pos=VERTEX;
	if(foliage)VERTEX.x+=.032*smoothstep(.4,.88,pos.y)*sin(1.6*TIME+pos.x+pos.z);
}
float grain(vec3 p){return fract(52.982*fract(dot(p,vec3(.06711,.005837,.047))))-.5;}
void fragment(){
	float g=grain(floor(pos*126.));
	float wash=grain(floor(pos*vec3(18.,38.,24.)+g*.34));
	float stria=sin(UV.y*122.+sin(UV.x*12.)*2.8+g*1.6);
	vec3 ink=COLOR.rgb*(1.+.18*g+.23*wash+.089*stria);
	if(masonry && pos.z<3.224){
		vec2 uv=vec2(.02+.96*fract(pos.x*.119),.109+clamp((-pos.y-.26)*.16,0.,.17));
		ink=mix(ink,texture(stone,uv).rgb*vec3(.57,.61,.76),.61);
	}
	ALBEDO=ink;
	EMISSION=ink*vec3(.52,.48,.61)*mix(.59,1.,smoothstep(0.,.46,pos.y+(masonry?.78:0.)))+vec3(.009,.006,.012);
}
void light(){
	float key=smoothstep(-.28,.88,dot(NORMAL,LIGHT));
	float band=floor(key*4.+.5)*.25;
	DIFFUSE_LIGHT+=vec3(1.06,.72,.38)*ATTENUATION*mix(band,key,.45);
}
