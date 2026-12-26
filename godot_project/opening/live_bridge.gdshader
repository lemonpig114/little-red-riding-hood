shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled;
#include "res://opening/gouache.gdshaderinc"
uniform sampler2D pigment : source_color,filter_linear,repeat_disable;
uniform float warmth;
uniform float power;
varying vec3 stone;
varying float occlusion;
varying float canopy;
void fragment(){
	vec4 paint=texture(pigment,SCREEN_UV);
	occlusion=paint.a;
	stone=mix(COLOR.rgb,paint.rgb,.68);
	canopy=step(2.5,UV.y)*(1.-step(3.5,UV.y));
	// The survey camera is fixed, so flecks stay on the same stones.
	vec2 p=floor(FRAGCOORD.xy);
	float grain=paper(p);
	float chip=paper(floor(p/vec2(4.,2.)+grain*.86));
	float wash=paper(floor(p/vec2(19.,9.)+chip*.68));
	stone*=1.+(.16*grain+.22*chip+.21*wash)*(1.-.58*canopy);
	stone+=vec3(.058,.042,.025)*smoothstep(.53,.83,chip+wash)*occlusion;
	ALBEDO=vec3(1.);
	if(abs(UV.x-5.)<.1){
		EMISSION=vec3(1.28,1.05,.54);
		stone=vec3(0.);
	}
}
void light(){
	vec3 n=normalize(NORMAL);
	float up=clamp(dot(n,VIEW_MATRIX[1].xyz),0.,1.);
	float aperture=smoothstep(.01,.92,occlusion);
	float facing=dot(n,LIGHT);
	float key=max(0.,facing)*ATTENUATION;
	float diffuse=smoothstep(-.14,.65,facing)*ATTENUATION;
	vec3 sky=mix(vec3(.59,.65,.81),vec3(.64,.56,.64),warmth);
	vec3 sun=mix(vec3(1.,.95,.77),vec3(1.4,.87,.45),warmth);
	float wash=.29+.71*aperture;
	vec3 fill=sky*(.39+.29*up)*wash;
	vec3 bounce=vec3(.026,.032,.054)*(1.-up)*(.4+.6*aperture);
	vec3 direct=sun*(key*.58+diffuse*.40)*power;
	DIFFUSE_LIGHT+=stone*(fill+direct*(.55+.45*wash))+bounce*(1.-canopy*.72)*step(.001,stone.r);
}
