shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "canopy.gdshaderinc"
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D surface_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cut_mask : filter_nearest, repeat_disable;
uniform bool has_cut_mask = false;
uniform sampler2D scars_atlas : filter_linear_mipmap, repeat_disable;
uniform bool has_scars = false;
uniform bool scar_is_local = false;
uniform int scar_count = 0;
uniform vec4 scar_pos[12];
uniform vec4 scar_rot[12];
uniform vec4 scar_info[12];
uniform vec3 hero_pos = vec3(-999.0, 0.0, 0.0);
uniform vec2 hero_vel = vec2(0.0);
uniform vec4 gust0 = vec4(-999.0, 0.0, 0.0, 9.0);
uniform vec4 gust1 = vec4(-999.0, 0.0, 0.0, 9.0);
uniform vec4 gust2 = vec4(-999.0, 0.0, 0.0, 9.0);
uniform vec4 gust3 = vec4(-999.0, 0.0, 0.0, 9.0);
uniform bool leaves;
uniform bool vine;
uniform bool wood;
uniform bool stone;
#include "root_spring.gdshaderinc"
uniform bool spring;
uniform bool cliff;
uniform bool moss;
uniform bool water;
uniform bool flower;
uniform bool track;
uniform bool hollow;
uniform bool bank;
uniform bool attached;
uniform float bend;
varying vec3 wp;
varying vec3 lp;
varying vec3 wn;
varying float depth;
varying float v_cut;
varying float old_oak;

vec2 eval_gust(vec4 g, vec3 p) {
	if (g.w < 0.0 || g.w > 1.35 || abs(g.z) < 0.01) return vec2(0.0);
	float z_att = 1.0 - smoothstep(0.65, 5.2, abs(p.z));
	if (z_att <= 0.001) return vec2(0.0);
	vec2 dp = p.xy - g.xy;
	float dist = length(dp);
	float reach = 3.8 + abs(g.z) * 1.1;
	float prox = (1.0 - smoothstep(0.35, reach, dist)) * z_att;
	if (prox <= 0.001) return vec2(0.0);
	float local_t = g.w - dist * 0.038;
	if (local_t <= 0.0) return vec2(0.0);
	float env = smoothstep(0.0, 0.055, local_t) * exp(-local_t * 3.3);
	float osc = 0.66 + 0.44 * cos(local_t * 14.5 - dist * 1.8);
	// Signed g.z > 0/ < 0 pushes in slash direction; radial slam encoded via |g.z| >= 2.0
	float radial = step(2.0, abs(g.z));
	float mag = (radial > 0.5 ? (abs(g.z) - 2.0) : abs(g.z)) * 0.36;
	float dir_x = radial > 0.5 ? (abs(dp.x) < 0.08 ? 1.0 : sign(dp.x)) : sign(g.z);
	float push = dir_x * mag * env * osc * prox;
	float press = -abs(mag * env * (0.72 + 0.28 * abs(osc)) * prox) * 0.62;
	return vec2(push, press);
}

void vertex(){
	lp=VERTEX;
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
	depth=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
	v_cut=0.;
	old_oak=wood && abs(COLOR.a-.18)<.025 ? 1. : 0.;
	if(attached){
		float load=smoothstep(28.4,31.1,wp.x);
		VERTEX.y-=bend*load;
	}
	if(leaves || flower){
		if(has_cut_mask && UV2.x>.0005){
			float cut_val=textureLod(cut_mask,vec2(UV2.x,.5),0.).r;
			float stem_h=1.-UV2.y;
			if(cut_val>.5 && stem_h>.28){
				v_cut=1.;
			}
		}
		float gust=sin(wp.x*.84+wp.z*.37-GROVE_TIME*1.49)+.31*sin(wp.y*2.8-GROVE_TIME*4.);
		float amp=flower?.055:(attached?.018:.045);
		vec2 sway=vec2(gust*amp,gust*(flower?.012:.016));
		if(!attached){
			// Stepping / running parting near the hero's boots & skirt (follows active 3D mountain depth!)
			float foot_z=1.-smoothstep(.45,1.85,abs(wp.z-hero_pos.z));
			if(foot_z>.001){
				vec2 d_foot=wp.xy-(hero_pos.xy+vec2(0.,.32));
				float d2=length(d_foot*vec2(1.,1.35));
				float touch=(1.-smoothstep(.18,1.18,d2))*foot_z;
				if(touch>.001){
					float spd=clamp(abs(hero_vel.x)/4.2,0.,1.);
					float push_dir=mix(clamp(d_foot.x*2.2,-1.,1.),sign(hero_vel.x),spd*.65);
					float strength=(flower?.26:.20)*(0.55+0.45*spd);
					sway.x+=push_dir*strength*touch;
					sway.y-=strength*touch*.48;
				}
			}
			// Sword / dash / slam airwave shockwaves flattening & rebounding foliage
			vec2 wave=eval_gust(gust0,wp)+eval_gust(gust1,wp)+eval_gust(gust2,wp)+eval_gust(gust3,wp);
			sway+=wave*(flower?1.18:.92);
		}
		sway.x=clamp(sway.x,-.48,.48);
		sway.y=clamp(sway.y,-.34,.14);
		VERTEX.x+=sway.x*COLOR.a;
		VERTEX.y+=sway.y*COLOR.a;
	}
}
void fragment(){
	if(v_cut>.5)discard;
	vec2 uv=wp.xz*.16+wp.y*vec2(.031,.19);
	vec3 detail=texture(grain,uv).rgb;
	vec3 albedo=COLOR.rgb;
	if(leaves){
		vec4 leaf=texture(surface_tex,UV);
		// While climbing through the oak, shed only the near leaves between
		// the lens and the bough. Oversized cards must not fill the view.
		float clearing = smoothstep(11.,17.,wp.y)*smoothstep(178.,188.,wp.x);
		// The last outer sprays slide past the left side of the lens on the
		// ascent. Keep them on their twigs until the branch leaves the frame.
		if(wp.x>196. && wp.x<215. && wp.z> -10. && wp.y>18.){
			clearing*=1.-smoothstep(3.1,4.6,CAMERA_POSITION_WORLD.x-wp.x);
		}
		float near_card = 1.-smoothstep(13.5,20.5,depth);
		if(leaf.a < .42+.64*clearing*near_card)discard;
		albedo*=leaf.rgb*vec3(1.46,1.28,1.55);
	}else if(wood){
		// Retain fissures and lenticels but keep the grove on one bark palette.
		float grain_value=dot(texture(surface_tex,UV).rgb,vec3(.29,.58,.13));
		float value=clamp(.09+1.14*grain_value,.11,.49);
		albedo=mix(albedo,vec3(.57,.37,.245),.58)*value;
		if(old_oak>.5){
			vec2 plane=wp.xy+wp.z*vec2(.53,-.29);
			float lobe=texture(canopy,plane*vec2(.37,.52)).g;
			float flakes=texture(grain,plane*vec2(.87,1.26)).g;
			float ridge=smoothstep(.46,.94,wn.y);
			float lichens=smoothstep(.65,.89,.46*lobe+.53*flakes+.54*ridge);
			vec3 lichen=mix(vec3(.065,.095,.043),vec3(.39,.42,.104),smoothstep(.1,.61,flakes+.18*lobe));
			albedo=mix(albedo*(.99+.56*grain_value),lichen,lichens*.89);
		}
		float damp=(1.-smoothstep(-1.5,1.4,wp.y))*smoothstep(.23,.48,detail.g);
		albedo=mix(albedo,vec3(.067,.09,.042),.58*damp);
	}else if(spring){
		albedo=spring_paint(wp,UV,COLOR,GROVE_TIME);
	}else if(moss){
		vec2 patch=wp.xy+wp.z*vec2(.48,-.76);
		float velvet=texture(grain,patch*vec2(.78,.97)).g;
		float lobe=texture(canopy,patch*vec2(.22,.34)).r;
		float organic=smoothstep(.012,.047,albedo.g-albedo.r);
		float edge=smoothstep(.28,.61,.57*lobe+.63*velvet+.08*wn.y);
		vec3 pelt=mix(vec3(.034,.054,.019),albedo*vec3(.87,.91,.79),edge);
		albedo=mix(albedo*.78,pelt*(.63+velvet*1.3),organic);
	}else if(water){
		vec2 p=wp.xz*vec2(.12,.7);
		float ripple=texture(grain,p+vec2(.0,GROVE_TIME*.08)).g;
		float wave=texture(grain,p*vec2(.54,2.3)-vec2(GROVE_TIME*.013,GROVE_TIME*.08)).r;
		float sheen=smoothstep(.28,.62,wave*.46+ripple*.75);
		albedo=mix(vec3(.038,.083,.09),vec3(.36,.46,.35),sheen);
	}else if(cliff){
		vec3 n=normalize(wn);
		vec2 face=wp.xy+vec2(-.24,.31)*wp.z;
		vec2 strata=vec2(face.x,face.y-.24*face.x);
		float strata_noise=texture(canopy,face*.12).r;
		float beds=texture(grain,strata*vec2(.18,.21)+.031*strata_noise).g;
		float patina=texture(grain,face*.43).g;
		float veins=texture(grain,strata*vec2(.26,2.1)+patina*.13).g;
		float fringe=smoothstep(.62,1.21,n.y+patina*.77+beds*.39+.24*(strata_noise-.5));
		vec3 rock=albedo*vec3(.72,.78,.8)*(.37+.74*beds+.36*veins);
		float fissure=abs(fract((strata.y+.24*strata_noise)*.89+.12*beds)-.5);
		rock*=mix(.64,1.,smoothstep(.0,.046,fissure));
		rock+=vec3(.06,.046,.02)*smoothstep(.48,.73,beds+patina*.53);
		vec3 lichen=mix(vec3(.047,.086,.049),vec3(.29,.345,.109),smoothstep(.1,.71,beds+patina*.37));
		albedo=mix(rock,lichen,fringe);
		if(wp.x<240.){
			// The tilted grey beds continue across the face behind the ivy.
			// Only the pockets along the upper lip collect deep enough soil.
			vec2 cut=vec2(wp.x-.28*wp.z,wp.y-.35*wp.x-.04*wp.z);
			float wash=texture(canopy,cut*vec2(.075,.16)).r;
			float sand=texture(grain,cut*vec2(.21,.46)+.08*wash).g;
			float glow=smoothstep(.28,.79,.63*sand+.44*wash+.23*veins);
			float lip=smoothstep(.36,.89,COLOR.a+.37*(wash-.5)+.52*(sand-.4));
			vec3 slate=mix(vec3(.069,.086,.091),vec3(.274,.233,.184),glow);
			float pane=clamp(.67+.56*n.y-.33*n.x,.52,1.12);
			slate*=pane*(.63+.75*patina+.3*veins)*(.69+.92*COLOR.r);
			albedo=mix(slate,lichen,lip*.85);
		}
	}else if(stone){
		vec3 n=normalize(wn);
		// Oblique projection keeps mineral flecks on both the face and crown.
		vec2 p=wp.xy+wp.z*vec2(.53,-.79);
		float fissure=texture(grain,p*vec2(.19,.61)).r;
		float fleck=texture(grain,p*1.36).g;
		float patina=texture(grain,p*.44).g;
		float stone_moss=smoothstep(.57,.79,n.y+patina*1.32+fleck*.64-.56);
		float wet=1.-smoothstep(-2.74,-2.48,wp.y+fissure*.085);
		vec3 mineral=albedo*vec3(1.,.97,.93)*(.31+1.34*fissure+.84*fleck);
		// Intersecting seams break up broad faces. Keep a thin light-catching lip.
		float joint=abs(fract(p.x*.71+p.y*.27+.118*patina+.035*fissure)-.5);
		float bed=abs(fract(p.y*1.41-p.x*.26+.15*fissure+.031*fleck)-.5);
		float crack=min(joint,bed);
		mineral*=mix(.44,1.,smoothstep(.0,.022,crack+.05*max(0.,patina-.33)));
		mineral+=vec3(.065,.054,.04)*(1.-smoothstep(.0,.012,abs(crack-.026)));
		mineral+=vec3(.26,.26,.20)*smoothstep(.37,.57,fleck);
		mineral=mix(mineral,vec3(.43,.47,.32),.68*smoothstep(.42,.57,patina+.16*fleck));
		vec3 cushion=mix(vec3(.06,.096,.037),vec3(.42,.46,.115),smoothstep(.16,.64,patina+fleck*.35));
		albedo=mix(mineral,cushion,stone_moss*(1.-wet))*(.48+.62*COLOR.a)*(1.-wet*.53);
	}else if(flower){
		// Preserve cool blue-grey underside pigment on petals & deep emerald on stems/leaves.
		albedo*=mix(.86,1.08,detail.g);
	}else if(track){
		// Damp disturbed mud & wolf paw depressions.
		albedo*=clamp(.55+detail.r*.85,.50,1.15);
	}else if(hollow){
		// Deep shadowed hollow tree interior recess.
		albedo=vec3(.018,.020,.024)*(.7+detail.r*.6);
	}else{
		albedo*=clamp(.48+detail.g*1.38,.58,1.34);
		albedo*=vec3(.82,.84,.72);
		if(wp.x>190. && wp.z< -5. && wp.y>7.){
			// Project pigment across the exposed face so the brush marks
			// follow the strata rather than stretching up the steep ramp.
			vec2 slope_uv=vec2(wp.x-.31*wp.z,wp.y-.27*wp.x-.18*wp.z);
			float field=texture(canopy,slope_uv*vec2(.084,.15)).r;
			float grit=texture(grain,slope_uv*vec2(.42,.74)+field*.21).g;
			float mossy=smoothstep(.43,.98,field*.55+grit*.48+.38*wn.y);
			vec3 earth=mix(vec3(.087,.11,.098),vec3(.19,.234,.085),mossy);
			float spur=smoothstep(189.,199.,wp.x)*(1.-smoothstep(229.,242.,wp.x));
			float crag=(1.-smoothstep(.3,.83,wn.y))*smoothstep(15.,20.,wp.y)*smoothstep(17.,21.,-wp.z);
			crag=max(crag,spur*smoothstep(6.,9.,-wp.z)*smoothstep(7.,11.,wp.y)*(1.-smoothstep(29.,32.,-wp.z)));
			earth=mix(earth,vec3(.081,.092,.096)+vec3(.062,.057,.037)*field,spur*.93);
			albedo=mix(albedo,earth*(.44+1.43*grit+.22*field),.77*crag);
		}
	}
	if(has_scars && scar_count>0 && !leaves && !flower && !water){
		vec3 ref_p=scar_is_local?lp:wp;
		vec3 n_surf=normalize(wn);
		for(int i=0;i<12;i++){
			if(i>=scar_count)break;
			vec4 sp=scar_pos[i];
			vec4 sr=scar_rot[i];
			vec4 si=scar_info[i];
			bool ground_proj=(!scar_is_local && sp.w<0.0);
			if(!scar_is_local){
				float z_band=abs(sp.w);
				if(abs(ref_p.z-sp.z)>z_band)continue;
				if(ground_proj && n_surf.y<0.28)continue;
			}
			vec2 dp=ground_proj?vec2(ref_p.x-sp.x,ref_p.z-sp.z):vec2(ref_p.x-sp.x,ref_p.y-sp.y);
			float su=(dp.x*sr.x+dp.y*sr.y)/max(sr.z,0.01);
			float sv=(-dp.x*sr.y+dp.y*sr.x)/max(sr.w,0.01);
			if(abs(su)<1.0 && abs(sv)<1.0){
				vec2 tile_uv=vec2((si.x+su*0.5+0.5)*0.25,(si.y+0.5-sv*0.5)*0.5);
				vec4 sc=texture(scars_atlas,tile_uv);
				float inten=si.w;
				if(sc.a*inten>0.03){
					float gr=clamp(sc.r*inten*1.12,0.0,1.0);
					float bv=clamp(sc.g*inten*1.18,0.0,1.0);
					float br=clamp(sc.b*inten,0.0,1.0);
					if(si.z<0.5){
						// Stone scar: dark carved fissure + bright crushed chalk-quartz edge
						albedo*=1.0-0.48*br;
						albedo=mix(albedo,vec3(0.95,0.94,0.89),bv*0.88);
						albedo=mix(albedo,vec3(0.04,0.045,0.055),gr*0.95);
					}else if(si.z<1.5){
						// Wood scar: dark bark bruise + fresh pale oak heartwood + deep cleft
						albedo*=1.0-0.52*br;
						albedo=mix(albedo,vec3(0.92,0.72,0.45),bv*0.93);
						albedo=mix(albedo,vec3(0.035,0.020,0.012),gr*0.96);
					}else{
						// Earth furrow
						albedo*=1.0-0.44*br;
						albedo=mix(albedo,vec3(0.32,0.23,0.14),bv*0.66);
						albedo=mix(albedo,vec3(0.05,0.035,0.02),gr*0.92);
					}
				}
			}
		}
	}
	ALBEDO=max(albedo,vec3(.009));
}
void light(){
	vec3 n=normalize(wn);
	if(!LIGHT_IS_DIRECTIONAL){
		// The lantern is a local light in the same world as the trees and the river.
		float wrap=leaves?.34:.12;
		float facing=max(0.,(dot(n,LIGHT)+wrap)/(1.+wrap));
		DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*facing;
	}else{
	float lit=smoothstep(-.42,.8,dot(n,LIGHT)) * ATTENUATION;
	vec3 sun=morning(wp,TIME);
	float gaps=sun.y;
	vec3 base=ALBEDO*(vec3(.27,.33,.39)+vec3(1.32,1.12,.71)*lit*(.17+.83*gaps)*(.72+.82*sun.x));
	if(stone)base*=.43+1.19*smoothstep(-.45,.77,n.y-.37*n.x);
	if(leaves)base+=ALBEDO*.26*gaps;
	if(flower){
		// Wood anemones (ref06): cool slate-blue shadows, pearl midtones, warm luminous cream ONLY on sunlit sun-shaft petals!
		float petal=smoothstep(.45,.78,min(ALBEDO.r,min(ALBEDO.g,ALBEDO.b)));
		float sun_catch=lit*(.30+.70*gaps);
		float shaft=sun.x;
		vec3 cool_shadow=ALBEDO*vec3(.44,.53,.66);
		vec3 pearl_mid=ALBEDO*vec3(.88,.91,.94);
		vec3 warm_backlit=ALBEDO*vec3(1.26,1.20,1.02);
		vec3 flower_lit=mix(cool_shadow,pearl_mid,smoothstep(.12,.68,sun_catch));
		float glow_mask=shaft*smoothstep(.16,.68,sun_catch+.48*shaft)*smoothstep(.05,.72,n.y+.36);
		flower_lit=mix(flower_lit,warm_backlit,clamp(glow_mask*1.25,0.,1.));
		base=mix(base,flower_lit,petal);
	}
	if(water)base=ALBEDO*(.56+.37*ATTENUATION)+vec3(.58,.46,.23)*sun.z*smoothstep(.24,.44,ALBEDO.g);
	if(hollow)base=ALBEDO*vec3(.32,.36,.44);
	if(attached)base*=vec3(.56,.52,.54);
	if(bank){
		// Only the grassy lip sees the sky. Diffuse fill under the roots
		// keeps the cut face from inheriting long stripes of canopy light.
		float soil=smoothstep(.88,2.45,wp.z)*(1.-smoothstep(.55,.92,n.y));
		vec3 earth=ALBEDO*vec3(.28,.34,.42)*mix(1.,.47,smoothstep(1.45,3.7,wp.z));
		base=mix(base,earth,soil);
	}
	if(cliff)base*=.62+.46*smoothstep(-.45,.74,n.y-.52*n.x);
	if(moss)base+=ALBEDO*vec3(.034,.044,.022)*(.4+gaps);
	if(spring)base=ALBEDO*vec3(.92,1.1,1.17)+vec3(.58,.51,.34)*smoothstep(.38,.70,ALBEDO.g);
	// A cool well of shade and two breaks through the canopy above the old roots.
	if(wp.x>188. && wp.x<223. && wp.y<21. && !water){
		vec3 under=base;
		float gap=opening_at(wp.x+.56*wp.y,214.8,2.15)+.92*opening_at(wp.x+.48*wp.y,203.2,1.46);
		float ray=texture(canopy,vec2((wp.x+.56*wp.y)*.083,.56+.002*wp.z)).r;
		float beam=smoothstep(.29,.71,ray);
		base+=vec3(.159,.142,.082)*gap*beam*smoothstep(22.,35.,depth);
		float roots=opening_at(wp.x,205.,9.6)*smoothstep(190.,195.,wp.x)*(1.-smoothstep(216.,221.,wp.x));
		base*=mix(vec3(1.),vec3(.75,.95,1.12),roots);
		base+=ALBEDO*vec3(.91,.71,.31)*gap*(.29+.71*gaps)*(.4+.87*lit);
		if(wood)base+=ALBEDO*vec3(.61,.45,.27)*roots*smoothstep(.16,.83,-n.x+.46*n.y);
		if(moss)base+=ALBEDO*vec3(.5,.44,.19)*gap*beam;
		if(flower)base+=ALBEDO*vec3(.23,.23,.2)*roots;
		float weight=smoothstep(188.,194.,wp.x)*(1.-smoothstep(216.,223.,wp.x))*(1.-smoothstep(14.,21.,wp.y));
		base=mix(under,base,weight);
	}
	float mist=smoothstep(21.,79.,depth);
	vec3 air=mix(vec3(.19,.29,.27),vec3(.68,.61,.39),smoothstep(31.,83.,depth));
	base=mix(base,air,(wood?.41:(flower?.42:.66))*mist);
	base+=vec3(1.,.85,.55)*sun.z*smoothstep(23.,42.,depth)*(wood?.089:.20);
	// A high sun opens the shade to blue sky. Keep the warm highlights
	// on upward-facing surfaces, not on the whole woodland.
	float noon=smoothstep(0.,.25,day_loss)*(1.-smoothstep(.25,.5,day_loss));
	if(noon>0.){
		float open_top=smoothstep(-.12,.86,n.y)*lit;
		vec3 sky_tint=mix(vec3(.72,.98,1.32),vec3(1.02,1.04,1.03),open_top);
		vec3 high=base*sky_tint;
		high+=ALBEDO*vec3(.034,.057,.085)*(.25+.75*gaps);
		high=mix(high,vec3(.33,.50,.57),mist*.22);
		base=mix(base,high,noon);
	}
	if(day_loss>.25){
		float twilight=smoothstep(.49,.75,day_loss);
		float west=1.-twilight;
		float sky=.46+.54*smoothstep(-.6,.95,n.y);
		float opening=.18+.82*sun.x;
		float direct=max(0.,dot(n,LIGHT))*ATTENUATION*opening*(.13+1.12*gaps);
		// Thin leaves transmit the low sun even when the camera sees their backs.
		if(leaves||flower)direct+=.42*abs(dot(n,LIGHT))*gaps*opening*ATTENUATION;
		vec3 skylight=mix(vec3(.125,.136,.205),vec3(.038,.070,.146),twilight);
		float horizon_fill=sun.z*(.34+.66*gaps)*smoothstep(-.36,.78,n.y+.47*n.x);
		vec3 beam=(vec3(2.24,.89,.24)*direct+vec3(.67,.31,.093)*horizon_fill)*west;
		vec3 late=ALBEDO*(skylight*sky+beam);
		if(flower||leaves){
			float pearl=smoothstep(.38,.78,min(ALBEDO.r,ALBEDO.g));
			late+=ALBEDO*west*(.12+.88*sun.z)*vec3(1.,.54,.21)*(.23+.69*pearl);
		}
		if(wood)late+=ALBEDO*vec3(.59,.235,.09)*west*sun.z*smoothstep(.2,.89,n.x);
		if(stone)late*=.56+.86*max(n.y,0.);
		// Cool skylight through the crowns survives the loss of direct sun.
		float pool=opening_at(wp.x+.12*wp.z,27.,4.8)+opening_at(wp.x,46.,6.)+
			opening_at(wp.x,92.,7.)+opening_at(wp.x,137.,6.)+opening_at(wp.x,170.,6.);
		float top=smoothstep(-.12,.76,n.y);
		vec3 silver=vec3(.19,.25,.32)*twilight*(.21+.79*pool)*(.48+.52*gaps);
		late+=ALBEDO*(silver*top+vec3(.82,.91,1.)*twilight*direct);
		if(flower){
			float petal=smoothstep(.38,.78,min(ALBEDO.r,ALBEDO.g));
			late+=petal*twilight*vec3(.15,.17,.20)*(.32+.68*top)*(.55+.45*gaps);
		}
		if(wood)late+=ALBEDO*silver*.36*smoothstep(.48,.9,-n.x);
		if(bank){
			float soil=smoothstep(.89,2.34,wp.z)*(1.-smoothstep(.5,.92,n.y));
			late=mix(late,ALBEDO*skylight*.63,soil);
			late*=1.-.57*smoothstep(1.45,3.7,wp.z);
		}
		if(water){
			// Cool moving highlights survive in the water long after the bank goes dark.
			float glint=smoothstep(.22,.43,ALBEDO.g);
			late=ALBEDO*vec3(.093,.171,.24)+glint*(vec3(.092,.15,.18)+west*vec3(.57,.226,.051)*sun.x);
		}
		float horizon=exp(-.021*pow(abs(wp.y-3.5),2.));
		vec3 west_air=mix(vec3(.105,.105,.18),vec3(.67,.285,.102),horizon);
		vec3 blue_air=mix(vec3(.016,.038,.094),vec3(.083,.154,.235),horizon);
		float distance_fog=smoothstep(21.,76.,depth);
		late=mix(late,mix(west_air,blue_air,twilight),distance_fog*(wood?.58:.82));
		late+=vec3(1.,.52,.19)*sun.z*west*smoothstep(22.,47.,depth)*(wood?.099:.31);
		late+=vec3(.16,.19,.23)*twilight*sun.z*smoothstep(23.,46.,depth)*(wood?.26:.75);
		base=mix(base,late,smoothstep(.25,.5,day_loss));
	}
	if(wp.x>184. && wp.z< -19. && wp.y>16. && !wood && !cliff && !leaves && !flower && !stone){
		// Shade the downward-facing side of the grass lip like the lower bank.
		float face=1.-smoothstep(.38,.81,n.y);
		float shade=face*(1.-smoothstep(29.51,31.67,-wp.z))*smoothstep(16.,20.,wp.y)
			*smoothstep(19.,22.,-wp.z)*smoothstep(184.,191.,wp.x);
		base=mix(base,base*vec3(.36,.43,.49),shade*.8);
	}
	if(wp.x>182. && wp.z< -15. && !water){
		// Aerial perspective behind the lower forest. Keep the same slope
		// crisp when approached from the canopy.
		float far=smoothstep(32.,55.,depth)*smoothstep(182.,198.,wp.x)*smoothstep(15.,19.,-wp.z);
		vec3 fog=mix(vec3(.262,.403,.408),vec3(.428,.23,.136),smoothstep(.25,.5,day_loss));
		fog=mix(fog,vec3(.044,.096,.157),smoothstep(.50,.75,day_loss));
		base=mix(base,fog,far*.59);
	}
	if((cliff || (!leaves && !wood && !flower && !water && !stone)) && wp.x>190. && wp.x<241. && wp.y>7.){
		float spur=smoothstep(190.,202.,wp.x)*(1.-smoothstep(229.,241.,wp.x))*smoothstep(7.,13.,wp.y);
		base*=mix(vec3(1.),vec3(.68,.75,.86),spur*(1.-smoothstep(28.,32.,-wp.z)));
	}
	if(stone && wp.x>180. && wp.x<185. && wp.y>5.5){
		float opening=opening_at(wp.x,182.5,1.84)*smoothstep(.17,.88,n.y);
		base+=ALBEDO*vec3(.94,.8,.35)*opening*(1.-smoothstep(.25,.66,day_loss));
	}
	if(old_oak>.5 || vine){
		// Broken skylight catches exposed bark and the upper leaves of the ivy.
		float uplight=smoothstep(.23,.93,n.y);
		float sky=texture(canopy,wp.xy*vec2(.21,.18)+wp.z*.052).r;
		vec3 fill=mix(vec3(.84,.68,.32),vec3(.12,.19,.33),smoothstep(.25,.72,day_loss));
		if(vine)base+=ALBEDO*fill*vec3(1.34,1.11,.85)*(.72+.52*sky);
		else base+=ALBEDO*fill*(.083+uplight*(.44+.85*sky));
	}
	DIFFUSE_LIGHT+=base/max(ALBEDO,vec3(.009));
	}
}
