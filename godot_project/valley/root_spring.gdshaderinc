// Foreground spring, in metres. The mesh's R and G encode depth and bank shade.
float spring_ring(vec2 offset, float phase) {
	float radius = length(offset);
	float age = fract(phase);
	float outward = radius - .98 * age;
	float width = max(.018, .56 * fwidth(radius));
	float crest = 1. - smoothstep(0., width, abs(outward));
	float echo = 1. - smoothstep(0., width, abs(outward + .125));
	return (crest + .42 * echo) * smoothstep(.0, .10, age) * (1. - smoothstep(.26, .98, age));
}

vec3 spring_paint(vec3 p, vec2 uv, vec4 tint, float clock) {
	vec2 q = vec2(p.x - 211.82, -p.z - 4.13);
	vec2 wind = vec2(.016, .092) * clock;
	float broad = texture(grain, q * vec2(.14, .37) - wind * .38).g;
	float fine = texture(grain, q * vec2(.24, 1.26) + wind).r;
	float ripple = (broad - .35) * .68 + (fine - .33) * .42;
	float rings = spring_ring(q + vec2(1.59, -.38), clock * .34)
			+ spring_ring(q - vec2(1.47, -.29), clock * .235 + .56);

	// Leave the outer banks dark. A narrow canopy opening is mirrored between
	// the stone groups, with the silhouette broken up into short horizontal strokes.
	float reflection_x = q.x - .17 * q.y + ripple * 1.64 + .08 * rings;
	vec2 reflected = vec2(reflection_x * .076, q.y * .058 + ripple * .26);
	float branches = texture(canopy, reflected + vec2(.54, .27)).r;
	float opening = exp(-.245 * pow(abs(reflection_x - .58), 2.));
	float gap = opening * (.34 + .66 * smoothstep(.32, .64, branches));
	float glint = smoothstep(.38, .52, fine * .64 + broad * .36) * opening;
	vec3 bed = mix(vec3(.143, .175, .097), vec3(.021, .093, .098), tint.r);
	vec3 sky = mix(vec3(.091, .391, .404), vec3(.68, .84, .76), gap);
	vec3 dye = mix(bed, sky, .25 + .74 * gap);
	dye *= 1. + ripple * .8;
	dye += vec3(.55, .48, .32) * (glint + rings * .78);
	dye *= 1. - .44 * tint.g - .21 * smoothstep(.48, .92, abs(uv.x));
	return clamp(dye, vec3(.012), vec3(.96));
}
