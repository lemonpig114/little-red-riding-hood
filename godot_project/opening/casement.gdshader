shader_type canvas_item;
uniform float camera_x;
varying vec2 pos;
void vertex(){pos=VERTEX;}
void fragment(){
	float d=fract((pos.x-.45*pos.y-.085*camera_x)/143.);
	float streak=1.-smoothstep(.015,.093,abs(d-.54));
	streak+=.5*(1.-smoothstep(.0,.018,abs(d-.68)));
	vec2 rim=min(UV,1.-UV);
	COLOR=vec4(.69,.84,.91,(.11+.18*streak)*smoothstep(.0,.18,min(rim.x,rim.y)));
}
