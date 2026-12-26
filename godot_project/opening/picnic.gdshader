shader_type canvas_item;
uniform bool food=false;
uniform float fold=0.;
varying vec4 tint;

float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p){
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 a=floor(p);
	return mix(mix(hash(a),hash(a+vec2(1,0)),f.x),
		mix(hash(a+vec2(0,1)),hash(a+1.),f.x),f.y)-.5;
}
void vertex(){tint=COLOR;}
void fragment(){
	vec2 p=UV/TEXTURE_PIXEL_SIZE;
	float paper=grain(p*.095);
	float wash=grain(vec2(p.x+.36*p.y,p.y)*vec2(.032,.051));
	vec2 uv=UV+TEXTURE_PIXEL_SIZE*vec2(paper,wash)*3.;
	if(!food && fold>0.){
		// Pull the loose embroidered corner aside, keeping the wicker still.
		float flap=smoothstep(.405,.55,UV.x)*(1.-smoothstep(.82,.91,UV.x))
			*smoothstep(.395,.47,UV.y)*(1.-smoothstep(.65,.78,UV.y));
		uv+=vec2(-.082,.055)*flap*fold;
	}
	vec4 base=texture(TEXTURE,uv,-.38);
	vec3 c=base.rgb;
	float l=dot(c,vec3(.28,.58,.14));
	c=mix(vec3(l),c,food?.79:.62);
	// Muted warm lights and plum shadows, with the brush marks in prop space.
	c=c*vec3(.89,.84,.83)+vec3(.055,.028,.048)*(1.-l);
	if(food){
		c+=vec3(.055,.039,.037)*(1.-l);
		c*=1.-.18*smoothstep(.48,.81,UV.y);
		c+=.017*sin(l*31.+wash*2.);
	}else{
		c*=1.-.16*smoothstep(.53,.98,UV.y);
	}
	vec2 nib=TEXTURE_PIXEL_SIZE*vec2(5.,5.);
	float edge=min(texture(TEXTURE,uv+nib).a,texture(TEXTURE,uv-nib).a);
	c=mix(c,vec3(.15,.077,.09),.52*(1.-edge));
	c+=paper*.091+wash*.102;
	COLOR=vec4(c,base.a)*tint;
}
