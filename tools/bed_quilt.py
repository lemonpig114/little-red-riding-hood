"""Procedural gouache cover and carved bed frame, alpha plate at twice the stage resolution."""
from pathlib import Path
import math, random
import numpy as np
from PIL import Image,ImageDraw
from math import sin,cos,pi
out=Path(__file__).resolve().parents[1]/'godot_project/opening/bed/cover.png'
rng=np.random.default_rng(403)
r=random.Random(44)
u=r.uniform
H,W=920,1120
Y,X=np.mgrid[0:H,0:W].astype(np.float32)*.5
s,c=np.sin,np.cos
def V(*v):return np.array(v,np.float32)
def E(v):return np.exp(-v*v)
def sat(v):return v.clip(0,1)
def f(v):return v[...,None]
def noise(x,y):
 a=rng.normal(size=(y,x)).astype(np.float32)
 return np.asarray(Image.fromarray(a).resize((W,H),Image.Resampling.BICUBIC))
# Thread and brush breakup.
paper=noise(W,H)
coarse=noise(62,45)
brush=.035*paper+.044*noise(310,240)+.042*noise(118,106)+.038*coarse
wood=noise(530,23)+.65*noise(180,84)
def illuminate(z,alb,scale=1):
 dy,dx=np.gradient(z*2)
 direct=(.62+.67*dx-.75*dy)/np.sqrt(1+dx*dx+dy*dy)
 sky=(.4-.9*dx-.36*dy)/np.sqrt(1+dx*dx+dy*dy)
 return (alb*(V(.27,.215,.32)+f(sat(direct)*(.38+.58*X/560))*V(1.16,.94,.71)+f(sat(sky)*(1.-X/560))*V(.46,.62,1.18))+V(12,9,21))*f(np.asarray(scale,np.float32))
# Embroidered damask, stems carry pairs of veined leaves. Warp it with the folds below.
motif=Image.new('RGBA',(560,400))
d=ImageDraw.Draw(motif)
def at(x,y,t,w,h):return (x+w*cos(t)-h*sin(t),y+w*sin(t)+h*cos(t))
def leaf(x,y,t,length,dim):
 def a(w,h):return at(x,y,t,w*length,h*length)
 d.polygon([a(0,0),a(.4,-.24),a(.72,-.2),a(1,0),a(.52,.21)],(151,96,44,dim))
 d.polygon([a(0,0),a(.4,-.24),a(.72,-.2),a(1,0)],(208,150,64,dim))
 d.line([a(0,0),a(.78,-.02)],(251,191,103,dim),2)
 for i in range(1,4):d.line([a(i*.16,0),a(i*.16+.14,.145)],(236,170,81,dim),2)
def rose(x,y,k):
 for length,n,col,trim in [(42,10,'9a3b2c','db7250'),(30,8,'af4435','e18053'),(20,8,'88212a','f49760'),(12,6,'b34628','ec9068')]:
  for i in range(n):
   t=i*2*pi/n+length
   a=lambda w,h:at(x,y,t,w*length*k,h*length*k)
   path=[a(.5,-.3),a(.87,-.42),a(1.06,-.16),a(u(.91,1.1),.1),a(.9,.41),a(.25,.42)]
   d.polygon(path,'#'+col)
   d.line([path[1],path[2],path[3]],'#'+trim,5)
   d.line([a(.61,-.32),a(.76,-.18),a(.75,.07)],'#d0785e',3)
   d.line([a(.56,-.11),a(.85,.06)],'#cd5742',2)
 d.ellipse((x-4,y-4,x+4,y+4),'#d59051')
for x,y in [(140,100),(420,300)]:
 for t in [0,pi]:
  pts=[at(x,y,t,i*4,sin(.16*i)*29) for i in range(36)]
  d.line(pts,'#ba783f',3)
  for i in range(8,30,5):
   a,b=pts[i]
   leaf(a,b,t-.95,u(24,45),211)
   leaf(a,b,t+.94,u(25,40),234)
  a,b=at(x,y,t,117,-49)
  rose(a,b,.47)
  for i in range(4):leaf(a,b,t+2+i*.44,21,187)
 rose(x,y,1.37)
motif=np.asarray(motif)
def thread(m,n):
 return motif[(n*4).astype(int)%400,(m*4).astype(int)%560]
def overlay(col,tex,k):
 factor=f(tex[:,:,3]*(k/255.))
 return col*(1-factor)+tex[:,:,:3]*factor
t=X
bottom=379+5*s(t*.041)+4*s(t*.079)+2*c(t*.19)
top=225+8*c(t*.018)+5*s(t*.03)+2*s(t*.12)+7*E((t-24)/53)-11*E((t-478)/55)
hem=top+40+6*s(t*.037)+4*c(t*.016)+.61*coarse
u0=X+9*s(.031*X+.018*Y)+5*s(.067*X-.017*Y)+9*s(.014*Y)+.48*coarse
v=Y-hem*.33-bottom*.67+6*s(t*.065)+2*s(.092*Y)
w=(u0+v)*pi/50
b=(u0-v)*pi/50
seam=np.minimum(abs(s(w)),abs(s(b)))
z=5.25*np.sqrt(abs(s(w)*s(b))+.023)+1.2*s(t*.225+.08*Y)+.48*noise(141,77)
z+=7*s(t*.082-.03*Y)+4*s(t*.115+.035*Y)+6*s(t*.048+.05*Y)
z+=13*E((Y-hem-18)/55)+5*E((Y-bottom+5)/6)
albedo=overlay(V(121,44,38),thread(u0,v),.81)
albedo+=f(E(seam/.05)*(.32+.58*sat(s(w*25+b*25))))*V(133,73,30)
for off in [7,11,22]:
 albedo+=f(E((Y-bottom+off)/.85))*V(115,89,40)
albedo+=f(E((Y-bottom+16+2.9*s(X*.51))/1.))*V(116,68,22)
q=illuminate(z,albedo,.84+.26*E((Y-hem-26)/29)-.44*E((Y-hem-2)/6)-.14*E((Y-bottom)/11))
# Folded linen with a stitched border and gathered eyelet lace.
a=X+.14*(Y-top)+2.4*s(t*.11+Y*.035)+.38*coarse
h=Y-hem
k=Y-top
drape=2.4*s(a*.18)+1.2*s(a*.256)+.76*s(a*.714)
z=7.5*np.sqrt(sat(1-(k/23-1)**2)) + drape+1.6*s(a*.08+h*.2)+6*E((k-6)/5)+3.2*E((h+7)/5)+.14*noise(163,102)
albedo=overlay(V(198,159,130),thread(a*1.94,24+(h+20)*1.96),.81)
for dy in [9,11]:albedo-=f(E((h+dy)/.72))*V(45,79,68)
albedo-=f(E((h+4)/2)*sat(s(.88*a)*2))*V(105,107,88)
albedo+=f(E((h+1+2*s(a*.52))/1.8))*V(46,52,34)
lin=illuminate(z,albedo,.89+.11*E((h+18)/17))
q=np.where(f(h<1+2*s(a*.52)),lin,q)
# Turned cherrywood pillars. Separate profiles for the cap, leg and rail.
def turning(t):
 return np.interp(t,[0,3,5,9,11,18,20,28,35,39,48,53,58,65,77,88,108,193,232,269,334,367,384,391,407,413,419,429,435,440,442],
 [2,9,9,13,15,16,15,12,8,13,15,15,11,16,13,8,11,12,13,10,11,13,12,16,16,13,11,13,9,12,11])
rr=np.minimum(abs(X-21),abs(X-539))
dt=Y-8
rad=turning(dt)
ring=np.zeros_like(Y)
for y in [9,19,38,46,55,66,71,82,90,93,103,111,189,198,242,247,361,365,374,399,408,413,436]:
 ring+=E((dt-y)/1.95)
rad+=ring*2.8
theta=np.arcsin((np.where(X<280,X-21,X-539)/rad).clip(-1,1))
scroll=E((dt-150)/40)*np.cos(7*theta+.17*dt)
flute=sat((dt-220)/28)*sat((361-dt)/15)*np.cos(11*theta)
z=np.sqrt(np.maximum(rad**2-rr**2,.1))+scroll+flute+.2*wood
pil=illuminate(z,V(123,65,33)+f(wood+scroll+flute)*V(10,8,4)+f(ring**2)*V(54,40,21))
# Top valance, brocade pattern and brass drops.
dv=Y-15-5*s((t-3)*pi/278)**2
gold=V(184,115,57)
tex=overlay(V(114,35,28),thread(X*1.56,dv*1.56-4),.79)
for y in (3,6,31,35):tex+=f(E((dv-y)/.95))*gold*.64
z=5*E((dv-17)/11)+.34*s(t*.75)+.14*wood+2*E((dv-5)/2)+1.2*E((dv-33)/2)
rail=illuminate(z,tex,.91)
pend=np.abs((X+8.5)%17-8.5)
mask=(pend<3.4*(1-abs(dv-43)/6))|(pend<1.2)&(dv<44)&(dv>37)
pennant=illuminate(3*E(pend/2.7),gold)
# Footboard.
dd=Y-365
groove=E((dd-29+3*s(X*.168))/.94)
z=E((dd-24)/3)*2+E((dd-39)/2)*2+.16*noise(49,405)+1.2*groove
board=illuminate(z,V(106,49,31)+f(groove)*gold*.55,.55+.45*sat((Y-bottom)/14))
rgba=np.zeros((H,W,4),dtype=np.float32)
def paint(col,mask):
 rgba[mask,:3]=col[mask]
 rgba[mask,3]=255
paint(board,(dd>-12)&(dd<=45)&(X>21)&(X<538))
paint(q,(Y>top)&(Y<=bottom)&(X>20)&(X<540))
paint(pil,(rr<=rad)&(dt>0)&(dt<442))
paint(rail,(dv>0)&(dv<=38)&(X>1)&(X<559))
paint(pennant,mask&(X>4)&(X<556))
rgba[:,:,:3]*=1+f(brush)
Image.fromarray(rgba.clip(0,255).astype('uint8')).save(out)

