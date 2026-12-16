shader_type canvas_item;
render_mode unshaded;
uniform float opacity=1.;
uniform float blur=0.;
uniform float summer=0.;
void fragment(){
	vec3 c=texture(TEXTURE,UV).rgb;
	if(blur>.05){
		vec2 pixel=vec2(.0005208,.000926)*blur;
		// A fixed disk keeps the light on the white sheet stable under a rack focus.
		vec3 sum=c;
		vec2 dir=vec2(1.,0.);
		for(int i=1;i<=20;i++){
			dir=mat2(vec2(-.73737,.67549),vec2(-.67549,-.73737))*dir;
			sum+=texture(TEXTURE,UV+dir*pixel*sqrt(float(i)*.05)).rgb;
		}
		c=sum/21.;
	}
	float y=dot(c,vec3(.3,.56,.14));
	c=mix(c,vec3(y),.078);
	c*=mix(vec3(.988,.994,.997),vec3(1.045,1.013,.96),summer);
	c+=vec3(.033,.02,.033)*(1.-y);
	COLOR=vec4(c,opacity);
}
