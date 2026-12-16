"""Blender -b --factory-startup -P tools/portal_briar.py"""
from pathlib import Path
source=Path(__file__).with_name('portal_oak.py').read_text('utf8').split('# trunk,')[0]
source=source.replace('art/portal_oak','art/portal_briar').replace('18+72*v+56*rim,16+49*v+40*rim,25+37*v+15*rim','19+62*v+82*rim,19+44*v+51*rim,26+31*v+24*rim')
exec(source)
s.render.resolution_x,s.render.resolution_y=600,900
s.camera.location=(3,-4.5,40)
s.camera.data.ortho_scale=9
s.cycles.samples=8
# Dog rose hedge. Older canes fork at ground level, carrying fresh red shoots.
random.seed(735)
def spray(x,y,z,a,n):
    for k in range(n):
        angle=a+r(-1.23,1.23)
        l=r(26,61)
        u,v=cos(angle),sin(angle)
        col=ch([(38,59,47),(68,79,44),(97,94,49),(51,70,53),(95,49,42)])
        if y<405: col=ch([(119,53,46),(167,72,49),(101,69,43)])
        leaf(x+.49*l*u,y+.49*l*v,z+k,l,l*r(.18,.29),angle,col)
        leaf(x+.46*l*u,y+.46*l*v,z+k+4,l*.8,.85,angle,[v*1.28 for v in col])

def cane(path,z,green=1):
    twig(path,z,26,green,10)
    for i,(a,b) in enumerate(zip(path,path[1:])):
        dx,dy=b[0]-a[0],b[1]-a[1]
        count=max(1,round(math.hypot(dx,dy)/37))
        for k in range(count):
            f=(k+r(.19,.86))/count
            x,y=a[0]+dx*f,a[1]+dy*f
            size=a[2]*(1-f)+b[2]*f
            angle=math.atan2(dy,dx)
            side=ch([-1,1])
            u=angle+side*r(1.12,1.94)
            l=r(14,31)+size*.74
            bend=u+.49*side
            p=(x+cos(u)*l*.56,y+sin(u)*l*.56)
            twig([(x,y,max(2,size*.64)),(*p,l*.105),(p[0]+cos(bend)*l*.52,p[1]+sin(bend)*l*.52,.15)],z+size*.6,12,1.46,4)
            if r(0,1)<.17:spray(x,y,z+size+1,angle-side*.9,3)
    x,y,_=path[-2]
    if y>135:spray(x,y,z+6,-pi*.5,4)

for i in range(11):
    x=300+r(-124,124)
    top=r(265,632)
    drift=r(-119,119)
    ph=r(0,tau)
    cane([(x+sin(j*.91+ph)*42+drift*j/9,898+(top-898)*j/9,13*(1-j/9)+.8) for j in range(10)],-260+i*18,.66)
flush('Dry hedge')
for path,z in [
 ([(184,897,24),(194,811,21),(249,715,17),(264,616,16),(214,514,13),(194,431,11),(201,332,8),(172,261,4),(108,201,.4)],3),
 ([(395,901,26),(358,828,21),(346,735,18),(389,630,16),(422,544,13),(413,425,11),(459,355,7),(511,306,4),(525,250,.2)],18),
 ([(299,905,28),(281,795,21),(309,719,17),(301,607,15),(340,512,12),(338,420,9),(293,306,7),(308,220,5),(354,148,3),(347,86,.4)],46),
 ([(338,759,11),(249,652,11),(156,573,8),(112,475,6),(124,395,3),(84,348,.3)],64),
 ([(270,606,10),(263,509,9),(297,438,6),(268,363,4),(231,323,.5)],85),
 ([(337,566,10),(405,465,8),(391,373,6),(366,319,5),(385,223,3),(442,166,.3)],82),
 ([(365,894,15),(314,813,13),(226,779,10),(154,712,8),(130,644,4),(53,604,.4)],101),
 ([(133,897,13),(150,841,12),(204,794,9),(225,726,7),(208,666,3),(224,623,.4)],112),
 ([(453,902,12),(421,815,10),(447,735,9),(496,667,6),(498,563,2),(536,524,.3)],92),
 ([(201,891,15),(249,837,12),(336,799,10),(393,739,8),(403,684,3),(459,635,.3)],124)]:
    cane(path,z,1.08)
flush('Arching thorn canes')
for i in range(31):
    x=r(111,490);y=r(816,887)
    spray(x,y,155,-pi*.5,6)
for x,y in [(171,483),(376,409),(381,665),(268,776),(334,304),(144,735)]:
    twig([(x+25,y+17,2),(x,y-10,2),(x-17,y+7,1)],173,8)
    for j in range(3):
        u=x-16+j*11;v=y+r(3,15)
        leaf(u,v,180,20,8,1.42,(154,41,42))
        leaf(u+2,v-3,186,6,1.6,1.2,(255,165,111))
flush('Rose hips')
s.render.filepath=str(out/'briar.png')
bpy.ops.render.render(write_still=True)
