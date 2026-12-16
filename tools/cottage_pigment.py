"""Blender -b exports/dawn/cottage_3d.blend -P tools/cottage_pigment.py"""
import bpy
from pathlib import Path

folder=Path(__file__).resolve().parents[1]/'exports/dawn'
atlas=bpy.data.images.load(str(folder/'cottage_pigment.png'))
atlas.pack()
# quadrant origin (Blender UV), span in metres, linear pigment reference
styles={
    'lime': ((0,.5),3.8,(.80,.66,.49)),
    'wood': ((.5,.5),2.45,(.32,.119,.052)),
    'clay': ((0,0),2.2,(.46,.098,.069)),
    'stone':((.5,0),2.7,(.48,.334,.26))}
groups={
    'lime':'f3d69f 阁楼灰泥',
    'wood':'804830 74412a 522d24 bc7743 408082 29606b 深胡桃木 檐边木 屋面板 百叶窗',
    'clay':'窑烧红瓦 974937 b55839 ab4931',
    'stone':'94857b 988775 837376 81756a a79683 534b50'}
def paint(m,key,name):
    (u,v),span,reference=styles[key]
    tree=m.node_tree
    link=tree.links.new
    bs=tree.nodes.get('Principled BSDF')
    def node(kind,x,y):
        n=tree.nodes.new('ShaderNode'+kind)
        n.location=(x,y+720)
        return n
    # Use local coordinates on moving boards. Random offsets keep adjacent
    # boards distinct. Fixed plaster shares a continuous world projection.
    if key=='lime':
        coord=node('NewGeometry',-2000,0).outputs['Position']
    else:
        coord=node('TexCoord',-2200,0).outputs['Object']
        shift=node('VectorMath',-1900,0)
        shift.operation='ADD'
        link(coord,shift.inputs[0])
        link(node('ObjectInfo',-2200,-400).outputs['Random'],shift.inputs[1])
        coord=shift.outputs[0]
    axes=[(1,.79,0),(0,.14,1)]
    if key=='clay':axes=[(1,.13,0),(0,1,.72)]
    if name in ('74412a','29606b','檐边木','屋面板'):axes.reverse()
    uv=node('CombineXYZ',-900,0)
    for i,axis in enumerate(axes):
        dot=node('VectorMath',-1600,-270*i)
        dot.operation='DOT_PRODUCT'
        dot.inputs[1].default_value=tuple(a/span for a in axis)
        link(coord,dot.inputs[0])
        mirror=node('Math',-1380,-270*i)
        mirror.operation='PINGPONG'
        mirror.inputs[1].default_value=1
        link(dot.outputs['Value'],mirror.inputs[0])
        region=node('Math',-1150,-270*i)
        region.operation='MULTIPLY_ADD'
        region.inputs[1].default_value=.476
        region.inputs[2].default_value=(u,v)[i]+.012
        link(mirror.outputs[0],region.inputs[0])
        link(region.outputs[0],uv.inputs[i])
    pigment=node('TexImage',-680,0)
    pigment.image=atlas
    link(uv.outputs[0],pigment.inputs[0])
    tint=node('VectorMath',-320,0)
    tint.operation='MULTIPLY'
    tint.inputs[1].default_value=tuple(m.diffuse_color[i]/reference[i] for i in range(3))
    link(pigment.outputs[0],tint.inputs[0])
    link(tint.outputs[0],bs.inputs['Base Color'])

for key,names in groups.items():
    targets=[m for m in bpy.data.materials if m.name.split('.')[0] in names.split()]
    print(key,len(targets),flush=True)
    assert targets
    for m in targets:paint(m,key,m.name.split('.')[0])
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'cottage_painted.blend'))
