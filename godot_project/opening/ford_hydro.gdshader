shader_type canvas_item;
#include "res://opening/sky_light.gdshaderinc"
// Orthographic survey units (metres). +Y goes under the bridge and downstream.
// XY at the reference surface is evaluated from the pixel's orthographic ray.
// A dry Z atlas contains the *visible* soil, cobbles, arch and springing.
uniform sampler2D hydro : filter_linear, repeat_disable;
uniform sampler2D mirror : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 plate_origin = vec2(820.,527.);
uniform vec2 atlas_size = vec2(1688.,593.);
uniform sampler2D surface_data : filter_linear, repeat_disable;
uniform int debug_mode = 0;
varying vec4 ink_modulate;

const float MEAN = -2.92;
#include "res://opening/river_wave.gdshaderinc"
void vertex(){
	ink_modulate=COLOR;
}

vec2 locate(vec2 pix) {
	float y=((434.-pix.y)*.01-.98123518*MEAN)/.19281473;
	float x=((pix.x-1600.)*.01+.12284557*y-.02413941*MEAN)/.99213218;
	return vec2(x,y);
}
float unpack_z(vec4 v) {
	return (v.r*(65280./65535.)+v.g*(255./65535.))*4.8+MEAN-2.4;
}
float flake(vec2 p,float t) {
	// A few crumbs of reflected light stay readable as they drift through
	// the darker bridge shadow. Eddies warp the lanes round the two stones.
	vec2 a=p-EAST_COBBLE;
	vec2 b=p-WEST_STONE;
	vec2 swirl=.17*vec2(-a.y,a.x)/(1.+2.1*dot(a,a))-.21*vec2(-b.y,b.x)/(1.+2.3*dot(b,b));
	float slow=(1.-smoothstep(2.2,5.6,abs(p.x)));
	vec2 q=(p+swirl*2.-vec2(.047,.53+.31*slow)*t)/vec2(1.03,1.54);
	vec2 id=floor(q);
	float seed=fract(sin(dot(id,vec2(34.11,79.41)))*4374.116);
	vec2 u=fract(q)-vec2(.23+.49*seed,.27+.43*fract(23.2*seed));
	float grain=dot(u*vec2(9.6,11.5),u*vec2(9.6,11.5));
	return (1.-smoothstep(.14,1.,grain))*step(.865,seed);
}
float texture_packet(vec2 q){
	// Short elongated islands: no scrolling picture and no whole-tile reset.
	float grain=sin(q.x*7.45+.75*cos(q.y*6.14))+sin(q.y*9.86+sin(q.x*2.72)*.79);
	return smoothstep(1.13,1.86,grain);
}
void fragment(){
	vec4 chart=texture(hydro,UV);
	vec2 p=locate(plate_origin+UV*atlas_size);
	float s=unpack_z(chart);
	if (chart.a<.92 || s>MEAN+.260 || abs(p.x)>8.44 || p.y< -27. || p.y>19.35) {
		discard;
	}
	// The orthographic 3D pass resolves the frontmost crest even where
	// several displaced triangles project onto the same pixel.
	vec4 data=texture(surface_data,UV);
	if(data.a<.5){discard;}
	vec3 w=(data.rgb-.5)*vec3(.24,.64,.22);
	p+=vec2(-.654,-5.089)*w.z;
	float h=MEAN+w.z;
	float depth=h-s;
	float wet=smoothstep(-.011,.014,depth);
	float stain=(1.-smoothstep(MEAN+.065,MEAN+.221,s))*smoothstep(-.245,-.028,depth);
	float contact=smoothstep(-.043,.001,depth)*(1.-smoothstep(.017,.054,depth));
	if (debug_mode==2) { discard; }
	if (debug_mode==1) {
		COLOR=vec4(wet,.33+.5*clamp(depth+.5,0.,1.),contact,1.);
	} else {
		vec3 base=texture(TEXTURE,UV).rgb;
		float daylight=smoothstep(.04,.74,chart.b);
		vec2 refract=vec2(w.x*.93,w.y*.25)*smoothstep(.022,.25,depth)*18.*TEXTURE_PIXEL_SIZE;
		vec2 bent=clamp(UV+refract,TEXTURE_PIXEL_SIZE*.5,vec2(1.)-TEXTURE_PIXEL_SIZE*.5);
		vec4 lower=texture(hydro,bent);
		float safe=smoothstep(.012,.065,h-unpack_z(lower))*step(.95,lower.a);
		vec3 pebbles=mix(base,texture(TEXTURE,bent).rgb,safe*.84);
		float fog=smoothstep(.045,1.66,depth);
		vec3 shade=mix(vec3(.162,.203,.259),vec3(.290,.335,.347),daylight);
		// Where the bed is clear, the chroma belongs to the painted stones.
		vec3 trans=mix(pebbles*vec3(.65,.784,.858),shade,fog*.69);
		vec2 glazed_uv=UV+vec2(w.x*98.+16.*w.y,w.y*51.+15.*w.x)*TEXTURE_PIXEL_SIZE;
		vec4 geometry=texture(mirror,clamp(glazed_uv,vec2(.001),vec2(.999)));
		vec3 sky=mix(vec3(.220,.237,.314),vec3(.617,.448,.356),.23+daylight*.54);
		float facet=sin(19.4*p.y-2.2*seconds+1.17*sin(2.31*p.x+8.7*w.z));
		float chip=smoothstep(-.61,.42,facet)*(.51+.49*smoothstep(-.58,.72,sin(4.41*p.x+.62*p.y+seconds*.31)));
		vec2 reflected=(SCREEN_UV-.5)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,-1.);
		reflected+=(glazed_uv-UV)*vec2(1.4,-.7);
		vec3 reflected_air=atmosphere_at(reflected)*vec3(.54,.58,.75)+vec3(.13,.14,.19);
		vec3 reflected_scene=mix(reflected_air,geometry.rgb,geometry.a);
		vec3 reflection_colour=mix(sky,reflected_scene*vec3(.73,.79,.90),.31+.62*chip);
		vec3 submerged=mix(trans,reflection_colour,.183+fog*.28+w.x*.26);
		// Current passes through, rather than carrying, the stationary shadow.
		float lag=.68+.18*(1.-smoothstep(2.3,5.3,abs(p.x)));
		vec2 adv=p-vec2(.089,lag)*seconds+vec2(0.,5.*w.z);
		float grains=texture_packet(adv*vec2(.40,.73));
		float sun_path=1./(1.+pow(abs(reflected.x-solar_center().x)*6.4,3.));
		float bars=smoothstep(1.1,1.92,sin(adv.y*18.4+.98*sin(adv.x*4.81))+.82*sin(adv.x*5.05+.62*adv.y));
		float flash=smoothstep(-.006,.185,w.y+.23*w.x)*max(grains*.71,bars)*daylight;
		submerged+=vec3(.434,.292,.155)*sun_path*flash;
		submerged+=vec3(.056,.070,.082)*grains*(.53+.47*daylight);
		submerged+=vec3(.165,.128,.082)*flake(p,seconds)*(.54+.46*daylight);
		float broken=smoothstep(.08,.86,.52+.58*sin(13.7*p.x+2.1*p.y)+.32*w.y);
		float foam=contact*broken*(.32+.68*daylight)*(.21+.79*smoothstep(-.018,.085,w.z));
		submerged+=vec3(.150,.141,.111)*foam;
		vec3 exposed=base*(1.-.19*stain)+vec3(.069,.057,.035)*stain*flash;
		vec3 painted=mix(exposed,submerged,wet);
		// Overlay only the active fringe on dry land; transmit an *authored*
		// river bed, never the contents of the game screen or alpha sky.
		float cover=max(wet,max(stain*.97,contact*.7));
		COLOR=vec4(painted,cover)*ink_modulate;
		if (debug_mode==3) { COLOR=vec4(reflection_colour,wet)*ink_modulate; }
	}
}

