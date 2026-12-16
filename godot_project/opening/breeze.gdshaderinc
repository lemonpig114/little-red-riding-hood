uniform float seconds;
// A travelling pressure pulse. Positive x is downwind. High leaves lead the lawn.
float breeze(vec2 p, float lag){
	float t=seconds-p.x/940.-p.y*.00036-lag;
	float u=mod(t+1.4,5.8)-1.4;
	float front=smoothstep(-.84,.14,u)*(1.-smoothstep(.14,1.95,u));
	float wake=smoothstep(1.55,2.38,u)*(1.-smoothstep(2.38,3.61,u));
	return .13+.055*sin(3.25*t)+front*(.82+.09*sin(t*6.1))+.33*wake;
}
vec2 branch_motion(vec2 p,vec2 local){
	float flex=smoothstep(115.,790.,-local.y);
	float load=breeze(p,.18);
	float roll=sin(4.3*seconds-.0046*p.x-.011*p.y);
	return vec2((9.+13.*flex)*load+1.8*roll*load, -3.8*load+2.*roll*load)*(.38+.62*flex);
}
