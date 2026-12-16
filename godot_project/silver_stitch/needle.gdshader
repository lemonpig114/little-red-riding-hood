shader_type canvas_item;
uniform int layer;
uniform float picked;
uniform float sewn=1.;
void fragment(){
	vec4 p=texture(TEXTURE,UV);
	float a=COLOR.a;
	vec3 c=p.rgb;
	if(layer==1) {
		vec2 stitch=vec2(UV.x*39.,UV.y*86.+UV.x*6.);
		vec2 hole=fract(stitch)-.5;
		float rim=1.-smoothstep(.12,.24,length(hole-vec2(.0,.09)));
		float puncture=1.-smoothstep(.09,.25,length(hole));
		c=mix(vec3(.98,.55,.36),vec3(.10,.014,.032),puncture);
		a*=.025+.38*rim+.60*puncture;
	} else if(layer==2){
		c=vec3(.059,.007,.019);
		a*=.48;
	} else if(layer==3) {
		a*=smoothstep(.932,.936,UV.y)*picked;
	} else {
		a*=1.-picked*smoothstep(.932,.936,UV.y);
	}
	COLOR=vec4(c,a*smoothstep(UV.y-.018,UV.y+.001,sewn));
}
