"""Blender 5.2: blender -b --factory-startup -P build.py -- final"""
import bpy as b, numpy as np, sys
from pathlib import Path
from math import *
from mathutils import Vector
out=Path(__file__).parent
final='final' in sys.argv
b.ops.wm.read_factory_settings(use_empty=True)
b.context.preferences.filepaths.save_version=0
s=b.context.scene
s.render.engine='CYCLES'
s.cycles.samples=5 if final else 2
s.cycles.max_bounces=2
s.cycles.use_denoising=True
s.render.use_persistent_data=True
s.render.resolution_x=s.render.resolution_y=1280 if final else 550
s.render.resolution_percentage=100
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.world=b.data.worlds.new('Daylight')
s.world.color=(.64,.72,.9)
rng=np.random.default_rng(517)
def rgb(h):return (np.array(list(bytes.fromhex(h)))/255)**2.2
def mat(name,h=None,rough=.72,bump=0):
 m=b.data.materials.new(name)
 n=m.node_tree.nodes
 bs=n.get('Principled BSDF')
 bs.inputs['Roughness'].default_value=rough
 bs.inputs['Specular IOR Level'].default_value=.22
 if h:
  m.diffuse_color=bs.inputs[0].default_value=(*rgb(h),1)
 else:
  a=n.new('ShaderNodeAttribute');a.attribute_name='pigment';a.location=(-420,320)
  m.node_tree.links.new(a.outputs[0],bs.inputs[0])
 if bump:
  t=n.new('ShaderNodeTexVoronoi');t.location=(-690,-100);t.inputs['Scale'].default_value=bump
  f=n.new('ShaderNodeBump');f.location=(-350,-100);f.inputs['Distance'].default_value=.004;f.inputs['Strength'].default_value=.42
  m.node_tree.links.new(t.outputs[0],f.inputs['Height']);m.node_tree.links.new(f.outputs[0],bs.inputs['Normal'])
 return m
coat=mat('Undercoat');hair=mat('Silver guard hairs',None,.91)
ink=mat('Lid','211920',.52);lip=mat('Lip','32232a');nose=mat('Leather','26232a',.33,35)
hole=mat('Depth','0d090e');rose=mat('Tongue','995456');ivory=mat('Ivory','dcc8a4')
amber=mat('Iris',None,.18);white=mat('Reflection','fff4df',.12)
white.node_tree.nodes.get('Principled BSDF').inputs['Emission Color'].default_value=(1,.94,.84,1)
white.node_tree.nodes.get('Principled BSDF').inputs['Emission Strength'].default_value=2
def group(n):
 global col
 col=b.data.collections.new(n);s.collection.children.link(col)
group('00 | Pose')
def obj(n,d):
 o=b.data.objects.new(n,d);col.objects.link(o);return o
root=obj('Nod',None);jaw=obj('Mandible',None);jaw.parent=root;jaw.location=(0,-.33,-.34)
parent=root
def pigment(d,c):
 a=d.attributes.new('pigment','FLOAT_COLOR','POINT')
 a.data.foreach_set('color',np.column_stack((c,np.ones(len(c)))).astype('f').ravel())
def mesh(n,v,f,m,c=None,sub=0):
 d=b.data.meshes.new(n);d.from_pydata(v,[],f);d.update()
 o=obj(n,d);o.parent=parent
 if parent==jaw:o.location=-jaw.location
 d.materials.append(m)
 if c is not None:pigment(d,c)
 for a in d.polygons:a.use_smooth=True
 if sub:o.modifiers.new('Silk','SUBSURF').levels=sub
 return o
def grid(n,fn,U,V,m,colors=None,wrap=False,sub=0):
 v=[fn(i/U,j/V) for j in range(V+1) for i in range(U+1)]
 f=[(a,a+1,a+U+2,a+U+1) for j in range(V) for i in range(U) for a in [j*(U+1)+i]]
 return mesh(n,v,f,m,colors(np.array(v)) if colors else None,sub)
def ball(n,p,r,m):
 return grid(n,lambda u,v:np.array(p)+np.array(r)*[cos(2*pi*u)*sin(pi*v),sin(2*pi*u)*sin(pi*v),-cos(pi*v)],40,24,m)
def tube(n,points,r,m):
 p=np.array(points);t=np.gradient(p,axis=0);t/=np.linalg.norm(t,axis=1)[:,None]
 a=np.cross(t,[0,1,0]);a/=np.maximum(1e-7,np.linalg.norm(a,axis=1)[:,None]);d=np.cross(t,a)
 def ring(u,v):
  i=round(v*(len(p)-1))
  return p[i]+r[i]*(a[i]*cos(2*pi*u)+d[i]*sin(2*pi*u))
 return grid(n,ring,10,len(p)-1,m)
def mix(a,h,f):return a+(rgb(h)-a)*np.clip(f,0,1)[:,None]
def G(x):return np.exp(-x*x)
def mask(p):
 x,y,z=p.T;x=abs(x)
 c=np.tile(rgb('6d6663'),(len(x),1))
 c=mix(c,'423f43',.48*G((x-.68)/.39)*G((z-.48)/.64)+.55*G(x/.085)*G((z-.59)/.43))
 c=mix(c,'a18a77',G(x/.37)*G((z-.03)/.55))
 c=mix(c,'ede0c7',(1.05-z*6+.16*np.sin(8*x))*np.clip((x-.21)*6,0,1)+np.clip((-z-.22)*8,0,1))
 c=mix(c,'392f30',G((x-.47)/.176)*G((z-.14)/.115)+.85*G((x-.368)/.055)*G((z-.018)/.2))
 c=mix(c,'c0b19b',G((x-.40)/.132)*G((z-.355)/.089))
 c=mix(c,'f6e7cc',np.clip((-y-1.05)*2,0,1)*np.clip((-z-.16)*9,0,1))
 return c
def unit(x):return x/np.maximum(np.linalg.norm(x,axis=1)[:,None],1e-7)
def strands(n,p,r,c):
 d=b.data.hair_curves.new(n)
 d.add_curves([p.shape[1]]*len(p))
 d.attributes['position'].data.foreach_set('vector',p.astype('f').ravel())
 d.attributes.new('radius','FLOAT','POINT').data.foreach_set('value',r.astype('f').ravel())
 pigment(d,c.reshape(-1,3));d.materials.append(hair)
 o=obj(n,d);o.parent=parent
 if parent==jaw:o.location=-jaw.location
 return o
def groom(o,count,kind,q=1):
 d=o.data;v=np.array([a.co[:] for a in d.vertices])
 f=np.array([a.vertices[:] for a in d.polygons])
 A,B,C,D=v[f].transpose(1,0,2)
 areas=np.linalg.norm(np.cross(B-D,C-A),axis=1)
 N=int(count*(1 if final else .38))
 k=rng.choice(len(f),N,p=areas/areas.sum())
 u,w=rng.random((2,N,1));p=(A[k]*(1-u)+B[k]*u)*(1-w)+(D[k]*(1-u)+C[k]*u)*w
 x,y,z=p.T
 norm=unit(np.cross((B-A)[k],(D-A)[k]))
 R=lambda:rng.normal(size=N)
 if kind=='lid':
  norm=np.tile([q*.56,-.824,0],(N,1))
  direction=np.tile([q*.824,.56,.24],(N,1));length=np.full(N,.036);c=mask(p)*.62
 elif kind=='mask':
  norm*=np.sign((norm*(p-[0,0,-.07])).sum(1))[:,None]
  cheek=G((abs(x)-.82)/.38)*G((z+.14)/.58)
  length=.041+.11*np.clip(y+1.04,0,1)+.259*cheek
  direction=np.stack((x*.73,np.ones(N)*.93,.41*np.tanh(6*(z-.08))-.94*cheek),1)
  c=mask(p+R()[:,None]*.014)
 elif kind=='ear':
  norm*=np.sign(norm[:,1])[:,None]*np.where(y<-.093,-1,1)[:,None]
  direction=np.stack((q*(.28-.7*(abs(x)-.68)),.25+0*x,.86+0*x),1)
  length=.045+.095*G((z-.91)/.23);c=earpaint(p)
 else:
  norm*=np.sign((norm*(p-[0,-1.16,-.46])).sum(1))[:,None]
  direction=np.stack((x,.7+0*x,-.56+0*x),1);length=.049+.12*np.clip(y+1.45,0,1);c=mask(p)
 length*=np.clip(1+.26*R(),.42,2)
 direction=unit(direction+.125*rng.normal(size=p.shape))
 tang=unit(direction-norm*(direction*norm).sum(1)[:,None])
 t=np.array([0,.33,.71,1])[None,:,None]
 path=p[:,None,:]-.004*norm[:,None,:]+length[:,None,None]*(t*tang[:,None,:]+(.69*t-.4*t*t)*norm[:,None,:]+t*t*rng.normal(size=(N,1,3))*.075)
 c=c*np.clip(.98+.37*R(),.28,1.85)[:,None]
 c=c[:,None,:]*np.array([.63,.95,1.1,.69])[None,:,None]
 radii=(.00149 if final else .0027)*rng.uniform(.58,1.33,(N,1))*[.85,1,.64,.07]
 return strands(kind+' | brushed',path,radii,c)
def spline(rows,t):
 i=min(int(t*(len(rows)-1)),len(rows)-2);u=t*(len(rows)-1)-i
 a,b,c,d=[rows[max(0,min(j,len(rows)-1))] for j in range(i-1,i+3)]
 return b+.5*u*((c-a)+u*((2*a-5*b+4*c-d)+u*(3*b-a-3*c+d)))
group('01 | Cranial planes')
rows=np.array([[-1.94,.14,-.2,-.35],[-1.81,.365,-.031,-.402],[-1.55,.445,.054,-.459],[-1.22,.471,.116,-.432],[-1,.527,.186,-.371],[-.84,.598,.374,-.362],[-.68,.761,.616,-.403],[-.43,.876,.792,-.524],[-.08,.94,.894,-.683],[.29,.922,.902,-.83],[.64,.791,.761,-.92],[.92,.518,.475,-.8],[1.13,.012,-.09,-.12]])
def skull(u,v):
 y,r,top,bot=spline(rows,v);a=u*2*pi
 x=r*sin(a);z=bot+(top-bot)*(.5+.5*cos(a))
 g=lambda X,Y,Z:exp(-X*X-Y*Y-Z*Z)
 e=g((abs(x)-.45)/.23,(y+.77)/.27,(z-.16)/.145)
 y+=.068*e
 y-=.149*g((abs(x)-.41)/.28,(y+.66)/.28,(z-.355)/.153)
 z-=.083*max(0,-y-.85)+.082*max(0,z-.41)
 x*=1+.077*g((abs(x)-.65)/.29,(y+.52)/.33,(z+.085)/.23)
 return x,y,z
head=grid('Brow • zygoma • bridge',skull,176,168,coat,mask)
groom(head,185000,'mask')
parent=jaw
lower=np.array([[-1.861,.014,-.384,-.405],[-1.73,.273,-.36,-.555],[-1.4,.35,-.36,-.632],[-1.02,.402,-.307,-.66],[-.65,.544,-.26,-.624],[-.29,.656,-.31,-.678],[.14,.45,-.42,-.77],[.34,.04,-.55,-.61]])
def chin(u,v):
 y,r,a,b=spline(lower,v);return r*sin(2*pi*u),y,b-.082*max(0,-y-.85)+(a-b)*(.5+.5*cos(2*pi*u))
groom(grid('Chin',chin,80,72,coat,mask),17000,'chin')
ball('Inner lip',(0,-1.31,-.428),(.314,.55,.088),lip)
ball('Tongue',(0,-1.3,-.365),(.268,.452,.072),rose)
parent=root
ball('Palate',(0,-1.27,-.308),(.306,.56,.089),hole)
group('02 | Ears')
def earpaint(p):
 x,y,z=p.T
 c=np.tile(rgb('665344'),(len(x),1))
 c=mix(c,'b69875',G((abs(x)-.75)/.37))
 return mix(c,'342628',G((abs(x)-.76-.19*(z-1))/.222)*G((z-1.03)/.34)*np.clip((-y+.025)*14,0,1))
for q in [-1,1]:
 def ear(u,v):
  a=2*pi*u;T=v**1.5
  w=.362*(1-T)**.59+.003
  x=w*sin(a);y=-.175+(.19-.074*q)*v-.239*cos(a)*(1-T)**.5
  y+=.143*max(0,cos(a))**4*sin(pi*v)
  return q*(.548+.351*v+x),y-.28*x, .29+(.99+.046*q)*v-.05*x
 groom(grid('Pinna',ear,80,65,coat,earpaint),18500,'ear',q)
 # Sweep short pale hairs inward from the folds, leaving the ear canal dark.
 for direction in [-1,1]:
  n=2600 if final else 950
  v=rng.uniform(.2,.95,(n,1));a=direction*rng.normal(.97,.17,(n,1))
  roots=np.array([ear(t[0]/(2*pi),h[0]) for t,h in zip(a,v)])
  t=np.array([0,.35,.7,1])[None,:,None]
  L=rng.uniform(.062,.208,(n,1))*(1.23-v)
  vec=np.column_stack((-q*direction*L,-.57*L,L*rng.uniform(.5,1.75,(n,1))))
  path=roots[:,None,:]+vec[:,None,:]*t+[0,-.04,0]*np.sin(t*pi)
  color=rgb('d1b99b')*rng.uniform(.46,1.15,(n,1,1))*np.array([.6,.88,1,.9])[None,:,None]
  strands('Ear fringe',path,np.tile([.0015,.0018,.001,.0001],(n,1)),color)
group('03 | Rhinarium')
def leather(u,v):
 a=2*pi*u;t=pi*(v-.5)
 x=.298*sin(a)*cos(t)*(1+.26*sin(t));z=-.273+.18*sin(t)
 y=-1.904-.169*cos(a)*cos(t)
 if cos(a)>0:
  y+=.062*exp(-((abs(x)-.141)/.068)**2-((z+.275)/.046)**2)+.013*exp(-(x/.011)**2)*max(0,-sin(t))
 return x,y,z
grid('Nasal plane',leather,144,88,nose)
for q in [-1,1]:
 def nostril(u,v):
  a=u*2*pi;x=.143+.082*cos(a)*v
  return q*x,-2.031+.5*(x-.143)+.031*(1-v*v),-.274+.04*sin(a)*v+.19*(x-.143)
 grid('Naris',nostril,52,18,hole)
 t=np.linspace(-.4,pi+.24,42)
 tube('Ala',[(q*(.143+.091*cos(a)),-2.03+.043*cos(a),-.273+.053*sin(a)+.018*cos(a)) for a in t],.015*np.sin(np.linspace(.02,pi-.02,len(t)))**.55,nose)
 t=np.linspace(0,1,48)
 tube('Lip seam',[(q*(.047+.312*sin(a*pi*.74)+.067*exp(-((a-.225)/.159)**2)),-1.908+.96*a,-.471-.018*sin(pi*a)+.107*a**3) for a in t],.018*np.sin(t*pi)**.4,lip)
 ball('Canine',(q*.226,-1.547,-.445),(.039,.056,.102),ivory)
 for j in range(4):
  for k in range(3):
   y=-1.697+.101*j+.037*k;z=-.254-.048*k+.02*j
   x=.394+.014*j-.021*k
   ball('Follicle',(q*x,y,z),(.012,.017,.011),lip)
   t=np.linspace(0,1,12)
   tube('Vibrissa',[(q*(x-.036+(.52+.076*sin(3*j+k))*a),y+(.12+.105*j)*a,z+(.116-.056*k+.038*cos(4*j+k))*a-(.135+.04*k)*a*a) for a in t],.0022*(1-t*.99),lip)
group('04 | Amber')
openparts=[];closedparts=[]
for q in [-1,1]:
 def E(u,v,off=0):
  return np.array([q*(.472+.824*u+.56*off),-.878+.56*u-.824*off,.164+v+.127*u])
 def eye(u,v):
  x=(2*u-1)*.164
  z=sin(pi*u)**.8*(.142*v-.074+.009*(u-.5))
  return E(x,z,.039-.035*(x/.164)**2-.029*(z/.09)**2)
 def colour(p):
  x,y,z=p.T;u=(abs(x)-.472)*.824+(y+.878)*.56
  z=z-.164-.127*u
  r=np.hypot(u+.032,z);a=np.arctan2(z,u+.032)
  c=np.tile(rgb('24181a'),(len(p),1))
  c=mix(c,'ae8f61',np.clip((.086-r)*105,0,1))
  c*=((.93+.17*np.sin(76*a+17*r)+.105*np.sin(129*a)-z*4.2))[:,None]
  return mix(c,'110d14',(.043-r)*500)
 openparts.append(grid('Amber • limbus',eye,112,56,amber,colour))
 for a in [-1,1]:
  t=np.linspace(0,1,52);p=[eye(i,(a+1)/2) for i in t]
  openparts.append(tube('Wet lid',p,.006+(.014 if a>0 else .007)*np.sin(t*pi),ink))
  def mantle(u,v):
   return eye(u,(a+1)/2)+np.array([-q*.06*v,.26*v,a*v*(.053+.073*sin(pi*u))])
  openparts.append(grid('Orbital fold',mantle,52,14,coat,mask))
  openparts.append(groom(openparts[-1],1800,'lid',q))
 for x,z,r in [(-.043,.027,.008),(-.017,.034,.003),(.029,-.04,.004)]:
  openparts.append(ball('Catchlight',E(x,z,.036),(r,r,r),white))
 closedparts.append(grid('Resting eyelid',lambda u,v:E(.164*(2*u-1),.25*(v-.5),.016-.118*((2*u-1)**2+(2*v-1)**2)),52,28,coat,mask))
 closedparts.append(groom(closedparts[-1],3200,'lid',q))
 closedparts.append(tube('Lash line',[E(.164*(2*i-1),-.022*sin(pi*i),.023-.118*(2*i-1)**2) for i in t],.012*np.sin(t*pi),ink))
def blink(state):
 for parts,value in [(openparts,state),(closedparts,not state)]:
  for o in parts:o.hide_render=o.hide_viewport=value
blink(False)
root.location=(0,-.175,8.93)
root.scale=(1.235,1.19,1.318)
parent=None
def sat(x):return np.clip(x,0,1)
def pelage(p,kind):
 x,y,z=p.T
 a=abs(x)
 noise=.08*np.sin(y*3+z*4)+.062*np.cos(x*6+y*4-z*3)+.04*np.cos(12*z+7*y)
 c=np.tile(rgb('908276'),(len(p),1))
 if kind=='tail':
  c=mix(c,'423d41',sat((y-10.4)*.51+(2.8-z)*.75))
  return mix(c,'343038',sat((y-12.94)*.94+noise))
 if kind in ['front','rear','foot']:
  c=mix(c,'b19a7e',sat((6.3-z)*.55))
  c=mix(c,'c6b8a3',sat((3.9-z)*.45+noise+(1-a)*.42))
  c=mix(c,'695d56',.5*G((z-1.4)/1.2)*sat((a-.8)*5))
  return mix(c,'504b4b',sat((z-5.5)*.725+noise))
 # Saddle, silver flanks, ochre guard hairs and a pale throat.
 c=mix(c,'564f4e',sat((z-5.8)*.73+noise+.24*np.sin(y*1.6)))
 c=mix(c,'36343a',sat((z-6.86)*1.08+noise)*sat((y-.6)*.84))
 c=mix(c,'a49d92',.69*G((z-6.74+.32*np.cos(1.6*y))/.52)*sat(1.9-y*.35))
 c=mix(c,'c4ac8c',.6*G((z-5.4)/.76))
 c=mix(c,'e5d8bf',sat((4.91+.35*G((y-7.5)/1.7)-z)*1.35+noise))
 bib=sat((1.64-y)*1.5+.31*(z-6)-a*1.73+noise)
 c=mix(c,'e6dcc8',bib)
 return mix(c,'655f59',sat((z-8)*.91)*sat((y-.3)*2))
def fur(o,count,kind):
 d=o.data;v=np.array([i.co[:] for i in d.vertices])
 f=np.array([i.vertices[:] for i in d.polygons])
 A,B,C,D=v[f].transpose(1,0,2)
 cross=np.cross(B-D,C-A);areas=np.linalg.norm(cross,axis=1)
 N=int(count*(1 if final else .21))
 k=rng.choice(len(f),N,p=areas/areas.sum())
 u,w=rng.random((2,N,1));p=(A[k]*(1-u)+B[k]*u)*(1-w)+(D[k]*(1-u)+C[k]*u)*w
 x,y,z=p.T;nx,ny,nz=norm=unit(cross[k]).T
 norm=norm.T
 R=lambda:rng.normal(size=N)
 a=abs(x)
 if kind=='body':
  bib=sat((2.8-y)*.69)
  length=.211+.293*bib+.073*sat(-nz)+.11*G((y-2)/1.4)
  length*=1-.57*sat((z-8.25)*1.55)
  direction=np.stack((.33*x,.96-.26*bib,-.48-.43*bib+.4*sat(nz)),1)
 elif kind=='tail':
  length=.419+.21*G((z-3.3)/1.8)-.32*sat((y-13.04)*1.12)
  direction=np.stack((x*.11,.54+.68*sat(2.55-z),-.99+.91*sat(2.37-z)),1)
 else:
  length=.065+sat((z-2.55)*.45)*(.139+.16*sat(ny))+.08*G((z-3.8)/.45)*sat(ny)
  direction=np.stack((nx*.16,.05+.37*ny,-1+0*z),1)
  if kind=='foot':
   length[:]=.07;direction[:,1]=-.78
 drift=np.sin(7*x+4*y+3*z)*np.cos(9*y-4*z)
 length*=np.clip(.95+.24*R()+.13*drift,.33,1.74)
 direction[:,0]+=.084*drift
 tang=unit(direction-norm*(direction*norm).sum(1)[:,None]+.124*rng.normal(size=p.shape))
 t=np.array([0,.31,.67,1])[None,:,None]
 flow=t*tang[:,None,:]+(.71*t-.43*t*t)*norm[:,None,:]+t*t*(rng.normal(size=(N,1,3))*.078+[0,0,-.18])
 path=p[:,None,:]-.009*norm[:,None,:]+length[:,None,None]*flow
 path[:,:,2]=np.maximum(.007,path[:,:,2])
 c=pelage(p+R()[:,None]*.038,kind)*np.clip(.99+.39*R(),.21,2.1)[:,None]
 c=c[:,None,:]*np.array([.58,.95,1.08,.59])[None,:,None]
 r=(.00293 if final else .0058)*rng.uniform(.64,1.35,(N,1))*[.89,1,.66,.045]
 if kind=='foot':r*=.65
 strands(o.name+' • guard',path,r,c)
def sweep(name,rows,kind,count,U=68,V=92):
 # Sections give center and two radii with a tilt in the sagittal plane.
 rows=np.array(rows,float)
 def section(u,v):
  x,y,z,w,h,theta=spline(rows,v);theta=radians(theta)
  a=u*2*pi;side=sin(a);k=cos(a)
  if kind=='body':
   w*=1+.044*cos(2*y+z)*side**2
  return x+side*w,y+k*h*sin(theta),z+k*h*cos(theta)
 o=grid(name,section,U,V,coat,lambda p:pelage(p,kind))
 fur(o,count,kind)
 return o
group('05 | Throat • withers • loin')
sweep('Mantle',[
(0,.01,8.94,.32,.4,61),(0,.4,8.59,.86,.99,58),(0,.73,8.13,1.02,1.22,52),
(0,1.1,7.44,1.13,1.46,46),(0,1.55,6.73,1.23,1.83,38),
(0,2.25,6.33,1.26,1.84,22),(0,3.21,6.06,1.305,1.916,7),
(0,4.3,6.0,1.29,1.775,0),(0,5.48,6.03,1.21,1.495,0),
(0,6.63,6.05,1.05,1.43,0),(0,7.44,6.15,.94,1.28,0),
(0,8.45,6.02,1.13,1.5,0),(0,9.31,5.91,1.17,1.49,0),
(0,10.04,5.89,.82,1.09,0),(0,10.36,5.94,.02,.03,0)],'body',365000,112,176)
group('06 | Brush')
sweep('Brush',[(0,9.59,6.52,.13,.19,9),(0,10.26,6.32,.4,.44,27),(.02,10.84,5.64,.47,.54,58),(.09,11.21,4.66,.56,.64,67),(.15,11.63,3.56,.6,.7,65),(.14,12.22,2.65,.62,.74,51),(.03,12.93,2.08,.394,.47,30),(-.1,13.59,2.012,.186,.212,4),(-.25,14.19,2.26,.017,.022,-18)],'tail',98000)
horn=mat('Horn','393339',.42)
def paw(x,y,scale):
 def foot(name,center,r,amount):
  def fn(u,v):
   a=u*2*pi;t=(v-.5)*pi
   return (center[0]+r[0]*cos(t)*sin(a),center[1]+r[1]*cos(t)*cos(a),max(.026,center[2]-r[2]*sin(t)))
  o=grid(name,fn,32,24,coat,lambda p:pelage(p,'foot'));fur(o,amount,'foot')
 foot('Metacarpal',(x,y-.09,.335),(.394*scale,.535,.346),4100)
 for i in range(4):
  side=i-1.5;X=x+side*.212*scale;Y=y-.59+.127*(abs(side)-.5)
  foot('Digit',(X,Y,.226),(.142*scale,.301,.251 if abs(side)<1 else .221),1500)
  t=np.linspace(0,1,13)
  tube('Horn',[(X+.018*side*j,Y-.215-.191*j,.206-.142*j*j) for j in t],.067*(1-t**1.8)+.001,horn)
for q in [1,-1]:
 group('07 | Near limbs' if q==1 else '08 | Far limbs')
 X=.845*q;F=2.11 if q==1 else 3.28
 sweep('Scapula • radius',[(X*.86,3.16,7.56,.12,.21,90),(X*.94,2.94,6.98,.47,.79,90),(X,2.48,6.14,.625,.95,90),(X,2.35,5.46,.61,.85,90),(X,2.62,4.84,.501,.72,90),(X,2.72+.29*(F-2.11),4.13,.411,.545,90),(X,2.64+.36*(F-2.11),3.8,.391,.474,90),(X,2.52+(F-2.11)*.53,3.29,.332,.404,90),(X,F+.26,2.45,.262,.307,90),(X,F+.17,1.44,.207,.255,90),(X,F+.156,1.15,.238,.292,90),(X,F+.08,.84,.211,.235,90),(X,F,.48,.258,.326,90),(X,F,.23,.15,.22,90)],'front',55000)
 paw(X,F,1.05)
 H=10.01 if q==1 else 8.21
 X=.78*q
 sweep('Thigh • hock',[(X*.77,8.93,7.27,.12,.15,90),(X,8.98,6.87,.466,.87,90),(X,8.97,6.12,.634,1.177,90),(X,8.8,5.32,.623,1.207,90),(X,8.41+(H-10)*.39,4.38,.528,.933,90),(X,8.38+(H-10)*.54,3.94,.427,.671,90),(X,8.64+(H-10)*.6,3.56,.366,.609,90),(X,9.35+(H-10)*.77,2.98,.31,.565,90),(X,H+.19,2.34,.222,.376,90),(X,H+.34,2.12,.244,.311,90),(X,H+.304,1.83,.191,.234,90),(X,H+.147,1.19,.166,.197,90),(X,H,.56,.221,.262,90),(X,H,.275,.148,.157,90)],'rear',66000)
 paw(X,H,.96)
group('09 | Daylight')
def aim(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def light(p,w,size,c,target=(0,3,6)):
 l=b.data.lights.new('Softbox','AREA');l.energy=w;l.shape='DISK';l.size=size;l.color=c
 o=obj('Softbox',l);o.location=p;aim(o,target)
light((6,-6,15),1980,8,(1,.88,.73))
light((-5,6,14),2750,7,(1,.83,.68))
light((-6,-6,11),730,5,(.77,.86,1))
light((2,-4,9.9),128,2.5,(1,.95,.88),(0,0,9))
cam=obj('Portrait',b.data.cameras.new('Portrait'));cam.data.type='ORTHO';s.camera=cam
light((6,9,10),1540,8,(.83,.89,1),(0,8,4))
paper=mat('Linen','d2c4b1')
bs=paper.node_tree.nodes.get('Principled BSDF')
bs.inputs['Emission Color'].default_value=(.445,.396,.332,1)
bs.inputs['Emission Strength'].default_value=.57
# Soften the wash along the contact plane.
nt=paper.node_tree
geo=nt.nodes.new('ShaderNodeNewGeometry')
sep=nt.nodes.new('ShaderNodeSeparateXYZ')
nt.links.new(geo.outputs['Position'],sep.inputs[0])
def mathnode(op,a,c):
 m=nt.nodes.new('ShaderNodeMath');m.operation=op
 for i,l in enumerate([a,c]):
  if isinstance(l,(int,float)):m.inputs[i].default_value=l
  else:nt.links.new(l,m.inputs[i])
 return m.outputs[0]
wash=.87
for xx,yy,ww,dd,amount in [(0,5.4,2.5,6.95,.39),(.845,1.82,.59,.87,.88),(-.845,3.13,.59,.87,.88),(.78,9.68,.55,.87,.88),(-.78,7.86,.55,.87,.88),(0,-6.39,.82,1.6,.63)]:
 if yy<0:
  basewash=wash
 dx=mathnode('MULTIPLY',mathnode('SUBTRACT',sep.outputs[0],xx),1/ww)
 dy=mathnode('MULTIPLY',mathnode('SUBTRACT',sep.outputs[1],yy),1/dd)
 dist=mathnode('ADD',mathnode('MULTIPLY',dx,dx),mathnode('MULTIPLY',dy,dy))
 wash=mathnode('MULTIPLY',wash,mathnode('SUBTRACT',1,mathnode('MULTIPLY',amount,mathnode('POWER',.16,dist))))
redwash=wash
wash=basewash
nt.links.new(wash,bs.inputs['Emission Strength'])
color=nt.nodes.new('ShaderNodeMixRGB')
color.inputs[1].default_value=(.06,.044,.039,1);color.inputs[2].default_value=(.72,.62,.48,1)
nt.links.new(wash,color.inputs[0]);nt.links.new(color.outputs[0],bs.inputs[0])
s.world.node_tree.nodes.get('Background').inputs[0].default_value=(.195,.222,.275,1)
grid('Paper',lambda u,v:((u-.5)*2500,(v-.5)*2500,0),1,1,paper)
def shot(name,frame,angle,target,width,aspect,yaw=0,nod=0,tilt=.055,closed=False,gape=0):
 a=radians(angle)
 cam.location=Vector(target)+Vector((38*sin(a),-38*cos(a),38*tilt))
 aim(cam,target);cam.data.ortho_scale=width
 root.rotation_euler=(radians(nod),0,radians(yaw));jaw.rotation_euler.x=radians(gape);blink(closed)
 s.render.filepath=str(out/(name+'.png'))
 s.timeline_markers.new(name,frame=frame)
 for o,attrs in [(cam,['location','rotation_euler']),(cam.data,['ortho_scale']),(root,['rotation_euler']),(jaw,['rotation_euler']),(cam,['scale'])]+[(a,['hide_render','hide_viewport']) for a in openparts+closedparts]:
  for attr in attrs:
   o.keyframe_insert(data_path=attr,frame=frame)
 s.frame_set(frame)
 s.render.resolution_x=(2100 if final else 860) if aspect>1.3 else (1400 if final else 640)
 s.render.resolution_y=round(s.render.resolution_x/aspect)
 b.ops.render.render(write_still=True)
shot('profile',1,90,(0,6,5.24),19.12,1.53,5,3)
shot('three_quarter',2,39,(0,4.43,5.23),14.6,1.13,6,3,.093)
shot('portrait',3,45,(0,-.12,8.88),4.98,1,5,5)
shot('front',4,0,(0,0,8.83),4.56,1,0,6)

shot('listening',5,59,(0,1.5,6.88),12.85,1.46,28,10,.052)
shot('stance',6,6,(0,1.35,5.31),12.98,1.0,-14,5,.085)
if final:
 # Keep the stored landscape camera wide enough for each square detail view.
 s.render.resolution_x=2100;s.render.resolution_y=1372
 for i,aspect in enumerate([1.53,1.13,1,1,1.46,1],1):
  s.frame_set(i)
  cam.data.ortho_scale*=1.53/aspect
  cam.data.keyframe_insert(data_path='ortho_scale',frame=i)
 s.frame_start=1;s.frame_end=6;s.frame_set(1)
 for area in b.context.screen.areas:
  if area.type=='VIEW_3D':
   area.spaces.active.region_3d.view_perspective='CAMERA'
   area.spaces.active.overlay.show_overlays=False
   area.spaces.active.shading.color_type='MATERIAL'
 s.render.filepath='//preview.png'
 b.ops.wm.save_as_mainfile(filepath=str(out/'GreyWolf_V3.blend'),compress=True)
# Reference only, omitted from the model file.
nt.links.new(redwash,bs.inputs['Emission Strength'])
nt.links.new(redwash,color.inputs[0])
import json
src=out.parents[2]/'godot_project/assets/character/red_riding_hood'
group('10 | Red • scale study')
s.cycles.transparent_max_bounces=48
s.cycles.max_bounces=4
meta=json.loads((src/'layers_meta.json').read_text(encoding='utf-8-sig'))
for layer in meta['layers']:
 if layer['z_index'] in (2,33,34,43,44,45):continue
 x,y,w,h=layer['rect']
 k=9.86/1208
 Y=-6.39+(x-627)*k
 Z=(1242-y)*k+.02
 X=(layer['z_index']-25)*.003
 ob=mesh(layer['name'],[(X,Y,Z),(X,Y,Z-h*k),(X,Y+w*k,Z-h*k),(X,Y+w*k,Z)],[(0,1,2,3)],ink)
 uv=ob.data.uv_layers.new()
 for loop in ob.data.loops:uv.data[loop.index].uv=[(0,1),(0,0),(1,0),(1,1)][loop.vertex_index]
 m=b.data.materials.new(layer['name']);ob.data.materials[0]=m
 n=m.node_tree.nodes;n.clear();link=m.node_tree.links.new
 def node(t):return n.new('ShaderNode'+t)
 tex=node('TexImage');tex.image=b.data.images.load(str(src/layer['file']))
 lit=node('Emission');link(tex.outputs[0],lit.inputs[0])
 mixshader=node('MixShader');link(tex.outputs[1],mixshader.inputs[0])
 link(node('BsdfTransparent').outputs[0],mixshader.inputs[1])
 link(lit.outputs[0],mixshader.inputs[2]);link(mixshader.outputs[0],node('OutputMaterial').inputs[0])
shot('encounter',7,90,(0,2.32,5.21),26.45,2.12,6,10,.046)
