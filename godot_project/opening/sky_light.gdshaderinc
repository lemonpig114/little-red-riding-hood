#include "res://opening/gouache.gdshaderinc"
uniform sampler2D cloud_bank : source_color, filter_linear_mipmap, repeat_enable;
uniform float sky_seconds;
uniform vec2 solar_disc;
uniform float dusk;
uniform float late;
uniform float afterglow;
vec2 solar_center(){
	return solar_disc;
}
vec3 atmosphere_at(vec2 p){
	vec2 center=solar_center();
	vec2 d=p-center;
	float r=length(d);
	float grain=paper(floor(p*1050.));
	float h=smoothstep(-.71,-.08,p.y);
	vec3 clear=mix(vec3(.39,.66,.76),vec3(1.,.934,.76),h);
	vec3 apricot=mix(vec3(.54,.346,.48),vec3(1.,.765,.494),h);
	apricot+=vec3(.12,.13,.084)*exp(-9.*r*r);
	vec3 sky=mix(clear,apricot,dusk);
	sky=mix(sky,sky*vec3(.82,.67,.86)+vec3(.035,.005,.035),late);
	float sunset=smoothstep(.36,.85,dusk);
	sky+=vec3(.12,.166,.10)*exp(-r*9.)*sunset;
	float disk=1.-smoothstep(.058,.061,r+grain*.0019);
	sky=mix(sky,mix(vec3(1.,.977,.77),vec3(1.,.71,.47),late),disk*sunset);
	vec2 uv=vec2(.46+p.x*.66-sky_seconds*.0032,clamp(.697+p.y*1.46,.01,.484));
	vec4 high=texture(cloud_bank,uv);
	vec4 low=texture(cloud_bank,vec2(.42+p.x*.53-sky_seconds*.0061,clamp(1.11+p.y*1.12,.51,.993)));
	vec3 cloud=mix(vec3(.99,.961,.844),vec3(1.,.794,.594),dusk);
	cloud*=vec3(1.,1.-.18*late,1.-.09*late);
	sky=mix(sky,cloud*high.rgb,high.a*mix(.87,.54,dusk));
	sky=mix(sky,cloud*low.rgb+vec3(.052,.063,.042),low.a*.59);
	return sky*mix(vec3(1.),vec3(.71,.68,.84),afterglow)+grain*.022;
}
