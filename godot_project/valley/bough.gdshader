shader_type canvas_item;
uniform float bend = 0.;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float limb = smoothstep(1320.,1590.,p.x) * smoothstep(915.,970.,p.y)
		* (1.-smoothstep(1390.,1450.,p.y));
	float tip = 1.+.38*smoothstep(2070.,2260.,p.x);
	COLOR = texture(TEXTURE,UV-vec2(0.,bend*limb*tip*TEXTURE_PIXEL_SIZE.y))*tint;
}
