shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/portrait.gdshaderinc"
#include "res://shaders/hood_light.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
	relief_position = (MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy;
}

void fragment() {
	vec2 offset = 0.64 * dFdx(UV) + 0.97 * dFdy(UV);
	vec4 tex = portrait(texture(TEXTURE, UV, -0.34 * finish), UV,
		texture(TEXTURE, UV-offset).a, texture(TEXTURE, UV+offset).a);
	tex.rgb = sculpt(tex.rgb,UV,TEXTURE_PIXEL_SIZE);
	COLOR = tex * tint;
}
