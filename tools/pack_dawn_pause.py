"""Pack the selected V6 leg-region renders into a single Godot texture."""
from pathlib import Path
from PIL import Image
R=Path(__file__).resolve().parents[1]
SRC=R/'exports/dawn/pause/occluded'
ORDER=('stride01','brake01','stride06','stride13','stride14','stride19')
W,H=(238,182)
atlas=Image.new('RGBA',(W*4,H*len(ORDER)))
for j,key in enumerate(ORDER):
 for i in range(4):
  with Image.open(SRC/('%s_%s.png'%(key,i))) as source:
   assert source.size==(W,H),source.size
   atlas.paste(source,(W*i,H*j))
atlas.save(R/'godot_project/opening/art/wolf_contact.png',optimize=True)
