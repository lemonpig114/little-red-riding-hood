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
s.cycles.samples=6 if final else 2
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
 c=np.tile(rgb('746b62'),(len(x),1))
 c=mix(c,'423f43',.38*G((x-.68)/.39)*G((z-.48)/.64)+.55*G(x/.085)*G((z-.59)/.43))
 c=mix(c,'b69a7d',G(x/.37)*G((z-.03)/.55))
 c=mix(c,'ede0c7',(1.05-z*6+.16*np.sin(8*x))*np.clip((x-.21)*6,0,1)+np.clip((-z-.22)*8,0,1))
 c=mix(c,'392f30',G((x-.47)/.176)*G((z-.14)/.115)+.85*G((x-.368)/.055)*G((z-.018)/.2))
 c=mix(c,'ddc49a',G((x-.40)/.132)*G((z-.355)/.089))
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
  length=.041+.095*np.clip(y+1.04,0,1)+.25*cheek
  direction=np.stack((x*.73,np.ones(N)*.93,.41*np.tanh(6*(z-.08))-.85*cheek),1)
  c=mask(p+R()[:,None]*.014)
 elif kind=='ear':
  norm*=np.sign(norm[:,1])[:,None]*np.where(y<-.093,-1,1)[:,None]
  direction=np.stack((q*(.28-.7*(abs(x)-.68)),.25+0*x,.86+0*x),1)
  length=.045+.095*G((z-.91)/.23);c=earpaint(p)
 else:
  norm*=np.sign((norm*(p-[0,-1.16,-.46])).sum(1))[:,None]
  direction=np.stack((x,.7+0*x,-.56+0*x),1);length=.049+.12*np.clip(y+1.45,0,1);c=mask(p)
 length*=np.clip(1+.28*R(),.42,2)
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
rows=np.array([[-1.94,.14,-.2,-.35],[-1.81,.338,-.056,-.402],[-1.55,.409,.037,-.459],[-1.22,.433,.104,-.432],[-1,.498,.176,-.371],[-.84,.598,.374,-.362],[-.68,.761,.616,-.403],[-.43,.876,.792,-.524],[-.08,.94,.894,-.683],[.29,.922,.902,-.83],[.64,.791,.761,-.92],[.92,.518,.475,-.8],[1.13,.012,-.09,-.12]])
def skull(u,v):
 y,r,top,bot=spline(rows,v);a=u*2*pi
 x=r*sin(a);z=bot+(top-bot)*(.5+.5*cos(a))
 g=lambda X,Y,Z:exp(-X*X-Y*Y-Z*Z)
 e=g((abs(x)-.45)/.23,(y+.77)/.27,(z-.16)/.145)
 y+=.068*e
 y-=.131*g((abs(x)-.41)/.29,(y+.66)/.28,(z-.36)/.16)
 z-=.083*max(0,-y-.85)+.082*max(0,z-.41)
 x*=1+.077*g((abs(x)-.65)/.29,(y+.52)/.33,(z+.085)/.23)
 return x,y,z
head=grid('Brow • zygoma • bridge',skull,176,168,coat,mask)
groom(head,185000,'mask')
parent=jaw
lower=np.array([[-1.861,.014,-.384,-.405],[-1.73,.239,-.36,-.507],[-1.4,.313,-.36,-.569],[-1.02,.377,-.307,-.581],[-.65,.544,-.26,-.624],[-.29,.656,-.31,-.678],[.14,.45,-.42,-.77],[.34,.04,-.55,-.61]])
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
  x=w*sin(a);y=-.175+.105*v-.239*cos(a)*(1-T)**.5
  y+=.143*max(0,cos(a))**4*sin(pi*v)
  return q*(.548+.373*v+x),y-.28*x, .29+1.055*v-.05*x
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
 x=.281*sin(a)*cos(t)*(1+.26*sin(t));z=-.273+.18*sin(t)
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
 tube('Lip seam',[(q*(.047+.302*sin(a*pi*.74)+.078*exp(-((a-.225)/.159)**2)),-1.908+.96*a,-.471-.018*sin(pi*a)+.149*a**3) for a in t],.018*np.sin(t*pi)**.4,lip)
 ball('Canine',(q*.226,-1.547,-.445),(.039,.056,.102),ivory)
 for j in range(4):
  for k in range(3):
   y=-1.697+.101*j+.037*k;z=-.254-.048*k+.02*j
   x=.363+.014*j-.021*k
   ball('Follicle',(q*x,y,z),(.012,.017,.011),lip)
   t=np.linspace(0,1,12)
   tube('Vibrissa',[(q*(x-.036+(.52+.076*sin(3*j+k))*a),y+(.12+.105*j)*a,z+(.116-.056*k+.038*cos(4*j+k))*a-(.135+.04*k)*a*a) for a in t],.0022*(1-t*.99),lip)
group('04 | Amber')
openparts=[];closedparts=[]
for q in [-1,1]:
 def E(u,v,off=0):
  return np.array([q*(.472+.824*u+.56*off),-.878+.56*u-.824*off,.164+v+.096*u])
 def eye(u,v):
  x=(2*u-1)*.164
  z=sin(pi*u)**.8*(.156*v-.077)
  return E(x,z,.039-.035*(x/.164)**2-.029*(z/.09)**2)
 def colour(p):
  x,y,z=p.T;u=(abs(x)-.472)*.824+(y+.878)*.56
  z=z-.164-.096*u
  r=np.hypot(u+.02,z);a=np.arctan2(z,u+.02)
  c=np.tile(rgb('24181a'),(len(p),1))
  c=mix(c,'ba955b',np.clip((.095-r)*105,0,1))
  c*=((.93+.17*np.sin(76*a+17*r)+.105*np.sin(129*a)-z*4.2))[:,None]
  return mix(c,'110d14',(.052-r)*500)
 openparts.append(grid('Amber • limbus',eye,112,56,amber,colour))
 for a in [-1,1]:
  t=np.linspace(0,1,52);p=[eye(i,(a+1)/2) for i in t]
  openparts.append(tube('Wet lid',p,.006+(.014 if a>0 else .007)*np.sin(t*pi),ink))
  def mantle(u,v):
   return eye(u,(a+1)/2)+np.array([-q*.06*v,.26*v,a*v*(.053+.073*sin(pi*u))])
  openparts.append(grid('Orbital fold',mantle,52,14,coat,mask))
  openparts.append(groom(openparts[-1],1800,'lid',q))
 for x,z,r in [(-.047,.037,.011),(-.019,.045,.005),(.029,-.04,.004)]:
  openparts.append(ball('Catchlight',E(x,z,.036),(r,r,r),white))
 closedparts.append(grid('Resting eyelid',lambda u,v:E(.164*(2*u-1),.25*(v-.5),.016-.118*((2*u-1)**2+(2*v-1)**2)),52,28,coat,mask))
 closedparts.append(groom(closedparts[-1],3200,'lid',q))
 closedparts.append(tube('Lash line',[E(.164*(2*i-1),-.022*sin(pi*i),.023-.118*(2*i-1)**2) for i in t],.012*np.sin(t*pi),ink))
def blink(state):
 for parts,value in [(openparts,state),(closedparts,not state)]:
  for o in parts:o.hide_render=o.hide_viewport=value
blink(False)
group('05 | Studio')
def aim(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def light(p,w,size,c):
 l=b.data.lights.new('Softbox','AREA');l.energy=w;l.shape='DISK';l.size=size;l.color=c
 o=obj('Softbox',l);o.location=p;aim(o,(0,0,.1))
light((-3,-4,5),550,4,(1,.88,.74));light((2,2,3.5),720,3,(1,.8,.59))
light((4,-2,1.6),165,3,(.74,.84,1))
light((0,-4,-2),108,4,(1,.91,.82))
root.scale=(1,1,1.105)
cam=obj('Portrait',b.data.cameras.new('Portrait'));cam.data.type='ORTHO';s.camera=cam
paper=mat('Linen','dbcdb6')
bg=grid('Paper',lambda u,v:((u-.5)*40,(v-.5)*40,0),1,1,paper)
bg.parent=cam;bg.location.z=-17
bg.visible_shadow=False
def shot(name,angle,width=3.28,nod=0,closed=False,gape=0):
 a=radians(angle);target=(0,-.44,.26)
 cam.location=(9*sin(a),-9*cos(a)-.44,.74);aim(cam,target);cam.data.ortho_scale=width
 root.rotation_euler.x=radians(nod);jaw.rotation_euler.x=radians(gape);blink(closed)
 s.render.filepath=str(out/(name+'.png'))
 frame={'front':1,'profile':2,'portrait':3,'gaze':4,'rest':5,'speak':6,'cover':7}[name]
 s.timeline_markers.new(name,frame=frame)
 for o,attrs in [(cam,['location','rotation_euler']),(cam.data,['ortho_scale']),(root,['rotation_euler']),(jaw,['rotation_euler'])]+[(a,['hide_render','hide_viewport']) for a in openparts+closedparts]:
  for attr in attrs:o.keyframe_insert(data_path=attr,frame=frame)
 s.frame_set(frame)
 b.ops.render.render(write_still=True)
shot('front',0,3.28,6)
shot('profile',89,3.82)
shot('portrait',43,3.61)
if final or 'poses' in sys.argv:
 shot('gaze',18,3.4,11)
 shot('rest',-32,3.46,0,True)
 shot('speak',64,3.79,0,False,8)
if final:
 shot('cover',-39,3.52)
 for a in b.context.screen.areas:
  if a.type=='VIEW_3D':
   a.spaces.active.region_3d.view_perspective='CAMERA'
   a.spaces.active.overlay.show_overlays=False
 s.frame_start=1;s.frame_end=7;s.frame_set(3)
 s.render.filepath='//preview.png'
 b.ops.wm.save_as_mainfile(filepath=str(out/'GreyWolf_Head.blend'),compress=True)
