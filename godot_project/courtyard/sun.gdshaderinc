// World-space leaf shadows run across paint, character, timber and cloth.
uniform float clock_time;
uniform float finish_amount = 1.0;
float hash21(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float wash(vec2 p){
	vec2 f=fract(p), k=f*f*(3.-2.*f), i=floor(p);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),k.x),mix(hash21(i+vec2(0,1)),hash21(i+1.),k.x),k.y);
}
float fleck(vec3 w) {
	vec2 uv=vec2(w.x+.54*w.y+.25*w.z, w.z-.43*w.y);
	uv+=vec2(.052*sin(clock_time*1.3+uv.x),.038*cos(clock_time+uv.y));
	return smoothstep(.39,.61,.50*wash(uv*1.65)+.32*wash(uv*4.7)+.18*wash(uv*12.));
}
vec3 glaze(vec3 c, vec3 p, float weight){
	float sun=fleck(p);
	vec3 toning=mix(vec3(.75,.82,.973),vec3(1.055,1.02,.97),sun);
	vec3 a=c*toning+sun*vec3(.069,.038,.013)*(.3+c);
	float mist=(1.-exp(-max(0.,-p.z-2.4)*.065))*(1.-.65*smoothstep(.0,6.,p.y));
	a=mix(a,vec3(.79,.799,.787),mist);
	float front=smoothstep(1.,3.8,p.z);
	a=mix(a,a*vec3(.38,.39,.50)+vec3(.03,.016,.045),front);
	return mix(c,a,weight*finish_amount);
}
