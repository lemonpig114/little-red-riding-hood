shader_type canvas_item;
render_mode unshaded;
uniform bool sleeve=false;
uniform float crouch=0.;
uniform float bow=0.;
uniform float nod=0.;
uniform vec2 root;
uniform vec2 hinge;
uniform vec2 here;
uniform vec2 joint;
uniform float upper_turn;
uniform float lower_turn;
uniform vec2 stretch=vec2(1.,1.);
vec2 rot(vec2 p,float a){
	float c=cos(a),s=sin(a);
	return vec2(p.x*c-p.y*s,p.x*s+p.y*c);
}
void vertex(){
	vec2 p=VERTEX;
	if(!sleeve){
		float weight=1.-smoothstep(271.,366.,p.y);
		vec2 neck=vec2(368.,316.);
		p=mix(p,neck+rot(p-neck,nod),weight);
		vec2 hip=vec2(384.,894.);
		p=mix(p,hip+rot(p-hip,bow),1.-smoothstep(759.,1148.,p.y));
		p+=vec2(-50.,349.)*crouch*(1.-smoothstep(856.,1502.,p.y));
	}else{
		float blend=smoothstep(hinge.y-62.,hinge.y+62.,p.y);
		vec2 up=here+rot(p-root,upper_turn)*stretch.x;
		vec2 down=joint+rot(p-hinge,lower_turn)*stretch.y;
		p=mix(up,down,blend);
	}
	VERTEX=p;
}
void fragment(){
	vec4 c=texture(TEXTURE,UV);
	c.a*=smoothstep(.05,.52,c.a);
	c.rgb*=vec3(.97,.947,.923);
	c.rgb=mix(c.rgb,vec3(.19,.14,.18),.04);
	COLOR=c;
}
