shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://opening/river_wave.gdshaderinc"
varying vec3 slopes;
void vertex(){
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	slopes=wave(vec2(wp.x-216.,-wp.z));
	VERTEX.y+=slopes.z;
}
void fragment(){
	// Invert the viewport sRGB transfer so the canvas reads signed data.
	vec3 packed=clamp(.5+slopes/vec3(.24,.64,.22),0.,1.);
	ALBEDO=mix(packed/12.92,pow((packed+.055)/1.055,vec3(2.4)),step(vec3(.04045),packed));
}
