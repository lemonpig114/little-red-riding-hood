// Only the player opts in. UV corrections stay attached to the painted layers.
uniform int paint_layer = 0;
uniform float finish : hint_range(0.0, 1.0) = 1.0;
uniform float moon_rim : hint_range(0.0, 0.3) = 0.115;

float soft_spot(vec2 p, vec2 center, vec2 radius) {
	vec2 delta = (p - center) / radius;
	return exp2(-dot(delta, delta) * 1.5);
}

vec4 portrait(sampler2D sheet, vec2 uv, vec2 pixel) {
	// A small mip bias keeps the ink strokes readable at the default zoom.
	vec4 src = texture(sheet, uv, -0.34 * finish);
	if (paint_layer == 0) {
		return texture(sheet, uv);
	}
	vec3 c = src.rgb;
	float a = src.a;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 step_uv = max(fwidth(uv), pixel);
	vec4 light_side = texture(sheet, uv - 0.64 * dx - 0.97 * dy);
	vec4 inner = texture(sheet, uv + 0.64 * dx + 0.97 * dy);
	float luma = dot(c, vec3(.299,.587,.114));
	float mid = 4.0 * luma * (1.0 - luma);
	// Preserve pigment under the blue stage light. Keep paper whites below bloom.
	c *= vec3(.975, .963, .977);
	c += (c - vec3(luma)) * .043 * mid;
	if (paint_layer == 2) {
		// Head crop from the layered painting, in its native pixel coordinates.
		vec2 p = uv * vec2(178., 256.);
		float cheek = soft_spot(p, vec2(99.,134.), vec2(20.,10.))
			+ .58 * soft_spot(p, vec2(151.,135.), vec2(10.,7.));
		c += vec3(.014,-.040,-.031) * cheek;
		float nose = soft_spot(p, vec2(145.,141.), vec2(6.5,6.));
		float lip = soft_spot(p, vec2(130.,163.), vec2(8.,2.5));
		c -= vec3(.018,.066,.052) * (nose + lip);
		float eye = soft_spot(p,vec2(103.,115.),vec2(9.,10.))
			+ soft_spot(p,vec2(152.,120.),vec2(5.,9.));
		c += vec3(-.038,.008,.042) * eye;
		float spark = soft_spot(p,vec2(100.,112.),vec2(1.85,1.65))
			+ soft_spot(p,vec2(151.,117.),vec2(1.35,1.55));
		c = mix(c,vec3(.98,.97,.93),spark*.88);
	} else if (paint_layer == 3) {
		// Garnet cape: deepen creases without losing the warm raised folds.
		c += vec3(.026,-.009,-.006) * mid;
		c += (luma - .39) * .061;
	} else if (paint_layer == 4) {
		// A warmer glint on the engraved clasp.
		vec2 p = uv * vec2(115.,94.);
		float metal = soft_spot(p,vec2(55.,14.),vec2(12.,14.));
		c += vec3(.115,.069,.023) * metal * mid;
		c += vec3(.47,.38,.24) * soft_spot(p,vec2(51.,8.),vec2(2.,1.6));
	} else if (paint_layer == 5) {
		// Remove isolated pale matte remnants below the charcoal petticoat.
		a *= 1.0 - smoothstep(.901,.946,uv.y);
		a *= 1.0 - smoothstep(.45,.65,luma) * smoothstep(.47,.61,uv.y);
	} else if (paint_layer == 6) {
		c += vec3(.011,.008,.008) * mid;
	} else if (paint_layer == 7) {
		// Silver strands, toned down just under the hood.
		c *= vec3(.996,.992,.99);
	}
	// Suppress faint white matte specks. Keep thin, connected flyaway hairs.
	float support = max(light_side.a,inner.a);
	float isolated = (1.0-smoothstep(.035,.23,support)) * smoothstep(.04,.19,a);
	if (paint_layer != 7) {
		a *= 1.0 - isolated * .88;
	}
	float rim = smoothstep(.13,.91,a-light_side.a) * smoothstep(.19,.86,inner.a);
	if (paint_layer == 3 || paint_layer == 6 || paint_layer == 7) {
		c += vec3(.54,.76,1.) * moon_rim * rim * (1.0-.62*luma);
	}
	return mix(src, vec4(clamp(c,vec3(0.),vec3(.985)),a), finish);
}
