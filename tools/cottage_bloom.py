"""Dimensional cottage plantings. Coordinates in metres, Z up, front at -Y."""
import bpy
from math import sin, cos, pi, tau
from mathutils import Vector as V
from random import Random

def build():
    garden=bpy.data.collections.new('06 · 窗台与庭花')
    bpy.context.scene.collection.children.link(garden)
    rng=Random(724)
    pick=rng.choice
    rand=rng.uniform
    up=V((0,0,1))
    palette=['43292a','80503a','9c6643','b88352','46332b','665448',
             '48602b','6e842c','92a03b','355332','aabe52','596625',
             'fff2cd','fffbe5','ea755d','ffad91','f3b032','d67825','b98e61']
    materials=[]
    for code in palette:
        m=bpy.data.materials.new('花园 · '+code)
        m.use_nodes=True
        b=m.node_tree.nodes.get('Principled BSDF')
        m.diffuse_color=tuple((x/255)**2.2 for x in bytes.fromhex(code))+(1.,)
        b.inputs['Base Color'].default_value=m.diffuse_color
        b.inputs['Roughness'].default_value=.76
        materials.append(m)
    vertices=[];faces=[];inks=[]
    def finish(label,edge=0):
        if not vertices:return
        mesh=bpy.data.meshes.new(label)
        mesh.from_pydata(vertices,[],faces)
        for mat in materials:mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index',inks)
        obj=bpy.data.objects.new(label,mesh)
        group.objects.link(obj)
        if not edge:obj['wind_layer']=True
        if edge:
            mod=obj.modifiers.new('磨圆木边','BEVEL')
            mod.width=edge;mod.segments=2
        vertices.clear();faces.clear();inks.clear()
    def face(loop,mat):
        faces.append(loop);inks.append(mat)
    def box(x,y,z,w,d,h,mat):
        k=len(vertices)
        for r in [-1,1]:
            for p,q in [(-1,-1),(1,-1),(1,1),(-1,1)]:
                vertices.append((x+p*w*.5,y+q*d*.5,z+r*h*.5))
        for f in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:
            face(tuple(k+i for i in f),mat)
    def axes(n):
        a=(n.cross(up) if abs(n.z)<.96 else n.cross(V((1,0,0)))).normalized()
        return a,n.cross(a)
    def loft(rings,ink):
        k=len(vertices);sides=len(rings[0])
        for ring in rings:vertices.extend(ring)
        face(tuple(reversed(range(k,k+sides))),ink)
        for j in range(1,len(rings)):
            for i in range(sides):
                a=k+i;b=k+(i+1)%sides
                face((a,b,b+sides,a+sides),ink)
            k+=sides
        face(tuple(range(k,k+sides)),ink)
    def stem(p,q,r,ink=6,r2=None,n=5):
        a,b=axes((q-p).normalized())
        ring=[a*cos(tau*i/n)+b*sin(tau*i/n) for i in range(n)]
        loft([[p+v*r for v in ring],[q+v*(r2 or r) for v in ring]],ink)
    def blade(p,d,w,ink,normal=None):
        # Four-sided curved sections give the leaf a raised midrib and a solid underside.
        n=d.normalized()
        if normal is None:
            a,b=axes(n);theta=rand(-1.1,1.1)
            tangent=a*cos(theta)+b*sin(theta)
            profile=((0,.07),(.32,.96),(.62,.78),(1,.018))
            bend=w*.65
        else:
            tangent=normal.cross(n).normalized()
            profile=((0,.24),(.69,1),(.94,.68),(1,.17))
            bend=-w*.25
        b=n.cross(tangent)
        rings=[]
        for t,s in profile:
            c=p+d*t+b*(bend*sin(pi*t))
            u=tangent*w*s;v=b*w*(.06+s*.2)
            rings.append((c+u,c+v,c-u,c-v*.48))
        loft(rings,ink)
    def sprout(p,size):
        for j in range(7):
            theta=rand(0,tau)
            d=V((sin(theta),cos(theta),rand(-.34,1.6))).normalized()
            blade(p,d*size*rand(.65,1.1),size*rand(.135,.275),pick([6,7,8,9,11,7]))
    def daisy(p,h,r,ink):
        q=p+V((rand(-.38,.38)*h,rand(-.17,.17)*h,h))
        stem(p,q,.009,6,.005)
        for sign in [-1,1]:
            blade(p.lerp(q,rand(.25,.68)),V((sign,rand(-.6,.6),.64))*r*.88,r*.205,pick([6,8,10]))
        n=V((rand(-.67,.67),-1,rand(.12,1.6))).normalized()
        a,b=axes(n)
        count=pick([6,7,8]);turn=rand(0,pi)
        for i in range(count):
            theta=tau*i/count+turn
            d=a*cos(theta)+b*sin(theta)
            blade(q,d*rand(.86,1.1)*r+n*rand(-.02,.25)*r,r*.275,ink,n)
        stem(q-n*.04*r,q+n*.24*r,r*.375,16,r*.27,8)
        stem(q+n*.24*r,q+n*.31*r,r*.2,17,r*.125,6)
    def trail(p,s,drop,wander):
        n=max(4,int(drop/.075));q=p
        for j in range(1,n+1):
            t=j/n
            nxt=p+V((s*wander*t+.029*sin(7*t),-.06*sin(t*pi),-drop*t))
            stem(q,nxt,.014*(1-t)+.004,11)
            d=V(((-1)**j*rand(.55,1.25),-.44,-.81))
            blade(nxt,d*(1.14-.64*t)*.117,.059*(1.14-.64*t),pick([6,7,9,11,8]))
            q=nxt
    def planter(x,w):
        box(x,-.34,1.285,w-.09,.365,.13,4)
        box(x,-.32,1.125,w,.47,.055,1)
        for sign in [-1,1]:
            box(x+sign*(w/2-.025),-.32,1.239,.05,.49,.27,1)
            box(x+sign*w*.33,-.23,.993,.09,.42,.19,0)
            box(x+sign*w*.33,-.09,.91,.09,.13,.26,1)
        for y in [-.54,-.10]:
            for j in range(2):box(x,y,1.17+.12*j,w,.049,.117,j+1)
            box(x,y,1.36,w+.05,.081,.052,3)
        for sign in [-1,1]:
            xx=x+sign*w*.38
            box(xx,-.57,1.235,.048,.023,.233,5)
            for z in [1.165,1.298]:
                stem(V((xx,-.58,z)),V((xx,-.6,z)),.016,18)
        finish('杉木花箱',.008)
        for i in range(int(w*18)):
            p=V((x+rand(-.46,.46)*w,rand(-.5,-.23),1.34))
            sprout(p,rand(.095,.214))
        for offset in [-.38,-.15,.26,.38]:
            p=V((x+w*offset,-.47,1.36))
            q=p+V((0,-.15,.038))
            stem(p,q,.012);trail(q,pick([-1,1]),rand(.25,.72),rand(.08,.21))
        finish('垂叶与绿绒')
        for offset in [-.39,-.17,.17,.4]:
            for j in range(3):
                daisy(V((x+w*offset+rand(-.08,.08),rand(-.49,-.28),1.35)),rand(.16,.41),rand(.058,.099),pick([12,13,14,15,13]))
        finish('雏菊')
    def ivy(x):
        q=V((x,-.18,-.25))
        for i in range(1,44):
            t=i/43
            p=V((x+.081*sin(15*t),-.18+.031*sin(10*t),-.25+3.58*t))
            stem(q,p,.025-.012*t,11)
            for j in [-1,1]:
                d=V((j*rand(.055,.19),rand(-.15,-.048),rand(-.17,.055)))
                blade(p,d,.073,pick([6,7,8,9,11]))
            if i in [17,24,31,41]:trail(p,pick([-1,1]),rand(.25,.53),.25)
            if i in [18,21,32,36,40,42]:
                daisy(p+V((0,-.02,0)),.107,.084,pick([12,14,15]))
            q=p
        finish('攀花藤')
    def edge(lo,hi):
        for j in range(int((hi-lo)*9)):
            x=rand(lo,hi);p=V((x,rand(-.53,-.14),-.29))
            scale=rand(.19,.51)*(.76+.23*sin(4*x))
            sprout(p,scale)
            for k in range(4):
                blade(p,V((rand(-.19,.19),rand(-.15,.15),rand(.13,.39))),.022,pick([8,10,11]))
            if j%4==1:daisy(p,scale+.116,rand(.049,.092),pick([12,13,15]))
        finish('石基边草花')
    for side in [False,True]:
        group=bpy.data.collections.new('东侧窗' if side else '正面窗')
        garden.children.link(group)
        if side:
            planter(2.8,1.70)
            edge(.03,5.57)
            for ob in group.objects:
                ob.rotation_euler.z=pi/2
                ob.location.x=5.9
        else:
            for s in [-1,1]:
                planter(s*3.65,1.82)
                ivy(s*5.65)
                edge(*sorted((s*1.85,s*5.9)))
