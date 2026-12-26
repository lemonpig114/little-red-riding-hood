shader_type canvas_item;
render_mode unshaded;
#include "canopy.gdshaderinc"
// Textured 2D slash scar strictly clipped to the target sprite's opaque silhouette or exact bounding box,
// and synced with Whiteflower Valley canopy sunlight, dusk/twilight day_loss, and bridge lantern wick.
uniform sampler2D clip_tex : filter_linear;
uniform bool use_clip_tex = false;
uniform vec4 clip_rect = vec4(0.0, 0.0, 1.0, 1.0); // world xy top-left, zw width/height
uniform vec4 box_clip = vec4(-99999.0, -99999.0, 99999.0, 99999.0); // min_x, min_y, max_x, max_y
uniform int mat_kind = 0; // 0 = stone, 1 = wood, 2 = earth
uniform float strength = 1.0;
uniform vec3 wick = vec3(0.0);
uniform vec3 sky_fill = vec3(1.0);
uniform float grove_amount = 1.0;

varying vec2 world_p;
varying float v_mod_a;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_mod_a = COLOR.a;
}

void fragment() {
	// Strict object boundary clipping (never overhang past post, trunk, step, bench, or bridge!)
	if (world_p.x < box_clip.x || world_p.x > box_clip.z || world_p.y < box_clip.y || world_p.y > box_clip.w) {
		discard;
	}
	if (use_clip_tex) {
		vec2 cuv = (world_p - clip_rect.xy) / max(clip_rect.zw, vec2(1.0));
		if (cuv.x < 0.0 || cuv.x > 1.0 || cuv.y < 0.0 || cuv.y > 1.0) {
			discard;
		}
		if (texture(clip_tex, cuv).a < 0.42) {
			discard;
		}
	}

	vec4 mask = texture(TEXTURE, UV);
	float groove = clamp(mask.r * strength, 0.0, 1.0);
	float bevel = clamp(mask.g * strength, 0.0, 1.0);
	float bruise = clamp(mask.b * strength, 0.0, 1.0);
	float cov = clamp(mask.a * strength, 0.0, 1.0);
	if (cov < 0.04) {
		discard;
	}

	vec3 col;
	float alpha;
	if (mat_kind == 0) {
		// Stone: dark carved granite core + chalky pale crushed-quartz lip + dark hairline cracks
		vec3 dark_core = vec3(0.06, 0.07, 0.09);
		vec3 chalk = vec3(0.95, 0.93, 0.87);
		vec3 crack_c = vec3(0.14, 0.15, 0.17);
		col = mix(crack_c, chalk, clamp(bevel * 1.4, 0.0, 1.0));
		col = mix(col, dark_core, clamp(groove * 1.25, 0.0, 1.0));
		alpha = clamp(max(groove * 0.96, max(bevel * 0.90, bruise * 0.72)), 0.0, 0.96);
	} else if (mat_kind == 1) {
		// Wood: dark recessed oak cleft + fresh pale heartwood wedge + torn dark bark rim
		vec3 cleft = vec3(0.08, 0.045, 0.025);
		vec3 heart = vec3(0.88, 0.69, 0.44);
		vec3 bark = vec3(0.15, 0.10, 0.06);
		col = mix(bark, heart, clamp(bevel * 1.45, 0.0, 1.0));
		col = mix(col, cleft, clamp(groove * 1.25, 0.0, 1.0));
		alpha = clamp(max(groove * 0.96, max(bevel * 0.92, bruise * 0.70)), 0.0, 0.96);
	} else {
		// Earth / grass furrow
		vec3 trench = vec3(0.08, 0.06, 0.04);
		vec3 loam = vec3(0.35, 0.26, 0.17);
		col = mix(loam, trench, clamp(groove * 1.25, 0.0, 1.0));
		alpha = clamp(max(groove * 0.90, max(bevel * 0.65, bruise * 0.55)), 0.0, 0.90);
	}
	// Valley lighting (dappled canopy sunlight, dusk/twilight day_loss, swinging bridge lantern)
	vec3 wp = vec3(world_p.x * 0.01, -world_p.y * 0.01, 0.0);
	vec3 sun = morning(wp, TIME);
	float gaps = sun.y;
	float shaft = clamp(sun.x, 0.0, 1.25);
	float dapple = gaps * (0.30 + 0.70 * shaft);
	vec3 day_lit = col * mix(vec3(0.68, 0.74, 0.83), vec3(1.12, 1.06, 0.94), smoothstep(0.08, 0.82, dapple));
	vec3 lit_col = day_lit;
	if (day_loss > 0.25) {
		float dusk_t = smoothstep(0.25, 0.50, day_loss);
		float blue_t = smoothstep(0.50, 0.75, day_loss);
		float direct = (0.20 + 0.80 * shaft) * (0.15 + 0.85 * gaps) * (1.0 - blue_t);
		vec3 sky = mix(vec3(0.39, 0.39, 0.49), vec3(0.20, 0.28, 0.43), blue_t);
		vec3 late = col * (sky + vec3(1.85, 0.68, 0.19) * direct);
		lit_col = mix(day_lit, late, dusk_t);
	}
	lit_col = mix(col * sky_fill, lit_col, grove_amount);
	if (wick.z > 0.001) {
		vec2 to_light = wick.xy - world_p;
		float dist2 = dot(to_light, to_light);
		float falloff = wick.z / (1.0 + dist2 / 39500.0) * (1.0 - smoothstep(300.0, 580.0, sqrt(dist2)));
		lit_col += vec3(1.0, 0.53, 0.16) * falloff * (0.22 + col * 1.35);
	}
	lit_col *= 1.0 - 0.88 * smoothstep(0.75, 1.0, day_loss);

	COLOR = vec4(lit_col, alpha * v_mod_a);
}
