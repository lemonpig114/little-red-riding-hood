shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/portrait.gdshaderinc"
#include "res://shaders/animal_frames.gdshaderinc"

uniform float wash : hint_range(0.,1.) = .94;
uniform float line : hint_range(0.,1.) = .77;
uniform float tooth : hint_range(0.,1.) = .63;
// Pixel offsets default to zero for the valley and original walk sprites.
uniform vec2 iris_center = vec2(-100.);
uniform vec2 gaze_shift = vec2(0.);
varying vec4 tint;
void vertex(){ tint=COLOR; }
float grain(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float dab(vec2 p){
 vec2 i=floor(p), f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),mix(grain(i+vec2(0,1)),grain(i+1.),f.x),f.y)-.5;
}
float value(vec3 c){return dot(c,vec3(.299,.587,.114));}
// Opt-in, set only by the stationary story wolf. UV bases are projected
// from the V6 model, so the lid follows its real iris on each pose.
uniform float idle_blink=0.;
uniform vec2 lid_center=vec2(-100.);
uniform vec2 lid_u=vec2(5.,0.);
uniform vec2 lid_v=vec2(0.,-5.);

vec4 eyelid_shape(vec2 p){
 vec2 d=p-lid_center;
 float det=lid_u.x*lid_v.y-lid_u.y*lid_v.x;
 if(abs(det)<.1){return vec4(0.);}
 vec2 q=vec2(lid_v.y*d.x-lid_v.x*d.y,lid_u.x*d.y-lid_u.y*d.x)/det;
 if(abs(q.x)>1.65 || abs(q.y)>1.8){return vec4(0.);}
 // Replace the open iris top-to-bottom with the adjacent orbital fur.
 // At closure the upper lash settles into a short angled crease.
 float curve=.14-.32*pow(clamp(q.x,-1.,1.),2.);
 float edge=mix(1.22,-.84,idle_blink)+curve;
 float lid=smoothstep(edge-.18,edge+.17,q.y);
 float mask=(1.-smoothstep(.88,1.50,length(q*vec2(.93,.9))))*lid;
 vec2 fur_pixel=lid_center+lid_u*q.x+lid_v*(1.65+.17*q.y);
 float lash=(1.-smoothstep(.075,.25,abs(q.y-edge)))*(1.-smoothstep(.83,1.26,abs(q.x)));
 return vec4(fur_pixel,mask,lash*.77);
}

// A few cels hide the far paw completely. Sample only the small area where
// Blender reveals it while the toe comes down, otherwise keep TEXTURE.
uniform sampler2D contact_atlas : filter_linear, repeat_disable;
uniform vec3 contact_patch=vec3(0.,-1.,0.); // source x, atlas row, 0..1 plant
vec4 sample_plate(vec4 stock, vec2 uv, vec2 pixel){
 if(contact_patch.y<0. || contact_patch.z<.001){return stock;}
 vec2 q=uv/pixel-vec2(contact_patch.x,280.);
 if(q.x<0. || q.y<0. || q.x>=238. || q.y>=182.){return stock;}
 float t=contact_patch.z*4.;
 float from=max(0.,floor(t)-1.);
 float to=min(3.,floor(t));
 vec2 atlas_size=vec2(952.,1092.);
 vec2 sample_pos=clamp(q,vec2(1.),vec2(237.,181.))+vec2(0.,contact_patch.y*182.);
 vec4 pose_a=floor(t)<1.?stock:texture(contact_atlas,(sample_pos+vec2(from*238.,0.))/atlas_size);
 vec4 pose_b=texture(contact_atlas,(sample_pos+vec2(to*238.,0.))/atlas_size);
 vec4 step=t>=4.?pose_b:mix(pose_a,pose_b,fract(t));
 float blend=smoothstep(0.,24.,q.y)*(1.-smoothstep(171.,182.,q.y))
  *smoothstep(0.,12.,q.x)*(1.-smoothstep(226.,238.,q.x));
 return mix(stock,step,blend);
}

void fragment(){
 // Keep both eyelid corners fixed as the iris tracks its target.
 vec2 delta=(UV/TEXTURE_PIXEL_SIZE-iris_center)/vec2(6.2,5.1);
 float iris=1.-smoothstep(.20,1.,dot(delta,delta));
 vec2 travel=model_travel(UV);
 vec2 sample_uv=UV-TEXTURE_PIXEL_SIZE*gaze_shift*iris-motion_phase*travel;
 vec4 src=sample_plate(animal_sample(texture(TEXTURE,sample_uv),sample_uv,travel),sample_uv,TEXTURE_PIXEL_SIZE);
 vec2 p=UV/TEXTURE_PIXEL_SIZE;
 if(idle_blink>.001){
  vec4 lid=eyelid_shape(p);
  vec3 coat=texture(TEXTURE,lid.xy*TEXTURE_PIXEL_SIZE).rgb;
  src.rgb=mix(src.rgb,mix(coat,vec3(.052,.035,.046),lid.w),lid.z);
 }
 // Broken brush marks in sprite space, independent of camera motion.
 vec2 b=mat2(vec2(.77,-.64),vec2(.64,.77))*p;
 float dry=dab(b/vec2(8.,1.9))+.54*dab(b/vec2(19.,7.))+.36*(grain(floor(p))-.5);
 vec2 px=TEXTURE_PIXEL_SIZE*(1.55+dry*.65);
 vec2 dx=vec2(px.x,0.),dy=vec2(0.,px.y);
 vec4 l=sample_plate(animal_sample(texture(TEXTURE,sample_uv-dx),sample_uv-dx,travel),sample_uv-dx,TEXTURE_PIXEL_SIZE);
 vec4 r=sample_plate(animal_sample(texture(TEXTURE,sample_uv+dx),sample_uv+dx,travel),sample_uv+dx,TEXTURE_PIXEL_SIZE);
 vec4 u=sample_plate(animal_sample(texture(TEXTURE,sample_uv-dy),sample_uv-dy,travel),sample_uv-dy,TEXTURE_PIXEL_SIZE);
 vec4 d=sample_plate(animal_sample(texture(TEXTURE,sample_uv+dy),sample_uv+dy,travel),sample_uv+dy,TEXTURE_PIXEL_SIZE);
 float outline=smoothstep(.09,.64,src.a-min(min(l.a,r.a),min(u.a,d.a)));
 float v=value(src.rgb);
 float crease=smoothstep(.018,.127,value((l+r+u+d).rgb*.25)-v);
 float y=v+dry*.095*tooth;
 vec3 ink=vec3(.092,.065,.096);
 vec3 col=mix(ink,vec3(.232,.194,.245),smoothstep(.09,.31,y));
 col=mix(col,vec3(.394,.358,.394),smoothstep(.319,.424,y));
 col=mix(col,vec3(.596,.549,.544),smoothstep(.47,.545,y));
 col=mix(col,vec3(.806,.759,.723),smoothstep(.58,.685,y));
 col=mix(col,vec3(.97,.918,.846),smoothstep(.704,.87,y));
 col+=.47*(src.rgb-v)+dry*.113*tooth;
 col=mix(col,ink,line*max(outline,crease*.86));
 float gold=smoothstep(.215,.355,src.r-src.b)*smoothstep(.42,.67,src.r);
 col=mix(col,src.rgb*vec3(1.1,1.,.87),gold);
 vec4 paint=portrait(vec4(mix(src.rgb,col,wash),src.a),UV,min(l.a,u.a),max(r.a,d.a));
 COLOR=paint*tint;
}
