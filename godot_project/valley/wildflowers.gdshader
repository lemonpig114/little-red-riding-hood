shader_type canvas_item;
uniform float seconds;
uniform vec2 feet;
uniform vec2 trail;
void vertex(){
	// UV stores the root in local coordinates, shared by every petal and leaf.
	vec2 d=VERTEX-UV;
	float h=clamp(-d.y/110.,0.,1.25);
	float phase=UV.x*.009;
	float wind=.055+.085*sin(seconds*2.4-phase)+.038*sin(seconds*4.1-UV.x*.037);
	vec2 brush=feet-trail;
	float t=clamp(dot(UV-trail,brush)/max(dot(brush,brush),1.),0.,1.);
	float touch=(1.-smoothstep(18.,94.,distance(UV,trail+t*brush)))*(.24+.76*t);
	float push=mix(clamp((UV.x-feet.x)*.024,-.48,.48),sign(brush.x)*.7,smoothstep(5.,48.,abs(brush.x)));
	float a=(wind+push*touch)*h;
	float s=sin(a),c=cos(a);
	VERTEX=UV+mat2(vec2(c,s),vec2(-s,c))*d;
}
