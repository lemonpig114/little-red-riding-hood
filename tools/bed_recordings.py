"""Edit CC0 field recordings. Every audible sample comes from the source files."""
from pathlib import Path
import json,numpy as np,soundfile as sf
root=Path(__file__).resolve().parents[1]
raw=root/'sfx_library_raw/bed_recordings'
out=root/'godot_project/opening/bed_audio'
sr=44100
rows=[]
def take(name,start,end,rate=1.,fade=.006,tail=.07):
    key,n=name.rsplit('-',1)
    title,href,_=json.loads((raw/(key+'.json')).read_text())[int(n)]
    title=title.replace('|','/')
    rows.append(f'[{title}](https://freesound.org{href})')
    file=raw/(name+'.mp3')
    if name=='room tone-0':file=raw/'room tone-0-excerpt.wav'
    x,s=sf.read(file,always_2d=True)
    y=x[round(start*s):round(end*s)].mean(1)
    y=np.interp(np.arange(0,len(y)-1,s*rate/sr),np.arange(len(y)),y)
    y-=y.mean()
    y[:round(sr*fade)]*=np.linspace(0,1,round(sr*fade))
    y[-round(sr*tail):]*=np.linspace(1,0,round(sr*tail))
    return y/max(abs(y))
def save(name,y):
    y=y*.705
    sf.write(out/('real_'+name+'.wav'),y,sr,subtype='PCM_16')
    print(name,round(len(y)/sr,2),round(10*np.log10(np.mean(y*y)),1))
    doc.append('| real_'+name+' | '+' / '.join(rows)+' |')
    rows.clear()
doc=['# 床前实录素材','','以下为 Freesound 上按 Creative Commons 0 筛选的录音，条目链接含原作者和录音信息。使用公开提供的试听文件，按表中所列用途节选、变速或混合。原始素材索引保存在 sfx_library_raw/bed_recordings。','', '桌边放篮与拿烛分别用一条玻璃器皿放下和拿起的录音拟音，选用放桌时的钝响。real_setdown 为留存的同一录音，游戏只播一遍，金属落地用瓶起子替代。犬喘与低吼表现狼，只截取一次无声带振动的短吸气，避开随后的发声。木件坠落与玻璃破碎混在一起，室内底噪在尾部交叉淡化。','','| 游戏文件 | 录音 |','|---|---|']
save('china',take('glass table-2',.96,1.76))
save('setdown',take('glass table-7',.79,1.64))
save('fall',take('metal drop-6',.345,1.62,.9))
x=take('wood crash-1',.52,3.22,.98,tail=.29)
g=take('glass break-7',3.816,5.92,1.,tail=.20)
a=round(sr*.228)
x[a:a+len(g)]+=.54*g
save('collapse',x/max(abs(x)))
save('breath',take('dog breathing-1',3.26,5.44,.84,.2,.24))
save('growl',take('dog growl-0',0,.935,.85,.075,.13))
save('gasp',take('female gasp-7',.51,.78,1.,.036,.041))
save('step',take('footstep wood-5',1.316,1.89))
save('door',take('door creak-2',0,1.91,1.08))
save('knock',take('knock wood-3',.24,.467,1.,.004,.03))
save('kindle',take('match strike-0',0,1.34))
save('basket_set',take('glass table-7',.79,1.64))
save('pocket',take('fabric rustle-0',0,.495,1.,.006,.13))
save('claw',take('basket-0',2.38,3.55,1.,.04,.105))
save('drape',take('cloth-8',1.06,2.17,.84,.07,.14))
save('far_shot',take('rifle shot-2',0,1.54,.89,.001))
y=take('room tone-0',.25,11.65,1.,.2,.2)[:11*sr]
a=sr
w=np.linspace(0,1,a)
y[a:2*a]=y[a:2*a]*w+y[-a:]*(1-w)
save('room',np.concatenate([y[2*a:-a],y[a:2*a]]))
(root/'docs/music/bed_recordings.md').write_text('\n'.join(doc)+'\n',encoding='utf8')

