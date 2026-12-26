shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/animal_frames.gdshaderinc"
uniform float opacity;
varying float tint;
void vertex(){tint=COLOR.a;}
void fragment(){
	vec2 r=TEXTURE_PIXEL_SIZE*vec2(2.,8.)*(1.1-UV.y);
	vec2 travel=model_travel(UV);
	vec2 at=UV-travel*motion_phase;
	vec2 q=vec2(r.x,-r.y);
	float a=animal_sample(texture(TEXTURE,at),at,travel).a*.32+.17*(
		animal_sample(texture(TEXTURE,at+r),at+r,travel).a+animal_sample(texture(TEXTURE,at-r),at-r,travel).a+
		animal_sample(texture(TEXTURE,at+q),at+q,travel).a+animal_sample(texture(TEXTURE,at-q),at-q,travel).a);
	COLOR=vec4(.15,.12,.18,opacity*a*tint);
}
