shader_type canvas_item;
render_mode unshaded;

// Filter the transparent 3D view at the size of a screen pixel. Keep a fine
// brown ink line along the outer edge, especially around the pale sleeves.
void fragment() {
	vec2 step_uv = max(fwidth(UV), TEXTURE_PIXEL_SIZE);
	vec2 d = step_uv * 0.30;
	vec4 center = texture(TEXTURE,UV);
	vec4 paint = center * 2.0;
	paint += texture(TEXTURE,UV+d);
	paint += texture(TEXTURE,UV-d);
	paint += texture(TEXTURE,UV+vec2(d.x,-d.y));
	paint += texture(TEXTURE,UV-vec2(d.x,-d.y));
	paint /= 6.0;
	vec2 x = vec2(step_uv.x,0.0)*0.85;
	vec2 y = vec2(0.0,step_uv.y)*0.85;
	float cover = texture(TEXTURE,UV+x).a + texture(TEXTURE,UV-x).a
		+ texture(TEXTURE,UV+y).a + texture(TEXTURE,UV-y).a;
	float edge = clamp(cover*0.45,0.0,1.0) * (1.0-paint.a);
	COLOR = vec4(mix(paint.rgb,vec3(.18,.11,.11),edge),paint.a+edge);
}
