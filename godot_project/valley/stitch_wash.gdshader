shader_type canvas_item;
#include "res://shaders/animal_frames.gdshaderinc"
uniform vec2 next_tile;

// Work in the sprite's paper space so camera movement cannot slide the grain.
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform float wash : hint_range(0.0, 1.0) = 0.76;
uniform float ink_width : hint_range(0.0, 4.0) = 2.35;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.94;
varying vec4 tint;
uniform float impact_edge = 0.0;
uniform bool fatal = false;
uniform float disperse = 0.0;
uniform vec3 wick;
uniform vec3 seam;
uniform vec2 rush_px;
#include "canopy.gdshaderinc"
#include "attack_eye.gdshaderinc"
uniform sampler2D surface_map : filter_linear, repeat_disable;
uniform vec2 tile;
uniform vec3 sun_key;
varying vec2 world;

void vertex(){
	tint = COLOR;
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}

void fragment(){
	vec2 travel=model_travel(UV);
	vec2 at=UV-motion_phase*travel;
	vec4 base = animal_sample(texture(TEXTURE,at),at,travel);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float speed=smoothstep(2.,29.,length(rush_px))*seam.z;
	// A brief exposure of the moving fur, confined to the receding contour.
	// Vary its length along the grain to retain the tufts of fur.
	float swept=0.;
	if(speed>.001 && base.a<.995){
		vec2 dir=normalize(rush_px);
		vec2 comb=vec2(dot(dir,UV/px),dot(vec2(-dir.y,dir.x),UV/px));
		float grain=texture(paper,comb*vec2(.00066,.0056)).r;
		vec2 lag=px*rush_px*(.52+1.10*grain);
		for(int k=1;k<=8;k++){
			float u=float(k)/8.;
			swept+=texture(TEXTURE,at+lag*u).a*(1.-.83*u);
		}
		swept*=speed*.15*(.46+.93*grain);
		// A small wash rolls past the actual toes during contact. Sample
		// the animated silhouette so the light opens and closes with the paws.
		float paw_light=speed*smoothstep(193.,249.,at.y/px.y);
		if(paw_light>.005){
			float halo=0.;
			for(int i=0;i<8;i++){
				float a=.785398*float(i);
				vec2 d=vec2(cos(a),sin(a))*px;
				halo+=texture(TEXTURE,at+d*3.).a+.51*texture(TEXTURE,at+d*7.).a;
			}
			swept+=halo*.063*paw_light;
		}
		swept=min(swept,.90);
		swept*=smoothstep(0.,.04,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
	}
	if(base.a<.003 && swept<.004){discard;}
	float tooth = texture(paper, UV * vec2(0.72, 0.57)).r - 0.5;
	float pool = texture(paper, UV * vec2(0.16, 0.13) + 0.32).r - 0.5;
	// Sample inside the silhouette. Whiskers keep their original coverage.
	vec2 d = px * ink_width * clamp(1.0 + pool * 0.54 + tooth * 0.15, .77, 1.24);
	vec2 dx1=vec2(d.x,0.),dy1=vec2(0.,d.y);
	vec4 e = animal_sample(texture(TEXTURE,at+dx1),at+dx1,travel);
	vec4 w = animal_sample(texture(TEXTURE,at-dx1),at-dx1,travel);
	vec4 s = animal_sample(texture(TEXTURE,at+dy1),at+dy1,travel);
	vec4 n = animal_sample(texture(TEXTURE,at-dy1),at-dy1,travel);
	vec4 around = (e+w+s+n)*0.25;
	vec2 diag = d * 0.7071;
	vec2 alt=vec2(diag.x,-diag.y);
	vec4 diagonal=vec4(animal_sample(texture(TEXTURE,at+diag),at+diag,travel).a,
		animal_sample(texture(TEXTURE,at-diag),at-diag,travel).a,
		animal_sample(texture(TEXTURE,at+alt),at+alt,travel).a,
		animal_sample(texture(TEXTURE,at-alt),at-alt,travel).a);
	float cover = min(min(min(e.a,w.a),min(s.a,n.a)),min(min(diagonal.x,diagonal.y),min(diagonal.z,diagonal.w)));
	vec3 luma = vec3(0.299, 0.587, 0.114);
	float y = dot(base.rgb, luma);
	// Preserve dark pupils, whiskers, stitches and red warning glints.
	float detail = max(smoothstep(0.16, 0.34, base.r - base.g),
		1.0 - smoothstep(0.08, 0.24, y));
	vec3 pigment = mix(base.rgb, around.rgb, 0.39 * around.a);
	float wet = dot(pigment, luma) + pool * 0.13;
	float level = wet * 6.0;
	float band = (floor(level) + smoothstep(0.25, 0.75, fract(level))) / 6.0;
	pigment += band - dot(pigment, luma);
	pigment = mix(pigment, vec3(1.0, 0.95, 0.83), 0.14 * smoothstep(0.54, 0.9, y));
	pigment += vec3(0.025, 0.022, 0.052) * (1.0 - y);
	float rim = max(base.a - around.a, 0.0);
	pigment += tooth * 0.16 - rim * 0.12;
	vec3 fur = mix(base.rgb, pigment, wash * (1.0 - detail));
	// Taper the line along the crown and back. Pool plum ink under the jaw
	// and legs. Interior folds get ink on the darker side only.
	float upper = smoothstep(0.05,0.85,s.a-n.a);
	float outline = smoothstep(0.12,0.79,base.a-cover)*smoothstep(.32,.88,around.a+0.28);
	float peak = max(max(dot(e.rgb,luma),dot(w.rgb,luma)),max(dot(n.rgb,luma),dot(s.rgb,luma)));
	float fold = smoothstep(.13,.34,peak-y)*smoothstep(.04,.16,dot(around.rgb,luma)-y);
	float stroke = max(outline*(1.0-.32*upper),fold*.68*cover);
	vec3 ink = mix(vec3(.16,.078,.105),vec3(.36,.177,.109),upper*.62+y*.29);
	fur = mix(fur,min(ink,fur*.68),stroke*ink_strength);
	COLOR = vec4(fur, base.a) * tint;
	if(sun_key.y<0.){
		vec4 field=texture(surface_map,(tile+clamp(UV-travel*motion_phase,vec2(.003),vec2(.997)))/13.);
		if(motion_phase>0.){
			vec2 next_uv=UV+travel*(1.-motion_phase);
			field=mix(field,texture(surface_map,(next_tile+clamp(next_uv,vec2(.003),vec2(.997)))/13.),motion_phase);
		}
		vec2 plane=field.rg*2.-1.;
		vec2 dx=dFdx(UV)/px, dy=dFdy(UV)/px;
		vec2 xy=vec2(dot(dx,plane),dot(dy,plane))/max(.001,.5*(length(dx)+length(dy)));
		vec3 normal=normalize(vec3(xy,sqrt(max(.012,1.-dot(plane,plane)))));
		float depth=(field.b-.5)*126.;
		float ear=smoothstep(.435,.575,field.a);
		float occlusion=clamp((field.a-.1-ear*.5)/.32,0.,1.);
		vec3 leaves=morning(vec3(world*vec2(.01,-.01),depth*.01),TIME);
		float exposed=leaves.y*(.24+.76*leaves.x);
		float dusk=smoothstep(.25,.5,day_loss), night=smoothstep(.5,.75,day_loss);
		vec3 sky=mix(vec3(.95,.98,1.03),vec3(.90,.73,.67),dusk);
		sky=mix(sky,vec3(.59,.69,.84),night);
		vec3 gold=mix(vec3(1.,.87,.59),vec3(1.,.49,.16),dusk);
		float lit=dot(normal,sun_key);
		float pen=(1.-stroke*.84)*(1.-detail*.83);
		float direct=(.38+.62*exposed)*(1.-night);
		float edge_light=smoothstep(.48,.95,length(xy))*smoothstep(-.1,.75,lit);
		vec3 turn=gold*(.31*smoothstep(-.18,.65,lit)+.29*edge_light)
			-vec3(.16,.15,.12)*smoothstep(.06,.64,sun_key.z-lit);
		vec3 delta=vec3(wick.xy-world,35.-depth);
		float lamp=wick.z/(1.+dot(delta,delta)/39500.)*(1.-smoothstep(300.,570.,length(delta)));
		float facing=max(0.,dot(normal,normalize(delta)));
		vec3 painted=fur*(sky+pen*(direct*turn+lamp*vec3(1.,.52,.18)*(.4+1.28*facing)));
		painted+=night*pen*vec3(.23,.26,.29)*smoothstep(.13,.78,lit)*(.37+.63*exposed);
		painted*=1.-.23*occlusion;
		painted+=pen*ear*vec3(.21,.062,.024)*direct*max(0.,-sun_key.z)*(.4+.6*abs(lit));
		COLOR.rgb=painted*tint.rgb;
	}
	if(seam.z>0.){
		vec2 p=at/px-seam.xy;
		float r2=dot(p,p);
		float thread=smoothstep(.46,.74,1.-max(base.g,base.b)/max(base.r,.01))*smoothstep(.13,.32,base.r);
		float spill=.39*exp(-r2/178.)+.13*exp(-r2/838.);
		vec3 glow=vec3(.94,.083,.026)*spill*(1.+.74*tooth+.46*pool);
		glow+=vec3(1.,.39,.14)*thread*(1.-smoothstep(132.,280.,r2));
		COLOR.rgb+=glow*seam.z;
		// Warm, broken highlights catch the tips of the striking paws.
		float paw=smoothstep(195.,252.,at.y/px.y);
		float fur_edge=max(outline*.7,1.-around.a);
		COLOR.rgb+=vec3(.93,.135,.055)*speed*(.055+.58*paw)*(.22+fur_edge)*(.88+tooth);
	}
	COLOR.rgb=warn_eye(COLOR.rgb,at/px,base.rgb,.32*pool+.15*tooth,smoothstep(.5,.75,day_loss),true);
	if (abs(impact_edge) > 0.001) {
		vec2 edge_uv=at-vec2(sign(impact_edge)*px.x*6.,0.);
		float outside = animal_sample(texture(TEXTURE,edge_uv),edge_uv,travel).a;
		float glint = max(base.a - outside, 0.0) * (0.87 + tooth*0.32);
		// Reflected light rolls off across the coat, leaving the eye,
		// stitches and ink readable within the silver silhouette.
		float near_side=1.-smoothstep(-.21,.24,(at.x-.5)*sign(impact_edge));
		float strength=abs(impact_edge);
		float relief=.73+.25*y+.19*tooth+.11*pool;
		float light=strength*(fatal?.98:.79)*(.67+.33*near_side)*relief;
		light*=1.-.62*detail;
		COLOR.rgb=mix(COLOR.rgb,vec3(.975,.975,1.),light);
		COLOR.rgb+=vec3(.27,.26,.24)*glint*strength;
	}
	if(disperse>0.){
		float density=.43+pool*.83+tooth*.39-rim*.45+(.46-at.x)*.18;
		float ink_edge=smoothstep(density-.17,density+.08,disperse);
		COLOR.rgb=mix(COLOR.rgb,vec3(.161,.083,.12)+tooth*.18,ink_edge*.87);
		COLOR.a*=1.-smoothstep(density,density+.17,disperse);
	}
	if(swept>0.){
		float behind=swept*(1.-COLOR.a);
		vec3 trace=mix(vec3(.31,.063,.083),vec3(.98,.26,.108),smoothstep(.08,.86,swept));
		COLOR=vec4((COLOR.rgb*COLOR.a+trace*behind)/(COLOR.a+behind),COLOR.a+behind);
	}
}
