// Anchor the pigment to the drawing, including when a branch bends.
float paper(vec2 p){
	return fract(52.982 * fract(dot(p, vec2(.06711, .005837)))) - .5;
}
vec3 gouache(vec3 ink, vec2 p){
	float tooth = paper(floor(p));
	float wash = paper(floor(p / vec2(12., 6.) + tooth * .36));
	float value = dot(ink, vec3(.25,.65,.10));
	// Cool forest shadows and warm, creamy sunlit planes.
	vec3 tint = mix(vec3(.21,.34,.28), vec3(.99,.94,.78), value);
	float band = floor(value * 8. + .5 + wash * .44) * .125;
	return mix(ink, tint, .19) + (band-value)*.32 + wash*.027 + tooth*.046;
}
