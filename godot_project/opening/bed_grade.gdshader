shader_type canvas_item;
render_mode blend_disabled;
uniform sampler2D painted:hint_screen_texture,filter_linear,repeat_disable;
uniform float fear;

uniform float flame;
uniform vec2 wick;
uniform float tilt;
uniform float sweep;
uniform vec2 ratio;
uniform float blackout;
uniform vec2 top_left;
uniform vec2 extent;
uniform float clock;
uniform sampler2D figure:filter_linear,repeat_disable;
uniform vec2 boots;
float mask_at(vec2 rel){
	vec2 p=(rel+vec2(184.,378.))/vec2(368.,404.);
	return texture(figure,clamp(p,vec2(.002),vec2(.998))).a
		*step(0.,min(p.x,p.y))*step(max(p.x,p.y),1.);
}
float grain(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711,.005837))))-.5;}
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 d=(uv-.5)*ratio;
	float r=length(d);
	vec3 col=texture(painted,uv).rgb;
	float glow=length((uv-wick)*ratio);
	vec2 world=(uv-top_left)/extent;
	vec2 fire=(wick-top_left)/extent;
	vec2 pos=world*vec2(1600.,900.);
	vec2 delta=pos-fire*vec2(1600.,900.);
	float body=mask_at(pos-boots);
	float luma=dot(col,vec3(.29,.56,.15));
	float floor_plane=smoothstep(650.,676.,pos.y);
	float window=exp(-length((pos-vec2(491.,326.))/vec2(208.,183.)));
	float beam=1.-smoothstep(94.,182.,abs(pos.x-520.-.46*(pos.y-650.)));
	float moon=clamp(1.37*window+floor_plane*beam*.41,0.,1.);
	float crack=exp(-abs(pos.x-264.-max(pos.y-656.,0.)*.52)/22.);
	moon+=.51*crack;
	float coal=exp(-length((pos-vec2(832.,609.))/vec2(70.,39.)));
	float flicker=.82+.066*sin(clock*6.9)+.058*sin(clock*10.61);
	vec3 base=mix(col,vec3(luma),.58);
	vec3 dim=base*vec3(.099,.132,.235)+vec3(.005,.008,.016)*smoothstep(.0,.12,luma);
	dim+=moon*mix(col,vec3(luma),.49)*vec3(.44,.64,.94);
	dim+=body*vec3(.052,.071,.12)*base;
	dim+=coal*flicker*col*vec3(.93,.44,.19);
	// Moonlight grazes the silhouette on the window side.
	vec2 rel=pos-boots;
	float rim=body*(1.-mask_at(rel+normalize(vec2(492.,330.)-pos)*3.4));
	dim+=rim*vec3(.068,.12,.21)*(.16+moon);
	// Differentiate the back wall, the bed curtain and the hand plane.
	float bed=smoothstep(948.,1016.,pos.x)*(1.-smoothstep(1495.,1545.,pos.x))*smoothstep(258.,318.,pos.y)*(1.-smoothstep(695.,735.,pos.y));
	vec2 local=mat2(vec2(cos(tilt),-sin(tilt)),vec2(sin(tilt),cos(tilt)))*delta;
	float candle_body=1.-smoothstep(.54,1.,length((local-vec2(0.,37.))/vec2(20.,56.)));
	float depth=mix(284.,92.,bed);
	depth=mix(depth,37.,candle_body);
	depth=mix(depth,42.,body);
	depth=mix(depth,194.,floor_plane*(1.-body));
	float radius=dot(delta,delta)+depth*depth;
	float lamp=flame*(42200./(29400.+radius));
	float occlusion=1.-.68*smoothstep(264.,340.,delta.y);
	float brass=smoothstep(52.,84.,local.y)*(1.-smoothstep(14.,22.+max(local.y,0.)*.52,abs(local.x)));
	occlusion*=1.-.65*brass*(1.-candle_body);
	// A candle held in front leaves the far side of the cape and the wall in shadow.
	occlusion*=1.-.49*smoothstep(80.,197.,-delta.x);
	vec3 warm=col*vec3(1.04,.84,.65)*min(1.,lamp*occlusion);
	col=dim*(1.-clamp(lamp*.61,0.,.7))+warm;
	col+=vec3(1.,.48,.12)*flame*(.195*exp(-glow*10.)+.68*exp(-glow*41.));
	col*=1.-(.44+fear*.41)*smoothstep(.23,.89,r);
	col+=grain(floor(FRAGCOORD.xy*.82)+floor(clock*9.))*.013;
	// The shadow washes across the room without revealing the creature.
	float front=1.25-1.62*sweep+.11*(uv.y-.5)+.075*sin(uv.y*5.);
	col*=1.-.97*smoothstep(front-.17,front+.21,uv.x);
	COLOR=vec4(col*(1.-blackout),1.);
}
