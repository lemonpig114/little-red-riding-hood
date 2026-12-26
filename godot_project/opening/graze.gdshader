shader_type canvas_item;
// A row per sheep. Consecutive painted patches differ by about one pixel.
uniform float pose;
varying vec4 tint;
void vertex(){
	tint=COLOR;
}
void fragment(){
	vec2 step_uv=vec2(36.*TEXTURE_PIXEL_SIZE.x,0.);
	vec2 a=UV+floor(pose)*step_uv;
	vec2 b=UV+min(16.,floor(pose)+1.)*step_uv;
	COLOR=mix(texture(TEXTURE,a),texture(TEXTURE,b),fract(pose))*tint;
}
