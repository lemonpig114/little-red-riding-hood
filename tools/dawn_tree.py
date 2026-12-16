"""blender -b --factory-startup -P tools/dawn_tree.py
XY brush geometry in world pixels. Bottom centre less 26 px is ground.
"""
import bpy, random, math
import struct, base64
from math import sin,cos,pi,sqrt
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'godot_project/opening/art'
out.mkdir(exist_ok=True,parents=True)
r=random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=7
sc.cycles.filter_width=.9
sc.cycles.use_denoising=False
sc.view_settings.view_transform='Standard'
sc.render.film_transparent=True
sc.render.resolution_percentage=100
sc.render.image_settings.color_mode='RGBA'
bpy.ops.object.camera_add(location=(0,0,30))
cam=sc.camera=bpy.context.object
cam.data.type='ORTHO'
mat=bpy.data.materials.new('Gouache')
mat.use_nodes=True
nodes=mat.node_tree.nodes
emit=nodes.new('ShaderNodeEmission')
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Paint'
link=mat.node_tree.links.new
link(attr.outputs[0],emit.inputs[0])
link(emit.outputs[0],nodes.get('Material Output').inputs[0])
vs=[];fs=[];cs=[]
def vertex(x,y,z,c,t=1):
    vs.append((x*.01,y*.01,z*.01))
    cs.extend(min(1,max(0,a*t/255))**2.2 for a in c)
    cs.append(1.)
def render(name):
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.color_attributes.new(name='Paint',type='FLOAT_COLOR',domain='POINT').data.foreach_set('color',cs)
    m.materials.append(mat)
    ob=bpy.data.objects.new(name,m)
    sc.collection.objects.link(ob)
    vs.clear();fs.clear();cs.clear()
    sc.render.filepath=str(out/('tree_'+name+'.png'))
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.meshes.remove(m)
def mix(a,b,t):
    return tuple(x+(y-x)*max(0,min(t,1)) for x,y in zip(a,b))
def twig(x,y,X,Y,w,W,z,bow=0,white=False):
    n=max(4,int(math.hypot(X-x,Y-y)/6))
    N=14 if w>10 else 6
    streak=[r(.91,1.06) for i in range(N+1)]
    for j in range(n+1):
        t=j/n
        u=x+(X-x)*t+bow*sin(pi*t)+r(-1,1)*sin(pi*t)
        v=y+(Y-y)*t
        radius=(w+(W-w)*t)*(1+.04*sin(t*8))
        angle=math.atan2(-(X-x+bow*pi*cos(t*pi)),Y-y)
        nx,ny=cos(angle),sin(angle)
        notch=r(-1.5,1.5)
        dark=r(.2,.78) if r(0,1)<.29 else 1
        for i in range(N+1):
            a=(i/N-.5)*pi
            h=sin(a)
            br=.57-.48*h+.11*cos(a)
            c=mix((45,35,38),(137,94,60),br)
            if white:
                light=mix((87,80,77),(248,231,184),br)
                c=mix(c,light,min(1,radius/10,.42+v/220))
                if abs(h-notch)<.36:c=tuple(b*dark for b in c)
            d=radius*h
            k=len(vs)
            vertex(u+nx*d,v+ny*d+r(-.9,.9),z+radius*cos(a),c,r(.95,1.06)*streak[i])
            if i*j:fs.append((k-N-2,k-N-1,k,k-1))
buds=[]
def limb(points,z):
    # One unbroken loft from buttress to crown. Bark tracks its local tangent.
    rows=[]
    ps=points[:1]+points+points[-1:]
    for j in range(1,len(ps)-2):
        A,B,C,D=ps[j-1:j+3]
        n=int(math.dist(B,C)/2)+1
        for i in range(n):
            t=i/n
            rows.append([b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))) for a,b,c,d in zip(A,B,C,D)])
    rows.append(points[-1])
    N=48 if apple else 32
    grain=[r(-.17,.14) for _ in range(N+1)]
    centre=-2.
    for j,(x,y,w) in enumerate(rows):
        a,b,_=rows[max(0,j-1)]
        u,v,_=rows[min(len(rows)-1,j+1)]
        angle=math.atan2(a-u,v-b)
        if j%6==0:
            centre=r(-1.4,1.2)
            width=r(.11,.34)
            intensity=r(.38,.83)
        for i in range(N+1):
            t=(i/N-.5)*pi
            h=sin(t)
            g=grain[i]*(.78+.42*sin(.052*j+i))+r(-.038,.038)
            l=.49-.39*h+.13*cos(t)+.07*sin(j*.03)+.035*sin(i*2+j*.07)
            if apple:
                c=mix((40,30,38),(148,99,63),l)
                g+=.064*sin(j*.05+i*4)+.037*sin(j*.2+i*.5)
                grain[i]=max(-.26,min(.22,grain[i]*.973+r(-.043,.043)))
            else:
                c=mix((58,52,56),(250,239,207),l)
                c=mix((75,55,49),c,min(w/9,.35+y/236))
                g*=.56
                if abs(h-centre)<width and j%6<r(1.3,3.5):g-=intensity
            d=w*(h+.043*sin(j*.052+i*.19)+.01*sin(j*.17+i*.4))
            k=len(vs)
            vertex(x+cos(angle)*d,y+sin(angle)*d,z+w*cos(t),c,1+g)
            if i*j:fs.append((k-N-2,k-N-1,k,k-1))
def crown(x,y,z,count=6):
    for i in range(count):
        a=i*2*pi/count
        X=max(-349,min(349,x+cos(a)*r(40,76)))
        Y=min(height-138,y+sin(a)*r(35,65))
        buds.append((X,Y,z))
    buds.append((x,y,z))
leaves=[]
fruit=[]
def leaf(x,y,z,angle,L,w,col):
    leaves.append((z,x,y,angle,L*1.07,min(w*.85,L*.33),col))
def paint(x,y,z,angle,L,w,col):
    dx=sin(angle);dy=-cos(angle)
    k=len(vs)
    for t,b,s in [(0,0,.74),(.17,.67,.89),(.39,1,1.16),(.71,.7,1.09),(1,.11,1.02),
                  (.7,-.47,.82),(.43,-.91,.71),(.18,-.61,.67),(.4,.07,1.14)]:
        vertex(x+t*L*dx-b*w*dy,y+t*L*dy+b*w*dx,z+2*t+(3 if s==1.14 else 0),col,s)
    for i in range(8):fs.append((k+i,k+(i+1)%8,k+8))

def split_leaves(key, generator='dawn_tree.py'):
    # Resolve coverage once in depth order on a coarse screen grid. Only
    # exposed blades become animated geometry. Keep an opaque bed behind.
    cover=set()
    for x,y in fruit:
        cover.update((round(x/4)+i,round(y/4)+j) for i in range(-4,5) for j in range(-4,5))
    front=[]
    rng=random.Random(803)
    for z,x,y,a,L,w,col in sorted(leaves,reverse=True):
        dx,dy=sin(a),-cos(a)
        taps={(round((x+L*dx*t-w*dy*b)/4),round((y+L*dy*t+w*dx*b)/4))
            for t,b in ((.1,0),(.3,0),(.45,-.65),(.45,.65),(.5,0),(.7,0),(.92,0))}
        visible=len(taps-cover)>=len(taps)*.61
        if visible and rng.random()<.72:
            front.append((x,-y,L*dx,-L*dy,w,*[c/255 for c in col]))
        else:
            paint(x,y,z,a,L,w,col)
        for i in range(1,int(L),3):
            wid=w*(1-abs(2*i/L-1))
            for j in range(-int(wid),int(wid)+1,3):
                cover.add((round((x+i*dx-j*dy)/4),round((y+i*dy+j*dx)/4)))
    print(key,len(front),'moving leaves of',len(leaves))
    payload=b''.join(struct.pack('<8f',*f) for f in reversed(front))
    data=base64.b64encode(payload).decode()
    with (out/('tree_'+key+'_canopy.gd')).open('w',encoding='utf8') as dst:
        dst.write(f'# Generated by tools/{generator}. Root xy, tip vector xy, width, RGB.\nextends RefCounted\nconst DATA="')
        dst.write(data+'"\n')
def cluster(x,y,z):
    rad=r(55,92) if apple else r(42,76)
    hue=r(-.22,.1)+.17*(y/height-x/460)
    z+=r(0,160)
    def color(t):
        a=(25,49,41);b=(99,120,53);c=(225,211,100)
        if apple:b=(72,105,49);c=(191,178,71)
        t+=hue
        return mix(a,b,t*2) if t<.5 else mix(b,c,2*t-1)
    for i in range(int(rad*1.55)):
        theta=r(0,pi*2);dist=sqrt(r(0,1))
        u=cos(theta)*dist;v=sin(theta)*dist
        J=z+32*sqrt(1-dist**2)
        t=.39+.36*v-.24*u+r(-.13,.14)
        leaf(x+u*rad,y+v*rad*.75,J,r(-1.5,1.5),r(14,34),r(6,14),color(t))
    if apple and r(0,1)<.28:
        x+=r(-20,25);y-=42
        fruit.append((x,y))
        for i in range(14):
            a=i*pi/7;b=a+pi/7;k=len(vs)
            vertex(x-4,y+4,z+55,(255,164,59))
            for t in [a,b]:vertex(x+10*cos(t),y+11*sin(t),z+50,mix((118,43,27),(218,88,35),.4+.48*sin(t)))
            fs.append((k,k+1,k+2))
    if apple or r(0,1)>.47:return
    n=random.randint(9,19)
    X=x+r(-35,35);Y=y-10*n
    twig(x,y,X,Y,1,.3,z,0)
    for i in range(n):
        leaf(x+(X-x)*i/n,y-10*i,z+3,(-1)**i*r(.3,1.1),r(13,26),r(5,9),color(r(.15,.56)))
# Also used as a brush library by dawn_pasture_birch.py; importing it must not
# rebake the three shared species.
species = ['birch','twin','apple'] if __name__ == '__main__' else ()
for idx,name in enumerate(species):
    random.seed(517+idx)
    buds.clear()
    leaves.clear()
    fruit.clear()
    apple=idx==2
    height=900 if apple else 1536
    sc.render.resolution_x,sc.render.resolution_y=1024,height
    cam.location.y=(height/2-26)/100
    cam.data.ortho_scale=height/100
    if apple:
        limb([(0,-24,96),(-18,62,63),(-11,150,50),(24,261,48),(7,348,36),(-39,462,26),(4,574,17),(-40,702,3)],0)
        limb([(18,231,36),(66,309,31),(161,352,23),(215,414,17),(276,532,3)],-7)
        limb([(18,320,34),(-36,376,30),(-152,410,24),(-190,481,16),(-265,540,2)],-8)
        limb([(156,353,16),(149,440,11),(98,557,3)],-14)
        limb([(-148,414,16),(-121,501,11),(-168,612,2)],-14)
        for x,y in [(-265,513),(-172,614),(-97,538),(-22,700),(112,619),(124,482),(254,500),(307,448),(-289,440),(0,538),(41,434)]:
            crown(x,y,8)
    else:
        for side in ([-1,1] if idx else [1]):
            h=1340 if not idx else (1280 if side<0 else 1050)
            def centre(t):
                return side*(20+t*158+19*sin(t*9)) if idx else 36*sin(t*6)-78*t
            path=[(centre(i/8),i*h/8-14,((49 if not idx else 33)*(1-i/8)+4)*(1.36 if i==0 else 1)) for i in range(9)]
            limb(path,side*10)
            crown(centre(1),h,15)
            for i in range(5 if not idx else 4):
                p=.30+.118*i+r(-.03,.03)
                d=(-1)**i*side
                x=centre(p);y=p*h-14
                span=d*r(230,340)*(1-.072*i)
                if idx and d!=side:span*=.55
                X=max(-325,min(325,x+span))
                Y=y+r(205,310)
                w=(16 if not idx else 11)*(1-.12*i)
                limb([(x,y,w),(x+(X-x)*.28,y+83,w*.78),(x+(X-x)*.74,y+135,w*.5),(X,Y,1)],side*10-7)
                crown(X,Y,20,7)
                crown(x+(X-x)*.71,y+145,15,4)
                crown(centre(p+.18),y+h*.18,2,3)
    render(name)
    for x,y,z in buds:cluster(x,y,z)
    if name=="birch":cluster(-85,1325,0)
    split_leaves(name)
    render(name+'_leaf')




