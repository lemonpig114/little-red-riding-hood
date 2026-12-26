uniform sampler2D wood : filter_linear, repeat_disable;
uniform vec2 slice;
uniform vec2 cast_dir;
uniform vec4 sun : source_color;
uniform float power;
vec2 shadow_uv(vec2 p){
	return vec2((p.x-slice.x)/slice.y,(p.y+82.)/240.);
}
float leaf_shadow(vec2 p,vec2 radius){
	if(p.x<slice.x || p.x>slice.x+slice.y || p.y>158.)return 0.;
	vec2 uv=shadow_uv(p);
	vec2 d=radius/vec2(slice.y,240.);
	return .32*texture(wood,uv).a+.17*(texture(wood,uv+d).a+texture(wood,uv-d).a+
		texture(wood,uv+vec2(d.x,-d.y)).a+texture(wood,uv+vec2(-d.x,d.y)).a);
}
