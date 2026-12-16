"""Run the four Blender generators with -- wind (append elm for the elm)."""
from pathlib import Path
import bpy, json

def bake(scene, name, groups):
    root=Path(__file__).resolve().parents[1]/'godot_project/valley/grove'
    root.mkdir(exist_ok=True)
    meshes=[m for m in scene.objects if m.type=='MESH']
    w,h=scene.render.resolution_x,scene.render.resolution_y
    meta={}
    for layer,(prefixes,rect) in groups.items():
        x,y,width,height=rect or (0,0,w,h)
        for m in meshes:
            m.hide_render=not m.name.startswith(prefixes)
        assert any(not m.hide_render for m in meshes),layer
        render=scene.render
        render.use_border=render.use_crop_to_border=True
        render.border_min_x=(x+.1)/w
        render.border_max_x=min(1,(x+width+.1)/w)
        render.border_min_y=(h-y-height+.1)/h
        render.border_max_y=min(1,(h-y+.1)/h)
        render.filepath=str(root/(name+'_'+layer+'.png'))
        bpy.ops.render.render(write_still=True)
        meta[layer]=[x,y,width,height]
    (root/(name+'.json')).write_text(json.dumps(meta),encoding='utf8')
