shader_type canvas_item;
render_mode unshaded;
// The old vista and the sunset share ONE canvas. Tint only its cooler
// paint on the return trip. The sundown end already contains warm light.
uniform float dusk = 0.0;
uniform float late = 0.0;
uniform vec2 painted = vec2(10000.,11000.);
void fragment() {
    vec3 ink = COLOR.rgb;
    float warm = smoothstep(painted.x,painted.y,UV.x/TEXTURE_PIXEL_SIZE.x);
    float light = dot(ink,vec3(.22,.67,.11));
    float sky = smoothstep(.035,.205,ink.b-ink.r+.028);
    float mist = smoothstep(.48,.9,light);
    vec3 mauve = vec3(.96,.79,.86)*ink + vec3(.055,.012,.013)*mist;
    vec3 rose = mix(vec3(.40,.29,.46),vec3(1.,.661,.45),smoothstep(.23,.86,light));
    vec3 tint = mix(mauve,rose,sky*.81);
    tint += vec3(.046,.024,-.075)*mist;
    COLOR.rgb = mix(ink,tint,dusk*(1.-warm))*mix(vec3(1.),vec3(.87,.82,.91),late);
}
