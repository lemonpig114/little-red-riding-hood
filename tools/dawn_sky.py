"""Offline gouache layers for the meadow. py tools/dawn_sky.py"""
import random,math,sys,re
from math import sin,cos,pi
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter,ImageColor
import numpy as np
out=Path(__file__).resolve().parents[1]/"godot_project/opening/art"
random.seed(37)
rng=np.random.default_rng(92)
r=random.uniform
def rgb(s):return ImageColor.getrgb('#'+s) if isinstance(s,str) else s
def color(s,f=0):return tuple(max(0,min(255,int(c+f))) for c in rgb(s))
def mix(s,t,w):return tuple(int(a*(1-w)+b*w) for a,b in zip(rgb(s),rgb(t)))
def start(w,h):
 global a,d,W,H
 W,H=w,h
 a=Image.new("RGBA",(W,H))
 d=ImageDraw.Draw(a)
def dots(x,y,w,h,c):
 d.ellipse((x-w,y-h,x+w,y+h),fill=rgb(c))
def poly(p,c): d.polygon(p,rgb(c))
def line(p,c,w=1):d.line(p,rgb(c),width=w)
def noise(k,ratio=1):
 return (np.asarray(Image.fromarray(rng.normal(127,40,(max(2,int(H/k)),max(2,int(W/k/ratio)))).clip(0,255).astype('uint8')).resize((W,H),Image.Resampling.BICUBIC),np.float32)-127)/40
def save(name,warp=1,blur=.45):
 n=noise(66)*3+noise(19)*2+noise(6)*2+noise(2)*2+noise(1)*3
 p=np.asarray(a)
 if warp:
  y,x=np.indices((H,W),np.int32)
  p=p[(y+np.rint((noise(6)+noise(2)*.45)*warp).astype('int32')).clip(0,H-1),(x+np.rint((noise(8)+noise(2)*.45)*warp).astype('int32')).clip(0,W-1)]
 else:p=p.copy()
 for i in range(3):p[:,:,i]=(p[:,:,i]+n).clip(0,255)
 im=Image.fromarray(p)
 if blur:im=im.convert("RGBa").filter(ImageFilter.GaussianBlur(blur)).convert("RGBA")
 if name and '--graze' not in sys.argv:im.save(out/('sky_'+name+'.png'),compress_level=3)
 print(name,flush=True)
 return im
def layer(f,c):
 poly([(x,f(x)) for x in range(0,W+2,2)]+[(W,H),(0,H)],c)
def woods(x,y,h,shade,mid,light):
 wd=h*r(.23,.52)
 line([(x,y+2),(x-1,y-h*.7)],shade,max(1,int(h*.07)))
 for i in range(24):
  u,v=r(-1,1),r(-1,1)
  X=x+u*wd*.68*math.sqrt(1-v*v)
  Y=y-h*(.57+.32*v)
  size=wd*r(.22,.51)
  dots(X,Y,size,size*1.15,color(shade,r(-6,5)))
 for i in range(40):
  u,v=r(-1,.7),r(-.8,1)
  X=x+u*wd*.71*math.sqrt(1-v*v)-.13*wd
  Y=y-h*(.61+.32*v)
  size=wd*r(.05,.36)
  dots(X,Y,size,size,color(light if v-u>1.03 else mid,r(-7,7)))
def cottage(x,y,w,church=False):
 h=w*(1.86 if church else .51)
 s=w*.36
 poly([(x,y),(x,y-h),(x+w,y-h),(x+w,y)],'eed8ae')
 poly([(x,y),(x,y-h),(x-s*.45,y-h-s),(x-s,y-h),(x-s,y)],'b9a893')
 t=h*(.6 if church else .83)
 poly([(x-s-2,y-h+2),(x-s*.48,y-h-t),(x+w-s*.45,y-h-t),(x+w+2,y-h+2)],'a5705b')
 poly([(x-s-2,y-h+2),(x-s*.48,y-h-t),(x,y-h+1)],'887268')
 for k in (.18,.55,.8):
  line([(x+w*k,y-h*.69),(x+w*k,y-h*.35)],'867973',max(1,int(w*.085)))
 if church:line([(x+w*.3,y-h-t-7),(x+w*.3,y-h-t)],'887268')
def sky():
 start(3000,1440)
 for y in range(H):line([(0,y),(W,y)],mix('6eacc7','ffe9be',min(1,y/630)**.85))
 for x,y,w in [(330,372,630),(1200,290,350),(2090,414,720),(2700,166,580),(80,60,600),(1560,449,520),(1010,478,380),(1860,220,205)]:
  for j in range(36):
   u=r(-1,1)
   s=w*(1.2-u*u)*r(.025,.14)
   Y=y-s*r(.25,1.25)
   dots(x+u*w*.48,Y,s*1.54,s,'fff5da')
   dots(x+u*w*.48+10,Y+s*.2,s*1.55,s*.92,'f7efda')
  for j in range(80):
   dots(x+r(-.65,.64)*w,y+r(-.05,.05)*w,w*r(.02,.21),r(1,6),'f7efda')
 for j,c in enumerate(['c1c9bb','aabebb','91afab','86a49b']):
  f=lambda x:490+51*j+57*sin(.006*x+j*3)+22*sin(.016*x+j)+6*sin(.052*x)+3*sin(.113*x+2*j)
  layer(f,c)
  for x in range(0,W,5):
   Y=f(x)
   line([(x,Y-1),(x,Y-r(0,9))],c,3)
  for y in range(599+j*51,710+j*49):
   z=(y-440-j*49)/270
   line([(0,y),(W,y)],mix(c,'fae4b3',.68*z))
 save('air',2.2,2)
def village():
 start(4400,1430)
 for j,c in enumerate(['aeb786','9ba874','829972']):
  f=lambda x:570+57*j+48*sin(x*.005+4*j)+24*cos(.008*x)
  layer(f,c)
  for x in range(0,W,6):
   if sin(x*.028+j)+sin(x*.014)<.3: woods(x,f(x)+4,r(10,41),color(c,-30),color(c,-14),c)
  for x in range(0,W,50):
   y=f(x)+r(5,42)
   dots(x,y,r(18,89),r(1,7),color(c,r(4,16)))
  if j==1:
   for x in [1190,1850,2140,3110,3650]:
    for i in range(14):
     X=x+r(-160,160)
     cottage(X,f(X)+r(-4,14),r(17,58),i==3)
    for X in range(x-165,x+165,17):woods(X,f(X)+r(25,52),r(14,65),'738872','889667','bdba77')
 save('village',.85,1.1)
def sheep(x,y,s,heads,alternate):
 dots(x+s*.42,y,s*.93,s*.17,'8d924e')
 for u in [-.39,-.21,.23,.44]:line([(x+s*u,y-s*.36),(x+s*(u+.05),y)],'5c5842',max(1,int(s*.095)))
 dots(x,y-s*.46,s*.66,s*.39,'cec7a4')
 for i in range(20):
  u=r(-.46,.46)
  dots(x+s*u,y-s*r(.42,.72),s*.19,s*.15,color('fcf1d6',r(-13,8)))
 sign=random.choice([-1,1])
 z=random.choice([.24,.65])
 # Reserve disjoint head patches, including the blur and warp margins.
 left=round(x+sign*s*.53)-16
 top=round(y)-38
 if all(abs(left-l)>=32 or abs(top-t)>=46 for l,t,_ in heads):
  heads.append((left,top,z<.5))
  if isinstance(alternate,float):
   other=.65 if z<.5 else .24
   z=z+(other-z)*alternate
  elif alternate:z=.65 if z<.5 else .24
 dots(x+sign*s*.56,y-s*z,s*.16,s*.23,'564f40')
 dots(x+sign*s*.51,y-s*(z+.12),s*.26,s*.08,'645947')
def field(alternate=False):
 heads=[]
 start(7280,1450)
 f=lambda x:709+68*sin((x-4550)*.0045)+23*cos(x*.009)
 layer(f,'afae58')
 for x in range(0,W,9):
  if abs(x-4660)>265 and sin(x*.013)+.62*sin(x*.005)<.08:
   woods(x,f(x)+6,r(46,112),'526d57','758849','a5ac5e')
 for _ in range(4500):
  x=r(0,W)
  y=f(x)+r(0,300)
  c=mix('cdd06d','718249',min(1.,max(0,(y-f(x))/190+.27*sin(x*.009)+.15*cos(y*.045))))
  poly([(x-72,y-4),(x+30,y-4),(x+67,y+7),(x,y+11)],color(c,r(-5,5)))
 for _ in range(13000):
  x=r(0,W)
  y=f(x)+r(0,250)
  dots(x,y,r(.6,5),r(.5,1.2),random.choice(['dfd378','ebde9a','94a345','8b914c']))
 x=4660;y=f(x)+7
 for i in range(0,440,2):
  X=x-23-i*.5+sin(i*.027)*i*.49
  d.rectangle([X-i*.22-7,y+i,X+i*.22+7,y+i],color('d7bc7e',r(-3,4)))
 for j in [1350,2260,3400,3920,4170,4960,5510,5800]:
  for i in range(6):
   u=j+r(-110,110)
   sheep(u,f(u)+r(21,124),r(17,36),heads,alternate)
 for i in range(90):
  X=x+r(33,290)
  woods(X,f(X)+19,r(16,55),'5b7345','82933f','b4b557')
 mill(x,y)
 for j in [1630,1960,2880,3750,5340,6380]:
  for i in range(13):
   X=j+r(-120,120)
   woods(X,f(X)+170,r(88,201),'355647','5a763d','939d47')
 return save(None if alternate else 'field',.54,.53),heads

def pasture():
 # Replay exactly the same paint strokes and paper texture in both poses.
 state=random.getstate(),rng.bit_generator.state
 base,heads=field()
 random.setstate(state[0])
 rng.bit_generator.state=state[1]
 other,_=field(True)
 atlas=Image.new('RGBA',(8*36,((len(heads)+7)//8)*50))
 data=[]
 for x,y,down in heads:
  box=(x,y,x+32,y+46)
  if base.crop(box).tobytes()==other.crop(box).tobytes():continue
  i=len(data)
  atlas.paste(other.crop((x-2,y-2,x+34,y+48)),(i%8*36,i//8*50))
  base.paste(other.crop(box),box)
  data.append(f'Vector3i({x},{y},{int(down)})')
 assert base.tobytes()==other.tobytes()
 atlas.save(out/'sky_graze.png')
 (out/'flock.gd').write_text('# Generated by dawn_sky.py. x, y, initially grazing.\nconst HEADS = [\n\t'+',\n\t'.join(data)+'\n]\n',encoding='utf8')
def mill(x,y):
 dots(x+86,y,174,16,'8d934e')
 for i in range(237):
  w=88-i*.139
  line([(x-w,y-i),(x+w,y-i)],'9d8065')
  line([(x-w,y-i),(x+w*.46,y-i)],'dfc699')
  line([(x-w*.95,y-i),(x+w*.13,y-i)],'f9dfac')
 for i in range(160):
  u,v=r(-49,37),r(-223,-8)
  line([(x+u,y+v),(x+u+r(2,10),y+v)],'e6c893',2)
 for u,v in [(-24,-26),(-16,-110),(34,-167),(48,-65)]:
  w=18 if v==-26 else 8
  dots(x+u,y+v-10,w,11,'634f46')
  d.rectangle((x+u-w,y+v-10,x+u+w,y+v+w*1.34),'#634f46')
  line([(x+u-w-3,y+v+w*1.34),(x+u+w+3,y+v+w*1.34)],'875845',4)
 for v in [81,87,219,225]:
  line([(x-83,y-v),(x+83,y-v)],'704637',4)
 for u in range(-82,83,13):
  line([(x+u,y-87),(x+u,y-112)],'564135',3)
 line([(x-84,y-112),(x+84,y-112)],'694634',4)
 poly([(x-80,y-229),(x-30,y-284),(x,y-308),(x+76,y-229)],'984737')
 poly([(x-12,y-296),(x,y-308),(x+76,y-229),(x+15,y-229)],'603536')
 for i in range(6):
  line([(x-73+i*10,y-234-i*11),(x+5-i*3,y-234-i*11)],'b3593e',3)
 line([(x,y-305),(x,y-336)],'704434',4)
 poly([(x,y-335),(x+51,y-329),(x,y-319)],'a03d30')
 print('hub',x,y-239)
def rotor():
 start(480,480)
 for a0 in range(4):
  def p(u,v):
   return [(240+u,240+v),(240-v,240+u),(240-u,240-v),(240+v,240-u)][a0]
  poly([p(43,0),p(50,25),p(211,39),p(219,0)],'fff0cd')
  line([p(48,26),p(211,40)],'8e694b',3)
  line([p(0,0),p(223,0)],'623b2a',7)
  for i in range(50,220,17):
   line([p(i,0),p(i-3,26+i*.069)],'b18b63',2)
  line([p(0,0),p(215,0)],'bd8761',2)
 dots(240,240,19,19,'603329')
 dots(238,238,12,12,'ac7751')
 dots(237,237,7,7,'714731')
 save('rotor',.27,.45)
def graze():
 # Replay the original drawing at intermediate head heights. Only write a
 # separate animation atlas after matching both existing endpoints.
 state=random.getstate(),rng.bit_generator.state
 heads=re.findall(r'Vector3i\((\d+),(\d+),\d\)',(out/'flock.gd').read_text('utf8'))
 base=Image.open(out/'sky_field.png').convert('RGBA')
 other=Image.open(out/'sky_graze.png').convert('RGBA')
 atlas=Image.new('RGBA',(17*36,len(heads)*50))
 for i in [0,16,*range(1,16)]:
  random.setstate(state[0])
  rng.bit_generator.state=state[1]
  painted,_=field(i/16.)
  for j,(x,y) in enumerate(heads):
   x,y=int(x),int(y)
   tile=painted.crop((x-2,y-2,x+34,y+48))
   if i==0:assert tile.tobytes()==base.crop((x-2,y-2,x+34,y+48)).tobytes()
   if i==16:
    l,t=j%8*36,j//8*50
    assert tile.tobytes()==other.crop((l,t,l+36,t+50)).tobytes()
   atlas.paste(tile,(i*36,j*50))
 atlas.save(out/'sky_nod.png')
 print('Verified both endpoints:',len(heads),'sheep, 17 poses')

if __name__=='__main__':
 sky();village()
 if '--graze' in sys.argv:graze()
 else:pasture();rotor()

