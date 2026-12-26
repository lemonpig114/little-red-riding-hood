shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
void vertex() {
    // Each UV is the buried root, including the two halves of a seed spike.
    vec2 local=VERTEX-UV;
    float h=clamp(-local.y/97.,0.,1.4);
    float wind=breeze(UV,.11);
    VERTEX.x+=(9.9*wind+1.32*sin(seconds*3.-UV.x*.031))*h*h;
    VERTEX.y+=wind*h*h*1.9;
}
