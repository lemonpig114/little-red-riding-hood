shader_type canvas_item;
render_mode unshaded;
#include "canopy.gdshaderinc"

// Valley-synced lighting for physical debris particles (petals, blossoms, leaves,
// wood splinters, granite shards, dust). Matches riverwood.gdshader, bridge_light.gdshader,
// and bench_oak.gdshader across morning canopy shafts, midday, dusk, twilight, nightfall,
// and the swinging Old Post Bridge lantern.
uniform vec3 wick = vec3(0.0);
uniform vec3 sky_fill = vec3(1.0);
uniform float grove_amount = 1.0;

varying vec2 world_p;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = COLOR;
	if (base.a < 0.004) {
		discard;
	}
	vec3 albedo = base.rgb;
	vec3 wp = vec3(world_p.x * 0.01, -world_p.y * 0.01, 0.0);
	vec3 sun = morning(wp, TIME);
	float gaps = sun.y;
	float shaft = clamp(sun.x, 0.0, 1.25);

	// 1. Morning (0.0) -> Midday (0.25): dappled cool forest shade vs sunlit golden shafts
	float luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	float petal_like = smoothstep(0.52, 0.82, min(albedo.r, min(albedo.g, albedo.b)));
	float dapple = gaps * (0.30 + 0.70 * shaft);
	vec3 cool_shade = mix(vec3(0.56, 0.65, 0.77), vec3(0.64, 0.70, 0.78), smoothstep(0.0, 0.25, day_loss));
	vec3 warm_sun = mix(vec3(1.13, 1.06, 0.91), vec3(1.18, 1.15, 1.03), smoothstep(0.0, 0.25, day_loss));
	vec3 day_lit = albedo * mix(cool_shade, warm_sun, smoothstep(0.06, 0.80, dapple));
	// Sun-shaft warm backlit catchlight on white anemone petals & tumbling foliage
	float shaft_catch = clamp(shaft * (0.32 + 0.68 * gaps), 0.0, 1.0);
	day_lit += albedo * vec3(0.22, 0.18, 0.08) * shaft_catch * (0.32 + 0.68 * petal_like);
	day_lit += vec3(0.09, 0.075, 0.045) * sun.z * (0.35 + 0.65 * luma);

	// 2. Sunset / Dusk (0.25 -> 0.50) & Blue Twilight (0.50 -> 0.75)
	vec3 lit_rgb = day_lit;
	if (day_loss > 0.25) {
		float dusk_t = smoothstep(0.25, 0.50, day_loss);
		float blue_t = smoothstep(0.50, 0.75, day_loss);
		float west = 1.0 - blue_t;
		float opening = 0.20 + 0.80 * shaft;
		float direct = opening * (0.15 + 0.85 * gaps) * west;
		vec3 sky = mix(vec3(0.39, 0.39, 0.49), vec3(0.21, 0.295, 0.45), blue_t);
		vec3 sunset_beam = vec3(1.92, 0.70, 0.19) * direct;
		// Subtle cool moonlight lift so white petals stay readable in blue twilight without glowing
		vec3 moon_lift = vec3(0.055, 0.095, 0.16) * blue_t * (0.30 + 0.70 * luma);
		vec3 late = albedo * (sky + sunset_beam) + moon_lift;
		lit_rgb = mix(day_lit, late, dusk_t);
	}

	// Respect pre-cut Room 0 fallback when vista hasn't opened yet
	lit_rgb = mix(albedo * sky_fill, lit_rgb, grove_amount);

	// 3. Old Post Bridge swinging hanging lantern warm local pool
	if (wick.z > 0.001) {
		vec2 to_light = wick.xy - world_p;
		float dist2 = dot(to_light, to_light);
		float dist = sqrt(dist2);
		float falloff = wick.z / (1.0 + dist2 / 39500.0) * (1.0 - smoothstep(300.0, 580.0, dist));
		vec3 gold = vec3(1.0, 0.53, 0.16);
		lit_rgb += gold * falloff * (0.26 + albedo * 1.40);
	}

	// 4. Death nightfall blackout (0.75 -> 1.0)
	lit_rgb *= 1.0 - 0.88 * smoothstep(0.75, 1.0, day_loss);

	COLOR = vec4(lit_rgb, base.a);
}
