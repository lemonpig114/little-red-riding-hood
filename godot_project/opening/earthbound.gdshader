shader_type canvas_item;
#include "res://opening/gouache.gdshaderinc"

uniform bool root = false;

void fragment(){
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	// Bury the base in the painted bank, keeping the crest sharp.
	float depth = UV.y + .022*sin(p.x*.026) + .009*sin(p.x*.083) + .036*paper(floor(p));
	COLOR.rgb = gouache(COLOR.rgb,p);
	if (root) {
		COLOR.a *= smoothstep(.22,.45,depth)*(1.0-smoothstep(.59,.82,depth));
	} else {
		COLOR.a *= 1.0-smoothstep(.78,1.0,depth);
	}
}
