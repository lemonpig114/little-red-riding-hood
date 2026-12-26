"""Generate the last shoulder, sunset woodland and the three oaks. Run from repository root."""
from dawn_fork import start, paint, art, g, line, oval, mass, tuft, limb, col, r, choose, sin, cos, np, road, Image
from pathlib import Path

# World coordinates shared with collision and the animated path shadow.
profile=[[24900,60],[25500,60],[25720,92],[25990,165],[26230,198],[26500,190],[28900,190]]
(art.parent/'threshold_profile.gd').write_text('extends RefCounted\nconst ROAD = '+str(profile)+'\n')
road.surface(profile,24900,4000,-220,'threshold_lane',False)
# Village behind the courtyard. Left edge sheltered by existing 3D trees.
start(3340,1170,152)
def ridge(x):return 707+54*sin(.004*x)+25*sin(.008*x)
mass(ridge,'b07655')
for i in range(125):
    x=r(-50,3390)
    tuft(x,ridge(x)-r(0,90),r(72,180),('87554c','b7714d','e69a56'))
for i in range(25):
    x=r(0,3450)
    y=ridge(x)+r(25,90)
    g.tree(x,y,r(10,30),'704445','af6745',('854349','ad5940','e49443'))
for i in range(140):
    x=r(-30,3380)
    tuft(x,ridge(x)+r(20,155),r(60,180),('553847','81443c','b9673e'))
for i in range(4300):
    x=r(0,3340)
    oval(x,ridge(x)+r(196,440),r(3,29),r(1,5),choose(['b17350','975348','744041','d18a4b']))
im=paint(None,1.,.72)
a=np.asarray(im).copy()
a[:,:,3]=(a[:,:,3]*np.clip(np.arange(3340)/370.,0,1)).astype('uint8')
Image.fromarray(a).save(art/'threshold_woods.png')
# The oak silhouettes are now the runtime mesh built by tools/oak_grove.gd.
