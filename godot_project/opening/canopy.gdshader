shader_type canvas_item;
#include "res://opening/gouache.gdshaderinc"
#include "res://opening/sunset_ink.gdshaderinc"
varying vec2 blade;
#include "res://opening/breeze.gdshaderinc"
void vertex(){
	blade=VERTEX;
	vec2 root=(MODEL_MATRIX*vec4(UV,0.,1.)).xy;
	float v=COLOR.a;
	float flow=breeze(root,.06);
	float ripple=sin(11.*seconds-.012*root.x+.022*root.y+.34*sin(UV.x));
	vec2 d=VERTEX-UV;
	// Fold the blade along the flow, keeping its petiole on the moving branch.
	d.y*=1.-.22*flow*v;
	d.x+=v*flow*(6.+1.15*ripple);
	VERTEX=UV+d+branch_motion(root,UV);
	COLOR=vec4(COLOR.rgb*(1.+v*flow*(.09+.048*ripple)),1.);
}
void fragment(){
	COLOR.rgb=gouache(COLOR.rgb,blade);
	if(evening_light>0.)COLOR.rgb=sunset_leaf(COLOR.rgb,blade+vec2(0.,850.));
}
