shader_type canvas_item;
varying vec2 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}
void fragment(){
	float scale_y=max(1.,abs(dFdy(world.y)));
	float hill=smoothstep(14500.,15100.,world.x)*(1.-smoothstep(17500.,17800.,world.x));
	if(hill>0. && world.y> -480. && COLOR.a>.001){
		// Viewport edges already carry premultiplied colour.
		COLOR.rgb/=mix(1.,COLOR.a,hill);
		float meadow=smoothstep(.44,.67,COLOR.g)*smoothstep(.05,.22,COLOR.g-COLOR.b);
		if(meadow>.01){
			vec2 dy=vec2(0.,1./scale_y)*TEXTURE_PIXEL_SIZE;
			float coverage=.06;
			for(int i=1;i<=6;i++){
				coverage+=texture(TEXTURE,UV-dy*float(i*i)*1.2).a*(.25667-.02857*float(i));
			}
			COLOR.a*=mix(1.,min(1.,coverage),hill*meadow);
		}
	}
	// Hide the end of the eastern grove behind the last stand of birches.
	COLOR.a*=1.-smoothstep(24300.,25020.,world.x);
}
