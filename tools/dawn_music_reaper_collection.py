"""Export the three selected music groups as portable REAPER sessions."""
from pathlib import Path
from shutil import copy2
from unittest.mock import patch
import re
import mido
import numpy as np
import soundfile as sf

root=Path(__file__).resolve().parents[1]
music=root/'exports/dawn/music'
dest=music/'REAPER'
ppq=960
programs={'Piano L':0,'Piano R':0,'钢琴':0,'高速钢琴':0,'Pizzicato':45,
          'Harp':46,'Flute':73,'Violins':48,'Violas':41,'Cellos':42,
          '大管':70,'电贝斯':33,'电吉他':30,'架子鼓':0}
names={'Piano L':'钢琴左手','Piano R':'钢琴右手','Harp':'竖琴','Cellos':'大提琴',
       'Pizzicato':'拨弦','Violas':'中提琴','Inner strings':'内声部弦乐','Violins':'小提琴',
       'Flute':'长笛','Clarinet':'单簧管','Horn':'圆号','Bass drum':'大鼓',
       'Timpani':'定音鼓','Cymbal':'镲','Drum kit':'架子鼓'}

def score_midi(score,bpm,meter):
    mf=mido.MidiFile(ticks_per_beat=ppq,charset='utf-8')
    meta=mf.add_track('Tempo')
    meta.append(mido.MetaMessage('set_tempo',tempo=mido.bpm2tempo(bpm)))
    meta.append(mido.MetaMessage('time_signature',numerator=meter))
    for name,notes in score.items():
        if not notes:continue
        track=mf.add_track(name)
        ch=9 if name=='架子鼓' else 0
        if ch!=9:track.append(mido.Message('program_change',program=programs[name]))
        peak=max(v for q,k,d,v in notes)
        events=[]
        end={}
        for q,k,d,v in sorted(notes,reverse=True):
            start=round(q*ppq)
            if (k,start) in end:continue
            end[k,start]=True
            stop=min(round((q+d)*ppq),end.get(k,10**9))
            end[k]=start
            events.extend([(start,k,max(1,round(110*v/peak))),(max(start+1,stop),k,0)])
        last=0
        for tick,k,v in sorted(events):
            track.append(mido.Message('note_on' if v else 'note_off',channel=ch,note=k,velocity=v,time=tick-last))
            last=tick
    return mf

def wave(folder,path,title,position=0,volume=1):
    file=folder/'Media'/path.name
    if not file.exists():copy2(path,file)
    info=sf.info(file)
    return f'''  <TRACK
    NAME "{title}"
    VOLPAN {volume} 0 -1 -1 1
    <ITEM
      POSITION {position}
      LENGTH {info.duration:.12f}
      LOOP 0
      NAME "{title}"
      <SOURCE WAVE
        FILE "Media/{file.name}"
      >
    >
  >'''

def midi_track(track,res,position,length):
    label=names.get(track.name,track.name)
    events=[]
    delta=0
    for msg in track:
        delta+=msg.time
        if msg.is_meta or msg.type=='sysex':continue
        events.append(f'        E {delta} '+' '.join(f'{b:02x}' for b in msg.bytes()))
        delta=0
    if not events:return ''
    events.append('        E 1 b0 7b 00')
    return f'''  <TRACK
    NAME "MIDI · {label}"
    <ITEM
      POSITION {position}
      LENGTH {length:.12f}
      LOOP 0
      MUTE 1 0
      NAME "{label}"
      <SOURCE MIDI
        HASDATA 1 {res} QN
'''+ '\n'.join(events)+'''
      >
    >
  >'''

def project(folder,title,mf,offset,audio,markers=(),initial_meter=None):
    folder.mkdir(parents=True,exist_ok=True)
    (folder/'Media').mkdir(exist_ok=True)
    path=folder/(title+'.rpp')
    if path.exists():raise FileExistsError(path)
    tb=mf.ticks_per_beat
    tempo=500000
    meter=initial_meter or 4
    seconds=0
    points=[]
    for msg in mido.merge_tracks(mf.tracks):
        seconds+=mido.tick2second(msg.time,tb,tempo)
        if msg.type=='time_signature' and seconds==0:meter=msg.numerator
        if msg.type=='set_tempo':
            tempo=msg.tempo
            points.append((seconds,60e6/tempo))
    bpm=points[0][1] if points else 120
    chunks=['<REAPER_PROJECT 0.1 "7.86/win64" 0',f'  TEMPO {bpm:.12f} {meter} 4','  ZOOM 8 0 0',
            '  MASTER_VOLUME 1 0 -1 -1 1','  SAMPLERATE 32000 1 0']
    if len(points)>1:
        chunks+=['  <TEMPOENVEX','    ACT 1 -1',f'    PT 0 {bpm:.12f} 1 {4*65536+meter} 0 1']
        chunks.extend(f'    PT {t+offset:.12f} {b:.12f} 1' for t,b in points[1:])
        chunks+=['  >']
    for i,(label,sec) in enumerate(markers,1):
        chunks.append(f'  MARKER {i} {sec:.12f} "{label}" 0 0 1 B')
    chunks.extend(wave(folder,*args) for args in audio)
    chunks.extend(midi_track(t,tb,offset,mf.length) for t in mf.tracks)
    mf.save(folder/(title+'.mid'))
    count=sum(x.count('<SOURCE MIDI') for x in chunks)
    assert count>0 and mido.MidiFile(folder/(title+'.mid'),charset=mf.charset).length==mf.length
    path.write_text('\n'.join(chunks+['>','']),encoding='utf-8')
    print(title,len(audio),'audio',count,'MIDI',flush=True)

def battle():
    import dawn_music_wolf_band_v2 as v
    import dawn_music_wolf_band as b
    from dawn_music_wolf_drive import Session,drive
    captures={}
    def capture(self,q,k,d,gain,*args,**kwargs):
        captures.setdefault(self,[]).append((q/4,k,d/4,gain))
    with patch.object(Session,'note',capture),patch.object(Session,'finish',lambda self:None):
        drive(True,b.line)
    # Accompaniment and lead sessions are both based on the original 20 bars.
    original=[n for track in captures.values() for n in track]
    piano=[]
    for i,bar in enumerate(b.bars):
        for q,k,d,gain in original:
            if 4*bar<=q<4*bar+4:
                piano.append((q+4*(i-bar),k,d,gain))
    captures.clear()
    with patch.object(Session,'note',capture):
        v.cascade()
    score={'钢琴':piano,'高速钢琴':next(iter(captures.values()))}
    with patch.object(b.e,'voice',lambda name:np.float32(0)),patch.object(b.e,'room',lambda audio:audio):
        b.strings()
        score.update(b.e.parts)
    for name,func in [('架子鼓',b.rhythm),('电贝斯',b.electric_bass),('电吉他',b.guitars)]:
        events=[]
        func(True,events)
        score[name]=events
    old=music/'wolf_band/REAPER_D9/Media'
    audio=[(old/(k+'.wav'),label,0,v) for k,label,v in [
        ('piano','主钢琴',1),('cascade','高速钢琴',1),('wet','钢琴混响',1),('strings','弦乐',.73),
        ('kit','架子鼓',.96),('bass','电贝斯',.97),('guitar','电吉他',1.47)]]
    project(dest/'灰狼', 'D9 灰狼战斗曲',score_midi(score,134,4),.21,audio,
            [('快速钢琴',.21+16*60/134),('全乐队',.21+184*60/134),('最后合奏',.21+232*60/134)])

def meadow():
    import dawn_music_morning as m
    m.second_draft()
    score={n:[ev for ev in events if ev[0]<57] for n,events in m.score.items()}
    score['Piano R'].append((57.02,78,1.58,.184))
    score['Piano L'].extend((57+t,k,d,v) for t,k,d,v in [
        (0,38,1.64,.185),(1,54,.53,.104),(1.02,60,.52,.092),(2,54,.54,.084),(2.02,57,.51,.08)])
    cues=root/'godot_project/opening/morning'
    audio=[(cues/(k+'.wav'),label) for k,label in [
        ('pulse','三拍钢琴'),('melody','旋律钢琴'),('pizz','拨弦'),('harp','竖琴'),('flute','长笛'),('strings','高弦')]]
    project(dest/'牧场系列','牧场清晨',score_midi(score,108,3),.32,audio)
    import dawn_music_wolf_meeting as w
    score={}
    for name,events in {**w.e.parts,'大管':w.bassoon_notes}.items():
        score[name]=[(q-30,k,d,v) for q,k,d,v in events if 30<=q<100]
        score[name]+=[(q-26,k,d,v) for q,k,d,v in events if q>=100]
    score['Harp'] += [(70+q,k,d,v) for q,k,d,v in [
        (.68,62,2.02,.067),(1.72,67,1.83,.081),(2.71,69,1.17,.058),(3.20,74,1.55,.056)]]
    tail=sf.info(cues/'wolf_visit.wav').duration
    project(dest/'牧场系列','牧场至灰狼初遇',score_midi(score,108,4),.16,
            [(cues/'wolf_visit.wav','初遇与交谈'),(cues/'wolf_farewell.wav','离场与牧场回归',tail)],
            [('循环开始',6*60/108),('离场',tail)])

if __name__=='__main__':
    battle()
    mf=mido.MidiFile(music/'full_v6/Half_an_Hour.mid')
    project(dest/'小红帽','Little Red',mf,.32,[(music/'full_v6/Little Red.wav','第六版混音')])
    meadow()
