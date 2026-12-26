// RG holds the outward normal in the drawing plane (+Y down), B a limited
// estimate of painted directional shade, A the exposure under the hood.
uniform sampler2D relief_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief_leaves : filter_linear, repeat_disable;
uniform vec4 relief_key = vec4(0.0);
uniform vec4 relief_ground = vec4(0.0);
uniform vec4 relief_wick = vec4(0.0);
uniform float relief_warmth = 0.0;
#include "res://valley/canopy.gdshaderinc"
uniform float grove_light = 0.;
varying vec2 relief_position;

vec3 sculpt(vec3 ink, vec2 uv, vec2 pixel_size) {
	if (relief_key.w <= 0.) { return ink; }
	if (paint_layer == 2) {
		// Soften the painted tip and its portrait tint only in relief mode.
		vec2 p = uv / pixel_size;
		float tip = soft_spot(p,vec2(145.,141.),vec2(6.5,6.));
		ink += tip*finish*vec3(.014,.053,.042);
		ink = mix(ink,vec3(.94,.87,.83),.42*tip);
	}
	vec4 data = texture(relief_map,uv);
	vec2 xy = data.rg*2.-1.;
	// Transform the height gradient through the *deformed* UV frame. In
	// particular, mirroring the actor must not mirror the direction of light.
	vec2 dx = dFdx(uv)/pixel_size;
	vec2 dy = dFdy(uv)/pixel_size;
	float mean_scale = max(.001,.5*(length(dx)+length(dy)));
	vec3 n = normalize(vec3(vec2(dot(xy,dx),dot(xy,dy))/mean_scale,
		sqrt(max(.02,1.-dot(xy,xy)))));
	vec3 key = relief_key.xyz;
	float relief_energy = relief_key.w;
	float warm = relief_warmth;
	float shade = 0.;
	if (grove_light > 0.) {
		vec3 sun=morning(vec3(relief_position*vec2(.01,-.01),0.),TIME);
		float caught=sun.y*(.24+.76*sun.x);
		shade=grove_light*(1.-caught)*.71;
		vec3 tint=mix(vec3(.87,.92,1.),vec3(1.25,1.14,1.02),caught);
		ink*=mix(vec3(1.),tint,grove_light*(1.-smoothstep(.47,.91,ink.g)));
		relief_energy*=1.+.52*caught*grove_light;
		if (relief_wick.w>0.) {
			vec2 delta=relief_wick.xy-relief_position;
			float pool=relief_wick.z*(1.-smoothstep(20.,340.,length(delta)));
			key=normalize(mix(key,normalize(vec3(delta,72.)),pool));
			ink+=pool*vec3(.24,.13,.035)*smoothstep(.04,.3,ink.r);
			warm+=pool*.42;
			shade*=1.-pool;
		}
	} else if (relief_wick.w > 0.) {
		vec2 delta = (relief_wick.xy-relief_position)/relief_wick.w;
		float lamp = relief_wick.z/(1.+dot(delta,delta)/27500.);
		key = mix(key, normalize(vec3(delta,40.)), smoothstep(.03,.64,lamp));
		relief_energy = .46 + .73*lamp;
		warm = smoothstep(.04,.69,lamp);
	} else if (relief_ground.w != 0.) {
		vec2 q = vec2(relief_position.x-relief_ground.x,82.) +
			relief_ground.zw*(relief_ground.y-relief_position.y);
		vec2 leaf = q/vec2(7000.,240.);
		if (leaf.x>0. && leaf.x<1. && leaf.y>0. && leaf.y<1.) {
			vec2 r = vec2(.00086,.008);
			shade = .5*texture(relief_leaves,leaf).a+
				.25*(texture(relief_leaves,leaf-r).a+texture(relief_leaves,leaf+r).a);
		}
	}
	// Only add the difference from a flat piece in this light. Retain the
	// painter's local occlusion, watercolor granulation, white paper and ink.
	float luma = dot(ink,vec3(.30,.59,.11));
	float body = smoothstep(.055,.25,luma)*(1.-.82*smoothstep(.76,.99,luma));
	float facing = dot(n,key);
	float turn = facing - key.z;
	float sunward = max(0.,turn);
	float away = max(0.,-turn);
	float openness = data.a;
	float amount = relief_energy*(1.-.83*shade);
	vec3 light = mix(vec3(.82,.91,1.),vec3(1.,.77,.46),warm);
	vec3 base = ink - (data.b-.5)*.125*body*amount;
	vec3 lit = base + amount*body*(
		sunward*openness*light*(vec3(.085)+base*.24)
		-away*base*vec3(.34,.30,.24)
		- (1.-openness)*base*.14);
	// Soft sky fill on turned planes, narrow grazing sheen for hair and metal.
	lit += body*relief_energy*vec3(.009,.019,.037)*(away+.42*shade);
	float edge = smoothstep(.36,.92,length(n.xy))*smoothstep(.07,.75,turn);
	float sheen = paint_layer==7 ? .125 : (paint_layer==3 ? .115 : .064);
	if (paint_layer==4) {
		sheen = .14;
		lit += .21*amount*body*light*pow(max(0.,dot(n,normalize(key+vec3(0.,0.,1.15)))),23.);
	}
	lit += light*amount*edge*sheen*openness*body;
	if(grove_light>0. && day_loss>.25){
		float blue=smoothstep(.50,.75,day_loss);
		vec3 sky=mix(vec3(.85,.78,.76),vec3(.58,.69,.82),blue);
		float west=(1.-blue)*max(0.,dot(n,vec3(relief_key.xy,.15)));
		vec3 late=ink*(sky+vec3(.96,.39,.064)*west*(1.-shade));
		late+=vec3(.16,.075,.019)*west*openness;
		late+=blue*vec3(.27,.304,.34)*smoothstep(.18,.83,dot(n.xy,relief_key.xy))*openness*body;
		if(relief_wick.w>0.){
			vec2 delta=relief_wick.xy-relief_position;
			float lamp=relief_wick.z/(1.+dot(delta,delta)/43000.);
			float incidence=max(0.,dot(n,normalize(vec3(delta,62.))));
			late+=vec3(1.,.51,.15)*lamp*(.12+.95*incidence)*(.12+.8*ink)*openness;
		}
		lit=mix(lit,late,smoothstep(.25,.50,day_loss)*grove_light);
	}
	return clamp(lit,vec3(0.),vec3(1.));
}
