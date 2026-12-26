shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
uniform vec2 feet;
uniform vec2 trail;
varying float above_soil;
void vertex(){
	// UV stores the root in local coordinates, shared by every petal and leaf.
	vec2 d=VERTEX-UV;
	// Preserve the low-alpha painted ground shadows around each fan.
	above_soil=COLOR.a<.7 ? 6. : -d.y;
	float h=clamp(-d.y/76.,0.,1.);
	float wind=.34*breeze(UV,.09)*(1.+.085*sin(UV.x*.09-seconds*7.));
	vec2 brush=feet-trail;
	float t=clamp(dot(UV-trail,brush)/max(dot(brush,brush),1.),0.,1.);
	float touch=(1.-smoothstep(18.,94.,distance(UV,trail+t*brush)))*(.24+.76*t);
	float push=mix(clamp((UV.x-feet.x)*.024,-.48,.48),sign(brush.x)*.7,smoothstep(5.,48.,abs(brush.x)));
	float a=(wind+push*touch)*h;
	float s=sin(a),c=cos(a);
	VERTEX=UV+mat2(vec2(c,s),vec2(-s,c))*d;
}
void fragment(){
	COLOR.a*=smoothstep(-.35,4.5,above_soil);
}

