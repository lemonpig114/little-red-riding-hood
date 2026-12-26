shader_type canvas_item;
#include "canopy.gdshaderinc"
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_key;
uniform float warning;
uniform bool crown_only;
uniform float flash;
uniform float impact_side;
uniform float fade;
uniform vec2 atlas_offset;
#include "attack_eye.gdshaderinc"
varying vec2 world;
varying vec4 tint;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	tint=COLOR;
}
void fragment(){
	vec4 src=texture(TEXTURE,UV);
	if(src.a<.004)discard;
	vec2 dx=TEXTURE_PIXEL_SIZE*vec2(1.7,0.);
	vec2 dy=TEXTURE_PIXEL_SIZE*vec2(0.,1.7);
	float l=texture(TEXTURE,UV-dx).a, r=texture(TEXTURE,UV+dx).a;
	float u=texture(TEXTURE,UV-dy).a, d=texture(TEXTURE,UV+dy).a;
	float edge=1.-min(min(l,r),min(u,d));
	vec2 local_px=UV/TEXTURE_PIXEL_SIZE+atlas_offset;
	vec2 local_uv=local_px/vec2(608.,384.);
	float grain=texture(paper,local_uv*.85).r-.5;
	float pool=texture(paper,local_uv*.21).r-.5;
	vec3 leaves=morning(vec3(world*vec2(.01,-.01),0.),TIME);
	float exposure=leaves.y*(.24+.76*leaves.x);
	float night=smoothstep(.5,.75,day_loss);
	vec3 sun=mix(vec3(1.,.83,.56),vec3(.99,.49,.2),smoothstep(.26,.5,day_loss));
	vec3 light=mix(sun,vec3(.63,.78,1.),night);
	float rim=clamp(dot(vec2(r-l,d-u),sun_key.xy),0.,1.);
	vec3 c=src.rgb*(.86+.16*exposure)+vec3(.036,.029,.043)+grain*.078+pool*.055;
	c*=mix(vec3(1.),vec3(.65,.72,.87),night);
	c=mix(c,c*.46,edge*.72);
	c+=light*(rim*(.12+.23*exposure+.14*night)+.024*exposure+edge*night*.09);
	c=warn_eye(c,local_px,src.rgb,.28*pool+.12*grain,night,false);
	float tip=smoothstep(.28,.78,dot(src.rgb,vec3(.22,.54,.24)));
	float area=crown_only ? 1.-smoothstep(165.,240.,local_px.y) : 1.;
	c+=area*warning*vec3(.91,.064,.033)*(.55*tip+.58*edge);
	if(flash>.001){
		float near_side=smoothstep(-68.,45.,(local_px.x-304.)*impact_side);
		float barb=dot(src.rgb,vec3(.29,.57,.14))+.14*grain;
		vec3 glint=mix(vec3(.60,.66,.77),vec3(1.,.98,.93),smoothstep(.02,.23,barb));
		float strike=clamp(.38+.43*near_side+.38*edge,0.,1.);
		c=mix(c,glint,flash*strike);
	}
	// Erode along the quill tips first. Texture space holds the grain still
	// while the airborne camera and the body are moving independently.
	float coverage=src.a;
	if(fade>.001){
		float density=.56+pool*.62+grain*.26-edge*.30;
		density-=.26*smoothstep(6.,95.,local_px.x-304.);
		coverage*=1.-smoothstep(density,density+.20,fade);
		c=mix(c,vec3(.077,.052,.10),fade*.64);
	}
	COLOR=vec4(c,coverage)*tint;
}
