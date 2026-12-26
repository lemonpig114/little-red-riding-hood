shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
#include "res://opening/linen_shape.gdshaderinc"
uniform vec2 cast_dir;
uniform vec2 origin;
uniform float slice_start;
void vertex(){
	vec3 cloth=drape_sheet(VERTEX,UV,origin.x);
	float rise=max(0.,origin.y-cloth.y);
	vec2 projected=vec2(origin.x+cloth.x-slice_start,-71.+82.+cloth.z*.095)+rise*cast_dir;
	VERTEX=projected*vec2(.5,.6);
}
void fragment(){COLOR=vec4(1.,1.,1.,.66);}
