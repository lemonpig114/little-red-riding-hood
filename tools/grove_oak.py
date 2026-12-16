"""Blender 5.2 -b --factory-startup -P tools/grove_oak.py
Append -- elm for the smaller tree. Copy oak.png as valley/grove_oak.png
and elm.png as valley/elm.png. The origin in portal.gd is (1520,-1690).
Copy oak_profile.gd with the oak. Its paths use the same origin as the render.
"""
import bpy, random, math
from math import sin,cos,pi,tau
from pathlib import Path
from mathutils import Vector
out=Path(__file__).resolve().parents[1]/'art/grove_oak'
out.mkdir(parents=True,exist_ok=True)
random.seed(51)
r=random.uniform
ch=random.choice
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=4
s.cycles.use_denoising=False
s.view_settings.view_transform='Standard'
s.render.film_transparent=True
s.render.resolution_x,s.render.resolution_y=2400,1800
s.render.resolution_percentage=100
s.render.image_settings.color_mode='RGBA'
bpy.ops.object.camera_add(location=(12,-9,40))
s.camera=bpy.context.object
s.camera.data.type='ORTHO'
s.camera.data.ortho_scale=24
mat=bpy.data.materials.new('Oil strokes')
mat.use_nodes=True
nodes=mat.node_tree.nodes
emit=nodes.new('ShaderNodeEmission')
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Paint'
links=mat.node_tree.links
links.new(attr.outputs[0],emit.inputs[0])
links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
vs=[];fs=[];cs=[]
def vertex(x,y,z,c):
    vs.append((x/100,-y/100,z/100))
    cs.extend((min(1,max(0,a/255))**2.2 for a in c))
    cs.append(1.)
def flush(name):
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT").data.foreach_set('color',cs)
    m.materials.append(mat)
    ob=bpy.data.objects.new(name,m)
    s.collection.objects.link(ob)
    vs.clear();fs.clear();cs.clear()
profiles={"ROOT":[],"LIMB":[]}
def twig(path,z,n=12,tone=1,sub=6,walk=None):
    q=list(map(Vector,path))
    q=[q[0]]+q+[q[-1]]
    points=[]
    for j in range(1,len(q)-2):
        a,b,c,d=q[j-1:j+3]
        for k in range(sub):
            t=k/sub
            points.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*b-3*c+d-a))))
    points.append(q[-1])
    grain=[r(.5,1.25) for i in range(n)]
    phase=r(0,6)
    for j,(x,y,w) in enumerate(points):
        dx,dy,_=points[min(j+1,len(points)-1)]-points[max(0,j-1)]
        size=max(.01,math.hypot(dx,dy))
        nx,ny=dy/size,-dx/size
        start=len(vs)
        for i in range(n):
            a=tau*i/n+.42*sin(phase+j*.025)+.14*sin(j*.033+phase)
            h=cos(a)
            radius=max(.3,w)*(1+.048*sin(6*a+j*.046)+.023*cos(13*a-j*.054)+r(-.013,.013))
            light=max(0,(.74*nx-.67*ny)*h)
            v=tone*grain[i]*r(.75,1.19)*(.38+.6*light+.15*sin(j*.085+6*a)+.12*sin(j*.048+13*a))
            rim=light**3
            v*=.64 if sin(i*8+phase+j*.047)+sin(i*13-phase-j*.064)>1.12 else 1.07
            col=(18+72*v+56*rim,16+49*v+40*rim,25+37*v+15*rim)
            if walk and h>.45:
                profiles[walk].append((x+nx*h*radius,y+ny*h*radius))
            vertex(x+nx*h*radius,y+ny*h*radius,z+radius*sin(a),col)
            if j:
                b=start+i;c=start+(i+1)%n
                fs.append((b-n,c-n,c,b))
    if n<25:return
    # Split ridges and broken warm edges, following the grain of the timber.
    for _ in range(int(n*len(points)/45)):
        j=random.randrange(len(points)-5)
        length=min(random.randrange(5,27),len(points)-j)
        h=r(-.94,.94)
        bold=ch([.6,.8,1.3,2.7])
        for k in range(length):
            t=k/(length-1)
            x,y,w=points[j+k]
            dx,dy,_=points[min(j+k+1,len(points)-1)]-points[max(j+k-1,0)]
            size=max(.01,math.hypot(dx,dy))
            nx,ny=dy/size,-dx/size
            u=h+.035*sin(6*t+j)+r(-.01,.01)
            depth=z+max(.3,w)*math.sqrt(max(.001,1-u*u))+4
            contrast=max(0,(.74*nx-.67*ny)*u)
            b=len(vs)
            for delta,v in [(-1,.12),(0,.28),(1,.78+contrast)]:
                dist=w*u+delta*bold*sin(pi*t)**.55
                vertex(x+nx*dist,y+ny*dist,depth,(22+65*v,17+43*v,26+26*v))
            if k:fs.extend([(b-3,b-2,b+1,b),(b-2,b-1,b+2,b+1)])
def leaf(x,y,z,w,h,a,c):
    u,v=cos(a),sin(a)
    k=len(vs)
    for X,Y,Z,f in [(-.47,0,0,.55),(-.07,-1,0,1.),(.56,0,0,1.22),(-.08,1,0,.64),(.04,0,3,.95)]:
        vertex(x+X*w*u-Y*h*v,y+X*w*v+Y*h*u,z+Z,[j*f for j in c])
    for i in range(4):fs.append((k+i,k+(i+1)%4,k+4))
def tuft(x,y,z,w,h,N,bright=0):
    for i in range(N):
        a=r(0,tau);t=r(0,1)**.52
        b=t*sin(a);d=t*cos(a)
        f=r(.66,1.05)*(.62+.32*d-.43*b+bright)
        if r(0,1)<.09:f*=1.65
        col=(23+97*f**2,29+76*f,34+27*f)
        length=r(9,32)
        leaf(x+w*d,y+h*b,z+r(-6,8),length,length*r(.14,.39),a*.5+r(-.75,.75),col)
def vine(x,y,z,l,w=2):
    ph=r(0,tau)
    p=[]
    for i in range(17):
        t=i/16
        X=x+sin(t*6+ph)*11+sin(t*12)*4
        Y=y+l*t
        p.append((X,Y,w*(1-t*.85)))
        if i and r(0,1)<.68:
            D=(-1)**i
            leaf(X+D*5,Y+8,z+4,r(12,24),r(3,7),pi*.5-D*.56,ch([(77,80,46),(47,55,44),(94,86,44)]))
    twig(p,z,5,.56,2)

import sys
oak='elm' not in sys.argv
def moss(x,y,w,h,z=260):
    for _ in range(12):
        a=r(0,tau)
        tuft(x+w*cos(a)*r(.1,1),y+h*sin(a)*r(.1,1),z,r(14,36),r(8,18),29,r(-.28,.05))
def knot(x,y,a,b):
    for i in range(6):
        f=(6-i)/6
        path=[]
        for j in range(33):
            t=j*pi/16
            path.append((x+f*a*cos(t)+.16*b*sin(t),y+b*f*sin(t),.3+f*3*(1.2+.8*sin(t))))
        twig(path,241+i,8,1.65 if i%2 else .24,1)
if oak:
    twig([(432,1770,202),(413,1550,145),(451,1280,138),(391,1070,129),(403,820,117),(584,543,109),(619,304,90),(532,106,79),(562,-142,66)],0,160,1.14,25)
    twig([(406,1260,59),(281,1030,83),(199,770,58),(227,492,45),(116,302,28),(86,30,10),(49,-60,1)],-74,77,1,21)
    twig([(455,743,84),(602,542,87),(874,420,64),(1063,237,51),(1139,-80,30)],-80,81,1,20)
    twig([(917,373,45),(1177,298,48),(1350,355,38),(1568,292,29),(1687,175,20),(1914,102,9),(2063,-90,2)],-84,65,1,18)
    twig([(1683,184,16),(1885,241,13),(1970,334,9),(2190,345,1)],-90,32,1,12)
    twig([(414,993,46),(686,740,54),(958,679,36),(1180,727,27),(1344,684,16),(1525,513,6),(1740,510,1)],-83,64,.94,19)
    twig([(949,680,22),(1100,593,18),(1150,456,10),(1270,390,1)],-60,26)
    # Buttress roots grip the slope behind the walkable path.
    s.render.resolution_y=2160
    s.camera.location.y=-10.8
    # A single tapering buttress follows the bank (y=1690+.5*(x-800)).
    twig([(403,1410,83),(524,1540,147),(668,1580,145),(799,1626,130),(922,1684,115),(1068,1752,96),(1178,1814,83),(1294,1923,41),(1390,2020,11)],-117,110,.92,23,"ROOT")
    twig([(440,1415,29),(534,1465,61),(674,1504,63),(790,1553,57),(916,1612,54),(1051,1691,41),(1186,1776,32),(1327,1969,4)],46,68,1.14,20,"ROOT")
    twig([(583,1531,22),(762,1629,66),(897,1710,46),(964,1818,29),(1035,1901,3)],82,56,.9,18)
    twig([(714,1531,22),(839,1634,37),(982,1668,27),(1087,1713,19),(1229,1878,4)],101,44,1.04,18)
    twig([(943,1704,27),(1073,1775,35),(1169,1886,23),(1273,1997,3)],90,42,.96,17)
    # Rising leader, upright fork and narrow springy tip.
    twig([(407,1445,61),(557,1348,79),(739,1238,63),(930,1209,51),(1111,1219,40),(1245,1233,34),(1451,1217,31),(1590,1227,27),(1795,1202,21),(1988,1157,14),(2070,1159,9),(2180,1141,6),(2262,1029,1)],-38,87,1.12,21,"LIMB")
    twig([(1085,1217,21),(1203,1152,23),(1278,1057,14),(1285,998,8),(1381,963,1)],-62,36)
    twig([(1238,1126,11),(1181,1132,7),(1088,1086,1)],-65,23)
    twig([(1251,1081,7),(1369,1080,5),(1442,1018,1)],-74)
    twig([(1973,1158,7),(2105,1167,9),(2199,1173,4),(2303,1121,1)],-72)
    twig([(2131,1156,6),(2179,1068,4),(2165,1004,1)],-67)
    flush("Trunk")
    for x,y in [(1120,1101),(1245,1065),(1310,1001),(1378,1063),(1252,1130),(2190,1066),(2245,1050),(2250,1145)]:
        moss(x,y,53,30,-6)
    flush("Tips")
    for x,y in [(583,1475),(717,1593),(934,1672),(1078,1747),(1026,1707),(1169,1834)]:
        moss(x,y,42,24,188)
    for i in range(6):
        side=(-1)**i
        x=418+side*r(14,72)
        twig([(x,1438,4),(x+side*20,1573,r(35,54)),(x+side*102,1653,46),(x+side*r(180,224),1683,20),(x+side*r(246,298),1712,2)],100+i*10,43,1,16)
    knot(366,1121,21,43)
    knot(453,896,15,29)
    for x,y in [(295,850),(284,920),(480,1235),(543,1322),(311,1464),(676,1480),(209,579),(150,788),(567,406)]:
        moss(x,y,39,41)
    # Only the shaded cleft collects moss. The exposed limb is bare bark.
    moss(790,1572,38,14)
    vine(797,1579,194,69)
    with (out/'oak_profile.gd').open('w',encoding='utf8') as data:
        print('# Generated by tools/grove_oak.py in local render coordinates.',file=data)
        for key,start,end in [('ROOT',528,1152),('LIMB',576,2112)]:
            points=profiles[key]
            samples=[]
            for x in range(start,end+1,48):
                y=sum(min(v for u,v in points if abs(u-x-k)<5) for k in (-12,-6,0,6,12))/5
                samples.append((x,round(y+3)))
            print('const '+key+' = ['+', '.join('Vector2(%d,%d)'%p for p in samples)+']',file=data)
    crowns=[(210,511),(383,159),(567,302),(794,418),(1053,262),(1206,298),(1507,305),(1707,168),(1918,98),(1915,252),(2070,344),(965,677),(1180,725),(1430,589),(1572,509)]
else:
    twig([(1270,1789,217),(1247,1577,138),(1168,1385,118),(1158,1155,124),(1276,852,98),(1258,551,77),(1148,284,60),(1155,74,43),(1209,-78,20)],0,140,1.04,29)
    twig([(1198,1135,43),(1324,926,78),(1524,792,67),(1703,753,55),(1857,640,42),(1980,381,29),(2141,220,16),(2174,-75,6)],-57,81,1.12,20)
    twig([(1787,699,23),(1926,620,29),(2144,581,19),(2292,388,2)],-72,32)
    twig([(1511,802,24),(1632,618,33),(1562,421,19),(1612,183,7),(1748,51,1)],-68,46,1,16)
    twig([(1202,445,39),(1247,336,52),(1435,168,47),(1500,-130,20)],-80,56)
    twig([(1156,1330,33),(1063,1130,74),(841,871,59),(762,551,52),(677,431,41),(447,327,27),(336,166,18),(346,-67,6)],-85,61,1,24)
    twig([(752,572,25),(625,492,36),(403,510,22),(230,469,15),(97,330,1)],-92,41,1,19)
    twig([(1032,1075,26),(807,943,41),(579,919,27),(354,834,14),(184,895,3)],-102,57,1,18)
    twig([(566,923,14),(472,914,22),(356,938,14),(188,1052,4)],-75,32)
    twig([(844,864,17),(874,689,31),(1034,452,25),(922,195,19),(742,60,2)],-71,37,1,23)
    for i in range(8):
        side=(-1)**i
        x=1229+side*r(28,86)
        twig([(x-67,1342,4),(x,1590,r(35,56)),(x+side*123,1664,43),(x+side*r(242,288),1685,17),(x+side*r(325,421),1712,2)],97+i*9,41,1,15)
    knot(1200,1295,20,35)
    for x,y in [(1121,1283),(1248,937),(1281,976),(1141,431),(1552,780),(1902,532),(817,865),(780,685),(698,939)]:
        moss(x,y,57,39)
        for i in range(4):vine(x+r(-21,21),y,220,r(82,251))
    crowns=[(208,479),(462,513),(360,175),(643,409),(890,190),(1118,184),(1247,327),(1396,192),(1595,247),(1610,562),(1908,591),(2051,352),(2157,207),(2153,578),(354,843),(222,972),(603,921),(861,747)]
flush("Heartwood")
for x,y in crowns:
    for i in range(5):vine(x+r(-39,39),y-28,103,r(73,278))
    for i in range(14):
        a=r(-pi,0);l=r(83,266)
        X=max(146,min(2245,x+l*cos(a)));Y=y+l*sin(a)
        twig([(x,y,6),(x+(X-x)*.56+r(-50,50),y+(Y-y)*.42,4),(X,Y,1)],-90,8,1,4)
        tuft(X,Y,125 if i%3 else -95,r(58,118),r(46,97),325,r(-.18,.12))
    flush("Bough")
s.render.filepath=str(out/('oak.png' if oak else 'elm.png'))
if 'wind' in sys.argv:
    sys.path.insert(0,str(Path(__file__).parent))
    from grove_layers import bake
    layers={'base':(('Trunk','Heartwood'),None),'leaves':('Bough',(0,0,2400,1450))}
    if oak:layers['tips']=('Tips',(980,900,1420,360))
    bake(s,'oak' if oak else 'elm',layers)
else:bpy.ops.render.render(write_still=True)








