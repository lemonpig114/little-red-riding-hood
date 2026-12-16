shader_type canvas_item;
uniform sampler2D outside : source_color, filter_linear;
uniform float drift;
uniform float depth;
uniform bool glazed = true;
varying vec2 wall;
void vertex(){
	wall=VERTEX;
}
void fragment(){
	vec2 uv=UV+vec2(drift*depth,0.)*TEXTURE_PIXEL_SIZE;
	vec3 room=texture(TEXTURE,uv).rgb;
	if(glazed){
		// Opposite motion of the reflected landscape and the interior.
		vec2 reflected=vec2(.53,.43)+vec2(-wall.x,wall.y)*.00036+vec2(.0018*drift,0.);
		vec3 sky=texture(outside,reflected).rgb;
		float vertical=clamp((-wall.y-224.)/155.,0.,1.);
		float slant=fract((wall.x-wall.y*.53-drift*1.36)/113.);
		float glint=1.-smoothstep(.02,.10,abs(slant-.53));
		glint+=.53*(1.-smoothstep(.0,.022,abs(slant-.66)));
		float fresnel=.12+.19*vertical+.23*glint;
		room=mix(room*vec3(.76,.83,.90),sky*vec3(.72,.92,1.),fresnel);
	} else {
		room*=vec3(.79,.79,.84);
	}
	COLOR=vec4(room,1.);
}
