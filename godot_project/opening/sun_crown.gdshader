shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
uniform vec2 root;
uniform float size_factor;
void vertex(){
	VERTEX+=branch_motion(root+VERTEX*size_factor,VERTEX);
}
