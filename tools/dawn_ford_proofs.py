"""Lay out actual 1280 x 720 Godot frames, with no image retouching.
Use after dawn_crossing_check.gd -- print compare and -- verified stability clock.
Before/ is the pre-integration run; don't overwrite it when changing the art.
"""
from pathlib import Path
import json
import subprocess
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

root=Path(__file__).resolve().parents[1]
art=root/'godot_project/opening/art'
out=root/'exports/dawn/upper_ford'
sets=out/'comparisons'
sets.mkdir(parents=True,exist_ok=True)
paper='#2c262b'
text='#f8ecda'
muted='#e5b681'
faint='#c6b7ac'
def face(px=19,bold=False):
    for path in ['C:/Windows/Fonts/msyh'+('bd' if bold else '')+'.ttc',
            '/usr/share/fonts/opentype/noto/NotoSansCJK-'+('Bold' if bold else 'Regular')+'.ttc']:
        if Path(path).exists():return ImageFont.truetype(path,px)
    raise RuntimeError('Need Microsoft YaHei or Noto Sans CJK for the Chinese captions.')

def label(pic,x,y,title,px=18,c=text,bold=False):
    d=ImageDraw.Draw(pic)
    f=face(px,bold)
    assert d.textlength(title,font=f)+x<=pic.width,(x,title)
    d.text((x,y),title,fill=c,font=f)

def page(w,h,title,caption):
    pic=Image.new('RGB',(w,h),paper)
    label(pic,26,15,title,29,muted,True)
    label(pic,27,61,caption,18,faint)
    return pic

def get(name,folder='print'):
    name='x'+str(name) if isinstance(name,int) else name
    return Image.open(out/folder/(name+'.png')).convert('RGB')

def blit(dst,pic,x,y,w=None):
    if w and w!=pic.width:pic=pic.resize((w,round(w*pic.height/pic.width)),Image.Resampling.LANCZOS)
    dst.paste(pic,(x,y))

def compare():
    # Pausing for both finishes samples the exact same physics tick twice.
    old,new=[np.loadtxt(out/k/'track.csv',delimiter=',',skiprows=1) for k in ['before','print']]
    new=new[np.unique(new[:,1],return_index=True)[1]]
    assert np.array_equal(old[:,1:8],new[:,1:8]),'The camera or the hero moved differently'
    print(len(old),'matched physics instants, all tracked positions, zoom and floor states identical')
    views=[(15980,'花坡   /   两棵树的根、脚边的坡面与起伏的花带'),
        (21040,'西岸   /   车辙接入磨亮的铺石，草土压住翼墙'),
        (23080,'东岸   /   桥台退入缓坡，出桥的土路接向下游'),
        (16430,'花坡下缘   /   树脚与灌木的背后是完整的地面'),
        (20760,'西桥台   /   原路面裁边落在新画面的内部'),
        (22600,'东桥台   /   从水线、湿石到草坡与土路')]
    pic=page(1606,1577,'第一幕   /   花坡与上游车桥','左侧为更改前，右侧为接入后。两次均从家门出发，用同一路线与同一镜位重走。')
    for j,(k,caption) in enumerate(views):
        y=97+j*489
        old,new=get(k,'before'),get(k)
        pair=page(2620,851,caption,'修前（左）     /     实机（右）              x '+str(k)+'      ·      原尺寸 1280 × 720')
        for i,img in enumerate([old,new]):
            blit(pair,img,26+1288*i,101)
            if j<3:blit(pic,img,26+782*i,y+37,772)
        pair.save(sets/(str(k)+'.png'))
        if j<3:
            label(pic,27,y,'0'+str(j+1)+'     '+caption,21,text,True)
            label(pic,1469,y,'x '+str(k),19,muted)
    pic.save(out/'02_before_after.jpg',quality=96,subsampling=0)

def roof():
    pic=page(1332,1303,'三棵橡树下   /   第二次望见外婆家','桥心向下游看，屋舍、树篱、曲折的土径与远坡在同一层。下面两幅只裁图放大，没有单独调色。')
    a,b=get('vista'),get(21600)
    blit(pic,b,26,101)
    label(pic,27,845,'断栏   /   和狼说起的红屋顶',20,muted,True)
    label(pic,674,845,'桥上   /   杏金屋脊、铜红瓦面与紫红檐底',20,muted,True)
    blit(pic,a.crop((623,121,1033,374)),26,887,635)
    blit(pic,b.crop((603,63,1013,316)),671,887,635)
    pic.save(out/'03_two_views.png')
    b.crop((603,63,1013,316)).save(sets/'roof_original_crop.png')

def looks():
    pic=page(1598,1214,'西岸样段   /   A 与 B','同一个模型、相机、光源和人物姿态。上排为完整实机画面；下排为同一区域的放大，比较灯脚、铺石、翼墙与拱腹。')
    for j,name in enumerate(['A','B']):
        x=26+j*779
        label(pic,x,108,['A    色块贴图与三档柔和明暗','B    分层调色，保留投影、接触暗部与冷暖反光（采用）'][j],21,muted,True)
        hero=get('finish_'+name)
        blit(pic,hero,x,151,768)
        blit(pic,hero.crop((289,293,800,683)),x,601,768)
    pic.save(out/'04_bridge_AB.png')

def model():
    pic=page(1644,1407,'桥背与翼墙   /   Blender 斜侧工作视图','两座灯、栏杆、铺石、拱腹、翼墙、岸石和承影水床是模型。远坡、溪流碎光与花木在合成和游戏中补入。')
    view=get('oblique','bake')
    blit(pic,view,26,104,1592)
    label(pic,27,991,'西岸同一镜位   /   固有色、日照、接触、投影、深度与分层',20,muted,True)
    # A single horizontal strip from the 3 by 2 pass inspection.
    passes=get('passes','bake')
    for j,n in enumerate(['固有色','日照','环境光遮蔽','投影','深度','遮挡编号']):
        x=(j%3)*443
        y=(j//3)*313
        crop=passes.crop((x,y+28,x+443,y+313))
        blit(pic,crop,26+j*266,1041,262)
        label(pic,27+j*266,1222,n,18,faint)
    label(pic,27,1282,'100 游戏单位 = 1 Blender 单位      /      正交相机 32      /      4800 × 1680 采样，登记至 3200 × 1120 世界底图',19)
    label(pic,27,1326,'源文件  art/dawn_crossing.blend       斜侧镜位  WORK       游戏镜位  GAME       水面只在本工作视图中显示为承影平面。',18,faint)
    pic.save(out/'05_work_view.jpg',quality=96,subsampling=0)

def thumbnails():
    pic=page(1356,706,'灰度缩略检查   /   25%','上排从西岸走向东岸。下排是在原场景折返，保留本次旅程已到达的最晚光照。')
    for j,k in enumerate([15980,21040,21600,22600,'back16000','back21200','back21600','back22800']):
        im=get(k).convert('L').convert('RGB')
        x=26+328*(j%4)
        y=110+(j//4)*267
        blit(pic,im,x,y,320)
        label(pic,x,y+188,('去程   x '+str(k)) if j<4 else ('回程   x '+k[4:]),17,faint)
    label(pic,26,641,'桥面与披风之间保留明度差。先读出石拱和人物的轮廓，再看树间的屋顶。',20,muted)
    pic.save(out/'06_values.png')

def route():
    pic=page(1612,1408,'行走   /   从花坡缝隙到暮色东岸','按实际路线截取连续长卷的中间位置。最后一排从东岸回走。')
    tiles=[15980,16430,18500,18800,19490,20150,20760,21040,21600,22100,22600,23650,
        'back22000','back20400','back18800','back15600']
    for j,k in enumerate(tiles):
        x=26+392*(j%4)
        y=105+(j//4)*266
        blit(pic,get(k),x,y,385)
        label(pic,x,y+222,('x '+str(k)) if j<12 else ('回程   x '+k[4:]),17,muted)
    label(pic,26,1187,'断栏首眺保留在原镜位。花坡尽头不再让另一片森林从整幅背景里浮现。',20)
    label(pic,26,1230,'短暂遮住视线的是有树根的坡肩。天光先穿过树隙，接着露出河湾、桥灯，最后是三棵橡树和红屋顶。',20)
    label(pic,26,1302,'原入口：第一幕·通往外婆家的路.bat    /    D 向右，A 回望，Shift 慢走，空格跳跃，E 采花或进入断栏支路。',19,faint)
    pic.save(out/'07_route.jpg',quality=96,subsampling=0)


def sheets():
    compare()
    roof()
    looks()
    model()
    thumbnails()
    route()

def stills():
    # Raw RGB comparison at identical poses, 72 physics ticks apart.
    pairs={}
    for mark in [15980,21675]:
        pairs[mark]=[get(f'still{mark}_{j}','verified') for j in [86,158]]
    scopes=[
        (15980,'花坡树脚',(519,300,700,409)),
        (21675,'拱顶石纹',(193,485,510,533)),
        (21675,'檐口与屋顶',(716,219,825,274)),
        (21675,'桥后栏杆',(630,354,751,415)),
        (21675,'东岸芦苇',(864,597,979,702)),
        (21675,'桥洞下的水',(360,633,633,707))]
    stats={}
    for k,name,box in scopes:
        a,b=[np.asarray(im.crop(box),dtype=np.int16) for im in pairs[k]]
        d=np.abs(a-b)
        count=int(np.count_nonzero(d.max(axis=2)))
        stats[name]={'x':k,'box':box,'pixels_changed':count,'peak':int(d.max()),'count':a.shape[0]*a.shape[1]}
        if name in ('檐口与屋顶','拱顶石纹','桥后栏杆'):assert count==0
        if name in ('桥洞下的水','东岸芦苇'):assert count>0
    # 33-column test at each real texture handoff, including the AA silhouette.
    for name,x,p0,plate,p1 in [('fork_lane1',20233,16850,'ford_west',20000),('east_lane',23012,22600,'ford_east',21886)]:
        lane=Image.open(art/(name+'.png')).convert('RGBA')
        bank=Image.open(art/(plate+'.png')).convert('RGBA')
        src=np.array(lane.crop((x-16-p0,117,x+17-p0,980)),dtype=np.int16)
        dst=np.array(bank.crop((x-16-p1,0,x+17-p1,863)),dtype=np.int16)
        d=np.abs(src-dst)
        stats[plate]={'x':x,'alpha_difference':int(d[:,:,3].max()),'opaque_RGB_difference':int(d[src[:,:,3]==255,:3].max())}
        assert stats[plate]['alpha_difference']==stats[plate]['opaque_RGB_difference']==0
    print(stats)
    (out/'stability.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2),encoding='utf8')
    pic=page(1412,1280,'站定以后   /   相隔 1.2 秒的两帧','左、右两列均来自同一次实机停步。数值统计原始 PNG，未计算插值放大的图。花瓣会从静止的树干前飘过。')
    for i,(k,name,box) in enumerate(scopes):
        y=103+i*184
        stat=stats[name]
        label(pic,28,y+36,name,22,muted,True)
        label(pic,28,y+86,'变化像素   '+str(stat['pixels_changed'])+' / '+str(stat['count']),17,faint)
        for j,img in enumerate(pairs[k]):
            view=img.crop(box)
            w=min(510,int(162*view.width/view.height))
            blit(pic,view,288+541*j+(510-w)//2,y+(162-round(view.height*w/view.width))//2,w)
    label(pic,28,1215,'两处实际接缝各比对 33 列：全实色 RGB 和轮廓 Alpha 均与原路面一致。',19,muted)
    pic.save(out/'08_stability.jpg',quality=96,subsampling=0)

def movie_scan():
    movie=out/'01_Upper_Ford.mp4'
    info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries',
        'stream=index,codec_name,width,height,duration,nb_frames,r_frame_rate,sample_rate,channels','-of','json',str(movie)]))
    a,b=info['streams']
    assert (a['width'],a['height'],a['r_frame_rate'])==(1280,720,'30/1')
    assert b['channels']==2 and abs(float(b['duration'])-float(a['duration']))<.04
    frames=int(a['nb_frames'])
    seq=subprocess.Popen(['ffmpeg','-v','error','-xerror','-i',str(movie),'-an','-vf','scale=320:180',
            '-pix_fmt','rgb24','-f','rawvideo','-'],stdout=subprocess.PIPE)
    last=None
    steps=[]
    levels=[]
    pic=page(1356,1300,'回放检查   /   同一次原声实机','按时间顺序抽取画面，保留从花坡出发、七次停跳、抵达东岸和原路折返。整段按 30 fps 逐帧解码检查。')
    marks=[0,147,201,300,380,578,714,851,982,1128,1240,1348,1501,1612,1728,1841,1941,2035,2119,2223,2327,2430,2533,frames-1]
    for n in range(frames):
        frame=seq.stdout.read(320*180*3)
        assert len(frame)==320*180*3
        im=np.frombuffer(frame,dtype='uint8').reshape(180,320,3)
        if n in marks:
            i=marks.index(n)
            x=26+328*(i%4)
            y=98+198*(i//4)
            pic.paste(Image.fromarray(im),(x,y))
            label(pic,x+4,y+177,'%05.2f s'%(n/30.),14,muted)
        levels.append(float(im.mean()))
        if last is not None:steps.append(float(np.mean(np.abs(im.astype('i2')-last))))
        last=im
    assert seq.wait()==0
    info['mean_rgb_range']=[min(levels),max(levels)]
    info['peak_interframe_MAD']=max(steps)
    info['peak_at_frame']=steps.index(max(steps))+1
    info['identical_neighbours']=int(np.count_nonzero(np.asarray(steps)==0))
    print(info)
    (out/'movie_probe.json').write_text(json.dumps(info,indent=2),encoding='utf8')
    pic.save(out/'09_playback.jpg',quality=95,subsampling=0)

if __name__=='__main__':
    for arg,fn in [('sheets',sheets),('stop',stills),('movie',movie_scan)]:
        if len(sys.argv)==1 or arg in sys.argv[1:]:fn()

