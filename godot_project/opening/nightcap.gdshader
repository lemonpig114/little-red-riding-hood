shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 point;
void vertex(){point=VERTEX;}
float tooth(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711,.005837))))-.5;}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(n.z<0.)n=-n;
	float rim=smoothstep(.2,.98,dot(n,normalize(vec3(.86,.67,.44))));
	float cool=smoothstep(.31,1.,dot(n,normalize(vec3(-.7,.7,.26))));
	vec3 paint=COLOR.rgb;
	float grain=tooth(floor(point.xy*1.6));
	float brush=tooth(floor(point.xy*vec2(.17,.49)+grain*.38));
	paint*=vec3(.48,.38,.47)+rim*vec3(.59,.42,.22)+cool*vec3(.24,.25,.36);
	paint+=vec3(.02,.016,.04);
	if(COLOR.r>.73 && COLOR.g<.56)paint=COLOR.rgb;
	if(COLOR.g>.9)paint=vec3(1.,.94,.71);
	ALBEDO=pow(max(paint*(1.+grain*.19+brush*.14),vec3(.0)),vec3(2.2));
}
