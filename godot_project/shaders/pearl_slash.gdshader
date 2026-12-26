shader_type canvas_item;
render_mode unshaded;

// The mesh narrows at both ends. UV.x follows the stroke and UV.y faces out.
uniform float sweep = 1.0;
uniform float progress = 0.0;
uniform float tip = -1.0;
uniform float heavy = 0.0;

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(cell), grain(cell + vec2(1, 0)), f.x),
			mix(grain(cell + vec2(0, 1)), grain(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float s = UV.x;
	float p = progress;
	float head = tip < 0.0 ? 0.77 * sweep + 1.12 * p : tip + 0.014;
	float rear = smoothstep(0.06, 1.0, p);
	float behind = head - s;
	float open = smoothstep(-0.006, 0.18, behind);
	float taper = smoothstep(0.0, 0.18, s - rear + 0.035);
	float envelope = smoothstep(-0.008, 0.038, behind)
			* smoothstep(-0.006, 0.055, s - rear)
			* (1.0 - smoothstep(0.944, 1.0, s));
	// Advance the reflection along the bevel as the tip passes. The saturated
	// colour belongs to the narrow side of the blade, never the whole ribbon.
	float gleam = 1.0 - smoothstep(0.0, 0.34, abs(behind - 0.116));
	float wide = (0.17 + 0.83 * open * taper) * (0.80 + 0.20 * gleam)
			* (1.0 - 0.57 * smoothstep(0.12, 0.85, p));
	float d = (0.94 - UV.y) / wide;
	float aa = clamp(0.52 * fwidth(d), 0.011, 0.092);
	float edge = 1.0 - smoothstep(0.044, 0.085 + aa, abs(d - 0.035));
	float lip = 1.0 - smoothstep(0.014, 0.040 + aa, abs(d + 0.032));
	float prism = 1.0 - smoothstep(0.036, 0.12 + aa, abs(d - 0.15));
	float iridescence = 0.5 + 0.5 * sin(10.0 * s - 4.0 * p + 7.0 * d);
	vec3 blue = mix(vec3(0.50, 0.79, 1.0), vec3(0.73, 0.60, 0.98), iridescence);
	vec3 ivory = mix(vec3(0.93, 0.97, 1.0), vec3(1.0, 0.99, 0.90), gleam);

	// Elongated gaps in the interior fade first, keeping faces and hit details visible.
	float pigment = wash(vec2(7.0 * s - 1.3 * p, d * 14.0));
	float fibres = wash(vec2(20.0 * s - 4.0 * p, d * 31.0 + pigment));
	float brush = smoothstep(0.12 + 0.42 * p, 0.72 + 0.23 * p, 0.56 * pigment + 0.44 * fibres);
	float body = smoothstep(-0.03, 0.04, d) * (1.0 - smoothstep(0.30, 0.94, d));
	float film = body * (0.20 + 0.36 * brush + 0.13 * heavy);
	float thread = 1.0 - smoothstep(0.006, 0.034 + aa, abs(d - 0.54 - 0.05 * pigment));
	film += thread * brush * 0.38;
	film *= 1.0 - smoothstep(0.09, 0.71, p);
	float bevel = prism * (0.66 + 0.14 * gleam) * (1.0 - smoothstep(0.12, 0.76, p));
	float glint = edge * (0.91 + 0.09 * gleam) * (1.0 - smoothstep(0.24, 0.88, p));
	vec3 colour = mix(vec3(0.87, 0.91, 0.98), blue, 0.76 * prism);
	colour = mix(colour, vec3(0.31, 0.35, 0.49), lip);
	colour = mix(colour, ivory, edge);
	float opacity = max(max(film, bevel), max(glint, lip * 0.38 * (1.0 - p)));
	COLOR = vec4(colour, clamp(opacity * envelope, 0.0, 1.0));
}
