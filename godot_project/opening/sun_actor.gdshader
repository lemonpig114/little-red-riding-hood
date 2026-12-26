shader_type canvas_item;
render_mode unshaded;
#include "res://opening/sun_common.gdshaderinc"
uniform vec2 ray;
uniform vec2 foot;
uniform vec2 pivot;
uniform vec4 sky : source_color;
void fragment(){
	// Project each point on the coat along the same ray as its ground shadow.
	vec2 local=UV/TEXTURE_PIXEL_SIZE-pivot;
	vec2 patch=vec2(foot.x+local.x,0.)+cast_dir*(foot.y-local.y);
	float shade=leaf_shadow(patch,vec2(6.,2.));
	float silhouette=COLOR.a;
	vec2 offset=TEXTURE_PIXEL_SIZE*ray*2.7;
	float rim=1.-texture(TEXTURE,UV-offset).a;
	vec3 slope=texture(TEXTURE,UV+offset).rgb-texture(TEXTURE,UV-offset).rgb;
	float relief=clamp(dot(slope,vec3(.24,.66,.1)),0.,.65);
	float cool=.22*shade;
	float warm=(.035+.56*rim+.17*relief)*(1.-shade);
	COLOR=vec4(mix(sky.rgb,sun.rgb,warm/max(.001,cool+warm)),silhouette*(warm+cool)*power);
}
