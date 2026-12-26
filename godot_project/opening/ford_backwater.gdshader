shader_type canvas_item;
uniform vec2 far_offset;
uniform sampler2D gravel : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bank : filter_linear_mipmap, repeat_disable;
uniform vec2 bank_origin;
uniform vec2 bank_scale;
varying vec2 bank_pixel;
uniform float seconds=0.;
uniform float mask_by_bank=0.;
void vertex(){
	// From the one orthographic registration to the far pasture. Near end
	// below the deck receives zero displacement relative to the bridge.
	float weight=(1.-smoothstep(.072,.667,UV.y));
	VERTEX+=far_offset*weight;
	bank_pixel=VERTEX/bank_scale-bank_origin;
}
void fragment(){
	// Distant water is bluer than the gated road and far too small for
	// resolved waves. Only a few blue facets brighten; no running gold line.
	float stream=smoothstep(-.012,.082,COLOR.b-COLOR.r+.025);
	// Transmit the submerged shelf only. Keep the woodland behind the channel opaque.
	vec2 p=UV/TEXTURE_PIXEL_SIZE;
	float wave=sin(p.y*.39+seconds*1.42+sin(p.x*.051))+.54*sin(p.x*.12-p.y*.71+seconds);
	vec4 bed=texture(gravel,UV+TEXTURE_PIXEL_SIZE*vec2(2.1,.54)*wave);
	float clear=bed.a*(1.-smoothstep(.45,.67,UV.y));
	COLOR.rgb=mix(COLOR.rgb,bed.rgb,clear);
	COLOR.rgb+=vec3(.078,.092,.088)*clear*smoothstep(1.08,1.46,wave);
	float spark=sin((UV.x*287.7+UV.y*43.)+.9*sin(UV.y*251.-seconds*.93));
	float spec=stream*smoothstep(.87,.98,spark)*smoothstep(.54,.98,sin(UV.y*416.+10.*UV.x+seconds*.83));
	COLOR.rgb+=vec3(.062,.057,.039)*spec;
	// The final bend passes behind the western trees, then in front of the meadow.
	// When the 3D midground (z=-34) sits in front of backwater (z=-36), real 3D trunks occlude water directly.
	float trees=texture(bank,bank_pixel/vec2(textureSize(bank,0))).a * mask_by_bank;
	COLOR.a*=smoothstep(0.,185.,p.x)*(1.-trees*(1.-smoothstep(2930.,3070.,bank_pixel.x)));
}

