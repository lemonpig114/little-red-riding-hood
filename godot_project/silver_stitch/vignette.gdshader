shader_type canvas_item;
void fragment(){
	vec2 q = (UV-.5)*2.;
	float alpha = .23*smoothstep(.38,1.56,length(q))+.23*smoothstep(.56,1.,q.y);
	COLOR=vec4(.043,.034,.085,alpha);
}
