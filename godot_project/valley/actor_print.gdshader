shader_type canvas_item;
render_mode unshaded;
#include "canopy.gdshaderinc"
#include "res://shaders/animal_frames.gdshaderinc"
global uniform bool low_quality;
uniform vec4 mask_rect=vec4(0.,0.,1.,1.);
uniform sampler2D mask_tex : filter_linear,repeat_disable;
uniform vec2 pivot;
uniform vec2 inv_size;
uniform vec2 cast;
uniform vec2 foot;
uniform float lift;
uniform float power;
uniform float fade;
uniform bool lamp;
uniform float lamp_height;
uniform vec2 limits;
uniform float ground[33];
varying vec2 pos;
void vertex(){
	pos=VERTEX;
}
float sample_alpha(vec2 p){
	vec2 uv=pivot+p*inv_size;
	if(any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.))))return 0.;
	if(motion_phase<=0.)return texture(mask_tex,mask_rect.xy+uv*mask_rect.zw).a;
	vec2 travel=model_travel(uv);
	uv-=motion_phase*travel;
	return animal_sample(texture(mask_tex,uv),uv,travel).a;
}
void fragment(){
	if(pos.x<limits.x || pos.x>limits.y)discard;
	float idx=clamp(pos.x/40.+16.,0.,31.999);
	int i=int(idx);
	float dy=pos.y-mix(ground[i],ground[i+1],fract(idx));
	float travel=dy/cast.y;
	// The bridge lantern is a point source. Invert the perspective
	// enlargement about the wick. Sunlight uses a parallel projection.
	float scale=lamp ? 1.+max(0.,travel)/lamp_height : 1.;
	float height=travel/scale;
	vec2 p=vec2((pos.x-travel*cast.x)/scale,lift-height);
	float blur=1.2+clamp(height*.027,0.,10.);
	vec2 dx=vec2(blur,0.),dy2=vec2(0.,blur*1.8);
	float a;
	if(low_quality){
		a=sample_alpha(p)*.32+
			.17*(sample_alpha(p+dx)+sample_alpha(p-dx)+sample_alpha(p+dy2)+sample_alpha(p-dy2));
	}else{
		a=sample_alpha(p)*.32+
			.12*(sample_alpha(p+dx)+sample_alpha(p-dx)+sample_alpha(p+dy2)+sample_alpha(p-dy2))+
			.05*(sample_alpha(p+dx+dy2)+sample_alpha(p-dx+dy2)+sample_alpha(p+dx-dy2)+sample_alpha(p-dx-dy2));
	}
	if(a<.005)discard;
	float value=power*(1.-smoothstep(12.,115.,abs(dy)))*(1.-smoothstep(415.,618.,abs(pos.x)));
	if(!lamp){
		vec3 sun=morning(vec3((foot+pos)*vec2(.01,-.01),0.),TIME);
		value*=.53+.47*sun.y*(.24+.76*sun.x);
	}
	a*=smoothstep(-9.,1.,travel)*(1.-.45*smoothstep(12.,370.,height));
	COLOR=vec4(mix(vec3(.135,.102,.172),vec3(.075,.10,.18),day_loss),a*value*fade);
}
