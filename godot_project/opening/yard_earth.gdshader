shader_type spatial;
render_mode cull_disabled,ambient_light_disabled,specular_disabled;
#include "res://opening/gouache.gdshaderinc"
varying vec3 p;
uniform float power;
void vertex(){p=VERTEX;}
void fragment(){
	vec2 q=p.xz*vec2(109.,39.);
	float grain=paper(floor(q));
	float wash=paper(floor(q/vec2(23.,9.)+grain*.5));
	float flake=paper(floor(q/vec2(5.,3.)+grain*.35));
	float moss=smoothstep(-.95,.51,-p.z+wash+.44*flake);
	vec3 dirt=mix(vec3(.32,.203,.127),vec3(.157,.165,.049),moss);
	float ao=1.-.87*exp(-2.*length((p.xz-vec2(8.82,.65))*vec2(.7,1.1)));
	ao*=1.-.58*exp(-2.*length((p.xz-vec2(-5.43,-.45))*vec2(.67,1.)));
	ao*=1.-.55*exp(-1.3*max(0.,abs(p.x-1.15)-5.3))*exp(-1.3*max(0.,p.z-.2));
	ao*=1.-.5*exp(-length((p.xz-vec2(-11.6,-2.))*vec2(.81,1.2)));
	ao*=1.-.29*exp(-length((p.xz-vec2(10.3,-.94))*.86));
	ALBEDO=dirt*ao*(1.+.24*grain+.29*wash+.25*flake);
	EMISSION=ALBEDO*vec3(.63,.62,.73)+vec3(.011,.008,.016);
	ALPHA=(1.-smoothstep(.42,1.55,p.z+wash*.41))*smoothstep(-16.9,-14.7,p.x);
}
void light(){
	DIFFUSE_LIGHT+=vec3(.77,.53,.22)*power*ATTENUATION;
}
