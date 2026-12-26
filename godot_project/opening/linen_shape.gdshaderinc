uniform vec2 size_px;
uniform float style;


vec3 drape_sheet(vec2 pos,vec2 uv,float cloth_origin_x){
	float u=uv.x, v=uv.y;
	float x=cloth_origin_x+pos.x;
	float line=-329.+42.*sin(3.141593*(x-930.)/820.);
	float a=clamp((pos.x-7.)/(size_px.x-14.),0.,1.);
	float arc=sin(3.141593*a);
	float wind=breeze(vec2(x,line),.16+.38*v);
	float phase=seconds*3.9-.006*x-5.*v;
	float soft=sin(phase)+.32*sin(2.2*phase+u*6.);
	float gust=wind*(1.+.13*soft);
	float hang=sin(3.14159*v);
	float width=size_px.x;
	// Two pinned corners, gathering at the clips, deeper travelling folds at the free edge.
	float s=pos.x+v*(7.*sin(u*7.+style)+6.*gust*soft)+hang*6.*sin(u*5.+style);
	float drape=sin(s*.081+style+.8*sin(s*.031+v*3.));
	float fold=sin(s*.144+v*2.+style);
	float depth=(.23+.77*smoothstep(0.,.38,v))*(9.*drape+3.*fold+5.*sin(s*.043+v));
	depth+=hang*arc*(13.+33.*wind)+4.*gust*v*sin(s*.06+phase);
	float edge=sin(u*8.+style+v*2.)*5.+4.*drape+2.*fold;
	float reach=size_px.y*v;
	pos.x+=reach*(.24*gust+.04*hang)+hang*(.5-u)*17.+v*edge*.66;
	pos.y=line+reach+arc*(10.+style*2.-v*5.)-2.+v*edge;
	pos.y-=reach*(.042*gust*gust)+7.*gust*v*v*sin(phase+u*4.);
	pos.y+=depth*.13;
	return vec3(pos,depth);
}

