shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/portrait.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = portrait(TEXTURE, UV, TEXTURE_PIXEL_SIZE) * tint;
}
