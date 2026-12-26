shader_type canvas_item;
float hash(vec2 p){
	vec3 h=fract(p.xyx*vec3(.105,.108,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z)-.5;
}
void fragment(){
	vec2 p=UV/TEXTURE_PIXEL_SIZE;
	float tooth=hash(floor(p*.54));
	float wash=hash(floor(p/vec2(13.,7.)+tooth*.52));
	float weft=hash(floor(p/vec2(4.,12.)));
	COLOR.rgb*=vec3(.88,.84,.91)*(1.+tooth*.19+wash*.096+weft*.07);
}
