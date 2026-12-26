// Shared painterly gouache shading, unified Act I wind field, and debug modes.
// Surface-anchored paper tooth (single texture tap!) + warm/cool stepped tonal bands + real 3D shadows.
// NOTE: Godot 4 multiplies DIFFUSE_LIGHT by ALBEDO automatically. Therefore, when
// returning an exact final shaded gouache color (with aerial perspective & colored
// shadow fill), we divide cleanly by max(ALBEDO, 0.005) inside light().

uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform float seconds = 0.0;
uniform float wind_scale = 0.55;
uniform vec3 sun_lit_tint : source_color = vec3(1.16, 1.07, 0.88);
uniform vec3 sky_shadow_tint : source_color = vec3(0.68, 0.74, 0.70);
uniform vec3 sky_bounce_lift : source_color = vec3(0.08, 0.10, 0.08);
uniform vec3 rim_sun_color : source_color = vec3(1.22, 0.86, 0.44);
uniform float evening_warmth = 0.0;
uniform vec3 aerial_color : source_color = vec3(0.88, 0.78, 0.66);
uniform float aerial_near = 30.0;
uniform float aerial_far = 62.0;
uniform float aerial_max = 0.28;
uniform int debug_mode = 0; // 0=gouache, 1=clay, 2=object_id, 3=depth
uniform vec3 object_id_color : source_color = vec3(0.4, 0.8, 0.5);

// Matches opening/breeze.gdshaderinc in 3D meters (1 m = 100 2D units).
float breeze_3d(vec3 wp, float lag) {
	float t = seconds - wp.x / 9.4 - wp.y * 0.036 - wp.z * 0.045 - lag;
	float u = mod(t + 1.4, 5.8) - 1.4;
	float front = smoothstep(-0.84, 0.14, u) * (1.0 - smoothstep(0.14, 1.95, u));
	float wake = smoothstep(1.55, 2.38, u) * (1.0 - smoothstep(2.38, 3.61, u));
	return 0.13 + 0.055 * sin(3.25 * t) + front * (0.82 + 0.09 * sin(t * 6.1)) + 0.33 * wake;
}

// Fast single-tap surface-anchored watercolor/gouache cold-press paper grain & brush wash.
float gouache_wash_fast(vec3 obj_pos) {
	vec2 p_uv = vec2(obj_pos.x * 0.31 + obj_pos.z * 0.23, obj_pos.y * 0.34 - obj_pos.z * 0.19);
	vec3 g = texture(paper_tex, p_uv).rgb - vec3(0.5);
	return g.g * 0.68 + g.r * 0.32;
}

// Soft-edged painterly tonal stepping (keeps big readable gouache planes).
float gouache_band(float x, float wash, float steps) {
	float v = clamp(x + wash * 0.16, 0.0, 1.0);
	float s = v * steps;
	float f = floor(s);
	float r = smoothstep(0.18, 0.82, fract(s));
	return mix(v, clamp((f + r) / steps, 0.0, 1.0), 0.50);
}

// Returns value to add to DIFFUSE_LIGHT (already compensated for Godot's * ALBEDO multiply!).
vec3 shade_gouache_surface(
	vec3 albedo,
	vec3 normal,
	vec3 light_dir,
	vec3 view_dir,
	float atten,
	float ao,
	vec3 obj_pos,
	float view_depth,
	float rim_amount,
	float translucency
) {
	if (debug_mode == 1) {
		float ndl = max(dot(normal, light_dir), 0.0);
		float hemi = 0.5 + 0.5 * normal.y;
		float s = (0.34 + 0.18 * hemi + 0.62 * ndl * mix(0.32, 1.0, atten)) * (0.72 + 0.28 * ao);
		return vec3(0.68, 0.65, 0.60) * s;
	}
	if (debug_mode == 2) {
		float ndl = 0.72 + 0.28 * max(dot(normal, light_dir), 0.0);
		return object_id_color * ndl;
	}
	if (debug_mode == 3) {
		float d = 1.0 - clamp((view_depth - 24.0) / 36.0, 0.0, 1.0);
		return vec3(d);
	}

	float wash = gouache_wash_fast(obj_pos);
	float ndl = dot(normal, light_dir);
	float wrap_lit = clamp(smoothstep(-0.55, 0.62, ndl), 0.0, 1.0);
	float shadow_vis = mix(0.24, 1.0, smoothstep(0.06, 0.92, atten));
	float sun_term = wrap_lit * shadow_vis;
	float band = gouache_band(sun_term, wash, 4.0);

	float hemi_up = clamp(normal.y * 0.5 + 0.5, 0.0, 1.0);
	float ao_soft = mix(0.68, 1.0, ao);

	vec3 shd = albedo * sky_shadow_tint * (0.82 + 0.26 * hemi_up) * ao_soft + sky_bounce_lift * (0.38 + 0.35 * hemi_up);
	vec3 lit = albedo * sun_lit_tint * (0.90 + 0.14 * ao_soft) + sky_bounce_lift * 0.18;
	vec3 col = mix(shd, lit, band);

	float fres = pow(1.0 - clamp(abs(dot(normal, view_dir)), 0.0, 1.0), 1.85);
	float sun_side = smoothstep(-0.35, 0.55, ndl) * mix(0.35, 1.0, atten);
	float back_lit = pow(clamp(dot(-view_dir, light_dir), 0.0, 1.0), 2.0) * mix(0.30, 1.0, atten);
	float glow = (fres * sun_side * rim_amount + back_lit * translucency) * (0.35 + 0.75 * evening_warmth);
	col += rim_sun_color * mix(albedo, vec3(0.75, 0.62, 0.38), 0.32) * glow * 0.62;

	col += vec3(wash * 0.028);

	float air = clamp((view_depth - aerial_near) / max(1.0, aerial_far - aerial_near), 0.0, 1.0);
	air = smoothstep(0.0, 1.0, air) * aerial_max;
	col = mix(col, aerial_color, air);

	return max(col, vec3(0.0)) / max(albedo, vec3(0.005));
}
