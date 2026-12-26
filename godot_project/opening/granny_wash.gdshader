shader_type canvas_item;
#include "res://opening/gouache.gdshaderinc"
void fragment(){
	vec2 p=UV/TEXTURE_PIXEL_SIZE;
	float tooth=paper(floor(p));
	float wash=paper(floor(p/vec2(11.,5.)+tooth*.36));
	vec3 ink=COLOR.rgb;
	float l=dot(ink,vec3(.28,.61,.11));
	ink=mix(ink,vec3(l),.14);
	float shade=smoothstep(0.,.46,.29-l);
	ink+=vec3(.056,.047,.082)*shade;
	ink+=(floor(l*13.+.5+wash*.32)/13.-l)*.27+wash*.028+tooth*.051;
	COLOR.rgb=ink;
}
