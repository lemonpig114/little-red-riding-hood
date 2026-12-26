"""Bake projected motion from the actual skinned meshes, without modifying any .blend or sprite.

From the repository root (same rasterizer as stitch_light):
  gcc -O3 -shared tools/stitch_depth.c -o exports/stitch_structure/depth.dll
  blender --factory-startup -b -t 6 --python-exit-code 7 -P tools/animal_motion.py -- rabbit wolf
Each texel describes travel between two poses at the mid-exposure surface.
"""
import ctypes as ct
from pathlib import Path
import runpy
import struct
import sys
import zlib

import bpy
import numpy as np

tools = Path(__file__).resolve().parent
root = tools.parent
game = root / 'godot_project'
lib = ct.CDLL(str(root/'exports/stitch_structure/depth.dll'))
lib.draw.argtypes = [ct.c_void_p, ct.c_int, ct.c_int, ct.c_void_p, ct.c_void_p, ct.c_int, ct.c_int]
lib.draw.restype = None


def data_png(path, rgb):
    # Linear 8-bit data, no alpha import processing or color transforms.
    def chunk(tag, data):
        return struct.pack('>I',len(data)) + tag + data + struct.pack('>I',zlib.crc32(tag+data))
    h,w,_ = rgb.shape
    scan = b''.join(b'\0'+row.tobytes() for row in rgb)
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))
                     + chunk(b'IDAT',zlib.compress(scan,9)) + chunk(b'IEND',b''))


def field(start, end, width, height):
    # Depth-test the projected midpoint. Keep the nearer foot/ear where two cross.
    buf = np.zeros((height*2,width*2,7),np.float32)
    buf[:,:,0] = -1000.
    for name,(p,triangles) in start.items():
        if name not in end:continue
        q = end[name][0]
        if q.shape!=p.shape:continue
        v = np.zeros((len(p),8),np.float32)
        v[:,:3] = (p+q)*.5
        v[:,3:5] = q[:,:2]-p[:,:2]
        lib.draw(buf.ctypes.data,width*2,height*2,v.ctypes.data,triangles.ctypes.data,len(triangles),1)
    sums = buf[:,:,1:4].reshape(height,2,width,2,3).sum(axis=(1,3))
    # Extend travel into whiskers, fur and the transparent border so the
    # outline moves with the surface. No recoloring or changes to the cels.
    for i in range(7):
        p = np.pad(sums,((1,1),(1,1),(0,0)),mode='edge')
        total = p[:-2,1:-1]+p[2:,1:-1]+p[1:-1,:-2]+p[1:-1,2:]+4.*sums
        total /= np.maximum(1., total[:,:,:1])
        sums = total if i<2 else np.where(sums[:,:,:1]>0,sums,total)
    flow = sums[:,:,1:3]
    # Signed square-root encoding gives sub-pixel precision near zero.
    packed = np.zeros((height,width,3),np.uint8)
    packed[:,:,:2] = np.clip(np.rint(128.+np.sign(flow)*np.sqrt(abs(flow))*16.),1,255)
    return packed


class Motion:
    def __init__(self, animal, w, h, cols):
        self.animal,self.w,self.h,self.cols = animal,w,h,cols
        self.fields = {}
        self.cache = {}
        self.last = self.first = None
        self.extra = {}

    def open(self, path):
        bpy.ops.wm.open_mainfile(filepath=str(root/'art'/path))
        self.cache.clear()
        self.last = self.first = None
        s = bpy.context.scene
        for ob in list(s.objects):
            if ob.type=='CURVES':
                bpy.data.objects.remove(ob,do_unlink=True)
        return s

    def script(self, blend, script):
        self.open(blend)
        runpy.run_path(str(tools/script),init_globals={'motion_capture':self.capture})

    def capture(self, s, key):
        bpy.context.view_layer.update()
        graph = bpy.context.evaluated_depsgraph_get()
        cam = s.camera
        assert cam.data.type=='ORTHO'
        view = cam.matrix_world.inverted()
        w,h = s.render.resolution_x,s.render.resolution_y
        proj = cam.calc_matrix_camera(graph,x=w,y=h)
        objects = bpy.data.collections['alert'].objects if self.animal=='rabbit' else s.objects
        current = {}
        for ob in objects:
            if ob.type!='MESH' or ob.hide_render:continue
            if self.animal=='rabbit' and not ob.name.startswith(('Bib','Mask','Scut','Folded pinna','Haunch','Paw')):continue
            if self.animal=='wolf' and ob.name.startswith(('Paper','Follicle','Catchlight','Amber','Canine')):continue
            o = ob.evaluated_get(graph)
            mesh = o.data
            n = len(mesh.vertices)
            if n<10:continue
            if ob.name not in self.cache:
                tri = np.empty((len(mesh.loop_triangles),3),np.int32)
                mesh.loop_triangles.foreach_get('vertices',tri.ravel())
                self.cache[ob.name] = tri
            mat = view @ o.matrix_world
            raster = np.array(proj @ mat,'f')
            pos = np.empty((n,3),'f')
            mesh.vertices.foreach_get('co',pos.ravel())
            p = np.empty_like(pos)
            p[:,:2] = ((pos@raster[:2,:3].T+raster[:2,3])*[1,-1]+1)*[self.w,self.h]
            p[:,2] = pos@np.array(mat[2][:3],'f')+mat[2][3]
            current[ob.name] = p,self.cache[ob.name]
        assert current,key
        clip = key[:-2]
        if self.last and self.last[0][:-2]==clip:
            self.add(*self.last,key,current)
        else:
            self.first = key,current
        self.last = key,current
        cycles = {'idle':19 if self.animal=='rabbit' else 17,'stride':23,'gallop':15}
        if cycles.get(clip)==int(key[-2:]):self.add(key,current,*self.first)
        if self.animal=='rabbit' and key in ('hop15','hop07','hop09','hop11','hop17'):
            self.extra[key] = current
        if int(key[-2:])%12==0:print('POSE',key,len(current),flush=True)

    def add(self, key, a, next_key, b):
        self.fields[key+'>'+next_key] = field(a,b,self.w,self.h)

    def save(self):
        keys = list(self.fields)
        count = (len(keys)+self.cols-1)//self.cols
        data = np.zeros((count*self.h,self.cols*self.w,3),np.uint8)
        for i,key in enumerate(keys):
            y,x = divmod(i,self.cols)
            data[y*self.h:(y+1)*self.h,x*self.w:(x+1)*self.w] = self.fields[key]
        path = game/('valley' if self.animal=='rabbit' else 'opening')/(self.animal+'_travel')
        data_png(path.with_suffix('.png'),data)
        with path.with_suffix('.gd').open('w',encoding='utf8',newline='\n') as f:
            f.write('# Generated by tools/animal_motion.py\n')
            f.write(f'const SIZE=Vector2({self.cols},{count})\n')
            f.write(f'const MAP=preload("{path.name}.png")\nconst INDEX={{\n')
            for i,key in enumerate(keys):f.write(f'\t"{key}":{i},\n')
            f.write('}\n')
        print('SAVED',self.animal,len(keys),data.shape,flush=True)


def rabbit():
    motion = Motion('rabbit',112,88,13)
    for script in ('stitch_frames.py','stitch_reactions.py'):
        motion.script('enemies/stitch/Stitch_rig.blend',script)
    for a,b in [('hop15','hop07'),('hop09','hop11'),('hop15','hop17')]:
        motion.add(a,motion.extra[a],b,motion.extra[b])
    motion.save()


def wolf():
    motion = Motion('wolf',126,82,16)
    between = (14,17,18,19,20,21,22,24,29,32,36,39,44,46,37,38)
    for file,clips in [('Talk',[('stride',24,101,1),('brake',12,125,1),('talk',96,1,1)]),
                       ('Motion',[('idle',18,33,4)]),('Performance',[('wolfwatch',29,160,1)]),
                       ('Bound',[('bound',32,150,1)]),('Listen',[('listen',48,1,2)])]:
        s = motion.open('grey_wolf/motion/Wolf'+file+'.blend')
        for clip,n,start,step in clips:
            for i in range(n):
                s.frame_set(start+step*i)
                key = f'{clip}{i:02d}'
                motion.capture(s,key)
                if clip=='listen' and i in between:
                    prev = motion.last
                    s.frame_set(start+step*i+1)
                    motion.capture(s,f'wolfsmell{between.index(i):02d}')
                    motion.add(*prev,*motion.last)
                    # Continue on to the next full key after the half beat.
                    s.frame_set(start+step*(i+1))
                    mid = motion.last
                    motion.capture(s,f'listen{i+1:02d}')
                    motion.add(*mid,*motion.last)
                    motion.last = prev
    motion.script('grey_wolf/motion/WolfTalk.blend','dawn_gallop.py')
    motion.script('grey_wolf/v6/GreyWolf_V6.blend','valley_wolf.py')
    motion.save()


if __name__=='__main__':
    if 'rabbit' in sys.argv:rabbit()
    if 'wolf' in sys.argv:wolf()
