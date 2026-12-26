shader_type canvas_item;
render_mode unshaded;
#include "res://opening/sun_common.gdshaderinc"
uniform vec4 sky : source_color;
uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform vec2 foot;
uniform vec2 pivot;
uniform vec3 ledge;
uniform bool on_top=false;
uniform sampler2D masonry : filter_linear,repeat_disable;
uniform sampler2D timber : filter_linear,repeat_disable;
varying vec2 local;
void vertex(){local=VERTEX;}
// At this pixel the ray can meet any height between the near and far
// faces. Project that interval as a whole, including the receding end.
float slab(vec2 p,float start,float width,float height,float rear,float radius){
	float dx=p.x-start;
	float offset=cast_dir.x*height;
	float reach=abs(offset);
	float u=cast_dir.x>=0.?dx:width-dx;
	float lo=clamp((u-width)/max(.01,reach),0.,1.);
	float hi=clamp(u/max(.01,reach),0.,1.);
	float left=smoothstep(-8.,12.,u);
	float right=1.-smoothstep(width+reach-23.,width+reach+20.,u);
	float run=cast_dir.y*height;
	float back=rear+min(run*lo,run*hi)-radius;
	float front=rear+max(run*lo,run*hi)+radius;
	float soft=6.+hi*height*.049;
	return left*right*smoothstep(back-8.,back+10.,p.y)*(1.-smoothstep(front-soft,front+soft,p.y));
}
float stone_shadow(vec2 p,float x,float h){
	// Sample the painted grass and stone caps at the upstream point.
	float u=(p.x-cast_dir.x*h-x+16.)/704.;
	float cap=texture(masonry,vec2(u,.157)).a+.7*texture(masonry,vec2(u,.122)).a;
	float relief=1.8*sin(p.x*.039)+1.25*sin(p.x*.113)+.8*sin(p.x*.21);
	p.y+=relief-2.1*cap;
	float projected=slab(p,x,672.,h,-67.,13.);
	float seat=smoothstep(-9.,18.,p.x-x)*(1.-smoothstep(654.,684.,p.x-x));
	float base=seat*exp(-abs(p.y+74.)*.051);
	return max(projected*.79,base);
}
float figure(vec2 p){
	// At grazing incidence the side-on cutout has almost no projected
	// width. Turn a fraction of its width into depth across the path.
	float dx=p.x-foot.x;
	vec2 side=vec2(1.,-.19*cast_dir.x*(1.-smoothstep(.03,.21,abs(cast_dir.y))));
	// Reduce the artificial thickness near the shoe soles.
	side.y*=mix(.13,1.,smoothstep(0.,105.,abs(dx)));
	float det=max(.01,cast_dir.y-side.y*cast_dir.x);
	float h=(p.y-side.y*dx)/det;
	vec2 q=pivot+vec2(dx-h*cast_dir.x,foot.y-h);
	vec2 size=vec2(textureSize(silhouette,0));
	if(any(lessThan(q,vec2(0.))) || any(greaterThanEqual(q,size)))return 0.;
	float blur=.68+.024*max(h,0.);
	vec2 d=vec2(blur,min(14.,blur/max(.15,det)))/size;
	q/=size;
	return texture(silhouette,q).a*.32+.17*(texture(silhouette,q+d).a+texture(silhouette,q-d).a+
		texture(silhouette,q+vec2(d.x,-d.y)).a+texture(silhouette,q+vec2(-d.x,d.y)).a);
}
void fragment(){
	vec2 p=UV;
	if(ledge.z>0.)p=local+vec2(ledge.x,0.);
	float deck=smoothstep(20570.,20900.,p.x)*(1.-smoothstep(22350.,22600.,p.x));
	float meadow=smoothstep(13750.,14800.,p.x);
	float edge=smoothstep(mix(-50.,-94.,meadow),mix(-37.,-76.,meadow),p.y)*(1.-smoothstep(36.,mix(99.,52.,deck),p.y));
	float shade=leaf_shadow(p,vec2(1.8,.8)*(1.+.015*max(0.,p.y+82.)));
	float cover=1.;
	float contact=0.;
	float rear=smoothstep(-91.,-66.,p.y);
	// A single feather along the verge avoids two bands of overlapping colour.
	edge=max(edge,smoothstep(.0,.35,shade)*rear*(1.-smoothstep(-30.,0.,p.y)));
	if(ledge.z>0.){
		float span=ledge.x>4800.?32.:15.;
		edge=smoothstep(-2.,2.,p.y)*(1.-smoothstep(span*.55,span,p.y));
		if(foot.y< -4.)edge=0.;
		edge*=smoothstep(0.,6.,local.x)*(1.-smoothstep(ledge.z-6.,ledge.z,local.x));
	}else if(p.x<6000.){
		float soil=local.y-p.y;
		float wall=0.;
		if(p.x>1300. && p.x<2970.)wall=stone_shadow(p,1780.,soil+117.);
		if(p.x>3120. && p.x<4780.)wall=stone_shadow(p,3610.,soil+207.);
		float log_shade=slab(p,4910.,720.,max(0.,soil-55.),-6.,35.);
		float posts=0.;
		if(p.x<2750.){
			posts=max(slab(p,879.,18.,448.,-71.,2.5),slab(p,1741.,18.,371.,-71.,2.5));
		}
		float obstruction=max(max(wall,posts*.79),log_shade);
		edge=max(edge,smoothstep(0.,.48,obstruction)*rear);
		contact=log_shade*.12;
		shade=max(shade,obstruction);
		if(p.x>4870. && p.x<5670.)cover=1.-texture(timber,vec2(p.x-4870.,local.y+95.)/vec2(800.,300.)).a;
	}
	float body=0.;
	if(!on_top && abs(p.x-foot.x)<180.+abs(cast_dir.x)*(foot.y+262.) && p.y>-38.)body=figure(p)*(1.-.55*smoothstep(0.,260.,foot.y));
	// Contact darkening stays anchored to the individual boots.
	float dark=max(contact+shade*mix(.43,.46,smoothstep(17500.,18500.,p.x)),body*.62)+body*shade*.09;
	if(ledge.z>0.)dark=body*.66;
	float slope=meadow*(1.-smoothstep(17700.,18600.,p.x));
	float morning=1.-smoothstep(1800.,6900.,p.x);
	float light=mix(.31+.32*morning,1.,meadow)*(1.-shade)*(1.-body)*.13;
	vec3 key=mix(sun.rgb,vec3(1.,.83,.43),slope*.78);
	light*=smoothstep(-73.,-35.,p.y)*(1.+slope*.33)*(1.-.92*deck);
	if(ledge.z>0.)light=0.;
	COLOR=vec4(mix(key,sky.rgb,dark/max(.001,dark+light)),(light+dark)*power*edge*cover);
}
