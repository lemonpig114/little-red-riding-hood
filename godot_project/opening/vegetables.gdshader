shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
void vertex(){
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	// The trailing vines catch wind above the stiff, heavy squash and the soil.
	float bend=1.-smoothstep(10.,112.,VERTEX.y);
	float flow=breeze(p,.14);
	VERTEX.x+=10.*flow*bend;
	VERTEX.y+=3.*flow*flow*bend;
}
#include "res://opening/gouache.gdshaderinc"
void fragment(){
	COLOR.rgb=gouache(COLOR.rgb,UV/TEXTURE_PIXEL_SIZE);
}
