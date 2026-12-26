shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture,filter_linear;
#include "canopy.gdshaderinc"
uniform float sun_amount=0.;
uniform vec4 sun_view;

uniform vec4 mend_origin=vec4(0.);
uniform vec2 mend_energy=vec2(0.);
uniform vec4 mend_wave=vec4(0.); // shadow, wave age, face offset from palms
uniform vec2 death_center=vec2(.5,.5);
uniform float death_freeze=0.;
uniform float death_wave=0.;
uniform float death_chroma=0.;
uniform float death_drain=0.;

// Grade the painted rooms and the live grove together, before HUD composition.
vec3 daylight(vec3 c,vec2 uv){
	float l=dot(c,vec3(.25,.62,.13));
	float lit=smoothstep(.13,.78,l);
	float red=smoothstep(.07,.32,c.r-max(c.g,c.b));
	float west=smoothstep(.03,.88,uv.x-.18*uv.y);
	vec3 noon=c*vec3(1.08,1.055,.99)+vec3(.077,.056,.023)*lit;
	vec3 dusk=mix(c,vec3(l),.19)*vec3(1.19,.77,.55);
	dusk+=vec3(.25,.103,.022)*lit*(.46+west)+vec3(.014,.002,.034)*(1.-lit);
	vec3 blue=mix(c,vec3(l),.47)*vec3(.46,.57,.93)+vec3(.028,.025,.083);
	blue+=vec3(.30,.104,.054)*lit*lit*west;
	blue+=red*vec3(.21,.008,.014);
	vec3 tint=mix(c,noon,smoothstep(0.,.25,day_loss));
	tint=mix(tint,dusk,smoothstep(.25,.5,day_loss));
	tint=mix(tint,blue,smoothstep(.5,.75,day_loss));

	return tint*(1.-.91*smoothstep(.75,1.,day_loss));
}

void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 rgb=texture(scene,uv).rgb;
	// Pure optical glass refraction & chromatic dispersion shockwave (no fuzzy white halo ring!)
	if(death_chroma>0.001){
		vec2 d=(uv-death_center)*vec2(1.7778,1.);
		float dist=length(d);
		vec2 dir=d/max(dist,.0001);
		float radius=death_wave*1.25;
		float ring=exp(-pow((dist-radius)/.072,2.))*smoothstep(.0,.06,death_wave)*(1.-smoothstep(.76,1.,death_wave));
		// Subtle lingering glass-prism edge aura persisting gently past 2.25s
		float edge_aura=smoothstep(.22,.88,dist);
		float refr=(ring*.0145+edge_aura*.0014)*death_chroma;
		float ca=(ring*.0155+edge_aura*.0042)*death_chroma;
		vec2 base_uv=clamp(uv-dir*refr,vec2(.001),vec2(.999));
		vec2 uv_r=clamp(base_uv+dir*ca,vec2(.001),vec2(.999));
		vec2 uv_b=clamp(base_uv-dir*ca,vec2(.001),vec2(.999));
		rgb=vec3(texture(scene,uv_r).r,texture(scene,base_uv).g,texture(scene,uv_b).b);
		// Whisper-thin optical glass glint only at the sharpest crest, modulated by dark ink contrast
		float crest=exp(-pow((dist-radius)/.016,2.))*smoothstep(.0,.05,death_wave)*(1.-smoothstep(.58,1.,death_wave));
		rgb+=rgb*vec3(.32,.28,.24)*crest*death_chroma;
	}
	float high_sun=1.-smoothstep(.25,.50,day_loss);
	float noon=smoothstep(0.,.25,day_loss)*high_sun;

	if(sun_amount>0.){
		vec2 pixel=sun_view.xy+(uv-.5)*sun_view.zw;
		vec3 p=vec3(pixel*vec2(.01,-.01),0.);


		vec3 sun=morning(p,TIME);
		float oak=(1.-smoothstep(30.,39.,p.x))*smoothstep(-3.8,-.4,p.y);
		float bridge=smoothstep(35.,39.,p.x)*(1.-smoothstep(61.,64.,p.x))*(1.-smoothstep(2.6,4.,p.y));
		float patch=sun.y*(.34+.78*sun.x);
		vec3 dye=mix(vec3(.81,.87,.95),vec3(1.36,1.22,1.04),patch);
		dye=mix(dye,mix(vec3(.80,.92,1.05),vec3(1.35,1.29,1.12),patch),noon);
		vec3 result=rgb*mix(vec3(1.),dye,max(oak,bridge)*(1.-smoothstep(.33,.73,rgb.g)));
		result+=mix(vec3(1.,.87,.60),vec3(.71,.81,.89),noon)*sun.z*(.016+.094*smoothstep(.05,.43,rgb.g))*(1.-smoothstep(.55,.92,rgb.g));
		// Water glints only reach the lower arch stones.
		if(bridge>0. && p.y<1.15){
			float caustic=texture(canopy,p.xy*vec2(.048,.32)+vec2(.017,-.048)*GROVE_TIME).r;
			result+=vec3(.028,.054,.052)*bridge*sun.x*(1.-smoothstep(-.6,1.15,p.y))*smoothstep(.38,.73,caustic);


		}
		rgb=mix(rgb,result,sun_amount*high_sun);
		float evening=(1.-high_sun)*(1.-smoothstep(.50,.75,day_loss));
		float scatter=smoothstep(.035,.32,rgb.g)*(1.-smoothstep(.5,.86,rgb.r));
		rgb+=sun_amount*evening*vec3(1.,.54,.22)*sun.z*scatter*(.12+.17*oak);
		float moon=sun_amount*smoothstep(.50,.75,day_loss);
		rgb+=moon*vec3(.83,.92,1.)*sun.z*(scatter*.14+oak*sun.y*.12*smoothstep(.014,.115,rgb.g));
	}
	if(day_loss>0.){
		// Only the painted prototype rooms need a full-frame fallback.
		float fallback=1.-sun_amount;
		rgb=mix(rgb,daylight(rgb,uv),fallback);
	}
	if(mend_energy.x>0. || mend_energy.y>0. || mend_wave.x>0. || (mend_wave.y>0. && mend_wave.y<1.)){
		// Camera and viewport independent distance from her hands in world units.
		vec2 r=(uv-mend_origin.xy)*mend_origin.zw;
		float d=length(r);
		float draw=mend_energy.x, peal=mend_energy.y;
		// The last motes disappear into her palms before the shadow lifts.
		rgb*=1.-vec3(.35,.295,.235)*mend_wave.x*smoothstep(72.,456.,d);
		vec3 tint=vec3(1.,.75,.43);
		float cover=exp(-d*d/5100.)*draw+exp(-d*d/23400.)*peal;
		// Keep the folds, eyelids and skin tone visible in the brightest frame.
		float core=exp(-d*d/55.)*.94+exp(-d*d/530.)*.33;
		float release=exp(-d*d/1100.)*.53+exp(-d*d/12600.)*.18;
		vec3 exposure=tint*((rgb+.06)*cover*.57+core*draw+release*peal);
		// A thin ivory lip leads a translucent gold wash. Its lower edge
		// stays soft where the wave crosses the deck or a landing platform.
		float u=mend_wave.y;
		if(u>0. && u<1.){
			float radius=24.+342.*(1.-(1.-u)*(1.-u)*(1.-u));
			float edge=d-radius;
			float rim=exp(-edge*edge/(12.+68.*u));
			float skirt=exp(-edge*edge/(250.+1610.*u))*(1.-smoothstep(-4.,22.,edge));
			float light=smoothstep(0.,.086,u)*(1.-smoothstep(.115,.98,u));
			float angle=.71-.25*r.y/max(d,1.)-.13*r.x/max(d,1.);
			exposure+=light*angle*(vec3(1.,.93,.71)*rim*.55+tint*skirt*.34);
		}
		float guard=smoothstep(13.,48.,length(r-mend_wave.zw));
		rgb+=exposure*max(vec3(0.),1.-rgb*.91)*mix(.36,1.,guard);
	}
	// Selective-red watercolor night drain & freeze-frame ink contrast snap
	if(death_drain>0.001 || death_freeze>0.001){
		float lum=dot(rgb,vec3(.25,.62,.13));
		float red_keep=smoothstep(.06,.24,rgb.r-max(rgb.g,rgb.b));
		if(death_drain>0.001){
			vec3 cold=vec3(lum)*vec3(.76,.84,1.06);
			rgb=mix(rgb,cold,death_drain*.66*(1.-red_keep*.88));
			rgb+=vec3(.075,-.012,.008)*red_keep*death_drain;
		}
		if(death_freeze>0.001){
			vec2 fd=(uv-death_center)*vec2(1.7778,1.);
			float fdist=length(fd);
			// Velvet ink edge compression + crisp pale moonlight paper flash around fracture
			float focus=exp(-fdist*fdist*3.6);
			vec3 snap=mix(rgb*vec3(.78,.80,.92),rgb*1.16+vec3(.09,.085,.10),focus);
			snap=mix(snap,rgb*vec3(1.12,.92,.94),red_keep*.72);
			rgb=mix(rgb,snap,death_freeze);
		}
	}
	float h=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))));
	float v=smoothstep(.26,.74,length((uv-.5)*vec2(1.04,1.)));
	rgb*=1.-.44*v;
	rgb+=.042*(h-.5)*(.34+smoothstep(0.,.32,rgb.g));
	COLOR=vec4(rgb,1.);
}
