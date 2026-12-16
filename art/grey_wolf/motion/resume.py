from pathlib import Path
import bpy as b
s=b.context.scene
d=Path(__file__).resolve().parents[3]/'godot_project/valley/wolf'
for name,start,count in [('stride',101,24),('brake',125,12)]:
 for i in range(count):
  path=d/('%s%02d.png'%(name,i))
  if path.exists() and path.stat().st_size>10000:continue
  s.frame_set(start+i)
  s.render.filepath=str(path)
  b.ops.render.render(write_still=True)
