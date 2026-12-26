shader_type canvas_item;
render_mode unshaded;

// Each quad carries its own normalized flight time and paper pattern.
varying vec2 flight;
varying float world_y;
uniform float deck;
void vertex(){
	flight = COLOR.rg;
	world_y = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).y;
}

float grain(vec2 p){
	vec3 p3 = fract(p.xyx * vec3(.1031,.1030,.0973));
	p3 += dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float value_noise(vec2 p){
	vec2 a = floor(p);
	vec2 b = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(grain(a),grain(a+vec2(1,0)),b.x),
		mix(grain(a+vec2(0,1)),grain(a+vec2(1,1)),b.x),b.y);
}

void fragment(){
	float t = flight.x;
	float x = UV.x;
	float y = UV.y*2.0-1.0;
	float seed = flight.y*37.0;
	vec2 p = vec2(x*7.0-t*0.9,y*1.7)+seed;
	float ripple = value_noise(p);
	float torn = value_noise(p*2.8);
	float fleck = value_noise(p*7.2);
	float fold = y - 0.23*sin(x*5.7+seed+t*4.7) - (ripple-0.5)*0.34;
	// A thin neck opens into an uneven, rolled lip, then tears from the tail.
	float lip = smoothstep(0.11,0.75,x)*0.54 + 0.065;
	lip *= 1.0-smoothstep(0.78,1.0,x);
	float fracture = smoothstep(0.32,0.98,t);
	float body = lip*(0.44+ripple+0.42*torn) - abs(fold);
	body += (torn-0.5)*0.23 + (fleck-0.5)*0.14;
	body -= fracture*(1.05-x)*0.65;
	float holes = smoothstep(0.18+fracture*0.43,0.26+fracture*0.43,torn*.7+fleck*.3);
	float alpha = smoothstep(-0.045,0.03,body)*holes;
	alpha *= smoothstep(0.0,0.045,min(x,1.0-x))*smoothstep(0.0,0.14,1.0-abs(y));
	alpha *= smoothstep(0.0,0.09,t)*(1.0-smoothstep(0.59,1.0,t));
	alpha *= 1.0-smoothstep(deck-4.0,deck,world_y);
	vec3 wine = mix(vec3(.19,.009,.063),vec3(.59,.015,.098),ripple*.75+fleck*.25);
	wine += vec3(.18,.026,.018)*(1.0-smoothstep(0.0,.19,body))*torn;
	COLOR = vec4(wine,alpha*.96);
}
