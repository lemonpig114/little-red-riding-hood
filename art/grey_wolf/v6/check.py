import bpy as b, numpy as np
s=b.context.scene; r=b.data.objects['Grey Wolf • FK']
print(len(r.pose.bones),'bones')
def points(d):
 a=d.attributes['position'].data
 p=np.empty(len(a)*3,'f');a.foreach_get('vector',p);return p.reshape(-1,3)[::953]
for i in (1,3,7):
 s.frame_set(i);dg=b.context.evaluated_depsgraph_get()
 for o in s.objects:
  if o.type!='CURVES' or not o.modifiers.get('Strand skin'):continue
  p=points(o.data);pred=np.zeros_like(p)
  for a in o.data.attributes:
   if not a.name.startswith('bind_'):continue
   w=np.empty(len(a.data),'f');a.data.foreach_get('value',w)
   pb=r.pose.bones[a.name[5:]]
   m=np.array(pb.matrix@pb.bone.matrix_local.inverted())
   pred+=(p@m[:3,:3].T+m[:3,3])*w[::953,None]
  err=np.max(abs(points(o.evaluated_get(dg).data)-pred))
  assert err<.0001,(i,o.name,err)
 print(i,'hair OK')
for o in s.objects:
 if o.type=='MESH' and o.modifiers.get('Wolf skin'):
  assert all(abs(sum(g.weight for g in v.groups)-1)<.0001 for v in o.data.vertices)
print('skin OK')
