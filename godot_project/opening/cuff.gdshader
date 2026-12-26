shader_type canvas_item;
void fragment(){
	float edge=1.-smoothstep(.378,.396,UV.x+.012*sin(31.*UV.y));
	COLOR.a*=edge;
}