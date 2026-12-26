shader_type canvas_item;
// Ceramic saucer shader driven by live flame position & intensity.
// Inner bowl catches direct warm candlelight, ceramic lip shifts highlight with flame,
// underside remains shaded, and everything sinks into dark void when flame dies.

uniform sampler2D maps_tex : filter_linear_mipmap;
uniform sampler2D paper_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 sprite_origin = vec2(1206.0, 725.0);
uniform vec2 sprite_size = vec2(175.0, 52.0);
uniform vec2 light_pos = vec2(1294.0, 566.0);
uniform float light_intensity = 1.0;
uniform float light_radius_scale = 1.0;
uniform float ember_glow = 0.0;

const vec3 VOID_COL = vec3(0.0196, 0.0157, 0.0627);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}
	vec2 stage_px = sprite_origin + UV * sprite_size;
	vec4 maps = texture(maps_tex, UV);
	vec3 paper = texture(paper_tex, stage_px / 512.0).rgb;

	vec3 albedo = tex.rgb;
	// Reconstruct ceramic normal (R=nx, G=ny where +ny faces UP toward flame, B=rim/bowl catch)
	float nx = (maps.r - 0.5) * 2.0;
	float ny = (maps.g - 0.5) * 2.0;
	float nz = sqrt(max(0.05, 1.0 - clamp(nx * nx + ny * ny, 0.0, 0.92)));
	vec3 N = normalize(vec3(nx, ny, nz));

	// Vector from saucer pixel toward live flame center (y-up convention for N.y!)
	vec2 to_light = light_pos - stage_px;
	vec3 L = normalize(vec3(to_light.x, -to_light.y, 85.0));
	float dist = length(to_light);
	float atten = 1.0 / (1.0 + pow(dist / (285.0 * max(light_radius_scale, 0.25)), 1.8));

	// Soft painterly diffuse wrap + ceramic lip catch shifting smoothly with flame X!
	float ndotl = clamp(dot(N, L) * 0.68 + 0.32, 0.0, 1.0);
	float rim_catch = maps.b * pow(clamp(dot(N, L) * 0.75 + 0.25, 0.0, 1.0), 1.65);

	// Subtle horizontal bias when flame bends right -> right side of saucer catches brighter highlight
	float horiz_shift = clamp((light_pos.x - (sprite_origin.x + sprite_size.x * 0.5)) / 75.0, -1.0, 1.0);
	float side_bias = 1.0 + (UV.x - 0.5) * horiz_shift * 0.55;

	// Underside contact darkness at bottom curve of saucer
	float under_ao = 1.0 - smoothstep(0.62, 0.98, UV.y) * 0.62;
	float pigment = 1.0 + (paper.r - 0.5) * 0.09;

	vec3 warm = vec3(1.16, 0.84, 0.56);
	vec3 direct = albedo * warm * (ndotl * 0.86 + rim_catch * 0.42) * atten * side_bias * under_ao * light_intensity * pigment;

	// Soft warm bounce from the table glow onto underside edge
	vec3 table_bounce = albedo * vec3(0.95, 0.56, 0.26) * smoothstep(0.50, 0.95, UV.y) * 0.16 * atten * light_intensity;

	// Faint dark-red ember catch inside bowl right after flame extinguishes
	vec3 ember_lit = albedo * vec3(0.68, 0.18, 0.06) * maps.b * 0.14 * ember_glow;

	vec3 col = VOID_COL + direct + table_bounce + ember_lit;
	COLOR = vec4(col, tex.a);
}
