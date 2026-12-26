"""Forensic plates and motion fixtures for the waterline rework.
Read actual Godot PNGs and the original references; these are labelled crops,
not full-frame substitutes. None of these tools touch playable scene files.
"""
from pathlib import Path
import argparse
import json
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from dawn_fluvial import MEAN,raw,STONE,PEBBLE,WEST
from dawn_patinas import ROOT
O=ROOT/'exports/dawn/ford_rework'
OLD=ROOT/'exports/dawn/upper_ford'
REF=ROOT/'docs/dawn_crossing_refs'
BG=(47,40,44)
CREAM='#f3e8d1'
GOLD='#f0c291'
DIM='#cab9af'
RES=Image.Resampling.LANCZOS
FONT='C:/Windows/Fonts/msyh.ttc'
if not Path(FONT).exists():FONT='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'

def word(p,x,y,s,px=20,c=CREAM):
    ImageDraw.Draw(p).text((x,y),s,fill=c,font=ImageFont.truetype(FONT,px))

def page(w,h,title,subtitle):
    im=Image.new('RGB',(w,h),BG)
    word(im,26,14,title,29,GOLD);word(im,27,59,subtitle,17,DIM)
    return im

def blit(p,im,x,y,w=None):
    if w:im=im.resize((w,round(w*im.height/im.width)),RES)
    p.paste(im,(x,y))

def screenshot(name,dirname):
    return Image.open(O/dirname/(name+'.png')).convert('RGB')

def ten(geometry,x0,y0,k,w,h):
    return geometry.transform((w,h),Image.Transform.AFFINE,(k,0,x0,0,k,y0),Image.Resampling.BICUBIC)

def shade(src):
    a=np.load(src/'paint.npy').astype('f')
    b=np.load(src/'alpha.npy').astype('f')
    # Colour pass over a neutral plate. Keep exact original XY/orthographic scale.
    a=np.clip(a*.78,0,1.)**(1./2.2)
    a=a+(.23*(1-b[:,:,None]))
    return Image.fromarray((a.clip(0,1)*255).astype('uint8')).resize((3200,1120),RES)

def crop_views(dirname,bake):
    p=page(1506,1526,'东岸桥台  /  同一 GAME 登记','左上：灰模；右上：原渲染；左下：分层合成；右下：Godot 实机同位置裁切。下排缩图为着色前后的图层编号。')
    match=(1897.9,312.3,.724,1398,704)
    def crop(im):return ten(im,*match)
    q=Image.open(REF/'04-east-return.png').convert('RGB')
    s=Image.open(OLD/'bake/B_finish.png').convert('RGB')
    before=[crop(Image.open(O/'baseline/clay.png').convert('RGB')),crop(shade(OLD/'bake')),crop(s),q]
    for i,img in enumerate(before):
        x=26+i%2*738
        y=103+i//2*405
        blit(p,img,x,y+25,720)
        word(p,x,y-2,['旧灰模  /  压顶在土坡前实际仍有长度','旧原渲染  /  翼墙和岸坡的真实交错','旧合成  /  规则的覆盖轮廓挡掉了压顶','用户原图  /  竖直截口与弧形土色'][i],17,GOLD)
    # Trace old layer at precisely the same visible source coordinates.
    oldpaint=Image.open(OLD/'bake/B_finish.png').convert('RGB')
    am=Image.open(OLD/'bake/plates/B_ford_east.png').getchannel('A')
    layer=Image.new('L',(3200,1120))
    layer.paste(am,(1886,257))
    ids=np.load(OLD/'bake/plate.npy').astype('f')
    if ids.shape!=layer.size[::-1]:
        ids=np.asarray(Image.fromarray(ids).resize(layer.size,Image.Resampling.NEAREST))
    killed=(np.asarray(layer)>200)&(ids==2)
    overlay=np.asarray(oldpaint).copy()
    overlay[killed]=(overlay[killed]*.33+np.array([225,129,68])*.67).astype('uint8')
    blit(p,crop(Image.fromarray(overlay)),26,977,960)
    word(p,27,1478,'琥珀：Cycles 实际看到桥体，旧合成却由东岸片覆盖的区域。问题位于模型内部，不是 x23012 的外部接缝。',18,GOLD)
    p.save(O/'01_east_diagnosis.jpg',quality=96,subsampling=0)
    # Replace the former bank silhouette with true visible-object masks.
    after=page(1506,1040,'返工后的东岸翼墙','同一画幅、同一投影。两岸压顶及石脚的可见轮廓只读取真实网格；道路原接点不变。')
    newframe=matched(dirname,'east',match)
    cards=[crop(Image.open(bake/'clay.png').convert('RGB')),crop(shade(bake)),crop(Image.open(bake/'depth_ids.png').convert('RGB')),newframe]
    for i,img in enumerate(cards):
        x=26+i%2*738
        y=102+i//2*405
        word(after,x,y,['无材质灰模','Cycles 原始渲染','真实遮挡物编号，暖红为翼墙/桥脚','Godot 实机同位置、同缩放裁切'][i],17,GOLD)
        blit(after,img,x,y+28,720)
    after.save(O/'02_east_solution.jpg',quality=96,subsampling=0)

def frame_row(dirname,name):
    lines=json.loads((O/dirname/'frames.json').read_text(encoding='utf8'))
    return next(a for a in lines if a[0]==name)

def matched(dirname,name,match):
    row=frame_row(dirname,name)
    rawx,rawy,ratio,W,H=match
    im=screenshot(name,dirname)
    cx,cy,z=row[5:8]
    scale=z*im.width/1920.
    x=im.width*.5+(20000.+rawx-cx)*scale
    y=im.height*.5+(-420.+rawy-cy)*scale
    k=scale*ratio
    assert x>=-2 and y>=-2 and x+W*k<=im.width+2 and y+H*k<=im.height+2,(name,(x,y,x+W*k,y+H*k),im.size)
    return ten(im,x,y,k,W,H)

def pairs(dirname):
    for j,(ref,name,x,y,k) in enumerate([('04-east-return','east',1897.9,312.3,.724),
                    ('05-channel','bridge',1129.,107.,.738)],3):
        old=Image.open(REF/(ref+'.png')).convert('RGB')
        new=matched(dirname,name,(x,y,k,*old.size))
        p=page(1628,1188 if j==4 else 690,
                '东翼墙和石脚' if j==3 else '同一条河  /  栏杆以外和拱洞以下',
                '按原截图内的石缝、栏柱与拱顶配准。用同一世界矩形、尺寸与比例比较；人物姿态及水相位不锁定。')
        for i,im in enumerate([old,new]):
            word(p,26+789*i,103,['用户原图','实机返工后'][i],19,GOLD)
            blit(p,im,26+789*i,134,778)
        p.save(O/(f'0{j}_matched.jpg'),quality=96,subsampling=0)

def pick_triplet(wet,bx,by,radius,allowed=None):
    xs=list(range(max(0,bx-radius),min(wet.shape[2],bx+radius+1)))
    ys=list(range(max(0,by-radius),min(wet.shape[1],by+radius+1)))
    best=None
    for i in xs:
        for j in ys:
            if allowed is not None and not allowed[j,i]:continue
            v=wet[:,j,i]
            if v.min()>28 or v.max()<222:continue
            change=np.diff(np.r_[False,v>=209,False].astype('i2'))
            starts=np.flatnonzero(change==1)
            stops=np.flatnonzero(change==-1)
            for a,b in zip(starts,stops):
                if b-a<2 or not a or b>=len(v):continue
                before=np.flatnonzero(v[:a]<=32)
                after=np.flatnonzero(v[b:]<=32)
                if not before.size or not after.size:continue
                left=int(before[-1]);right=b+int(after[0])
                mid=a+int(np.argmax(v[a:b]))
                strength=210-(i-bx)**2-(j-by)**2+min(15,b-a)
                row=(strength,i,j,left,mid,right,int(v[left]),int(v[mid]),int(v[right]))
                if best is None or row>best:best=row
    return best

def cycles(dirname):
    d=O/dirname
    c=np.loadtxt(d/'shoal.csv',delimiter=',',skiprows=1)
    assert np.max(np.ptp(c[:,4:7],axis=0))<.03
    masks=sorted(d.glob('shoal_mask[0-9]*.png'))
    assert len(c)==len(masks)
    phase=np.stack([np.asarray(Image.open(v))[:,:,0] for v in masks])
    bake=O/'bake'
    plate=np.load(bake/'plate.npy')
    pos=np.load(bake/'xyz.npy')[:,:,2]
    H,W=phase.shape[1:]
    cx,cy,z=c[0,4:7]
    fx=(np.arange(W)+.5-W*.5)/(z*W/1920.)+cx-20000.
    fy=(np.arange(H)+.5-H*.5)/(z*W/1920.)+cy+420.
    xi=np.clip(np.rint(fx*plate.shape[1]/3200.).astype(int),0,plate.shape[1]-1)
    yi=np.clip(np.rint(fy*plate.shape[0]/1120.).astype(int),0,plate.shape[0]-1)
    ids=plate[np.ix_(yi,xi)]
    height=pos[np.ix_(yi,xi)]
    around=(abs(height-MEAN)<.105)
    targets=c[0,7:11].copy()
    if targets[3]>H:targets*=W/1920.  # Viewport artist coordinates are 1920 × 1080.
    stone=pick_triplet(phase,*map(lambda k:int(round(k)),targets[:2]),32,(ids==9)&around)
    pebble=pick_triplet(phase,*map(lambda k:int(round(k)),targets[2:]),25,(ids==10)&around)
    print('actual mask positions',targets,'witnesses',stone,pebble)
    assert stone and pebble,'no exposed / submerged / exposed on measured stone or cobble'
    output={}
    p=page(1536,1265,'同一石缝  /  露出、淹没、再露出','两个局部都来自实机原始连续采样。箭头固定不动。下排为着色器的相同物理时刻遮罩，白/红表示水在石头前。')
    for j,(title,r) in enumerate([('东石脚的灰缝',stone),('半浸卵石',pebble)]):
        _,x,y,a,b,k,lo,hi,back=r
        output[title]={'pixel':[x,y],'dry_world_height':float(height[y,x]),'ray_id':int(ids[y,x]),'phases':[[int(c[i,0]),float(c[i,1]),int(phase[i,y,x])] for i in [a,b,k]]}
        # Preserve a little context so the image never looks like a generic wave.
        left=max(0,min(x-89,1280-178));top=max(0,min(y-53,720-85))
        box=(left,top,left+178,top+85)
        for index,i in enumerate([a,b,k]):
            txt=['波谷  /  石棱露出','波峰  /  同一处入水','波谷  /  同一处再露出'][index]
            u=26+501*index
            v=110+538*j
            word(p,u,v,f'{title}　{txt}',19,GOLD)
            im=screenshot('shoal_%04d'%c[i,0],dirname).crop(box)
            blit(p,im,u,v+36,484)
            draw=ImageDraw.Draw(p)
            p0=(u+int((x-left)*484/178), v+36+int((y-top)*484/178))
            draw.rectangle((p0[0]-4,p0[1]-4,p0[0]+4,p0[1]+4),outline='#ffe5ab',width=1)
            draw.line((p0[0]-43,p0[1]+35,p0[0]-8,p0[1]+7),fill='#ffe5ab',width=2)
            mask=Image.open(masks[i]).crop(box)
            blit(p,mask,u,v+294,351)
            word(p,u,v+467,'t %.3f 秒     遮挡 %d/255'%(c[i,1],phase[i,y,x]),16,DIM)
    p.save(O/'06_waterline.jpg',quality=96,subsampling=0)
    (O/'waterline_samples.json').write_text(json.dumps(output,ensure_ascii=False,indent=2),encoding='utf8')

def land(dirname):
    p=page(1540,920,'西岸、桥心、东岸  /  三个实际镜位','下排只为核对河道，两次拍摄都保留原游戏相机；临时遮掉近岸栏杆与桥体，并未改出一张新的游戏画面。')
    for i,name in enumerate(['west','bridge','east']):
        for row,mark in enumerate([name,name+'_open']):
            x=25+500*i
            y=106+348*row
            blit(p,screenshot(mark,dirname),x,y+29,483)
            word(p,x,y,['西岸','桥心','东岸'][i]+('   /   临时藏桥' if row else '   /   实际画面'),17,GOLD)
    p.save(O/'05_reach_three_views.jpg',quality=96,subsampling=0)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('run')
    p.add_argument('--draft',action='store_true')
    p.add_argument('--only-waves',action='store_true')
    a=p.parse_args()
    if not a.only_waves:
        crop_views(a.run,O/('study' if a.draft else 'bake'))
        pairs(a.run)
        land(a.run)
    cycles(a.run)

