shader_type canvas_item;
render_mode unshaded;
#include "canopy.gdshaderinc"
uniform vec3 wick;
uniform vec3 sun_key;
varying vec2 world;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}

void fragment(){
	vec3 ink=COLOR.rgb;
	float sunset=smoothstep(.25,.50,day_loss);
	float blue=smoothstep(.50,.75,day_loss);
	float below=world.y+208.;
	float stone=smoothstep(-4.,5.,below);
	float tread=exp(-abs(below)*.043);
	vec2 px=TEXTURE_PIXEL_SIZE*2.;
	// Read the exposed edges of the actual rail, posts and masonry.
	vec4 left=texture(TEXTURE,UV-vec2(px.x,0.));
	vec4 right=texture(TEXTURE,UV+vec2(px.x,0.));
	vec4 top=texture(TEXTURE,UV-vec2(0.,px.y));
	vec4 bottom=texture(TEXTURE,UV+vec2(0.,px.y));
	vec2 edge=vec2(right.a-left.a,bottom.a-top.a);
	vec2 bevel=vec2(right.g-left.g,bottom.g-top.g);
	vec3 n=normalize(vec3(-edge*2.6-bevel*1.7-vec2(0.,tread*2.),1.));
	vec3 shafts=morning(vec3(world*vec2(.01,-.01),0.),TIME);
	float gap=shafts.y*(.19+.81*shafts.x);
	float west=max(0.,dot(n,sun_key));
	float direct=gap*west*(1.-blue);
	vec3 sky=mix(vec3(.51,.49,.59),vec3(.26,.39,.60),blue);
	vec3 bounce=vec3(.016,.033,.045)*smoothstep(100.,390.,below);
	vec3 late=ink*(sky+vec3(1.94,.88,.29)*direct)+bounce;
	late+=vec3(.58,.25,.056)*direct*length(edge);
	late+=vec3(.28,.14,.053)*shafts.z*(1.-blue)*(tread+.44*length(edge)+.38*stone*exp(-abs(below)*.009));
	late+=vec3(.16,.187,.214)*blue*(tread+.54*west)*(.34+.66*shafts.y);
	late+=vec3(.40,.46,.52)*ink*blue*gap*west;
	vec2 to_light=wick.xy-world;
	float dist2=dot(to_light,to_light);
	float incidence=max(0.,dot(n,normalize(vec3(to_light,85.))));
	float falloff=wick.z/(1.+dist2/39500.)*(1.-smoothstep(300.,570.,sqrt(dist2)));
	float roof=1.-smoothstep(14.,105.,to_light.y);
	float visibility=1.-smoothstep(5.,115.,below);
	float pool=falloff*roof*visibility;
	vec3 gold=vec3(1.,.51,.15);
	vec3 light=gold*pool*(.19+incidence*1.42+tread*.74)*(.33+ink*1.46);
	COLOR.rgb=mix(ink,late,sunset)+light;
}
