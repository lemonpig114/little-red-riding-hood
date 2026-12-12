shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/portrait.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 offset = 0.64 * dFdx(UV) + 0.97 * dFdy(UV);
	COLOR = portrait(texture(TEXTURE, UV, -0.34 * finish), UV,
		texture(TEXTURE, UV-offset).a, texture(TEXTURE, UV+offset).a) * tint;
}
