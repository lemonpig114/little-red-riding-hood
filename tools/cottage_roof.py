"""Physical pitched roof for the dawn house. Dimensions are in scene metres."""
from math import sin, cos, pi
import random
import bpy
from mathutils import Vector

def build():
    rng=random.Random(1405)
    roof=bpy.data.collections.new("赤陶屋顶")
    bpy.context.scene.collection.children.link(roof)
    def group(name):
        c=bpy.data.collections.new(name)
        roof.children.link(c)
        return c
    deck=group("椽木与檐板")
    tiles=group("双坡瓦")
    dorm=group("老虎窗")
    clay=group("老虎窗瓦")
    flue=group("砖砌烟囱")
    def mat(name,code,rough=.79):
        m=bpy.data.materials.new(name)
        m.use_nodes=True
        rgb=tuple((k/255.)**2.2 for k in bytes.fromhex(code))+(1.,)
        m.diffuse_color=rgb
        bs=m.node_tree.nodes.get("Principled BSDF")
        bs.inputs['Base Color'].default_value=rgb
        bs.inputs['Roughness'].default_value=rough
        return m
    w=mat("深胡桃木","57332a")
    edge=mat("檐边木","895138")
    dark=mat("屋面板","502d28")
    roofmat=[mat("窑烧红瓦",c) for c in ("bb573b","af4d38","b6553c","b95034","a94931","c76443","97422f","c05436","b95438")]
    for m in roofmat:
        n=m.node_tree.nodes
        l=m.node_tree.links.new
        tex=n.new('ShaderNodeTexNoise')
        tex.inputs['Scale'].default_value=5
        tex.inputs['Detail'].default_value=4
        ramp=n.new('ShaderNodeValToRGB')
        for i,v in enumerate((.56,1.22)):
            ramp.color_ramp.elements[i].color=tuple(a*v for a in m.diffuse_color[:3])+(1.,)
        l(tex.outputs['Fac'],ramp.inputs[0])
        l(ramp.outputs[0],n.get("Principled BSDF").inputs['Base Color'])
    plaster=mat("阁楼灰泥","f6d6a1")
    curtain=mat("白棉布","fff0cd")
    teal=mat("百叶窗","467377")
    brass=mat("铜饰","c79b4f",.38)
    glass=mat("玻璃","668b8d",.21)
    gs=glass.node_tree.nodes.get("Principled BSDF")
    gs.inputs['Transmission Weight'].default_value=.61
    gs.inputs['IOR'].default_value=1.42
    slate=mat("烟道","291e24")
    def mesh(c,name,v,f,m,bevel=0):
        ctr=sum((Vector(p) for p in v),Vector())/len(v)
        me=bpy.data.meshes.new(name)
        me.from_pydata([Vector(p)-ctr for p in v],[],f)
        me.materials.append(m)
        ob=bpy.data.objects.new(name,me)
        ob.location=ctr
        c.objects.link(ob)
        if bevel:
            md=ob.modifiers.new('边缘','BEVEL')
            md.width=bevel
            md.segments=2
        return ob
    def prism(c,name,base,step,m,b=0):
        N=len(base)
        if sum((Vector(a).cross(Vector(d)).dot(Vector(step)) for a,d in zip(base,base[1:]+base[:1])))<0:
            base=base[::-1]
        fs=[tuple(reversed(range(N))),tuple(range(N,2*N))]
        fs.extend((i,(i+1)%N,N+(i+1)%N,N+i) for i in range(N))
        return mesh(c,name,base+[Vector(p)+Vector(step) for p in base],fs,m,b)
    def box(c,label,x,y,z,a,b,h,m,bevel=.009):
        return prism(c,label,[(x+u*a/2,y+v*b/2,z-h/2) for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]],(0,0,h),m,bevel)
    def strut(c,p,q,a,b,m,label="檐梁"):
        p,q=Vector(p),Vector(q)
        ob=box(c,label,*((p+q)/2),a,b,(q-p).length,m,.012)
        ob.rotation_mode='QUATERNION'
        ob.rotation_quaternion=(q-p).to_track_quat('Z','Y')
    k=2.9/2.8
    tilt=.6/3.15
    g=1.845
    def main(y):return 6.75-k*abs(y-2.8)
    def loft(x,y):return 6.75+(2.8-y)*tilt-g*abs(x)
    # x coordinate of the valley at a particular y
    def valley(y):return (2.8-y)*(tilt+k)/g
    X=6.38
    e=-.44
    de=-.69
    # flat clipping region is expressed in the roof's own two axes, then
    # projected onto a real pitched solid. The far end of each tile is tucked
    # under the next one, with a raised, eased lip at the low end.
    def face(label,points,zfunc):
        prism(deck,label,[(x,y,zfunc(x,y)-.035) for x,y in points],(0,0,.102),dark)
    face("北坡", [(-X,2.8),(X,2.8),(X,5.6-e),(-X,5.6-e)],lambda x,y:main(y))
    for s in (-1,1):
        pts=[(valley(e),e),(X,e),(X,2.8),(0,2.8)]
        face("南坡",[(s*x,y) for x,y in pts[::s]],lambda x,y:main(y))
        pts=[(0,de),(valley(de),de),(0,2.8)]
        face("斜谷",[(s*x,y) for x,y in pts[::s]],loft)
    def clip(pts,func):
        out=[]
        for i,p in enumerate(pts):
            a=pts[i-1]
            b=func(*a);d=func(*p)
            if (b<0)!=(d<0):
                out.append(tuple(x+(y-x)*(b/(b-d)) for x,y in zip(a,p)))
            if d>=0:out.append(p)
        return out
    def shingle(c,pts,project,bottom,tall):
        if len(pts)<3:return
        if sum(u*pts[(i+1)%len(pts)][1]-v*pts[(i+1)%len(pts)][0] for i,(u,v) in enumerate(pts))<.007:return
        z=rng.uniform(.119,.14)
        base=[]
        for u,v in pts:
            x,y,h=project(u,v)
            base.append((x,y,h+z-.068*(v-bottom)/tall))
        # Chamfered edges, closed body and an extra bevel along the exposed lip
        prism(c,"陶瓦",base,(0,0,.058),rng.choice(roofmat),.009)
    def panel(c,width0,width1,low,high,cols,rows,project,trim=None):
        w=(width1-width0)/cols
        d=(high-low)/rows
        for i in range(rows):
            for j in range(cols+1):
                a=width0+(j-.5*(i%2))*w
                l=max(a,width0)+.003
                r=min(a+w,width1)-.003
                if r-l<.07:continue
                v=low+i*d+rng.uniform(-.014,.014)
                end=min(v+d*1.32,high+.012)
                pts=[(l,v+.038),(l+.039,v+.009),((l+r)/2,v),(r-.032,v+.011),(r,v+.032),(r,end),(l,end)]
                if trim:pts=clip(pts,trim)
                shingle(c,pts,project,v,d*1.32)
    panel(tiles,-X,X,e,2.8,34,11,lambda u,v:(-u,5.6-v,main(v)))
    for s in (-1,1):
        panel(tiles,-X if s<0 else 0,0 if s<0 else X,e,2.8,17,11,lambda u,v:(u,v,main(v)),lambda u,v:s*u-valley(v))
        if s==1:
            panel(clay,de,2.8,-valley(de),0,10,10,lambda u,v:(-v,u,loft(v,u)),lambda u,v:valley(u)+v)
        else:
            panel(clay,-2.8,-de,-valley(de),0,10,10,lambda u,v:(v,-u,loft(v,-u)),lambda u,v:valley(-u)+v)
        # Timber verge board under the outer row.
        for y in (e,5.6-e):
            strut(deck,(X*s,y,main(y)-.055),(X*s,2.8,6.7),.18,.17,w)
            strut(deck,((X+.091)*s,y,main(y)-.03),((X+.091)*s,2.8,6.72),.044,.055,edge)
        end=valley(de)*s
        strut(dorm,(0,de,loft(0,de)-.06),(end,de,loft(end,de)-.06),.245,.19,w)
        strut(dorm,(0,de-.103,loft(0,de)),(end,de-.103,loft(end,de)),.073,.047,edge)
        strut(deck,(s*valley(e),e,main(e)+.14),(0,2.8,6.88),.127,.128,roofmat[6],"斜沟")
        box(deck,"檐板",s*(X+valley(e))/2,e,main(e)-.037,X-valley(e),.14,.17,w)
        box(deck,"檐口压条",s*(X+valley(e))/2,e-.072,main(e)+.012,X-valley(e),.033,.04,edge)
    box(deck,"后檐",0,5.6-e,main(e)-.037,2*X,.14,.17,w)
    for j in range(25):
        x=(j-12)*.51
        for side in (1,-1):
            if abs(x)<1.9 and side<0:continue
            y=2.8+side*3.25
            strut(deck,(x,y,main(y)-.11),(x,2.8,6.63),.12,.13,w,"椽")
    def ridge(c,p,q,N):
        for i in range(N):
            a=Vector(p).lerp(Vector(q),i/N)
            b=Vector(p).lerp(Vector(q),(i+1)/N)
            delta=b-a
            perp=Vector((-delta.y,delta.x,0)).normalized()
            shape=[]
            for r,idx in [(.185,range(9)),(.138,range(8,-1,-1))]:
                for j in idx:
                    t=(.1+.8*j/8)*pi
                    shape.append(a+perp*(r*cos(t))+Vector((0,0,r*sin(t))))
            prism(c,'脊瓦',shape,delta*1.045,rng.choice(roofmat[:5]),.006)
    box(deck,"脊梁",0,2.8,6.78,2*X,.26,.27,w)
    ridge(tiles,(-X,2.8,6.87),(X,2.8,6.87),30)
    ridge(clay,(0,de,loft(0,de)+.125),(0,2.8,6.87),9)
    # Dormer ends, a real window aperture and glazed transom
    for s in (-1,1):
        prism(dorm,'窗肩',[(s*x,-.35,z) for x,z in [(0.53,3.59),(1.8,3.59),(1.8,loft(1.8,-.35)),(.53,loft(.53,-.35))][::s]],(0,.24,0),plaster,.004)
        strut(dorm,(1.77*s,-.435,3.73),(0,-.435,7.27),.15,.17,w)
        box(dorm,"立木",s*.63,-.415,4.965,.12,.14,2.62,w)
        box(dorm,"短立木",s*1.19,-.42,4.34,.115,.15,1.32,w)
        box(dorm,"木窗板",s*.834,-.45,4.98,.32,.068,1.17,teal)
        for z in [4.53,5.38]:box(dorm,'横枋',s*.834,-.5,z,.34,.055,.078,w)
        for i in range(3):
            strut(dorm,(s*(.45-.06*i),-.246,5.55),(s*(.52-.029*i),-.246,4.42),.082,.064,curtain)
    box(dorm,"窗下",0,-.23,3.987,1.06,.24,.795,plaster)
    box(dorm,"窗上",0,-.23,5.955,1.06,.24,.80,plaster)
    prism(dorm,"尖顶",[(-.53,-.35,6.355),(.53,-.35,6.355),(0,-.35,7.35)],(0,.24,0),plaster)
    for z in [3.78,4.37,5.56]:box(dorm,"窗楣",0,-.45,z,3.86 if z<4 else 1.42,.23,.135,w)
    for x in (-.52,0,.52):box(dorm,"窗棂",x,-.422,4.98,.062,.107,1.14,w)
    box(dorm,"窗棂",0,-.422,5.06,1.12,.11,.066,w)
    box(dorm,"窗玻璃",0,-.37,4.98,1.07,.016,1.18,glass,.002)
    box(dorm,"顶柱",0,-.414,6.375,.135,.141,1.51,w)
    box(dorm,"楣钉",0,-.816,7.26,.115,.067,.115,brass,.03)
    # Stack with separate warm brick courses
    x=-3.95;y=2.52
    box(flue,"烟道",x,y,6.99,.91,.8,2.33,slate)
    for j in range(8):
        for side in [-1,1]:
            lengths=[(-.245,.483),(.245,.483)] if j%2 else [(-.364,.24),(0,.47),(.364,.24)]
            for off,l in lengths:
                box(flue,"烟砖",x+off,y+.42*side,6.31+j*.235,l,.133,.224,rng.choice(roofmat),.016)
            box(flue,"烟砖",x+.456*side,y,6.31+j*.235,.10,.704,.224,rng.choice(roofmat),.014)
    box(flue,"檐口",x,y,8.145,1.178,1.11,.18,w,.025)
    box(flue,"冠砖",x,y,8.3,1.245,1.146,.157,roofmat[4],.028)
    for d in (-.254,.254):box(flue,"通风孔",x+d,y,8.383,.344,.758,.038,slate)
