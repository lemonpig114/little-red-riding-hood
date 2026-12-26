"""Shared survey of the ford. Blender units are metres; +Y follows the valley south.
+X crosses west to east. GAME sees along +Y from the upstream side.
The orthographic drawing is fixed across the playable space. Beyond y=10 m
the survey goes to a weak-perspective *landscape layer*, not a new game camera.
"""
from math import sin, cos, exp, sqrt

MEAN=-2.92
GAME_ORIGIN=(20000,-420)
RIGHT=(.99213218,-.12284557,.02413941)
UP=(0.,.19281473,.98123518)
LOOK=(.12519483,.97351499,-.19129770)
W,H=3200,1120
# Mean profiles pass under the one arch. Labelled thalweg knots continue into the valley.
Y=[-25.,-14.,-8.,-3.,0.,3.,8.,12.,18.,25.,33.,43.,53.,65.,83.,109.]
X=[-.45,.19,.23,.02,.02,-.05,-.19,-.74,-2.0,-5.22,-9.,-15.,-24.,-39.,-55.,-63.]
L=[5.71,5.76,5.09,4.99,4.16,4.83,5.03,5.15,5.64,6.44,6.11,7.,7.3,7.35,7.9,7.71]
R=[5.77,5.90,5.65,5.19,4.26,4.72,5.31,5.61,5.82,6.22,6.56,6.77,7.19,7.8,7.6,7.45]
STONE=(5.08,-4.02,MEAN)
PEBBLE=(5.14,-6.12,MEAN)
WEST=(-4.92,-4.94,MEAN)
def clamp(v,lo=0.,hi=1.):
    return min(hi,max(lo,v))
def step(a,b,v):
    q=clamp((v-a)/(b-a))
    return q*q*(3.-2.*q)
def lerp(a,b,q):
    return a+(b-a)*q
def sample(ys,vals,y):
    if y<=ys[0]:return vals[0]
    if y>=ys[-1]:return vals[-1]
    i=next(i for i in range(len(ys)-1) if ys[i]<=y<ys[i+1])
    a,b=ys[i],ys[i+1]
    w=b-a
    j=max(0,i-1)
    k=min(len(ys)-1,i+2)
    da=(vals[i+1]-vals[j])/(b-ys[j])
    db=(vals[k]-vals[i])/(ys[k]-a)
    t=(y-a)/w
    A,B=vals[i],vals[i+1]
    return A+t*(w*da+t*(3*(B-A)-w*(2*da+db)+t*(2*(A-B)+w*(da+db))))
def survey(y):
    m=sample(Y,X,y)
    return m,sample(Y,L,y),sample(Y,R,y)
def limits(y):
    m,l,r=survey(y)
    return m-l,m+r
def distance(x,y):
    m,l,r=survey(y)
    off=x-m
    return abs(off)-(l if off<0 else r)
def bed(x,y):
    m,l,r=survey(y)
    off=x-m
    east=off>0
    gap=abs(off)-(r if east else l)
    # Bank transition is the same geometric object above and below the line.
    # The wider, shallow east shelf is interrupted by the real stone footing.
    d=gap+.14*sin(1.16*y+off*.65)+.061*sin(2.2*y-off*2.75)
    rows=[-10.,-2.7,-1.5,-.68,0.,.52,1.1,1.86,2.7,3.6,5.4,14.]
    hv=[-4.49,-4.33,-4.02,-3.37,MEAN,-2.65,-2.24,-1.57,-.95,-.47,-.12,-.13]
    if not east:
        rows=[-10.,-2.5,-1.57,-.49,0.,.57,1.09,1.69,2.53,3.58,5.4,14.]
        hv=[-4.25,-4.15,-3.88,-3.33,MEAN,-2.48,-2.04,-1.28,-.68,-.37,-.10,-.15]
    z=sample(rows,hv,d)
    # Torn clay behind the stepped east return. Nothing is cut off at MEAN.
    # Outboard of the wall the land climbs and eventually overtakes its top.
    z+=.27*exp(-((y+6.4)/2.4)**2)*step(.7,4.1,d)
    z+=.14*exp(-((y+6.9)/1.5)**2)*step(1.7,3.8,d) if east else 0.
    z+=.071*sin(x*1.68+y*.75)+.038*cos(x*3.05-y*1.22)+.022*sin(x*4.3+y*3.6)
    if y< -11.:
        z-=.062*(-y-11.)*step(0.,3.5,d)
    return z
def raw(x,y,z):
    return (1600.+100.*(RIGHT[0]*x+RIGHT[1]*y+RIGHT[2]*z),
            434.-100.*(UP[1]*y+UP[2]*z))
def landscape(x,y,z=MEAN):
    """Project both banks with the same taper. Scale is C1 at the old view."""
    px,py=raw(x,y,z)
    if y<=10.:return px,py,0.
    far=y-10.
    f=1./sqrt(1.+(far/17.5)**2)
    anchored=raw(0.,10.,MEAN)[1]
    return 1600.+(px-1600.)*f,anchored+(py-anchored)*f,1.-f

