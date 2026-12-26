shader_type canvas_item;
// Shallow current: break up a few warm reflections; never shift the stones,
// the waterline or the painted field. Both pattern and motion are world-locked.
uniform float seconds;
void fragment(){
    vec2 p=UV/TEXTURE_PIXEL_SIZE;
    float contact=smoothstep(122.,291.,p.y);
    float ripple=sin(.054*p.x+.775*p.y-seconds*1.9)+sin(.011*p.x-1.327*p.y+seconds*.87);
    float fleck=smoothstep(1.37,1.94,ripple)*smoothstep(.26,.60,COLOR.r);
    COLOR.rgb+=vec3(.137,.095,.043)*fleck*contact;
}
