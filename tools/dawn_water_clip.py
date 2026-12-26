"""Only exports one verified MP4 to 验收. Source AVI remains in OS temp.
The contact prints come directly from that MP4; a separate camera-locked
Godot mask run verifies the chosen ray IDs without compositing the masks into the movie.
"""
import argparse,csv,json,math,os,subprocess
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from dawn_patinas import ROOT
from dawn_fluvial import raw,STONE,PEBBLE,MEAN
out=ROOT/'exports/dawn/ford_rework'

def call(*args):
    return subprocess.run(args,check=True,capture_output=True)

def phase(x,y,t):
    # Mirrors the game shader. Use for locating fully wet/dry candidate
    # movie frames; the debug PNG, not this approximation, is proof of coverage.
    sn=np.sin;cs=np.cos
    lateral=np.abs(x-.07*cs(.21*y))
    bank=np.clip((lateral-3.)/2.7,0,1)
    bank=bank*bank*(3-2*bank)
    speed=.94-.37*bank
    ax=x-5.14;ay=y+6.12;bx=x+4.92;by=y+4.94
    ee=1./(1.+2.9*(ax*ax+ay*ay))
    we=1./(1.+2.25*(bx*bx+by*by))
    lee=.17*ee*sn(1.78*ay-1.93*ax)+.18*we*cs(1.61*by+1.57*bx)
    a=2.9*(y-speed*t)+.9*sn(.83*x+.52*y)+lee
    b=1.57*(y-.51*t)-1.18*x+.71*cs(.95*y-.7*x)
    c=4.1*y+.91*x-2.53*t+.43*cs(1.7*x-.63*y)
    return (.78+.23*bank)*(.049*sn(a)+.032*sn(b)+.019*sn(c))

def clip(source,run,stem):
    log=json.loads((out/run/'frames.json').read_text(encoding='utf8'))
    sync={x[0]:x for x in log}
    start=int(sync['edit_start'][1])-5
    end=int(sync['edit_end'][1])-3
    assert start>0 and end>start+300
    temp=Path(os.environ['TEMP'])/'redhood-ford-water-20261217'
    accept=ROOT/'验收'
    assert accept.is_dir(),'Root acceptance directory not created'
    assert len(list(accept.iterdir()))<5,'验收已满；不会覆盖现有文件'
    target=accept/(stem+'.mp4')
    assert not target.exists()
    preview=temp/(stem+'.pending')
    assert not preview.exists(),'pending encode exists'
    flags=['ffmpeg','-v','warning','-nostdin','-n','-ss',str(start/30.),'-i',str(source),
           '-frames:v',str(end-start),'-t',str((end-start)/30.),'-map','0:v','-vf',
           'scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p',
           '-c:v','libx264','-profile:v','high','-b:v','1650k','-preset','medium','-threads','7',
           '-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709',
           '-passlogfile',str(temp/'ford_rate')]
    a=call(*flags,'-pass','1','-an','-f','null','NUL')
    b=call(*flags,'-pass','2','-map','0:a','-c:a','aac','-b:a','126k','-movflags','+faststart','-f','mp4',str(preview))
    info=json.loads(call('ffprobe','-v','error','-of','json','-show_entries',
        'stream=index,codec_name,width,height,nb_frames,duration,r_frame_rate,sample_rate,channels',
       str(preview)).stdout)
    streams=info['streams']
    v,a0=streams
    assert int(v['nb_frames'])==end-start and v['width']==1280 and v['height']==720 and v['r_frame_rate']=='30/1'
    assert a0['channels']==2 and abs(float(v['duration'])-float(a0['duration']))<.075
    call('ffmpeg','-v','error','-xerror','-i',str(preview),'-f','null','NUL')
    assert len(list(accept.iterdir()))<5 and not target.exists()
    preview.rename(target)
    info['size_bytes']=target.stat().st_size
    info['native_clip_frames']=[start,end]
    info['printed_sync']={a:float(x[1]-start)/30. for a,x in sync.items()}
    info['output']=str(target)
    (out/'acceptance.json').write_text(json.dumps(info,ensure_ascii=False,indent=2),encoding='utf8')
    print(info)
    return target,start

def candidate_rows(z, idmap, rows, stone, ray_id):
    fp=raw(*stone)
    box=(int(fp[0])-69,int(fp[1])-48,int(fp[0])+104,int(fp[1])+52)
    x,y=np.meshgrid(np.arange(box[0],box[2]),np.arange(box[1],box[3]))
    good=(idmap[y,x]==ray_id)&(abs(z[y,x]-MEAN)<.075)
    yy=((434-y)*.01-.98123518*MEAN)/.19281473
    xx=((x-1600)*.01+.12284557*yy-.02413941*MEAN)/.99213218
    T=rows[:,1,None,None]
    h0=phase(xx,yy,T)
    h=phase(xx-.654*h0,yy-5.089*h0,T)
    w=h+MEAN-z[y,x]
    best=None
    for yi,xi in np.argwhere(good):
        levels=w[:,yi,xi]
        dry=np.flatnonzero(levels<-.026)
        wet=np.flatnonzero(levels>.035)
        for j in wet:
            first=dry[dry<j]
            after=dry[dry>j]
            if not first.size or not after.size:continue
            lo=int(first[-1]);hi=int(after[0])
            measure=levels[j]-min(levels[lo],levels[hi])-.00044*((x[yi,xi]-fp[0])**2+(y[yi,xi]-fp[1])**2)
            data=(measure,x[yi,xi],y[yi,xi],lo,int(j),hi)
            if best is None or data>best:best=data
    assert best and best[0]>.029,(stone,good.sum())
    return best

def crops(movie,start,run):
    b=out/'bake'
    rawmap=np.load(b/'plate.npy').astype('f')
    rawz=np.load(b/'xyz.npy').astype('f')[:,:,2]
    idmap=np.asarray(Image.fromarray(rawmap).resize((3200,1120),Image.Resampling.NEAREST))
    z=np.asarray(Image.fromarray(rawz).resize((3200,1120),Image.Resampling.NEAREST))
    rows=np.loadtxt(out/run/'shoal.csv',delimiter=',',skiprows=1)
    assert np.ptp(rows[:,4:7],axis=0).max()<.04 and rows.shape[1]>=12
    recipe=[candidate_rows(z,idmap,rows,p,k) for p,k in [(STONE,9),(PEBBLE,10)]]
    index=[]
    font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',23)
    thumb=Image.new('RGB',(1440,830),'#30292e')
    d=ImageDraw.Draw(thumb)
    d.text((24,12),'同一验收视频摘帧  /  岸脚与卵石反复出水',fill='#f3d6ae',font=font)
    d.text((25,52),'标记在场景中固定。三个时刻都截自一次原声连续记录，非独立摆拍。',fill='#d3c9be',font=font)
    for j,recipe0 in enumerate(recipe):
        _,wx,wy,*steps=recipe0
        info=[]
        for i,n in enumerate(steps):
            row=rows[n]
            cx,cy,zoom=row[4:7]
            frame=int(row[11])-start
            assert frame>=0
            sec=frame/30.
            image=out/f'video_wet_{j}_{i}.png'
            call('ffmpeg','-v','error','-nostdin','-y','-ss',str(sec),'-i',str(movie),'-frames:v','1',str(image))
            with Image.open(image) as src:
                sx=640.+(wx+20000.-cx)*zoom*2/3.
                sy=360.+(wy-420.-cy)*zoom*2/3.
                left=int(np.clip(sx-102,0,1280-204))
                top=int(np.clip(sy-64,0,720-111))
                t=src.crop((left,top,left+204,top+111)).resize((450,245),Image.Resampling.LANCZOS)
            ox,oy=25+i*475,154+j*331
            thumb.paste(t,(ox,oy))
            tx=ox+(sx-left)*450/204.
            ty=oy+(sy-top)*245/111.
            d.rectangle((tx-4,ty-4,tx+4,ty+4),outline='#de9149',width=2)
            d.line((tx-56,ty-27,tx-8,ty-6),fill='#de9149',width=2)
            d.text((ox,oy-35),f"{['石脚','卵石'][j]}   {['露出','淹没','再露出'][i]}    {sec:.2f} s",fill='#f3d6ae',font=font)
            info.append((frame,sec,int(wx)+20000,int(wy)-420))
        index.append(info)
    thumb.save(out/'07_movie_waves.jpg',quality=97,subsampling=0)
    (out/'movie_wave_frames.json').write_text(json.dumps(index,indent=2,ensure_ascii=False),encoding='utf8')
    print(index)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('source',type=Path)
    p.add_argument('session')
    p.add_argument('stem')
    a=p.parse_args()
    dest,first=clip(a.source,a.session,a.stem)
    crops(dest,first,a.session)

