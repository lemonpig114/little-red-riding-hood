shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

#include "res://opening/midground/shaders/midground_common.gdshaderinc"

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float alpha_cutoff = 0.42;
uniform float sway_amp = 0.11;
uniform float translucency_amt = 0.45;
uniform float rim_amt = 0.55;

varying vec3 v_obj_pos;
varying float v_ao;
varying float v_depth;
varying vec3 v_vcol;
varying vec3 v_view_normal;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Vertex color alpha stores dome AO/height; wind sway increases on outer foliage tips.
	float gust = breeze_3d(wp, 0.14);
	float flutter = sin(seconds * 3.8 + wp.x * 1.15 + wp.z * 0.9 + VERTEX.y * 1.4);
	float flex = clamp(COLOR.a, 0.15, 1.0) * wind_scale;
	VERTEX.x += (gust * 0.85 + flutter * 0.18) * sway_amp * flex;
	VERTEX.y += (flutter * 0.25 - gust * 0.22) * sway_amp * flex * 0.5;
	v_obj_pos = wp;
	v_ao = clamp(COLOR.a, 0.0, 1.0);
	v_vcol = COLOR.rgb;
	v_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	// Preserve dome-transferred normal in view space regardless of card face orientation.
	v_view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	if (debug_mode != 0) {
		ALBEDO = vec3(1.0);
	} else {
		ALBEDO = clamp(tex.rgb * 1.32 * tint_color * v_vcol, vec3(0.03), vec3(1.2));
	}
	ALPHA = 1.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 n = normalize(v_view_normal);
	DIFFUSE_LIGHT += shade_gouache_surface(
		ALBEDO, n, LIGHT, VIEW, ATTENUATION, v_ao, v_obj_pos, v_depth, rim_amt, translucency_amt
	);
}
