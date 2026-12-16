"""Blender 5.2 -b --factory-startup -P tools/dawn_house.py. Orthographic painted miniature, in screen pixels."""
import bpy, math, random, sys
from pathlib import Path
from math import pi, sin, cos, hypot
out=Path(__file__).resolve().parents[1]/'godot_project/opening/art'
out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=12
s.cycles.use_denoising=False
s.view_settings.view_transform='Standard'
s.render.film_transparent=True
s.render.resolution_percentage=100
s.render.image_settings.color_mode='RGBA'
bpy.ops.object.camera_add(location=(0,-4.1,40))
s.camera=bpy.context.object
s.camera.data.type='ORTHO'
mat=bpy.data.materials.new('Morning gouache')
mat.use_nodes=True
nodes=mat.node_tree.nodes
emit=nodes.new('ShaderNodeEmission')
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Tint'
link=mat.node_tree.links.new
mix=nodes.new('ShaderNodeMixRGB')
mix.blend_type='MULTIPLY'
mix.inputs[0].default_value=.48
noise=nodes.new('ShaderNodeTexNoise')
noise.inputs['Scale'].default_value=6.8
noise.inputs['Detail'].default_value=4
noise.inputs['Roughness'].default_value=.7
link(nodes.new('ShaderNodeTexCoord').outputs['Object'],noise.inputs[0])
paper=nodes.new('ShaderNodeTexNoise')
paper.inputs['Scale'].default_value=77
paper.inputs['Detail'].default_value=2
link(nodes.new('ShaderNodeTexCoord').outputs['Object'],paper.inputs[0])
wash=nodes.new('ShaderNodeMixRGB')
wash.blend_type='ADD'
wash.inputs[0].default_value=.63
link(noise.outputs[0],wash.inputs[1])
link(paper.outputs[0],wash.inputs[2])
tones=nodes.new('ShaderNodeValToRGB')
tones.color_ramp.elements[0].position=.45
tones.color_ramp.elements[1].position=1.
link(wash.outputs[0],tones.inputs[0])
link(tones.outputs[0],mix.inputs[2])
link(attr.outputs[0],mix.inputs[1])
link(mix.outputs[0],emit.inputs[0])
link(emit.outputs[0],nodes.get('Material Output').inputs[0])
vs=[];fs=[];cs=[]
random.seed(223)
detail=random.Random(418)
rr=detail.uniform
r=random.uniform
ch=random.choice
wood=0x6c4436; dark=0x352634; gold=0xd59548; wall=0xf6dfa9
def shade(c,a=1):
    if type(c)==int:c=((c>>16)&255,(c>>8)&255,c&255)
    return tuple(v*a+max(0,1-a)*g for v,g in zip(c,(13,13,28)))
def poly(ps,z,c,lights=None):
    fs.append(tuple(range(len(vs),len(vs)+len(ps))))
    for i,(x,y) in enumerate(ps):
        vs.append((x/100,y/100,z/100))
        cs.extend((max(0,t/255)**2.2 for t in shade(c,lights[i] if lights else 1)))
        cs.append(1.)
def rect(x,y,w,h,z,c,a=1,b=.85):
    poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],z,c,[b,b*.94,a*.94,a])
def disc(x,y,w,h,z,c,n=12):
    poly([(x+w*cos(i*pi*2/n),y+h*sin(i*pi*2/n)) for i in range(n)],z,c,[1-.19*cos(i*pi*2/n)+.25*sin(i*pi*2/n) for i in range(n)])
def timber(x,y,u,v,w,z,c=wood):
    l=hypot(u-x,v-y)
    dx,dy=(v-y)*w/l,(x-u)*w/l
    def pt(t,a):return (x+(u-x)*t+a*dx,y+(v-y)*t+a*dy)
    for i,(a,b) in enumerate(zip([-.5,-.41,.33],[-.41,.33,.5])):
        poly([pt(0,a),pt(1,a),pt(1,b),pt(0,b)],z,c,[1.42,1.25,1.09,.99] if i==0 else [1.1,.94,.8,.93] if i==1 else [.62,.57,.48,.52])
    for i in range(int(w*.32)):
        a=r(-.4,.29); t=r(0,.87); k=r(t,1)
        poly([pt(t,a),pt(k,a+.018),pt((t+k)/2,a+r(.02,.1))],z+.02,shade(c,r(.63,1.22)))
    if w>11 and l>20:
        for j in range(int(l*w/185)):
            a=rr(-.38,.30); b=rr(0,.91); e=min(.99,b+rr(10,90)/l)
            mid=rr(-.06,.06)+a
            poly([pt(b,a),pt((b+e)*.5,mid),pt(e,a),pt((b+e)*.5,mid+rr(.018,.062))],z+.06,shade(c,rr(.49,1.34)))
        if l>95:
            for j in range(1+int(l/160)):
                a=rr(-.2,.12); b=rr(.12,.88)
                for rad,tone in [(1,.6),(.74,1.2),(.49,.49)]:
                    poly([pt(b+rad*7*cos(m*pi/6)/l,a+rad*.11*sin(m*pi/6)) for m in range(12)],z+.16-.08*rad,shade(c,tone))
def brick(x,y,w,h,z,c):
    a=r(2,6)
    ps=[(x+a,y),(x+w-3,y),(x+w,y+5),(x+w,y+h-a),(x+w-a,y+h),(x+3,y+h),(x,y+h-4),(x,y+a)]
    poly(ps,z,c,[.56,.52,.69,.77,.96,1.31,1.12,.95])
    poly([(x+4,y+h-4),(x+w-a,y+h-3),(x+w-4,y+5),(x+5,y+6)],z+.01,c,[1.14,.95,.81,.96])
    for j in range(int(w*h/122)):
        X=x+rr(5,w-9);Y=y+rr(5,h-5)
        L=rr(1,5)
        poly([(X,Y),(X+L,Y+rr(0,2)),(X+L*.6,Y-rr(.4,2))],z+.06,shade(c,rr(.52,1.33)))
def tile(x,y,w,h,z):
    c=shade(ch([0xaa5840,0x834136,0x984937,0xb06443,0x8a4333]),1-x*.00019)
    y+=r(-3,3)
    k=rr(-1,2)
    edge=[(x+.6,y+6+k),(x+.21*w,y+3),(x+.49*w,y+rr(0,3)),(x+.84*w,y+2-k),(x+w-.4,y+5)]
    poly(edge+[(x+w,y+h),(x,y+h)],z,dark)
    for j in range(4):
        a,b=edge[j:j+2]
        X,Y=a;u,v=b
        light=[1.14,1.18,1.,.9,.71]
        poly([(X,Y+4),(u,v+4),(u,y+h),(X,y+h)],z+.04,c,[light[j],light[j+1],.34,.45])
        poly([a,b,(u,v+4),(X,Y+4)],z+.05,c,[.46,.51,.82,1.02])
    poly([(x+1,y+9+k),(x+3,y+8+k),(x+3,y+h)],z+.11,shade(c,1.4))
    poly([(x+3,y+8+k),(x+w*.52,y+6),(x+w*.28,y+8)],z+.12,shade(c,1.3))
    for j in range(7):
        X=x+rr(4,w-5);Y=y+rr(11,25)
        poly([(X,Y),(X+rr(.5,2),Y+1),(X+rr(-2,2),Y+rr(1,7))],z+.14,shade(c,rr(.52,1.28)))
    if rr(0,1)<.17:
        X=x+rr(.31,.65)*w
        poly([(X,y+5),(X+4,y+12),(X+1,y+18),(X+5,y+12),(X+2,y+5)],z+.15,shade(c,.42))
def foliage(x,y,w,h,z,flowers=False):
    for i in range(int(w*h/33)):
        a=r(0,pi*2); q=r(0,1)**.5
        X=x+cos(a)*w*q; Y=y+sin(a)*h*q
        L=r(8,22); b=a+r(-.8,.8)
        u,v=L*cos(b),L*sin(b)
        poly([(X,Y),(X+u*.36-v*.32,Y+v*.36+u*.32),(X+u,Y+v),(X+u*.44+v*.27,Y+v*.44-u*.27)],z+i*.001,shade(ch([0x718039,0x525f30,0x707733,0x526139]),1+.46*sin(a)*q),[.52,.85,1.55,.68])
    if flowers:
        for i in range(int(w/6)):
            X=x+r(-w,w);Y=y+r(-h*.3,h)
            c=ch([0xfff4c5,0xffedcd,0xdb5343,0xdc7059])
            for a in range(5):disc(X+4*cos(1.26*a),Y+4*sin(1.26*a),3,4,z+.7,c,6)
            disc(X,Y,2.5,2.5,z+.75,gold)
cutouts=[]
def opening(x,y,w,h,z):
    cutouts.append(len(fs))
    rect(x,y,w,h,z,0)
def window(x,y,w,h,z):
    if y<400:
        rect(x-w/2-59,y-14,w+132,h+11,z-.5,0xab895e)
        poly([(x-w*.59,y-30),(x+w*.59,y-30),(x+w*.76,y-63),(x-w*.47,y-63)],z-.3,0xc99e6a,[.67,.66,.88,.9])
    rect(x-w/2-14,y-12,w+28,h+24,z,dark)
    opening(x-w/2,y,w,h,z+1)
    for side in [1,-1]:
        for i in range(4):
            X=x+side*(w/2-i*w*.055)
            poly([(X,y+h-1),(X-side*8,y+h-1),(X+side*i*4-4*side,y+h*.36),(X,y),(X+side*6,y),(X+side*i*4+3*side,y+h*.36)],z+2.4,shade(0xffe5b6,r(.7,1.05)),[.6,.9,.82,.85,.6,.93])
    for X in [x-w/2,x,x+w/2]:timber(X,y-5,X,y+h+5,10,z+3)
    for Y in [y,y+h,y+h*.65]:timber(x-w/2-8,Y,x+w/2+8,Y,9,z+4)
    for side in [-1,1]:
        X=x+side*(w/2+36)
        for i in range(4):timber(X-18+i*12,y,X-18+i*12,y+h,12,z+4,shade(0x527276,r(.8,1.1)))
        for Y in [y+16,y+h-16]:timber(X-25,Y,X+25,Y,8,z+5,0x34494b)
        timber(X-19,y+20,X+19,y+h-20,7,z+5,0x46605c)
    timber(x-w*.66,y-15,x+w*.66,y-15,24,z+7)
    timber(x-w*.59,y-33,x+w*.59,y-33,19,z+7,0x966245)
    foliage(x,y,w*.56,19,z+8,True)
    for X in [x-w*.43,x+w*.36]:
        for j in range(5):foliage(X+5*sin(j),y-j*10,14-j*2,12,z+9+j)
parts=[]
def part(label):
    parts.append((label,len(vs),len(fs)))

def render(name,w,h,y):
    if '--source' in sys.argv:
        export_parts()
        return
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.color_attributes.new(name="Tint",type="FLOAT_COLOR",domain="POINT").data.foreach_set('color',cs)
    m.materials.append(mat)
    if cutouts:
        void=bpy.data.materials.new('Open into kitchen')
        void.use_nodes=True
        tree=void.node_tree
        tree.links.new(tree.nodes.new('ShaderNodeHoldout').outputs[0],tree.nodes.get('Material Output').inputs[0])
        m.materials.append(void)
        for index in cutouts:m.polygons[index].material_index=1
        cutouts.clear()
    ob=bpy.data.objects.new(name,m)
    s.collection.objects.link(ob)
    s.camera.location.y=y/100
    s.camera.data.ortho_scale=max(w,h)/100
    s.render.resolution_x,s.render.resolution_y=w,h
    s.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
    ob.hide_render=True
    vs.clear();fs.clear();cs.clear()
def export_parts():
    # Each polygon owns its vertices, including the oblique side wall.
    limits=parts+[('',len(vs),len(fs))]
    for (label,start,first),(_,end,last) in zip(limits,limits[1:]):
        m=bpy.data.meshes.new(label)
        m.from_pydata(vs[start:end],[],[tuple(i-start for i in f) for f in fs[first:last]])
        m.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT').data.foreach_set('color',cs[start*4:end*4])
        m.materials.append(mat)
        ob=bpy.data.objects.new(label,m)
        s.collection.objects.link(ob)
        if label=='门扇':
            for v in m.vertices:v.co.x+=.76
            ob.location=(-.76,0,.205)
        for i in cutouts:
            if first<=i<last:
                pane(m,i-first,label=='右侧墙与侧窗',label=='门廊')
    vs.clear();fs.clear();cs.clear();cutouts.clear();parts.clear()

def pane(m,index,side,door):
    # Embedded still of the same room for Blender; runtime parallax lives in Godot.
    glass=bpy.data.materials.new('门厅' if door else '窗内景')
    glass.use_nodes=True
    nt=glass.node_tree
    tex=nt.nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(out/('room_side.png' if side else 'room_front.png')),check_existing=True)
    tex.location=(-600,200)
    emitter=nt.nodes.new('ShaderNodeEmission')
    emitter.location=(0,200)
    nt.links.new(tex.outputs[0],emitter.inputs[0])
    nt.links.new(emitter.outputs[0],nt.nodes.get('Material Output').inputs[0])
    m.materials.append(glass)
    poly=m.polygons[index]
    poly.material_index=len(m.materials)-1
    uv=m.uv_layers.active or m.uv_layers.new()
    for j in poly.loop_indices:
        k=m.loops[j].vertex_index
        x,y,z=m.vertices[k].co*100
        if side:
            u=(x-569.71)/.32
            pos=((80+u)/720,1-(430-y+.082*u)/440)
        else:pos=((720+x)/1440,1-(690-y)/720)
        uv.data[j].uv=pos
        m.color_attributes['Tint'].data[k].color=(.18,.1,.055,1) if door else (.14,.25,.3,1)

# Fieldstone foundation and chimney
part('烟囱')
poly([(-340,455),(-340,771),(-308,783),(-308,462)],-8,0x643934)
for i in range(9):
    poly([(-340,458+i*34),(-309,468+i*34),(-309,501+i*34),(-340,491+i*34)],-7,0x754539,[.8,.61,.86,1])
poly([(-330,759),(-298,771),(-298,799),(-330,788)],-7,0x653a33)
poly([(-455,787),(-325,787),(-298,799),(-429,799)],-7,0xad7453)
rect(-442,450,104,322,-6,dark)
for i in range(9):
    for j in range(2):brick(-442+j*52,458+i*34,51,34,-5,shade(0xb27a58,r(.72,1.16)))
brick(-455,758,130,30,-4,0x89533d)
brick(-450,740,120,16,-4,0x653f3b)
part('正墙与石基')
rect(-591,-25,1160,490,0,wall,.6,.87)
rect(-591,85,1160,205,1,wall,1.05,.88)
rect(-591,290,1160,103,1,wall,.23,1.05)
for x in [-575,-185,175,552]:
    rect(x+6,90,25,267,2,0xb8895e,.38,1.16)
for j in range(1600):
    x=rr(-580,560);y=rr(92,346);a=rr(1,6)
    poly([(x,y),(x+a,y+.8),(x+.4*a,y+rr(1.1,3))],2.02,shade(wall,rr(.73,1.06)*min(1,1-(y-290)*.008)))
rect(-592,-32,1162,120,2,dark)
for i in range(3):
    joints=[-594]+[-594+j*83+rr(-11,11)+(28 if i==1 else 0) for j in range(1,14)]+[568]
    for a,b in zip(joints,joints[1:]):brick(a,-31+i*40,b-a-1,39,3,shade(0x877971,r(.73,1.2)))
part('正面木构')
for X in [-575,-185,175,552]:
    timber(X,65,X,423,32,5)
    for d in [-1,1]:
        if -590<X+d*115<570:timber(X,238,X+d*115,368,21,4)
for Y in (87,357,388):timber(-598,Y,576,Y,22,6)
part('左花窗')
window(-370,153,146,151,9)
part('右花窗')
window(362,153,144,137,9)
part('右侧墙与侧窗')
# Extrude 5.6 units back from the front corner. Oblique orthographic
# projection keeps the sill and door in the original pixel coordinates.
def extrude(start):
    for i in range(start,len(vs)):
        d,y,z=vs[i]
        vs[i]=(5.68+d*.32+z*.19,y+d*.082,-d+z-.4)
        for j in range(3):cs[i*4+j]*=(.59,.60,.70)[j]
start=len(vs)
rect(-8,-32,570,420,0,wall,.53,.93)
poly([(0,377),(280,654),(560,377)],0,wall,[.77,.5,.79])
rect(0,-32,560,120,1,dark)
for row in range(3):
    for col in range(7):
        brick(col*80,-31+40*row,79,39,2,shade(0x857772,r(.75,1.14)))
for X in (8,280,548):
    timber(X,75,X,380,25,3)
for Y in (86,356,380):timber(0,Y,560,Y,22,5)
timber(278,379,278,635,22,3)
for sign in [-1,1]:
    timber(280,390,280+sign*115,489,19,3)
    timber(280,244,280+sign*91,353,21,3)
    window(280+sign*130,157,112,130,8)
extrude(start)
# Slate fascia follows both slopes of the end gable.
part('山墙封檐')
poly([(558,372),(659,666),(766,414),(746,414)],-10,0x8e704e,[.42,.54,.55,.54])
for sign in [-1,1]:
    timber(659,672,659+sign*119,387+sign*24,31,.42,0x46282b)
    timber(659,675,659+sign*119,398+sign*24,13,.46,0x8c412c)
for i in range(6):timber(639+i*9,456+i*2,639+i*9,522+i*2,6,-.5,0x442927)
# Curving tiled eaves
part('主屋瓦与檐梁')
timber(-625,389,562,389,34,24,0x422824)
for X in range(-595,553,86):
    brick(X,353,22,25,24.1,0x624135)
start=len(vs)
rect(-636,389,1248,250,25,dark)
for i in range(9):
    for j in range(31):
        x=-647+j*41+(i%2)*16
        tile(x,363+i*31+27*(x/630)**2,41,47,26+i)
for j in range(30):
    X=-649+j*43
    Y=642+23*((j-14)/14)**2
    brick(X,Y-5,46,23,37+j*.025,shade(0xa65239,rr(.85,1.14)))
    timber(X+3,Y+14,X+40,Y+14,4,38.5,0xc77a4f)
for i in range(start,len(vs)):
    x,y,z=vs[i]
    t=min(1,max(0,(y-3.9)/2.77))
    vs[i]=(min(max(-6.46,x-.18)+.92*t,5.40+1.19*t),y,z-.077*t)
    # Cool cast shade downwind of the dormer.
    edge=x-(3.09-1.93*t)
    for chn in range(3):
        cs[i*4+chn]*=.38+.62*min(1,max(0,edge/.62)) if x>0 else 1
# Roof side visible along the projecting front dormer.
part('阁楼山花')
poly([(0,750),(119,668),(305,397),(246,376)],39,0x6f3027,[1,.79,.55,.83])
for i in range(9):
    t=i/9
    timber(249*t,752-377*t,116+185*t,667-271*t,8,39.2,0x9e5037)
# Gable
poly([(-234,370),(0,752),(234,370)],40,wall,[1,.49,.77])
for X in [-154,-100,0,100,154]:timber(X,366,X,730-abs(X)*1.56,18,41)
timber(-243,382,241,382,32,42)
timber(-220,362,230,362,13,42.1,0x40252a)
for x in range(-193,211,64):
    disc(x,381,4,4,43,0x38232a)
    disc(x,382,2,2,43.1,0xa2754e)
part('阁楼花窗')
window(0,450,90,108,44)
part('阁楼顶梁')
for side in [-1,1]:
    for j in range(8):
        x=side*(j*32);u=side*((j+1)*32)
        y=762-j*50-18*sin(j*.43);v=762-(j+1)*50-18*sin((j+1)*.43)
        timber(x-side*2,y+3,u+side*2,v-3,58,65,0x793729)
        timber(x-side*2,y-12,u+side*2,v-18,32,66,0x5e392f)
        timber(x+side*11,y+11,u+side*15,v+5,19,67,shade(0xa54b2e,r(.87,1.19)))
        disc(x,y-16,4,4,68,dark)
        disc(x-1,y-15,2.3,2.3,68.1,0xae7954)
brick(-26,743,52,33,69,0xb65838)
disc(0,748,7,7,70,gold)
# Entry
part('门廊')
rect(-154,294,303,37,21,dark)
opening(-76,-6,152,269,20)
for X in [-90,90]:
    timber(X,-1,X,283,29,21,0x684333)
    brick(X-21,-8,42,46,22,0x908477)
    timber(X,222,X*1.53,288,15,22)
timber(-139,278,139,278,33,23)
for i in range(2):
    for j in range(9): tile(-155+j*34,280+i*22,34,37,24+i)
timber(-156,338,151,338,12,26,0x57342b)
for X in [-89,89]:disc(X,274,4,4,27,gold)
part('攀藤与花丛')
for X in [-558,549,-175]:
    for i in range(19):
        foliage(X+17*sin(i*.55),354-i*14,30-i*.89,19,72+i)
    foliage(X,366,75,23,96,True)
for X in [-591,-477,488,562,199,-208]:
    foliage(X,6,53,35,100,True)
# Hanging brass porch lantern
part('门灯')
timber(173,256,127,256,6,104,dark)
disc(130,244,10,13,105,dark)
rect(114,195,32,42,106,dark)
rect(118,199,24,34,107,0xffbc53,1.16,.92)
timber(130,196,130,234,3,108,wood)
poly([(108,232),(130,248),(152,232)],109,wood,[1.6,1,.68])
disc(130,192,8,5,110,gold)
# The path drops below the doorstep on the garden side.
part('沿坡石基')
state=random.getstate()
rect(70,-139,498,108,1,dark)
for row in range(2):
    for col in range(6):
        brick(70+83*col,-71-row*40,82,39,3,shade(0x776a64,r(.7,1.02)))
start=len(vs)
rect(0,-139,560,108,1,dark)
for row in range(3):
    for col in range(7):
        brick(80*col,-71-row*40,79,39,2,shade(0x746664,r(.72,1.02)))
extrude(start)
for x in range(348,750,44):
    foliage(x,r(-68,-53),41,r(21,38),92,x%3==0)
random.setstate(state)
render('house',1800,1000,360)
# Door leaf
part('门扇')
rect(-76,-2,152,264,0,dark)
for i in range(9):
    X=-67.5+i*16.9
    timber(X,1,X,258,16.6,1,shade(0x855339,r(.84,1.08)))
for y in [30,230]:
    timber(-76,y,76,y,19,2,wood)
    timber(-76,y,2,y,9,3,dark)
    for X in [-65,-36,0]:disc(X,y,3,3,4,gold)
for y in [30,230]:
    poly([(0,y-5),(11,y-8),(21,y),(11,y+8),(0,y+5)],3,dark)
    disc(10,y+1,2,2,4,gold)
disc(52,115,15,23,5,dark)
disc(52,116,10,10,6,gold)
disc(49,120,3,3,7,0xffde93)
disc(52,101,2,3,7,0xb48859)
render('house_door',152,260,130)

if '--source' in sys.argv:
    folder=Path(__file__).resolve().parents[1]/'exports/dawn'
    s.name='01 木屋外观'
    s.camera.name='实机正交取景'
    s.camera.location.y=3.6
    s.camera.data.ortho_scale=18
    s.render.resolution_x,s.render.resolution_y=1800,1000
    s.render.filepath='//cottage.png'
    with bpy.data.libraries.load(str(folder/'kitchen.blend'),link=False) as (src,dst):
        dst.scenes=src.scenes
    dst.scenes[0].name='02 室内剖面'
    bpy.context.window.scene=s
    bpy.ops.object.select_all(action='DESELECT')
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            view=area.spaces.active
            view.region_3d.view_perspective='CAMERA'
            view.shading.light='FLAT'
            view.shading.color_type='VERTEX'
            view.overlay.show_overlays=False
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/'cottage.blend'))



