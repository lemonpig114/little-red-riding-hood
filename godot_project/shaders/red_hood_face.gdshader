shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "red_hood_idle.gdshaderinc"

uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D half_lid : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shut_lid : source_color, filter_linear_mipmap, repeat_disable;
uniform float phase = 0.;
uniform float blink : hint_range(0., 1.) = 0.;
varying vec3 point;

void vertex() {
	point = VERTEX * 1000.;
	VERTEX = idle_posture(VERTEX, phase);
	VERTEX.y += sin(phase) * .004;
	VERTEX.z += cos(phase) * .003;
}

float spot(vec2 position, vec2 center, vec2 radii) {
	vec2 v = (position-center)/radii;
	return exp(-dot(v,v));
}
vec3 pigment(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(1./2.2));
}

void fragment() {
	// The integer tile identifies skin, ear shell or neck. Green stores the
	// feathered coverage of the features transferred from the layered portrait.
	float tile = floor(UV.x);
	vec2 uv = vec2(fract(UV.x), UV.y);
	vec2 px = uv * vec2(179.,256.);
	vec3 ink = pigment(texture(portrait,uv).rgb);
	vec3 normal = faceforward(NORMAL,-VIEW,NORMAL);
	float facing = clamp(dot(normal,VIEW),0.,1.);
	float light = dot(normal,normalize(vec3(-.45,.72,.52)));
	float z = 1245.-point.y;
	float x = point.x-5.;
	float d = point.z;
	vec3 skin = vec3(.945,.898,.88);
	if (tile < .5) {
		float eye_region = smoothstep(118.,129.,z)*(1.-smoothstep(177.,189.,z));
		vec4 half_eye = texture(half_lid,(px-vec2(74.,95.))/vec2(95.,41.));
		vec4 closed = texture(shut_lid,(px-vec2(67.,95.))/vec2(102.,41.));
		vec3 half_color = mix(ink,pigment(half_eye.rgb),half_eye.a);
		vec3 closed_color = mix(ink,pigment(closed.rgb),closed.a);
		ink = mix(ink,half_color,eye_region*smoothstep(0.,.47,blink));
		ink = mix(ink,closed_color,eye_region*smoothstep(.47,.93,blink));
		float iris = spot(px,vec2(103.,115.),vec2(8.,9.));
		float gleam = spot(px,vec2(103.+sign(x)*3.,112.),vec2(1.7,1.9));
		ink += vec3(-.035,.01,.049)*iris*eye_region*(1.-blink);
		ink = mix(ink,vec3(1.,.992,.957),gleam*.94*eye_region*(1.-blink));
		skin = mix(skin,ink,COLOR.g);
		vec2 p = vec2(abs(x),z);
		float front = smoothstep(81.,113.,d);
		float blush = spot(p,vec2(41.,179.),vec2(20.,11.));
		skin += vec3(.012,-.032,-.026)*blush;
		skin += vec3(.022,-.054,-.064)*front*spot(p,vec2(0.,185.),vec2(6.,6.));
		skin += vec3(.081,.076,.065)*front*spot(p,vec2(1.,184.),vec2(1.8,1.5));
		skin -= vec3(.08,.15,.14)*front*spot(p,vec2(1.,189.),vec2(3.,1.6));
		skin -= vec3(.019,.072,.049)*front*spot(p,vec2(0.,205.),vec2(10.,3.5));
		float fringe = 1.-smoothstep(128.,151.,z+3.*cos(.19*x));
		skin *= 1.-.135*fringe-.053*(1.-smoothstep(-.56,.12,light));
		skin *= .86+.14*smoothstep(53.,97.,d);
		float jaw = smoothstep(188.,219.,z)*(1.-smoothstep(97.,122.,d));
		skin -= vec3(.044,.066,.068)*jaw;
	} else if (tile < 1.5) {
		skin = mix(ink,vec3(.93,.749,.66),.24)*(.86+.14*smoothstep(-.35,.35,light));
	} else {
		float jaw_shadow = 1.-smoothstep(209.,249.,z);
		float light_band = smoothstep(-.6,.5,light);
		skin = mix(vec3(.628,.424,.39),vec3(.947,.816,.75),.34+.56*light_band);
		skin *= 1.-jaw_shadow*.27-.07*smoothstep(242.,263.,z);
	}
	float rim = 1.-smoothstep(.025,.195,facing);
	skin = mix(skin,vec3(.29,.146,.129),rim*.76);
	ALBEDO = OUTPUT_IS_SRGB ? skin : pow(max(skin,vec3(0.)),vec3(2.2));
}
