shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float wind_time;
uniform float map_view=0.;
uniform float dusk=1.;
uniform bool through_hedge=false;
varying vec3 p;
varying vec3 ink;


float hash(vec2 p0) {
	vec3 s = fract(vec3(p0.xyx) * vec3(.1031,.1030,.0973));
	s += dot(s,s.yzx + 33.33);
	return fract((s.x+s.y)*s.z);
}
float grain(vec2 n) {
	vec2 f = fract(n);
	f=f*f*(3.-2.*f);
	vec2 i=floor(n);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	float wind = sin(p.x * 1.8 + p.z*.47 + wind_time*1.8) + .4*sin(p.z * 4.1 - p.y + wind_time*3.1);
	VERTEX.x += wind * UV.x;
	VERTEX.y += cos(p.z+wind_time*2.)*UV.x*.26;
	ink=COLOR.rgb;
	
}
void fragment(){
	if(map_view>.93 && p.y>3.3 && ink.b<ink.g*.98)discard;
	float distance_z=length(CAMERA_POSITION_WORLD-p)-14.-map_view*29.;
	if(through_hedge && p.x>.18) discard;
	vec2 q = p.xy+vec2(.6,.9)*p.z;
	float n = grain(q*vec2(7.,13.))*.65+grain(q*vec2(33.,67.))*.35;
	float h = dusk;
	vec3 tint = mix(vec3(1.06,1.,.9), vec3(.84,.88,1.1), h);
	vec3 fog = mix(vec3(.99,.83,.61),vec3(.53,.57,.76),h);
	float mist = (1.-exp(-max(0.,distance_z-2.)*.064))*(1.1-.52*smoothstep(.0,6.,p.y));
	vec3 c = ink*tint;
	if (distance_z > 6.0 && p.y < 1.4) {
		mist+=.17*(1.-smoothstep(.0,1.4,p.y));
	}
	float sun = grain(vec2(p.x*.91-p.y*.64+p.z*.16+wind_time*.049,p.z*.47+p.y*.31));
	float dapple = smoothstep(.46,.55, sun+n*.18);
	c *= .86 + .25*dapple + .18*(n-.5);
	c += vec3(.064,.046,.017)*dapple*(1.-h)*smoothstep(-.05,.7,ink.r);
	c = mix(c,fog,clamp(mist,0.,.88));
	float shafts=grain(vec2(p.x*.92-p.y*.47+p.z*.24+wind_time*.031,1.3));
	c+=vec3(.95,.62,.25)*smoothstep(.46,.87,shafts)*.084*(1.-h)*smoothstep(.0,1.8,p.y);
	c*=1.-.16*smoothstep(.38,.95,h)*smoothstep(-.58,1.3,p.z);
	c *= 1. - .4*(1.-smoothstep(-10.,-4.,distance_z));
	c *= 1. - .34*smoothstep(0.,.65,h);
	if (p.y<.16 && ink.g > ink.b*1.28) {
		c*=.78+.25*grain(p.xz*.93)+.09*grain(p.xz*24.);
	}
	c += .023*(hash(FRAGCOORD.xy)-.5);
	ALBEDO=pow(max(c,vec3(0.)),vec3(2.2));
}
