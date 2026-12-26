shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

#include "res://opening/midground/shaders/midground_common.gdshaderinc"

uniform sampler2D grass_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cutoff = 0.38;

varying vec3 v_obj_pos;
varying float v_ao;
varying float v_depth;
varying vec3 v_tint;
varying vec2 v_cell_uv;
varying vec3 v_view_normal;

void vertex() {
	// INSTANCE_CUSTOM: r = cell_col (0..3), g = cell_row (0..1), b = phase, a = warm_blend
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(1.0 - UV.y, 0.0, 1.0); // UV.y=1 at root, 0 at tip
	float gust = breeze_3d(wp, 0.11);
	float ripple = sin(seconds * 4.4 + INSTANCE_CUSTOM.b * 6.2831 + wp.x * 0.8);
	VERTEX.x += (gust * 0.72 + ripple * 0.16) * 0.12 * h * h * wind_scale;
	VERTEX.y -= abs(gust) * 0.025 * h * h * wind_scale;

	float col_i = floor(INSTANCE_CUSTOM.r + 0.5);
	float row_i = floor(INSTANCE_CUSTOM.g + 0.5);
	v_cell_uv = vec2((col_i + UV.x) * 0.25, (row_i + UV.y) * 0.5);
	v_tint = COLOR.rgb;
	v_ao = mix(0.68, 1.0, h);
	v_obj_pos = wp;
	v_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	vec3 up_n = normalize(mix(NORMAL, vec3(0.0, 0.94, 0.34), 0.78));
	v_view_normal = normalize((MODELVIEW_MATRIX * vec4(up_n, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(grass_atlas, v_cell_uv);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	if (debug_mode != 0) {
		ALBEDO = vec3(1.0);
	} else {
		ALBEDO = clamp(tex.rgb * v_tint, vec3(0.03), vec3(1.25));
	}
	ALPHA = 1.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += shade_gouache_surface(
		ALBEDO, normalize(v_view_normal), LIGHT, VIEW, ATTENUATION, v_ao, v_obj_pos, v_depth, 0.28, 0.25
	);
}
