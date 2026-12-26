shader_type canvas_item;
// The bank is still a painting. Clip buried wing walls against the original
// survey IDs only at the banks; preserve antialiasing on free silhouettes.
uniform sampler2D shore_cut : filter_nearest, repeat_disable;
void fragment(){
	vec2 px=UV*vec2(2560.,720.);
	COLOR.a*=smoothstep(0.,218.,min(px.x,2560.-px.x));
	if(abs(px.x-1280.)>455. && px.y>254. && texture(shore_cut,UV).r<.5)discard;
}
