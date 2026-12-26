shader_type canvas_item;
uniform float seconds;
uniform vec2 feet;
uniform vec2 trail;
uniform sampler2D cut_map : filter_nearest, repeat_disable;
uniform bool has_cut_map = false;
uniform vec4 gust0 = vec4(-9999.0, 0.0, 0.0, 9.0);
uniform vec4 gust1 = vec4(-9999.0, 0.0, 0.0, 9.0);
uniform vec4 gust2 = vec4(-9999.0, 0.0, 0.0, 9.0);
uniform vec4 gust3 = vec4(-9999.0, 0.0, 0.0, 9.0);
varying float v_cut_drop;

float eval_gust2d(vec4 g, vec2 root) {
	if (g.w < 0.0 || g.w > 1.35 || abs(g.z) < 0.01) return 0.0;
	vec2 dp = root - g.xy;
	float dist = length(dp * vec2(1.0, 1.25));
	float reach = 320.0 + abs(g.z) * 110.0;
	float prox = 1.0 - smoothstep(32.0, reach, dist);
	if (prox <= 0.001) return 0.0;
	float local_t = g.w - dist * 0.00038;
	if (local_t <= 0.0) return 0.0;
	float env = smoothstep(0.0, 0.05, local_t) * exp(-local_t * 3.2);
	float osc = 0.65 + 0.45 * cos(local_t * 14.5 - dist * 0.016);
	float radial = step(2.0, abs(g.z));
	float mag = (radial > 0.5 ? (abs(g.z) - 2.0) : abs(g.z)) * 0.92;
	float dir_x = radial > 0.5 ? (abs(dp.x) < 6.0 ? 1.0 : sign(dp.x)) : sign(g.z);
	return dir_x * mag * env * osc * prox;
}

void vertex(){
	// UV stores the root in local coordinates, shared by every petal and leaf.
	vec2 d=VERTEX-UV;
	v_cut_drop=0.;
	if(has_cut_map){
		float u_slot=clamp(UV.x/6400.,0.,1.);
		float cut_v=texture(cut_map,vec2(u_slot,.5)).r;
		if(cut_v>.5 && -d.y>19.){
			v_cut_drop=1.;
		}
	}
	float h=clamp(-d.y/110.,0.,1.25);
	float phase=UV.x*.009;
	float wind=.055+.085*sin(seconds*2.4-phase)+.038*sin(seconds*4.1-UV.x*.037);
	vec2 brush=feet-trail;
	float t=clamp(dot(UV-trail,brush)/max(dot(brush,brush),1.),0.,1.);
	float touch=(1.-smoothstep(18.,104.,distance(UV,trail+t*brush)))*(.28+.72*t);
	float push=mix(clamp((UV.x-feet.x)*.028,-.58,.58),sign(brush.x)*.82,smoothstep(5.,48.,abs(brush.x)));
	float gust=eval_gust2d(gust0,UV)+eval_gust2d(gust1,UV)+eval_gust2d(gust2,UV)+eval_gust2d(gust3,UV);
	float a=clamp((wind+push*touch+gust)*h,-1.18,1.18);
	float s=sin(a),c=cos(a);
	VERTEX=UV+mat2(vec2(c,s),vec2(-s,c))*d;
}

void fragment(){
	if(v_cut_drop>.5)discard;
	COLOR=COLOR;
}
