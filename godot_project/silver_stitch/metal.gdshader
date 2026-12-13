shader_type canvas_item;
uniform float visible_part=1.;
void fragment(){
	vec4 p=texture(TEXTURE,UV);
	float a=smoothstep(.178,.32,max(p.r,p.g));
	float edge=smoothstep(.98-visible_part,1.01-visible_part,UV.y);
	COLOR=vec4(p.rgb*1.09,a*edge);
}
