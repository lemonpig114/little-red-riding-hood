shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;

#include "res://opening/midground/shaders/midground_common.gdshaderinc"

uniform sampler2D ground_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_tile = vec2(0.075, 0.11);
uniform vec3 global_tint : source_color = vec3(1.0, 1.0, 1.0);

varying vec3 v_obj_pos;
varying float v_ao;
varying float v_depth;
varying vec3 v_vcol;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj_pos = wp;
	v_ao = clamp(COLOR.a, 0.0, 1.0);
	v_vcol = COLOR.rgb;
	v_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (debug_mode != 0) {
		ALBEDO = vec3(1.0);
	} else {
		// World-space horizontal brush strokes stay crisp & horizontal on BOTH flat meadows AND steeper hillsides!
		vec2 uv = vec2(v_obj_pos.x * uv_tile.x, (v_obj_pos.z * 0.65 - v_obj_pos.y * 1.35) * uv_tile.y);
		vec3 brush = texture(ground_tex, uv).rgb;
		// Normalize around neutral mid-value so vertex biome tint controls hue cleanly.
		vec3 detail = brush / vec3(0.36, 0.39, 0.14);
		detail = mix(vec3(1.0), clamp(detail, vec3(0.62), vec3(1.42)), 0.62);
		// Broad broken moss patches with shorter horizontal straw strokes.
		vec2 soil=v_obj_pos.xz+vec2(0.,v_obj_pos.y*1.25);
		vec3 flecks=texture(ground_tex,soil*vec2(.32,.58)+brush.rg*.06).rgb;
		float patch=smoothstep(.21,.55,brush.g*.62+flecks.g*.38);
		float straw=smoothstep(.43,.68,flecks.r)*smoothstep(.29,.55,brush.r);
		float spring=1.-smoothstep(119.,155.,v_obj_pos.x);
		vec3 earth=v_vcol*detail*global_tint;
		earth*=mix(vec3(.66,.68,.61),vec3(.96,.91,.78),patch)*spring+(1.-spring);
		earth+=vec3(.065,.041,.008)*straw;
		// Cool the last rows of the flower meadow towards the distant glade.
		float hill=smoothstep(145.,151.,v_obj_pos.x)*(1.-smoothstep(175.,178.,v_obj_pos.x));
		float verge=smoothstep(6.1,10.5,-v_obj_pos.z+patch*.6)*hill*(1.-smoothstep(10.61,11.,-v_obj_pos.z));
		earth*=mix(vec3(1.),vec3(.49,.64,.72),verge);
		ALBEDO=clamp(earth,vec3(.022),vec3(1.2));
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += shade_gouache_surface(
		ALBEDO, NORMAL, LIGHT, VIEW, ATTENUATION, v_ao, v_obj_pos, v_depth, 0.12, 0.0
	);
}
