shader_type canvas_item;
render_mode unshaded;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float amount=0.;
varying vec4 tint;
varying vec2 world;
void vertex(){
	tint=COLOR;
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}
void fragment(){
	vec4 src=texture(TEXTURE,UV);
	vec3 c=src.rgb;
	float y=dot(c,vec3(.29,.59,.12));
	float rock=(1.-smoothstep(.016,.078,c.g-c.b))*smoothstep(.036,.135,y);
	vec2 p=world*.01;
	float face=texture(grain,p*vec2(.12,.32)).g;
	float speck=texture(grain,p*.84).r;
	float stain=texture(grain,p*.39+vec2(face*.06)).g;
	// Break up the internal seams only. Alpha and the grassy tread stay registered.
	vec2 chip=vec2(stain+face-1.05,face-speck)*11.;
	vec2 uv=UV+TEXTURE_PIXEL_SIZE*chip;
	vec4 chipped=texture(TEXTURE,uv);
	vec3 side=mix(c,chipped.rgb,chipped.a);
	vec2 bevel=TEXTURE_PIXEL_SIZE*vec2(3.,6.);
	float light=texture(TEXTURE,uv-bevel).r;
	float dark=texture(TEXTURE,uv+bevel).r;
	float lip=clamp((dark-light)*1.36,-.085,.108);
	float lichen=smoothstep(.62,.79,stain*.7+speck*.30);
	vec3 granite=mix(side,vec3(1.01,1.,.98)*dot(side,vec3(.29,.59,.12)),.56);
	granite*=clamp(.58+face*.57+speck*.22,.71,1.38);
	granite+=vec3(.083,.096,.05)*lichen+vec3(.81,.73,.6)*lip;
	granite+=vec3(.049,.045,.041)*smoothstep(.68,.85,speck);
	granite=max(granite,vec3(.035,.047,.059));
	rock=max(rock,(1.-smoothstep(.03,.11,y))*smoothstep(.04,.16,max(light,dark)));
	COLOR=vec4(mix(c,granite,rock*amount),src.a)*tint;
}
