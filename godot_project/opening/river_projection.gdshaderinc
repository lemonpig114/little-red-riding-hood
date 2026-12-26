// Oblique elevation of the painted bridge. Keep physical depth for occlusion.
// The far bend approaches the horizon progressively, never a moving card.
vec3 river_view(vec3 v){
	float d=-v.z;
	float u=v.x-216.;
	float far_d=max(d-10.,0.);
	float run=min(d,10.)+far_d*inversesqrt(1.+far_d*far_d/400.);
	// The hand-painted landscape compresses the dry lip above the wet shelf.
	float bank=max(0.,v.y+2.92);
	float raised=v.y-bank*.76*smoothstep(.0,.5,bank);
	return vec3(216.+.99213218*u-.12284557*d+.02413941*v.y,
		-.14+.98123518*raised+.19281473*run,v.z);
}

// Texture coordinates of the original surveyed pebbles and ochre shore.
vec2 gravel_uv(vec2 p){
	float t=max(p.y-10.,0.)/17.5;
	float taper=inversesqrt(1.+t*t);
	vec2 raw=vec2(.99213218*p.x-.12284557*p.y-.02413941*2.92,-.19281473*(p.y-10.));
	return (vec2(1600.,348.705)+raw*100.*taper)/vec2(3200.,589.);
}
float bend_visibility(vec2 p){
	// The bend disappears into the western woods behind the near meadow.
	return 1.-smoothstep(36.,52.,p.y);
}
