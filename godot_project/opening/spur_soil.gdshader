shader_type canvas_item;
render_mode unshaded;
#include "res://opening/gouache.gdshaderinc"

varying vec2 paper_position;
void vertex() {
	// Keep the pigment registered to shared trail coordinates. The two
	// scene replicas move their parents, not the pattern on the stones.
	paper_position = VERTEX - vec2(14000., 0.);
}

void fragment() {
	vec2 q = paper_position;
	vec3 base = COLOR.rgb;
	vec3 stroke = gouache(base, q*.86);
	float aggregate = paper(floor(q*vec2(.18, .48)));
	float broad = paper(floor(q*vec2(.062, .14)));
	COLOR.rgb = mix(base, stroke, .44) + aggregate*.038 + broad*.017;
}

