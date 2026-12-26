shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
void vertex(){
	VERTEX+=branch_motion((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy,VERTEX);
}
#include "res://opening/gouache.gdshaderinc"
#include "res://opening/sunset_ink.gdshaderinc"
void fragment(){
	COLOR.rgb=gouache(COLOR.rgb,UV/TEXTURE_PIXEL_SIZE);
	if(evening_light>0.)COLOR.rgb=sunset_leaf(COLOR.rgb,(UV-.5)/TEXTURE_PIXEL_SIZE);
}
