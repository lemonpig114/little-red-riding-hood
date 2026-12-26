shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/portrait.gdshaderinc"
#include "res://shaders/hood_light.gdshaderinc"
uniform float shock;
varying vec4 tint;
void vertex(){
	tint=COLOR;
	relief_position=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}
void fragment(){
 vec2 px=UV/TEXTURE_PIXEL_SIZE;
 vec2 delta=px-((px.x<130.)?vec2(103.,115.):vec2(154.,120.));
 float iris=1.-smoothstep(.51,1.,length(delta/vec2(10.,12.)));
 vec2 uv=UV+delta*TEXTURE_PIXEL_SIZE*(.63*shock*iris);
 vec2 offset=.64*dFdx(UV)+.97*dFdy(UV);
 vec4 tex=portrait(texture(TEXTURE,uv,-.34*finish),uv,texture(TEXTURE,uv-offset).a,texture(TEXTURE,uv+offset).a);
 tex.rgb=sculpt(tex.rgb,uv,TEXTURE_PIXEL_SIZE);
 COLOR=tex*tint;
}
