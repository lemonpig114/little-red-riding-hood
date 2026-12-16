shader_type canvas_item;
#include "res://opening/gouache.gdshaderinc"
void fragment(){
	COLOR.rgb = gouache(COLOR.rgb, UV / TEXTURE_PIXEL_SIZE);
}
