shader_type canvas_item;
#include "res://opening/gouache.gdshaderinc"
#include "res://opening/sunset_ink.gdshaderinc"
void fragment(){
	COLOR.rgb = gouache(COLOR.rgb, UV / TEXTURE_PIXEL_SIZE);
	if(evening_light>0.){
		float l=dot(COLOR.rgb,vec3(.24,.66,.10));
		float face=smoothstep(-.10,.10,(.5-UV.x)*solar_ray.x);
		vec3 gold=COLOR.rgb*mix(vec3(.82,.68,.64),vec3(1.24,.94,.66),face)+vec3(.28,.121,.018)*face;
		COLOR.rgb=mix(COLOR.rgb,gold,evening_light*smoothstep(.12,.75,l));
	}
}
