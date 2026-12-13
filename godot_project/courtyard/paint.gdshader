shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, fog_disabled;
#include "res://courtyard/sun.gdshaderinc"
uniform sampler2D art : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 region=vec4(0.,0.,1.,1.);
uniform vec3 tint=vec3(1.);
uniform float bend=0.;
uniform float weight=1.;
uniform bool actor=false;
uniform int type_id=0;
varying vec3 point;
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float b=pow(1.-UV.y,2.)*bend;
	VERTEX.x+=b*(sin(world.x*1.42+clock_time*1.51+world.z)+.29*sin(world.x*6.22+clock_time*2.31));
	VERTEX.z+=b*.5*cos(clock_time+world.x);
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 uv=region.xy+UV*region.zw;
	vec4 paint=texture(art,uv);
	if(paint.a<.035)discard;
	vec3 c=paint.rgb;
	if(type_id!=0 && finish_amount>.0){
		vec3 blur=textureLod(art,uv,type_id==1 ? 2.16:1.53).rgb;
		float brush=wash(point.xy*vec2(12.,23.)+point.z);
		vec3 pigment=mix(blur,c,.24+brush*.23);
		float v=dot(pigment,vec3(.31,.57,.12));
		float leaf=smoothstep(.065,.18,pigment.g-pigment.b)*smoothstep(-.27,-.11,pigment.g-pigment.r);
		vec3 low=vec3(.118,.105,.16);
		vec3 mid=mix(vec3(.40,.372,.405),vec3(.196,.303,.267),leaf);
		vec3 hi=mix(vec3(.86,.82,.77),vec3(.69,.738,.565),leaf);
		if(type_id==1){
			leaf=smoothstep(-.246,-.098,pigment.g-pigment.r)*smoothstep(.042,.134,pigment.r-pigment.b);
			mid=mix(vec3(.275,.241,.275),vec3(.181,.31,.28),leaf);
			hi=mix(vec3(.704,.58,.517),vec3(.655,.726,.534),leaf);
			v+=.06*(brush-.5);
		}
		vec3 dyed=mix(mix(low,mid,smoothstep(.10,.51,v)),hi,smoothstep(.49,.93,v));
		dyed+=.07*(brush-.5);
		if(type_id==3)dyed=mix(vec3(.105,.274,.41),vec3(.97,.942,.86),v);
		c=mix(c,dyed,type_id==3?.89:.95);
	}
	if(actor){
		float rim=1.-texture(art,uv-vec2(.002,.002)).a;
		c+=finish_amount*rim*vec3(.28,.20,.13);
	}
	c=glaze(c*mix(vec3(1.),tint,finish_amount),point,weight);
	ALBEDO=pow(max(c,vec3(0)),vec3(2.2));
	ALPHA=paint.a;
	if(type_id==1 && point.z>1.)ALPHA*=1.-smoothstep(.57,.82,UV.y);
}
