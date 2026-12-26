// Projected pupil in unmirrored sprite pixels, followed by charge intensity.
uniform vec3 eye_light;

vec3 warn_eye(vec3 color, vec2 texel, vec3 base, float grain, float night, bool rabbit){
	if(eye_light.z<=0.)return color;
	vec2 p=texel-eye_light.xy;
	float d2=dot(p,p);
	if(d2>=1024.)return color;
	float power=eye_light.z;
	// A larger, slanted glass eye on the rabbit. Clip it to the original dark socket.
	vec2 q=rabbit ? vec2(.55*p.x,.72*(p.y+.17*p.x)) : vec2(p.x,1.09*p.y);
	float r=length(q);
	float lid=smoothstep(-3.2,-.6,q.y+.20*q.x);
	float fur=clamp(dot(base,vec3(1.3,1.,.6))+.31,.34,1.);
	float spill=(.65*exp(-d2*.020)+.31*exp(-d2*.0046));
	if(rabbit){
		spill=.44*exp(-d2*.009)+.17*exp(-d2*.0037);
		// The light wraps around the pale fur below the dark eyelid.
		spill*=.74+.26*smoothstep(-3.,6.,p.y);
	}
	spill*=power*(.61+.39*lid)*fur*(1.+grain)*(1.-.22*night);
	color+=vec3(.95,.125,.026)*spill;
	// Dark pupil contracts inside the brighter lower crescent.
	float iris=(1.-smoothstep(2.95,4.04,r))*(.36+.64*lid);
	if(rabbit)iris*=1.-smoothstep(.26,.55,base.r);
	float pupil=smoothstep(2.25-.9*power,2.9-.9*power,r);
	vec3 ember=mix(vec3(.63,.026,.009),vec3(1.,.28,.044),smoothstep(-1.4,3.,q.y));
	ember=mix(vec3(.19,.016,.021),ember,pupil);
	color=mix(color,ember,power*iris);
	vec2 glint=q-(rabbit ? vec2(.68,-1.04) : vec2(-1.12,-1.24));
	color+=power*vec3(1.,.83,.52)*exp(-dot(glint,glint)*(rabbit ? 2.1 : 1.18));
	return color;
}
