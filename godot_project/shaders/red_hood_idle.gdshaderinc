// Shared displacement keeps the jaw, collar, clasp and locks registered.
vec3 idle_posture(vec3 p, float cycle) {
	float chest = smoothstep(.53,.99,p.y);
	float balance = smoothstep(.17,.68,p.y);
	float sway = sin(cycle*.5);
	float inhale = sin(cycle-.55);
	p.x += balance * (.006 - chest*.009) * sway;
	p.z += chest * .004 * inhale;
	p.y += chest * (.0025*inhale - p.x*.014*sway);
	return p;
}
