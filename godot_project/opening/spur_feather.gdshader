shader_type canvas_item;

void fragment() {
	// The mid-distance rock rib merges down into the existing bank rather
	// than leaving the lower edge of its painted card across the river.
	float foot = .84 + .044*sin(UV.x*29.) + .023*sin(UV.x*71.);
	COLOR.a *= 1. - smoothstep(foot, .998, UV.y);
}
