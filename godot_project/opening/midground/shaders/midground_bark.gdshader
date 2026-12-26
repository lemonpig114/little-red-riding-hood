shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;

#include "res://opening/midground/shaders/midground_common.gdshaderinc"

uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float uv_scale_y = 1.0;

varying vec3 v_obj_pos;
varying float v_ao;
varying float v_depth;
varying vec3 v_vcol;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Gentle flex high up the trunk/limbs; roots stay 100% locked into ground.
	float flex = smoothstep(1.2, 6.5, VERTEX.y) * wind_scale * 0.35;
	float gust = breeze_3d(wp, 0.22);
	VERTEX.x += gust * flex * 0.09;
	v_obj_pos = wp;
	v_ao = clamp(COLOR.a, 0.0, 1.0);
	v_vcol = COLOR.rgb;
	v_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (debug_mode != 0) {
		ALBEDO = vec3(1.0);
	} else {
		vec2 uv = vec2(UV.x, UV.y * uv_scale_y);
		vec3 tex = texture(bark_tex, uv).rgb;
		// Lift normalized bark texture so vertex tint controls value cleanly without crushing dark!
		ALBEDO = clamp(tex * 1.42 * tint_color * v_vcol, vec3(0.03), vec3(1.2));
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += shade_gouache_surface(
		ALBEDO, NORMAL, LIGHT, VIEW, ATTENUATION, v_ao, v_obj_pos, v_depth, 0.45, 0.0
	);
}
