shader_type canvas_item;
void fragment(){
	float root=smoothstep(.35,.39,UV.x)*smoothstep(.891,.899,UV.y);
	COLOR.a*=1.-root;
}
