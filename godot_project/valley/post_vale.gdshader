shader_type canvas_item;
render_mode unshaded;
#include "grove_clock.gdshaderinc"
uniform bool foreground=false;
uniform float day_loss=0.;
varying vec4 tint;
void vertex(){
	tint=COLOR;
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	float wind=sin(GROVE_TIME*1.55+p.x*.008)+.44*sin(GROVE_TIME*2.22+p.y*.018);
	if(foreground){
		VERTEX.x+=wind*5.*(1.-smoothstep(.0,.46,UV.y));
	}else{
		VERTEX.x+=wind*.64*(1.-smoothstep(.09,.45,UV.y));
	}
}
void fragment(){
	vec2 uv=UV;
	if(foreground){
		vec4 leaf=texture(TEXTURE,uv);
		leaf.rgb=leaf.rgb*vec3(.39,.44,.53)+vec3(.009,.014,.033);
		leaf.a*=smoothstep(.0,.083,min(uv.x,1.-uv.x))*(1.-smoothstep(.84,1.,uv.y));
		COLOR=leaf*tint;
	}else{
		float water=smoothstep(.83,.87,uv.y)*(1.-smoothstep(.91,.95,uv.y));
		uv.y+=.00095*water*sin(GROVE_TIME*1.83+uv.y*446.+sin(uv.x*92.+GROVE_TIME));
		vec3 ink=texture(TEXTURE,uv).rgb;
		vec2 d=TEXTURE_PIXEL_SIZE*.83;
		ink=ink*.36+.16*(texture(TEXTURE,uv+d).rgb+texture(TEXTURE,uv-d).rgb+
			texture(TEXTURE,uv+vec2(d.x,-d.y)).rgb+texture(TEXTURE,uv+vec2(-d.x,d.y)).rgb);
		// The pale trunk group in the distant painting shares the grove's warm bark.
		float grove=1.-smoothstep(.036,.105,abs(uv.x-.456+.093*(uv.y-.34)));
		ink=mix(ink,vec3(.385,.336,.27),grove*.49*smoothstep(.21,.6,ink.r));
		ink=mix(ink,vec3(.83,.81,.67),.19);
		ink=mix(ink,vec3(.22,.38,.41),smoothstep(.69,.99,uv.y)*.49);
		float noon=smoothstep(0.,.25,day_loss)*(1.-smoothstep(.25,.5,day_loss));
		ink=mix(ink,mix(ink*vec3(.89,1.,1.12),vec3(.77,.86,.87),.42),noon);
		if(day_loss>.25){
			float depth=smoothstep(.18,.78,dot(ink,vec3(.27,.58,.15)));
			float haze=exp(-pow(abs(uv.y-.48)*6.,2.));
			vec3 horizon=mix(vec3(.55,.43,.51),vec3(1.,.73,.45),haze);
			vec3 dusk=mix(ink*vec3(.46,.34,.34),horizon,depth*.82);
			vec3 night=mix(ink*vec3(.16,.255,.40),vec3(.22,.34,.50)+haze*vec3(.27,.098,.033),depth*.85);
			ink=mix(ink,dusk,smoothstep(.25,.50,day_loss));
			ink=mix(ink,night,smoothstep(.50,.75,day_loss));
		}
		float fade=smoothstep(.0,.064,min(uv.x,1.-uv.x))*smoothstep(.0,.087,min(uv.y,1.-uv.y));
		COLOR=vec4(ink,fade)*tint;
	}
}
