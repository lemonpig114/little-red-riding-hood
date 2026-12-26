shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "grove_clock.gdshaderinc"
// Distant watersheds. Treat the opposite bank as one wash with ink pooling
// in ravines and the colour of the sky settling into the low ground.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float day_loss = 0.;
varying vec3 p;
varying vec3 normal_ws;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	normal_ws = MODEL_NORMAL_MATRIX * NORMAL;
}

vec3 open_sky(vec3 pos,float noon,float evening,float night) {
	float height=smoothstep(35.,77.,pos.y);
	vec2 coord=pos.xy*vec2(.0028,.0056)-vec2(.00038*GROVE_TIME,0.);
	float thin=texture(clouds,coord).r;
	float wisps=texture(clouds,coord*vec2(1.37,1.79)+.035*thin).r;
	float edges=texture(clouds,coord*vec2(5.44,4.24)+.14*wisps).r;
	float brush=texture(grain,coord*vec2(1.17,.87)).g;
	float cloud=thin*.57+wisps*.20+edges*.13+brush*.10;
	float sun=exp(-.0018*pow(abs(pos.x-244.),2.)-.012*pow(abs(pos.y-48.),2.));
	vec3 sky=mix(vec3(.98,.813,.559),vec3(.195,.433,.639),height);
	sky=mix(sky,vec3(.149,.384,.698),.6*noon);
	sky=mix(sky,mix(vec3(.98,.402,.147),vec3(.248,.229,.395),height),evening);
	vec3 daylight_cloud=mix(vec3(.992,.89,.74),vec3(.94,.474,.246),evening);
	float bloom=smoothstep(.413,.656,cloud);
	vec3 shade=mix(vec3(.674,.725,.811),vec3(.622,.302,.273),evening);
	vec3 bank=mix(daylight_cloud,shade,smoothstep(.47,.72,thin)*bloom*.86);
	sky=mix(sky,bank,.93*bloom)*(.969+.106*brush);
	sky+=sun*vec3(.22,.192,.094);
	return mix(sky,mix(vec3(.154,.242,.34),vec3(.014,.034,.10),height)+cloud*.034,night);
}

void fragment() {
	// The old painted forest remains visible west of the pass. Transition
	// through the trees without sliding the mountains as the camera moves.
	if(CAMERA_POSITION_WORLD.x<177.){
		float reveal=smoothstep(165.,177.,CAMERA_POSITION_WORLD.x);
		vec3 key=fract(floor(FRAGCOORD.xyx)*vec3(.1031,.1030,.0973));
		key+=dot(key,key.yzx+33.33);
		float grain_mask=fract((key.x+key.y)*key.z);
		if(reveal<=grain_mask)discard;
	}
	float y = -p.z;
	float evening = smoothstep(.25,.50,day_loss);
	float night = smoothstep(.50,.75,day_loss);
	float noon = smoothstep(0.,.25,day_loss)*(1.-evening);
	float middle = smoothstep(66.,75.,y);
	float divide = smoothstep(89.,97.,y);
	float far = smoothstep(108.,117.,y);
	// Carry the wash across the slope. Large oblique pigment pools and a
	// softer second pass across the fold keep the vertical mesh rings quiet.
	vec2 plane = vec2(p.x + .49*p.y, p.y - .17*p.x) + p.z*vec2(.048,.034);
	float wash = texture(grain,plane*vec2(.041,.084)).g;
	float fleck = texture(grain,plane*vec2(.23,.32)).g;
	float fold = texture(clouds,plane*vec2(.008,.012)+.027*wash).r;
	float crowns = texture(clouds,p.xy*vec2(.078,.093)+.072*fold).r;
	// A few broad lit buttresses sweep down and left from the two high points.
	// Break their edges with washes of denser pigment. Angle and width change
	// between ranges, so the intervening valley can cross the grain of the hill.
	float sun_side = mix(1.,-1.,evening*(1.-night));
	float side = -normal_ws.x*sun_side;
	float drift = .78*(fold-.5)+.49*(wash-.36)+.18*(crowns-.50);
	float offset = p.x+.74*(p.y-52.)+drift*2.;
	float breakline = mix(247.2,283.6,smoothstep(265.,274.,p.x));
	float face = offset-breakline;
	float crag = .5-smoothstep(-2.1,1.5,face);
	crag += .38*sin(face*.78+.62*sin(face*.51)+drift);
	// Project a fixed grain across the whole range. Varying its angle with
	// depth traced the contour lines of the terrain as dark chevrons.
	vec2 slope = vec2(p.x+.69*p.y, p.y-.42*p.x);
	float gullies = texture(clouds,slope*vec2(.041,.009)+drift*.075).r-.5;
	float ledge = texture(grain,slope*vec2(.045,.013)+.07*wash).g-.38;
	float lit_fold = mix(.31*gullies+.19*ledge,.27*crag,far)*sun_side;
	float light = smoothstep(.08,.96,.68*fold+.24*wash+.16*crowns+.10*side+lit_fold);
	vec3 trees = mix(vec3(.020,.078,.091),vec3(.093,.214,.147),light);
	vec3 spurs = mix(vec3(.052,.126,.163),vec3(.193,.322,.274),light);
	vec3 ridge = mix(vec3(.155,.241,.322),vec3(.318,.397,.421),light);
	vec3 skyline = mix(vec3(.245,.309,.435),vec3(.541,.558,.564),light);
	vec3 base = mix(mix(mix(trees,spurs,middle),ridge,divide),skyline,far);
	vec3 haze = mix(vec3(.61,.729,.692),vec3(.834,.815,.73),far);
	float level = 23. + 6.8*middle+3.1*divide+4.3*far;
	float vapour = texture(clouds,p.xy*vec2(.007,.036)+vec2(.00073*GROVE_TIME,.21)).r;
	float cloudbank = (vapour-.5)*2.7+1.22*sin(.23*p.x-.11*y);
	float valley = 1.-smoothstep(level-2.4,level+6.3,p.y+3.*(fold-.5)+1.7*(wash-.36)-cloudbank);
	float mist = min(.82,valley*(.33+.31*vapour)+.034+.08*middle+.075*divide+.061*far);
	mist += .042*(1.-far)*smoothstep(.46,.65,vapour)*smoothstep(.22,.64,valley);
	if(COLOR.g < .65){
		// Keep each little tree within the tonal range of its own hill.
		base *= .83+.26*COLOR.r+.11*crowns;
	}
	float rim = far*smoothstep(40.,49.,p.y+1.3*fleck)*smoothstep(.05,.84,light);
	base = mix(base,vec3(.95,.74,.53),.43*rim);
	base *= .90+wash*.16+fleck*.12+(.16-.11*divide)*(crowns-.5);
	base *= mix(vec3(1.),vec3(.79,1.01,1.21),noon);
	base = mix(base,base*vec3(.66,.34,.42)+vec3(.264,.094,.041)*light*(.42+.58*middle),evening);
	haze = mix(haze,vec3(.93,.445,.214),evening);
	haze = mix(haze,vec3(.084,.173,.279),night);
	base = mix(base,base*vec3(.09,.22,.4)+vec3(.021,.055,.10)*light,night);
	ALBEDO = y>148. ? open_sky(p,noon,evening,night) : mix(base,haze,mist);
}
