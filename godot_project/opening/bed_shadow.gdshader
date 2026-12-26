shader_type canvas_item;
global uniform bool low_quality;
uniform float softness=2.;
void fragment(){
	float sum=0.;
	int stride=low_quality?2:1;
	for(int i=-2;i<=2;i+=stride){
		for(int j=-2;j<=2;j+=stride){
			vec2 q=vec2(float(i),float(j));
			sum+=texture(TEXTURE,UV+q*TEXTURE_PIXEL_SIZE*softness).a;
		}
	}
	COLOR=vec4(.066,.032,.079,sum*(low_quality?.075:.027)*COLOR.a*smoothstep(.02,.18,UV.y));
}
