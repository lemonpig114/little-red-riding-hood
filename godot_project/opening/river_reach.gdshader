shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha;
#include "res://opening/river_wave.gdshaderinc"
#include "res://opening/river_projection.gdshaderinc"
uniform sampler2D gravel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D woodland : source_color,filter_linear,repeat_disable;
uniform vec3 source;
varying float shore_line;
uniform float light;
varying vec2 p;
varying vec3 swell;
void vertex(){
	p=vec2(VERTEX.x-216.,-VERTEX.z);
	// The projected bank at the bend is the hinge for the reflected canopy.
	vec4 rim=PROJECTION_MATRIX*VIEW_MATRIX*vec4(river_view(vec3(216.,-2.92,-25.)),1.);
	shore_line=.5-.5*rim.y/rim.w;
	swell=wave(p);
	VERTEX.y+=swell.z;
	VERTEX=river_view(VERTEX);
}
void fragment(){
	float depth=UV.x+swell.z;
	if(depth<0.)discard;
	float deep=smoothstep(.03,1.6,depth);
	vec2 flow=vec2(p.x,p.y-seconds*.71);
	float brush=sin(flow.y*5.+sin(p.x*2.1)+swell.y*4.)+sin(flow.x*3.+flow.y*9.);
	vec4 stones=texture(gravel,gravel_uv(p)+swell.xy*.006);
	vec3 gravel_color=mix(vec3(.18,.21,.17),stones.rgb,min(1.,stones.a*2.4));
	vec3 water=mix(gravel_color*vec3(.61,.77,.86),vec3(.057,.138,.174),.28+.58*deep);
	vec3 reflection=mix(vec3(.069,.093,.066),vec3(.33,.317,.29),smoothstep(.05,1.6,UV.y+swell.y));
	vec2 mirror=vec2(SCREEN_UV.x,2.*shore_line-SCREEN_UV.y);
	mirror+=swell.xy*vec2(.08,.123);
	vec4 trees=texture(woodland,clamp(mirror,vec2(.001),vec2(.999)));
	reflection=mix(reflection,trees.rgb*vec3(.69,.8,.92),trees.a*.52*smoothstep(0.,.12,mirror.y));
	float glint=smoothstep(1.16,1.9,brush)*smoothstep(.012,.17,swell.y);
	float path=exp(-8.*abs(VIEW.x+source.x));
	vec3 ink=mix(water,reflection,.16+.2*deep+swell.y*.24);
	ink+=vec3(1.,.755,.47)*glint*(.041+.29*path)*light;
	float shallows=1.-smoothstep(.12,.76,depth);
	ink=mix(ink,gravel_color*vec3(.72,.86,.94),shallows*.32);
	ink+=.017*brush*vec3(.82,.92,1.);
	ink+=vec3(.132,.105,.077)*(1.-smoothstep(.0,.068,depth))*smoothstep(-.34,1.42,brush);
	ALBEDO=ink;
	ALPHA=bend_visibility(p)*mix(.74,.985,smoothstep(.01,.65,depth));
}
