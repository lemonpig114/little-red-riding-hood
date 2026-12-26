// Keep the original pigment in occluded leaves. Thin sun-facing edges
// transmit amber light; the cooler blue shade stays visible in the crown.
uniform float evening_light=0.;
uniform vec2 solar_ray=vec2(.74,.159);
vec3 sunset_leaf(vec3 ink,vec2 local){
	float light=dot(ink,vec3(.24,.66,.10));
	float facing=clamp(.56-dot(local,normalize(solar_ray))*.00088,.08,1.);
	float open=smoothstep(.19,.73,light)*(.49+.65*facing);
	vec3 warm=ink*vec3(1.12,.82,.62)+vec3(.24,.036,.005)*facing;
	vec3 amber=mix(warm,vec3(1.24,.78,.265),smoothstep(.52,.92,light)*.74);
	vec3 cool=ink*vec3(.95,.80,.97)+vec3(.048,.008,.028);
	return mix(ink,mix(cool,amber,min(1.,open)),evening_light);
}
