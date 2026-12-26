"""Register Cycles passes to the act-I lane paintings, not to a screenshot.
py tools/dawn_span_grade.py --study  # editable test plates from a survey render
py tools/dawn_span_grade.py          # ship the full-resolution B plates
"""
import argparse
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from dawn_patinas import ART, ROOT, field
from dawn_fluvial import MEAN
PROOF=ROOT/'exports/dawn/ford_rework'

W,H=3200,1120
Y,X=np.ogrid[:H,:W]
X=X.astype('f')
Y=Y.astype('f')
U=X-1600
V=Y-434
args=argparse.ArgumentParser()
args.add_argument('--study',action='store_true')
args.add_argument('--sample',action='store_true',help='stage test plates from --study as a reversible preview')
args.add_argument('--images-only',action='store_true')
opts=args.parse_args()
ship=(not opts.study or opts.sample) and not opts.images_only
raw=PROOF/('study' if opts.study else 'bake')
frames=raw/'plates'
frames.mkdir(parents=True,exist_ok=True)
R=random.Random(71591)
rng=np.random.default_rng(86539)
rand=R.uniform
pick=R.choice
def unit(x):
    return np.clip(x,0,1)
def curve(a,b,x):
    v=unit((x-a)/(b-a))
    return v*v*(3.-2*v)
def chips(x):
    return Image.fromarray(np.clip(x,0,255).astype('uint8'))
def rgb(s):
    return np.frombuffer(bytes.fromhex(s),dtype=np.uint8).astype('f')
def wash(size_x,size_y):
    return field(rng,(W,H),size_x,size_y)
def soften(a,radius):
    return np.asarray(chips(a*255).filter(ImageFilter.GaussianBlur(radius)),dtype='f')/255.
def value(c):
    return (.23*c[:,:,0]+.68*c[:,:,1]+.09*c[:,:,2])
def load(name,nearest=False):
    a=np.load(raw/(name+'.npy')).astype('f')
    if a.shape[:2]==(H,W):return a
    def f(v):
        return np.asarray(Image.fromarray(v).resize((W,H),Image.Resampling.NEAREST if nearest else Image.Resampling.BILINEAR))
    if a.ndim==2:return f(a)
    return np.stack([f(a[:,:,i]) for i in range(3)],axis=-1)
def gamma(a):
    return 255*np.maximum(0,a)**(1/2.2)
def tint(a,b,k):
    t=unit(k)[...,None]
    return a*(1-t)+b*t

# Masked rays. Solving the red/blue lighting basis separates the warm sun
# visibility from the blue world fill (unlike using a luminance threshold).
plate=load('plate',True).astype(np.uint8)
kind=load('material',True).astype(np.uint8)
xyz=load('xyz',True)
light=load('direct')
normal=load('normal')
ao=soften(load('occlusion'),1.27)
z=load('depth',True)
sun=np.load(raw/'sun.npy')
key=unit((light[:,:,0]-.71*light[:,:,2])/.9)
theory=unit(np.einsum('ijk,k->ij',normal,sun)*1.09)
shadow=soften(unit(theory-key),1.55)
key=soften(key,1.12)
ward=unit(normal[:,:,2])
left=unit(-normal[:,:,0])
albedo=gamma(load('albedo')/np.maximum(load('alpha')[:,:,None],.36))
flat=soften(value(light),2.62)
grain=wash(4,3)
pigment=wash(39,12)*2.5+wash(13,6)*2.05+1.8*grain+1.55*wash(1,1)
stroke=wash(17,5)
contact=unit(1.-ao)
dist=unit((z-47.5)*.162)

def colour(model):
    c=np.empty_like(albedo)
    if model=='A':
        # The same painted pigments, but organised in just three soft families.
        band=.54+.14*curve(.045,.42,flat)+.31*curve(.55,.94,flat)
        for i in range(3):
            c[:,:,i]=albedo[:,:,i]*band+[4,6,10][i]+pigment*.51
    else:
        # Compression at both ends keeps the sunlit footpath matte and the
        # undercroft violet. Do not grade on the camera or a screen-space UV.
        lamp=curve(.02,.72,key)*.64+key*.36
        body=unit(.75*ao+.25*soften(ao,5.8))
        glint=curve(.12,.65,stroke+.35*grain)*curve(.05,.65,left+ward*.24)
        depth=curve(.43,.98,dist)
        for j in range(3):
            c[:,:,j]=albedo[:,:,j]*(.41+body*.217+ward*.073+
                lamp*[.435,.381,.288][j]+glint*[.085,.062,.042][j])
            c[:,:,j]+=[12,11,23][j]+(1-lamp)*[.2,3,8][j]+pigment
            c[:,:,j]-=contact*[14,11,9][j]+shadow*[21,16,8][j]
            c[:,:,j]-=depth*contact*[8,5,2][j]
        # A few interrupted knife edges facing the setting sun, not a white outline.
        rim=unit((ward-np.roll(ward,3,axis=0))*1.35)*curve(-.14,.9,stroke+.42*grain)*unit(.52+key)
        c+=rim[:,:,None]*np.array([24,17,9],dtype='f')
        # Pitched courses closest to the stream pick up reflected sky.
        bounce=curve(507,772,Y)*(1-ward)*(.55+.37*stroke.clip(-.4,.4))*(plate==2)
        c+=bounce[:,:,None]*np.array([3,7,14],dtype='f')
        # Reduce the triangular light changes of the earth, not the contact shadows.
        peat=((kind==2)|(kind==6)) & (plate==4)
        dust=curve(472,562,Y)*curve(725,606,Y)
        for j in range(3):
            band=np.interp(np.arange(H),[365,446,480,509,574,646,729,790,915],
                           [[117,114,97,77,64,60,65,99,72],[126,121,101,74,55,49,53,80,59],[62,62,52,50,49,51,53,72,60]][j]).astype('f')[:,None]
            scumble=band+pigment*1.28+4.1*stroke-19.*contact-3*dust
            c[:,:,j]=np.where(peat,.38*c[:,:,j]+.62*scumble,c[:,:,j])
        dark=curve(725,875,Y)*.22*(plate==4)
        c=tint(c,rgb('3b3742'),dark)
        # Ambient colour in the flared mouth rolls off with actual view depth.
        cave=(plate==1)&(Y>560)
        for j in range(3):
            wet=unit((z-48.1)/3.4)
            v=c[:,:,j]*.48+[15,14,23][j]-(wet**.85)*[25,20,18][j]+pigment*.29
            c[:,:,j]=np.where(cave,v,c[:,:,j])
        c=tint(c,rgb('56414a'),(plate==3)*(.08+.18*contact))
    # The panes, not the whole post, are lit. Keep the steel lattice.
    flame=(kind==5)
    c=tint(c,rgb('ffdb89'),flame*.94)
    c=tint(c,rgb('fff3bb'),flame*curve(244,208,Y)*.73)
    return chips(c)

def material_dabs(im):
    # Group by the material the point actually lands on. Marks stay short in
    # mortar, longer in earth. Oak fibres follow grain in the packed UV paint.
    d=ImageDraw.Draw(im)
    p=im.load()
    for _ in range(22800):
        x=R.randint(255,2953)
        y=R.randint(267,945)
        layer=plate[y,x]
        if layer not in (1,2,3,4,6,8,9,10):continue
        earth=kind[y,x] in [2,6]
        oak=layer==3 and kind[y,x]==3
        dx=rand(2,19 if earth else 12)
        dy=rand(1,4)
        if oak and abs(normal[y,x,1])>.75 and abs(x%181-22)<16:dx,dy=1,rand(3,13)
        if x+dx<W and plate[y,int(x+dx)]!=layer:continue
        if y+dy<H and plate[int(y+dy),x]!=layer:continue
        k=rand(-15,16)+3.6*stroke[y,x]
        if earth:k*=1.23
        if layer==1:k*=.51
        v=tuple(min(255,max(0,int(channel+k*b))) for channel,b in zip(p[x,y],(1,.88,.63)))
        m=rand(-1.92,1.2)
        d.polygon([(x,y),(x+dx*.66,y+m),(x+dx,y+m+dy*.7),(x+dx*.48,y+dy),(x+.8,y+dy*.78)],v)
    return im


def lane_margins():
    # Only copy actual old lane texels near the two external registrations.
    # No eastbank/westbank screen contour decides what hides a wing stone.
    old_w=np.asarray(Image.open(ART/'fork_lane1.png').convert('RGBA'))
    old_e=np.asarray(Image.open(ART/'east_lane.png').convert('RGBA'))
    src=np.zeros((H,W,4),'uint8')
    v=(np.arange(H)-140).clip(0,999)
    src[:,:755]=old_w[v[:,None],np.arange(755)[None,:]+3150]
    src[:,2604:]=old_e[v[:,None],np.arange(4,600)[None,:]]
    return src

def solid(c):
    m=plate.copy()
    ref=lane_margins()
    a=np.asarray(c,dtype=np.float32).copy()
    d=np.minimum(X,W-1-X)
    p=np.nan_to_num(xyz,nan=0.,neginf=0.,posinf=0.)
    dirt=(m==8)|(m==4)
    front=p[:,:,1]
    height=p[:,:,2]
    # The back pasture is composited at z-59 from the same surveyed river.
    # Trim land only behind the road's back shoulder, never facing wings.
    m[dirt & (front>3.64) & (Y<530)]=0
    model=m.copy()
    m[dirt&(m!=0)]=4
    m[np.isin(m,[6,9])]=2
    m[m==10]=4
    # Keep a muted top-lit green and stratified ochre on the physical levee.
    shaded=(1.-ward)*.39+contact*.29
    peat=(kind==2)|(kind==6)
    dry=dirt*peat*(m==4)
    slope=curve(.16,-2.71,height)
    wrap=curve(-1.5,-4.65,front)
    ink=tint(rgb('8a854d'),rgb('785c4e'),slope)
    ink=tint(ink,rgb('5a4b4d'),shaded*.93)
    ink+=pigment[:,:,None]*1.13
    a=tint(a,ink,dry*(.53+.16*wrap))
    # The original compacted dirt rubs out on worn model cobbles by colour
    # and texture, never by borrowing the old bank's cutting mask.
    dy=V+np.clip(390-X,0,440)*.091-np.clip(X-2900,0,400)*.173
    wheel=np.exp(-((np.abs(dy+2.6*np.sin(.0124*X)+grain*1.29)-19.9)/7.8)**2)
    approach=curve(272.,464.,d)*curve(798.,530.,d)*(Y>378)*(Y<494)
    worn=(m==2)&(ward>.41)&(model!=6)
    margin=approach*(m==4)*curve(115.,33.,abs(dy))
    a=tint(a,rgb('ae8864')+pigment[:,:,None]*2.1,margin*.53)
    a+=worn[:,:,None]*(wheel*(.41+.19*stroke)-.16*grain)[:,:,None]*[30,21,14]
    a-=((m==4)*approach*wheel*curve(71.,38.,abs(dy)))[:,:,None]*[17,12,8]
    # Only the outer margins meet 2D. Where both surfaces coincide, match
    # adjacent pigments; where the source is absent, do not make a sky slit.
    exact=(d<=319)
    copy=(ref[:,:,3]>0)
    have=m!=0
    keep=exact & copy
    a[keep]=ref[:,:,:3][keep]
    m[exact&~copy]=0
    m[keep]=4
    outer=(d>319)&(d<540)&copy
    t=curve(319,540,d)
    a=tint(a,ref[:,:,:3],outer*(1.-t)*have)
    filler=outer&~have&(Y>332)
    m[filler]=4
    a[filler]=ref[:,:,:3][filler]
    # Clay at the distant outside edge of the field has a different value
    # than the river bed. Guide the view towards the shape of the arch.
    dark=curve(489,729,Y+grain*4)*curve(958,494,d+stroke*15)*curve(337,430,d)*(m==4)
    a=tint(a,rgb('292633')+pigment[:,:,None]*.61,dark*.66)
    return earth_marks(chips(a),m,model,p),m,model,p

def earth_marks(im,m,model,p):
    mask=(m==4)&np.isin(kind,[2,6])&np.isin(model,[4,8])
    z=p[:,:,2]
    ny=p[:,:,1]
    xx=p[:,:,0]
    # Strata and patches follow contours on the bank. Upper turf stays
    # narrow. The loose mineral bars below it turn grey-brown and amber.
    slope=.52+.48*np.sin(z*5.7+ny*.56+.32*np.sin(xx*1.6+ny*.81))
    clumps=curve(-.45,1.,wash(162,64)+.5*wash(61,29))
    terra=curve(350,707,np.minimum(X,W-X))*(Y>448)*mask
    soil=(z<-.29)*terra
    grass=curve(-.94,-.115,z)*terra*curve(.10,.96,ward)
    wet=curve(MEAN-.39,MEAN+.024,z)*curve(MEAN+.37,MEAN+.07,z)*terra
    color=np.asarray(im,dtype='f')
    bar=tint(rgb('67554c'),rgb('a38566'),.44*ward+.35*slope+.15*clumps)
    bar=tint(bar,rgb('795443'),curve(-1.90,-3.32,z)*.34)
    bar+=pigment[:,:,None]*.68
    color=tint(color,bar,soil*(.39+.36*clumps))
    stubble=tint(rgb('676939'),rgb('a4a160'),clumps)+pigment[:,:,None]*.83
    color=tint(color,stubble,grass*.42)
    fixed_moss=wet*curve(.02,.51,clumps)*curve(.05,.53,ward)
    color=tint(color,rgb('717650'),fixed_moss*.47)
    im=chips(color)
    sample=im.load()
    d=ImageDraw.Draw(im)
    for i in range(4910):
        x=R.randint(366,2830)
        y=R.randint(460,1059)
        if not mask[y,x] or terra[y,x]<.03:continue
        if z[y,x]>-.33 and i%3:continue
        if y>854 and i%3:continue
        a,b=rand(4,35)*(1.3 if i%13==0 else .8),rand(.8,6.3)
        dx=rand(-.13,.14)+.106*(1 if x>1600 else -1)+.057*stroke[y,x]
        u=min(W-1,int(x+a))
        v=int(y+dx*a)
        if not mask[v,u] or abs(z[y,x]-z[v,u])>.24:continue
        k=rand(-18,19)*(.74 if z[y,x]<MEAN+.04 else 1.)
        c=tuple(int(min(255,max(0,h+k*f))) for h,f in zip(sample[x,y],[1.,.87,.54]))
        d.polygon([(x,y),(x+a*.52,y+dx*a*.48-b*.41),(x+a,y+dx*a),(x+a*.74,y+dx*a*.81+b*.49),(x+a*.16,y+dx*a*.34+b*.6)],fill=c)
    return im

BOUNDS=(820,527,2508,1120)

def hydraulic(c,m,model,p):
    x0,y0,x1,y1=BOUNDS
    s=np.s_[y0:y1,x0:x1]
    solid=c.crop(BOUNDS).convert('RGB')
    # 16-bit signed relative height linearized as two channels of raw data.
    # The fourth channel marks where the ray hit geometry. It stays either
    # 0 or 255; shader considers wetness only where an authored ray exists.
    height=np.clip((p[s][:,:,2]-(MEAN-2.4))/4.8,0,1)
    height=np.round(height*65535).astype('uint16')
    q=np.zeros((*height.shape,4),'uint8')
    q[:,:,0]=(height>>8).astype('uint8')
    q[:,:,1]=(height&255).astype('uint8')
    # Real static light at the reference water plane. Use nearest defined
    # illumination only to fill the narrow wave fringe next to occluders.
    il=np.load(raw/'shadow_probe'/'direct.npy').astype('f')
    mask=np.load(raw/'shadow_probe'/'plate.npy')==5
    qkey=unit((il[:,:,0]-.71*il[:,:,2])/.9)*mask
    # Values outside the mean wave are projected with the same shadow rays.
    # For a wet footprint the projection itself supplies mask=1.
    near=qkey[s]
    k=mask[s]
    b=.27+.56*unit(.62*key[s]+.38*ao[s])  # retreat under bed and footings
    inplane=(np.asarray(Image.fromarray((k*255).astype('uint8')).filter(ImageFilter.MaxFilter(9)))>0)
    halo=np.asarray(Image.fromarray((near*255).astype('uint8')).filter(ImageFilter.MaxFilter(9)),dtype='f')/255.
    val=np.where(k,near,np.where(inplane,halo,b*.39))
    q[:,:,2]=(255.*val).clip(0,255).astype('uint8')
    q[:,:,3]=(np.isin(model[s],[1,2,4,6,8,9,10])*(m[s]!=0)*255).astype('uint8')
    # Entire water image is a view-locked soil and stone colour atlas; all
    # transmission, waveform specular and reflection are added in Godot.
    # Resize mirror only; retain enough reflectance structure to break the
    # actual returns and the opposite arch into separate dark brush strokes.
    mirror=Image.open(raw/'mirror_flipped.png').transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    mirror=mirror.resize((W,H),Image.Resampling.LANCZOS).crop(BOUNDS)
    mirror=mirror.resize(((x1-x0)//2,(y1-y0+1)//2),Image.Resampling.LANCZOS)
    mirror=mirror.convert('RGBa').filter(ImageFilter.GaussianBlur(2.4)).convert('RGBA')
    # Reflection rays with no masonry intercept see the actual sunset
    # panorama's broken clouds, taken at the bridge register and turned over.
    sky=Image.open(ART/'ford_vale.png').convert('RGB').crop((2560,326,4028,630))
    sky=sky.transpose(Image.Transpose.FLIP_TOP_BOTTOM).resize(mirror.size,Image.Resampling.LANCZOS)
    rgb_=np.asarray(sky,dtype='f')*[.54,.58,.75]+[33,35,49]
    sky=chips(rgb_).convert('RGBA')
    sky.alpha_composite(mirror)
    mirror=sky
    for n,im in [('flow_base',solid),('hydro_map',Image.fromarray(q)),('mirror',mirror)]:
        im.save(raw/(n+'.png'),compress_level=4)
        if ship:im.save(ART/(f'ford2_{n}.png'),compress_level=4)
    ytest(np.asarray(q),model[s],p[s])

def ytest(h,yes,p):
    from dawn_fluvial import raw as reg,STONE,PEBBLE,WEST
    print('visible submerged samples:',np.sum((h[:,:,3]>0)&(p[:,:,2]<MEAN-.10)),flush=True)
    for n,o in [('east seam',STONE),('cobble',PEBBLE),('west brownstone',WEST)]:
        X,Y=reg(*o)
        x=int(X-BOUNDS[0]);y=int(Y-BOUNDS[1])
        rr=np.s_[y-21:y+21,x-41:x+41]
        h0=p[rr][:,:,2]
        print(n,'pose',tuple(round(v,2) for v in (X,Y)),'height extrema',
              float(np.min(h0)),float(np.max(h0)),'intertidal',int(np.sum(np.abs(h0-MEAN)<.091)),flush=True)

def split(c,m,model,p):
    edges_xy={'reveal':1,'rail':3,'span':2,'west':4,'east':4}
    layout=[('reveal',-8),('rail',-7),('span',-6),('west',-5),('east',-5)]
    stack=Image.new('RGBA',(W,H),(99,83,85,255))
    script=['extends RefCounted','# Generated by tools/dawn_span_grade.py at the GAME registration.','const PLATES = [']
    visible=np.zeros_like(m,bool)
    # The visible ray ID is final. Only one pixel of underpaint is added,
    # into the neighbour behind a texture filtering edge.
    for n,zindex in layout:
        k=edges_xy[n]
        sel=m==k
        if n=='west':sel&=X<1601.
        if n=='east':sel&=X>=1601.
        if k==1 or k==2:
            near=np.isin(m,[2,3,4] if k==1 else [3,4])
            border=(np.array(chips(sel*255).filter(ImageFilter.MaxFilter(5)))>0)&near
            sel|=border
        if n in ('west','east'):
            # One shared strip along the bed midline, each identical.
            sel|=(m==k)&(abs(X-1600.5)<=1.6)
        # Both real lane joins have binary source masks. Ignore the old
        # east texture's internal opacity ramp (x22880): leaking it into
        # one side of this ray-ID composite makes a new vertical seam.
        alpha=chips(sel*255)
        box=alpha.getbbox()
        x0,y0,x1,y1=box
        box=(max(0,x0-2),max(0,y0-2),min(W,x1+2),min(H,y1+2))
        ink=c.crop(box).convert('RGBA')
        ink.putalpha(alpha.crop(box))
        name='ford2_'+n
        ink.save(raw/(name+'.png'),compress_level=4)
        if ship:ink.save(ART/(name+'.png'),compress_level=4)
        stack.alpha_composite(ink,box[:2])
        script.append('    ["%s",%d,%d,%d],'% (name,20000+box[0],-420+box[1],zindex))
        visible|=sel
    x0,y0,x1,y1=BOUNDS
    script.append('    ["ford2_flow_base",%d,%d,-4],'% (20000+x0,-420+y0))
    script+= [']','const WATER_ORIGIN = Vector2(%d,%d)'%(x0,y0),
              'const WATER_SIZE = Vector2(%d,%d)'%(x1-x0,y1-y0),'']
    if ship:
        (ROOT/'godot_project/opening/ford2_plates.gd').write_text('\n'.join(script).replace('    [','\t['),encoding='utf8')
    print('unassigned solids',np.count_nonzero((m!=0)&(~visible)),flush=True)
    stack.convert('RGB').save(raw/'solid.png')
    hydraulic(c,m,model,p)
    # ID proof corresponds 1:1 to the clay and play-cam, with real wings
    # in vermilion and alluvium / bed in golden brown and sage.
    palette=np.array([[147,134,130],[53,66,108],[105,128,190],[113,93,130],
                      [172,133,84],[81,158,170],[211,101,71],[138,113,100],[132,140,83],[236,179,102],[212,187,142]],dtype=np.uint8)
    Image.fromarray(palette[model]).save(raw/'depth_ids.png')

def diagnostic():
    rows=[]
    for name,values in [('Base',albedo),('Sun',key*255),('Contact',ao*255),('Cast',shadow*255),('Depth',unit((58-z)*.068)*255),('Plates',plate*45)]:
        pic=chips(values).convert('RGB').crop((435,160,1523,928)).resize((443,313))
        d=ImageDraw.Draw(pic)
        d.rectangle((0,0,95,28),fill='#40383c')
        d.text((10,4),name,fill='#f6e2b5',font_size=17)
        rows.append(pic)
    proof=Image.new('RGB',(443*3,313*2))
    for j,p in enumerate(rows):proof.paste(p,(443*(j%3),313*(j//3)))
    proof.save(raw/'passes.png')

if __name__=='__main__':
    diagnostic()
    R.seed(444)
    c=colour('B')
    material_dabs(c)
    c,m,model,p=solid(c)
    split(c,m,model,p)
