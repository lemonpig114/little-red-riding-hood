shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec3 w;
uniform float dusk=1.;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float rnd(vec2 p){return fract(sin(dot(p,vec2(27.18,88.11)))*12345.67);}
void fragment(){
	float x = dusk*smoothstep(-8.,6.,w.x);
	float v = smoothstep(-2.,15.,w.y);
	vec3 day=mix(vec3(1.,.88,.64),vec3(.60,.76,.78),v);
	vec3 night=mix(vec3(.99,.60,.51),vec3(.095,.13,.33),v);
	vec3 c=mix(day,night,x);
	float hill=4.5+1.26*sin(w.x*.19)+.54*sin(w.x*.42)+.32*cos(w.x*.87);
	vec3 ridge=mix(vec3(.83,.72,.51),vec3(.43,.4,.6),x);
	c=mix(c,ridge,.53*(1.-smoothstep(hill-.5,hill+.1,w.y)));
	float streaks=sin(w.y*2.1+.3*sin(w.x*.85))+sin(w.x*.38+w.y*.42)+.5*cos(w.y*5.+.21*w.x);
	c+=vec3(.14,.09,.045)*smoothstep(1.15,2.5,streaks)*exp(-abs(w.y-7.)*.25);
	c += dusk*vec3(.23,.16,.08)*exp(-length((w.xy-vec2(10.,2.5))*vec2(.14,.35)));
	vec2 m = w.xy-vec2(13.,6.7);
	c += dusk*vec3(.16,.14,.125)*exp(-length(m)*.52);
	float moon=(1.-smoothstep(.95,1.,length(m)))*smoothstep(.88,.94,length(m-vec2(-.38,.31)));
	c = mix(c,vec3(1.,.95,.8),moon*dusk);
	vec2 s = w.xy*2.3;
	float star = 1.-smoothstep(.0,.056,length(fract(s)-.5));
	c+=step(.978,rnd(floor(s)))*star*smoothstep(3.,11.,w.y)*x;
	c += .018*(rnd(FRAGCOORD.xy)-.5);
	ALBEDO=pow(max(c,vec3(0.)),vec3(2.2));
}
