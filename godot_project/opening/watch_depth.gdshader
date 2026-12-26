shader_type canvas_item;
render_mode unshaded;
uniform float age;

float hash(float x){return fract(sin(x*93.17)*1846.43);}
float band(float x,float width){
    return 1.-smoothstep(width,width+.0025,abs(x));
}
void fragment(){
    vec2 p=(UV-.5)*vec2(2.,1.125);
    p.y-=.036;
    float r=max(.002,length(p));
    float a=atan(p.y,p.x)/TAU;
    float wake=smoothstep(.26,2.2,age);
    float drive=smoothstep(1.,4.56,age);
    float strike=smoothstep(4.49,4.64,age);
    float fly=smoothstep(4.51,5.31,age);
    float z=log(r);
    float travel=.19*age+.047*age*age*age+2.6*fly;
    float spin=a+.017*travel+.076*z*drive;
    vec3 brass=vec3(1.,.59,.235);
    vec3 blue=vec3(.31,.57,.8);
    vec3 glow=mix(vec3(.65,.135,.058),brass,drive);
    float smoke=.5+.25*sin(TAU*spin*7.+sin(z*5.-travel))+.25*cos(19.*TAU*spin-travel);
    vec3 c=(blue*.095+glow*.082)*exp(-r*2.)*(.46+smoke)*wake;
    // Project the engraved minute scales through successively nearer planes.
    for(int i=0;i<4;i++){
        float j=float(i);
        float f=fract(.32*travel+j*.25);
        float radius=.105*exp(2.59*f);
        float dist=r-radius;
        float angle=a+(.5-mod(j,2.))*(.08*travel+j*.29);
        float minute=abs(fract(60.*angle+.5)-.5);
        float hour=abs(fract(12.*angle+.5)-.5);
        float mark=1.-smoothstep(.021,.021+.018/max(.16,r),minute);
        float big=1.-smoothstep(.016,.025,hour);
        float cuts=band(dist+.047*radius,.027*radius)*mark+
                   band(dist+.084*radius,.063*radius)*big;
        float engraving=band(dist,.0009)+.37*band(dist+.018*radius,.0006)
                  +.28*band(dist+.153*radius,.001)+cuts;
        float sector=.12+.88*pow(.5+.5*sin(TAU*(angle*3.+j*.74)),3.);
        float strength=sin(PI*f)*sector*(.37+.63*drive)*wake;
        c+=mix(brass,blue,mod(j,2.)*.74)*strength*(.95*engraving+.21*exp(-abs(dist)*66.));
    }
    // Fine radial filaments, in two counter-rotating layers.
    for(int i=0;i<2;i++){
        float j=float(i);
        float h=fract(spin+.012*j*travel)*(251.+j*132.);
        float seed=hash(floor(h));
        float edge=abs(fract(h)-.5);
        float path=fract(.3*z-.42*travel+seed*4.);
        float line=(1.-smoothstep(.012,.126,edge))*smoothstep(.60,.97,path);
        c+=mix(blue,brass,seed)*line*seed*seed*drive*(.95+fly)*smoothstep(.12,.36,r);
    }
    c*=1.47-.54*smoothstep(.38,1.16,r);
    // Dawn opens at the pivot, overtakes the dial and fills the frame.
    c+=glow*exp(-abs(r-1.44*fly)*19.)*strike;
    c+=brass*.61*strike*exp(-abs(p.y)*39.-r*2.);
    float sun=1.-smoothstep(1.53*fly-.28,1.53*fly+.14,r);
    c=mix(c,vec3(1.,.884,.69),sun*strike);
    COLOR=vec4(c,1.);
}
