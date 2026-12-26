# 《小红帽》音乐设计

## 暂停不断播与轻音编配（仿《终焉的莉莉》）

[白花幽林暂停过渡试听](<../../exports/dawn/music/stag/Valley-V2/Valley-Pause-Transition-Demo.mp3>) · [白花幽林纯暂停轨](<../../exports/dawn/music/stag/Valley-V2/Valley-Pause.mp3>) · [追狼暂停过渡试听](<../../exports/dawn/music/pause_previews/Preview_WolfChase_Pause.mp3>) · [黄昏暂停过渡试听](<../../exports/dawn/music/pause_previews/Preview_Sunset_Pause.mp3>) · [初遇暂停过渡试听](<../../exports/dawn/music/pause_previews/Preview_FirstMeeting_Pause.mp3>)

按 `Esc` 打开暂停菜单（含设置、存档、快速定位 `T`）或在白花幽林按 `M` 打开地图时，背景音乐不再中断，而是以 `PROCESS_MODE_ALWAYS` 锁相继续播放，在约 0.45 秒内平滑减轻音量并撤去激昂或密集声部、切换为柔和的毡音钢琴 / 竖琴 / 八音盒轻音编配；恢复游玩后约 0.55 秒无缝沿原节拍回升。

- **白花幽林**（`valley/valley_music.gd` + `tools/dawn_music_valley_pause.py`）：新增与 `explore.wav`、`skirmish.wav` 逐样本等长（51.429 秒）的 `valley/music/pause.wav`（`-23.4 LUFS`，比探索轨轻约 3.4 dB、比遇怪全编轻约 5.8 dB）。暂停或打开地图时，快弦乐 `skirmish` 与宽弦乐/高音小提琴/低音大提琴/长笛退去，交叉淡入柔和毡音钢琴 + 竖琴分解和弦 + 轻盈八音盒主旋律点缀与极轻底垫；遇怪状态保留，恢复后快弦乐直接踩原拍回归。
- **第一幕清晨牧场**（`opening/morning_music.gd`）：既有六轨直接动态剥离，暂停时撤去 `pizz`、`flute`、`strings`，仅保留轻声钢琴（`pulse`、`melody`）与若隐若现的 `harp`（约降低 4.2–4.7 dB）。
- **第一幕灰狼初遇、重逢追逐与黄昏**（`opening/morning_music.gd`、`opening/vesper_music.gd` + `tools/dawn_music_act1_pause.py`）：生成与原轨逐样本等长、同循环点的 9 条暂停分轨（`wolf_visit_pause`、`wolf_farewell_pause`、`wolf_reunion_pause`、`wolf_accel_pause`、`wolf_landing_pause`、`afterglow_pause`、`sunset_pause`、`blue_hour_pause`、`porch_pause`），撤去底鼓、定音鼓、急促中提琴跳弓、巴松、暗色大提琴与高扬小提琴，以毡音钢琴与竖琴接过旋律与和声（降约 3.6–4.8 dB）。
- **第一幕外婆屋四问过场**（`opening/bedside.gd`）：因与台词时间轴逐帧绑定，保持随场景树暂停以确保过场音画不错位。
- **重建与校验**：运行 `py -X utf8 tools/dawn_music_valley_pause.py` 与 `py -X utf8 tools/dawn_music_act1_pause.py` 重建分轨（全部无压缩 PCM `compress/mode=0`）；Godot 无画面自动化校验见 `godot_project/opening/pause_music_check.gd`。

## 鹿第一阶段 A3/A4

[30 秒对照](<../../exports/dawn/music/stag/A2 A3 A4.mp3>) 每 10 秒换版。[A3 三步上行](<../../exports/dawn/music/stag/A3 - Three Steps.mp3>) 重复短短长，交替回落与上扬。[A4 腾跃](<../../exports/dawn/music/stag/A4 - The Leap.mp3>) 留空再跳进。保留 A2 的九条伴奏，第一小提琴、同奏第二小提琴与长笛随新旋律变化。用 py tools/dawn_music_stag_hooks.py 重建，需要本机 A2 缓存 stagWild.wav。

## 鹿第一阶段 A2

[原 A 第一阶段](<../../exports/dawn/music/stag/A - Phase I.mp3>) · [A2 林间冲锋](<../../exports/dawn/music/stag/A2 - Wildwood.mp3>)。保留开头四小节，约 8 秒急停，19 秒低声接句，29 秒回到主题，38 秒往高处展开。全程第一阶段，独立收尾。使用本机音源及首版渲染缓存 stag0.wav，运行 py tools/dawn_music_stag_wild.py。

## 鹿眠谷与首领战

首轮选旋律，三版都按探索、惊醒、盛放演奏。0–16 秒长笛与竖琴，16 秒起短弓与急鼓，35.2 秒离开第一阶段，38.2 秒圆号弦乐合奏，47.8 秒展开高音答句。第二阶段部分小节重拍从两次转为三次。以下均为试听剪辑，未做循环或实机攻击同步。

- [A 枝上风](<../../exports/dawn/music/stag/A - Branches.mp3>) 从低处跃起，重复后继续上行。
- [B 白花潮](<../../exports/dawn/music/stag/B - White Current.mp3>) 长音起句，逐层回落，盛放时向更高处展开。
- [C 蹄声之间](<../../exports/dawn/music/stag/C - Between Hoofbeats.mp3>) 让出第一个小拍，旋律追着鼓点进来。

用 py tools/dawn_music_stag.py 在本机重建。每版含 MIDI、REAPER 工程和 -18 LUFS 试听，依赖既有 RedhoodInstruments、Sonatina LR3 和 LR2 圆号。署名见 stag/Credits.txt。

[开花的鹿](../flowering_stag.md)记录退水苏醒、两阶段战斗、受击表现、借风与回访构想。

[首领战的重音与攻击时机](boss_rhythm.md)记录开花的鹿的节奏试作、动作判定、动态选招与静音验收。

## 第一幕 · 第二次相遇

[牧场走到重逢的混音预览](../../exports/dawn/music/wolf_meeting/Windmill_to_wolf.mp3) · [两次相遇对照，19 秒切换](../../exports/dawn/music/wolf_meeting/Meeting_AB.mp3) · [重逢曲与循环接缝](../../exports/dawn/music/wolf_meeting/Second_morning.mp3)

[重逢、渐快追逐与断栏试听](../../exports/dawn/music/wolf_meeting/Into_the_chase.mp3) · [旧版实机演出](../../exports/dawn/live/Chase.mp4)

倒表回到风车牧场 x4580，沿用原版牧场声部。第二轮到 x7430 后等下一小节接入 wolf_reunion.wav。保留初见的六拍引子与十六小节和声，每分钟 116 拍，中提琴短弓与内声部长弓逐渐加入。钢琴提前半拍接出小红帽的主题。

狼说完“我记得”起跑，morning_music.gd 对齐下一拍，wolf_accel.wav 用四拍（约 1.94 秒）从每分钟 116 拍渐快到 132 拍。巴松保留灰狼 D9 的起句，长短弓交替，大鼓与定音鼓轻托。渐快只演奏一次，后段可循环。断栏起跳时顺拍接入 wolf_landing.wav，以弦乐和巴松收尾。追逐与起跳均无钢琴。试听约第 21.4 秒开始加速，第 37.9 秒转入收尾，游戏按演出触发。运行 py tools/dawn_music_reunion.py 重建，渐快段由 tools/dawn_music_accel.py 生成。

## 第一幕 · 四问

[实机演出](../../exports/dawn/live/Knock.mp4) · [敲击与怀表](../../exports/dawn/live/Knock-Watch.mp4) · [纯配乐](<../../exports/dawn/music/four_questions/Four Questions.mp3>) · [怀表与机芯](<../../exports/dawn/music/four_questions/Back to Morning.mp3>)

- 点烛开始四问。小提琴三音问句，大提琴四音回答，长弓连接。10.56 秒爪影配短弓，15.28 秒圆号渐入。游戏在 19.05 秒休止处停止四问，常速扑击留给低吼、吸气与撞击，20.59 秒全黑。纯配乐文件仍含旧版尾奏。
- 第二次有效敲击后先留 0.94 秒给敲击与表盘渐显，再播放 5.36 秒怀表段。大提琴先走灰狼 D9 的四个音，钢琴在低声部收尾时接出《Little Red》的八音。用首调简谱记作 3 6 6 1′ | 2′ 1′ 7 5。真实机芯越转越快，钢琴逐渐拉开间距，回到三拍律动。最后一齿与钢琴落音对齐，余音留到画面复位。实机叠加 real_passage.wav，单独配乐试听不含此轨。
- 房内不加合成提示音。远枪和两次敲击采用原版文件，敲声按 0.74 倍速播放，比上版增加 4 dB。小红帽只用无嗓音的气息，猎人只出字幕。参见[床前录音](bed_recordings.md)、[机芯录音](clock_recording.md)和[演出时间表](../bedside_proposal.md)。
- 依次运行 py tools/bed_recordings.py、py tools/bed_passage.py、py tools/bed_clock_recording.py、py tools/dawn_music_four_questions.py，生成游戏 WAV、配乐 MIDI 和 MP3。使用 VSCO 2 CE、Salamander Grand Piano V3。触发见 opening/bedside.gd，验证见 bedside_check.gd，Godot 录制入口 four_questions_take.gd。
- 历史对照保留[旧版四问](../../exports/dawn/live/FourQuestions2.mp4)和[慢镜试拍](../../exports/dawn/live/Leap-AB.mp4)。

## 第一幕 · 太阳入睡之前

[连续试听](<../../exports/dawn/music/vesper/Before the Sun Sleeps.mp3>) 从无竖琴的灰狼离场接入，[新段 MIDI](<../../exports/dawn/music/vesper/Before the Sun Sleeps.mid>) 有速度图、四个标记及六个乐器声部。[干声分轨](../../exports/dawn/music/vesper/Vesper-Tracks.zip) 按段分目录，统一预留 12.04 dB，第一拍前 0.24 秒，末尾保留 4 秒。依次用 py tools/dawn_music_meeting_cues.py、py tools/dawn_music_vesper.py 生成。游戏沿用清晨的采样与房间效果。素材许可同 tools/dawn_music_full.py 的 credit。

| 试听起点 | 游戏进度 | 拍速 | 设计 |
|---|---|---|---|
| 0:00 | 灰狼离开 | 108 | 花坡无竖琴，长笛回到三拍 |
| 0:17 | 离场后未到花坡 | 100 | afterglow，八小节，拨弦渐退 |
| 0:32 | x16900 | 96 | sunset，十六小节，钢琴与小提琴交接小红帽主题 |
| 1:02 | x22950 | 86 | blue_hour，八小节，大提琴引用 D9 的四音，和声转暗 |
| 1:18 | x25400 | 76 | porch，十六小节降低全音，两次主题问答 |

采花动作无独立竖琴音。opening/morning_music.gd 在 x13600–14300 从原初遇同步过渡到 wolf_hill.wav，保留弦乐拨奏，移除竖琴。狼离场后交给 vesper_music.gd。四段均循环，按最远位置选段并等小节交界，已走过花坡则跳过过渡段。[门前两轮试听](../../exports/dawn/music/vesper/Porch-Loop.mp3) 每轮 37.895 秒，推门后钢琴用 2.6 秒淡出，风声用 1.75 秒退出，室内底噪在 1.12 秒内接入。退回院子时恢复门外环境与钢琴。[前后对比](../../exports/dawn/music/vesper/Door-AB.mp3) 为同素材模拟，每段 9 秒。连续版让每段各奏一次。长按 T 一秒可跳花坡、东岸林道、院前或门口。无头测试脚本 res://opening/vesper_check.gd 和 res://opening/bedside_check.gd。

## 回忆 D 尼龙弦版

[D 吉他试听](<../../exports/dawn/music/memory/D - Your Turn - Nylon.mp3>) · [D 钢琴试听](<../../exports/dawn/music/memory/D - Your Turn.mp3>)。已选 D 结构，约 19 秒从外婆过渡到 Little Red。尼龙弦版用两轨 GeneralUser GS 古典吉他分别演奏主旋律与交替低音、分解和弦，轻微柔化高音起音，不加失真。保留大提琴、单簧管和二四拍拍手。用 py tools/dawn_music_memory_nylon.py 依赖本机 D 钢琴工程、MIDI、FluidSynth 与 GeneralUser GS 重建，采样器为 MemoryNylon。

## 回忆 D 与 E

[D · 轮到你了](<../../exports/dawn/music/memory/D - Your Turn.mp3>) 前八小节给外婆，留出气口后在约 19 秒接 Little Red。[E · 杏色阳光](<../../exports/dawn/music/memory/E - Apricot Light.mp3>) 仅用小红帽主题，旋律下移五度，在 C 大调里反复起句，单簧管从上方回答。两版均为 16 小节四拍子，保留二四拍的轻拍手，最后两小节撤鼓。

运行 py tools/dawn_music_memory_de.py，依赖回忆 C 版本机乐器及署名。E 另建 MemoryPiano 补齐钢琴采样映射，沿用原 Piano.wav。

## 回忆 C 两双手

[试听](<../../exports/dawn/music/memory/C - Two Hands.mp3>) · [REAPER](<../../exports/dawn/music/memory/C - Two Hands.rpp>)

四拍子，起速每分钟 108 拍。外婆的 1、3、5、3 和小红帽的 3、6、6、高音 1 共用一个 3。第 9 小节拍手减轻，钢琴与单簧管互答，第 15 小节再现融合句，末两小节让钢琴独自收尾。用 py tools/dawn_music_two_hands.py 重建，依赖本机 GeneralUser GS、FluidSynth、原回忆采样器与 KitMix。署名见同目录 C - Two Hands Credits.txt。

## 回忆双小样

[A · 阳光里的 Little Red](<../../exports/dawn/music/memory/A - In the Sunlight.mp3>) 与 [B · 外婆的摇篮曲](<../../exports/dawn/music/memory/B - Grandmas Lullaby.mp3>) 均为三拍子，16 小节。A 取第八版主题起句，以大调和声重新落句。B 用 1、3、5、3 的短句起头，反复三次后回到主音。两版同用钢琴、单簧管、大提琴，约 19 秒后加厚。仅供旋律试听，尚未按演出计时。

本机运行 py tools/dawn_music_memory.py 生成两组 MIDI、RPP 与 MP3。共用 REAPER 的 Piano、LR3Celli、LR3Clarinet、Stage、Ceiling 与 D9Chamber，采样署名见同目录 Credits.txt。

## Little Red C 完整版

[完整试听](<../../exports/dawn/music/REAPER_Mix/Little Red C/Little Red C.mp3>) · [无损版](<../../exports/dawn/music/REAPER_Mix/Little Red C/Little Red C.wav>) · [本机工程](<../../exports/dawn/music/REAPER_Mix/Little Red C/Little Red C.rpp>)

以选定的 C 版为基础，保留原鼓组增益、钢琴、高潮表情和 18 条 MIDI。约 0:25 起给五条管弦声部加入逐句力度、起音、收尾与模拟换弓，约 2:00 后逐渐交还钢琴。用 py tools/dawn_music_red_full_c.py 在本机已有 Sonatina 和 Expression 工程与音源基础上重建，另用 LRC 系列采样器，工程依赖本机 REAPER 资源目录。成品 -20.4 LUFS，真峰值 -3.2 dBTP。沿用下文 Sonatina 授权与署名说明。

## Little Red 高潮演奏

[三版对比](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Sonatina/Expression/Compare ABC.mp3>) · [五轨前后对照](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Sonatina/Expression/Bows AB.mp3>)

每 10 秒依次听 Sonatina 原版、仅调整演奏、演奏加鼓，30 秒起换高潮后段。五轨对照每 12 秒切换。tools/dawn_music_red_expression.py 按原谱第 132 至 180 拍的位置给五条采样轨设定起音、收尾、力度和弓压变化，模拟换弓，不含真实换弓过渡采样。仅适配当前速度与音符位置。试验工程另调鼓轨整体增益，底鼓 +2.45 dB、通鼓 +2.4 dB、军鼓 +1.15 dB。重建依赖前版 Sonatina 本地库及临时目录中的 lrSonatina.wav 和 lrSSOsolo.wav，必要时先运行 dawn_music_red_sonatina.py。

## Little Red 免费音源对比

[高潮](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Sonatina/Crest.mp3>) · [等响对比](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Sonatina/Compare.mp3>) · [新五轨](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Sonatina/Strings and Winds.mp3>)

每 10 秒切换，上一版 VSCO2 在前，Sonatina 在后，两组取高潮前半与后半。保留原谱，换第一、第二小提琴、大提琴、长笛及单簧管，调节连奏起音、句内强弱与尾音。长笛实际音高比文件名高一个八度，已校正。先运行 py tools/dawn_music_sso_samples.py 缓存采样，再运行 py tools/dawn_music_red_sonatina.py 依赖本机弦乐版工程与插件重建。

采样来自 Mattias Westlund 与贡献者的 [Sonatina Symphonic Orchestra](https://github.com/peastman/sso)，经重采样、力度处理及混音。[CC Sampling Plus 1.0](https://creativecommons.org/licenses/sampling+/1.0/) 要求署名，限制广告宣传用途。正式使用前保留 Credits.txt 并核对用途，尤其是游戏宣传片，不随游戏分发采样库。

后续备选为先做分句表情和换弓，再按需要评估 Vienna 专业音源。保留试用机会，预算和正式发行授权另行评估。

## Little Red 弦乐版

[整曲](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Little Red Strings.mp3>) · [分段对比](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Strings Compare.mp3>) · [独奏辨听](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Strings/Lead Solo.mp3>)

在上一版重混工程基础上，将内声部误用的中提琴跳弓复原为小提琴组长弓，原节奏声部保留跳弓。用本机 VSCO2 原录音另建 LR2 采样库，保留弓头、气声和部分自然音量起伏。钢琴与 MIDI 保持不变。用 py tools/dawn_music_red_strings.py 可重建本版工程、音源和试听，覆盖同名弦乐版。分段对比每组 24 秒，依次为上一版重混、上一版静音长笛和单簧管、弦乐新版，各 8 秒，三组取自中段、高潮开头与高潮后半。独奏每 6 秒依次为旧版单簧管、小提琴、圆号与长笛。

## Little Red 主题曲重混

[完整试听](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Little Red Remastered.mp3>) · [原版与重混对照](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Little Red AB.mp3>) · [REAPER 工程](<../../exports/dawn/music/REAPER_Mix/Little Red Remastered/Little Red Remastered.rpp>)

以 full_v6/Little Red.wav 为听感参照。对照每 24 秒一组，每组前 12 秒原版、后 12 秒新版，依次是钢琴、弦乐与木管、进入高潮、合奏。仅对照片段逐对匹配响度。保留旧混音工程的 18 条 MIDI 与速度变化，调整左右手、弦乐和鼓组平衡，共用一条混响返回，89.4 秒处按原曲反向演奏镲采样。使用本机 RedhoodInstruments 采样、Stage、D9Chamber 与 D9Ensemble，运行 py tools/dawn_music_red_remaster.py 可重新生成专用 LittleRedCymbal、工程与试听，会覆盖同名重混版本。

## 灰狼 D9 融合混音

[融合工程](<../../exports/dawn/music/REAPER_Mix/D9 灰狼战斗曲 · 融合混音.rpp>) 沿用鼓组重音版 14 条 MIDI，新增共享空间返回轨。两条快速钢琴的混响较少。用本机已有的乐器和 `py tools/dawn_music_d9_ensemble.py` 可重建并验证工程，再用 `py tools/dawn_music_d9_listen.py` 输出试听。生成会覆盖同名版本。

[两版混音](../../exports/dawn/music/REAPER_Mix/D9-Mix-AB.mp3) 每组先鼓组重音版、后融合版。[三版对比](../../exports/dawn/music/REAPER_Mix/D9-Ensemble-ABC.mp3) 每组依次为 Python 原版、鼓组重音版、融合版。每段 8 秒，各组依次为开头分解和弦、中段高速钢琴、最后合奏。完整盲听包另行打乱顺序，A 为融合，B 为原版，C 为鼓组重音版。

## REAPER 混音版

[灰狼 D9](<../../exports/dawn/music/REAPER_Mix/D9 灰狼战斗曲 · 混音版.rpp>) 和 [Little Red](<../../exports/dawn/music/REAPER_Mix/Little Red · 混音版.rpp>) 各自保留纯 MIDI，鼓按部件分轨。轨道 FX 中 Stage 调整增益、低切、亮度和空间，灰狼主钢琴按段落自动改变混响。总线 Soft Ceiling 控制峰值。原工程与游戏资源保留。

[灰狼等响度试听](../../exports/dawn/music/REAPER_Mix/D9-ABC.mp3) 每 11 秒依次为初版 MIDI、原版成品、新混音，编码前各段均为 -18 LUFS。[开关鼓组](../../exports/dawn/music/REAPER_Mix/D9-Drums.mp3) 前 8 秒无鼓，后 8 秒有鼓，总线设置相同。

本机已安装项目 JSFX 后，运行 `py tools/dawn_music_reaper_mix.py --render --preview` 可重建工程和试听，重建会覆盖混音版，手调请另存。

## REAPER 纯 MIDI 工程

| 曲目 | 工程 | 音源 |
|---|---|---|
| 灰狼 D9 | [灰狼战斗曲](<../../exports/dawn/music/REAPER_MIDI/灰狼/D9 灰狼战斗曲.rpp>) | 8 轨，Salamander V3、VSCO、Red Zeppelin、Emilyguitar、Growlybass |
| 小红帽 | [Little Red](<../../exports/dawn/music/REAPER_MIDI/小红帽/Little Red.rpp>) | 15 轨，Salamander V3、VSCO、Red Zeppelin |
| 牧场 | [牧场清晨](../../exports/dawn/music/REAPER_MIDI/牧场系列/牧场清晨.rpp) · [牧场至灰狼初遇](../../exports/dawn/music/REAPER_MIDI/牧场系列/牧场至灰狼初遇.rpp) | 6 轨和 7 轨，Salamander V3、VSCO，初遇加入实录大管 |

时间线仅有 MIDI 片段，轨道上的 JSFX 采样器即时发声。样本库位于本机 `%LOCALAPPDATA%/RedhoodMusic/InstrumentLibraries`。迁移时一并复制 REAPER 资源目录下的 `Data/RedhoodInstruments` 和 `Effects/RedhoodInstruments`。构建脚本为 `tools/dawn_music_reaper_instruments.py`。

采样出处为 [Salamander Grand Piano V3](https://github.com/sfzinstruments/SalamanderGrandPiano)、[VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE)、[Emilyguitar](https://github.com/sfzinstruments/karoryfer.emilyguitar)、[Growlybass](https://github.com/sfzinstruments/karoryfer.growlybass) 和 [AVL Red Zeppelin](https://github.com/x42/avldrums.lv2)。吉他过载和音箱滤波由工程准备脚本处理。部分镲片沿用 VSCO。

## REAPER 音频参考工程存档

仅整理以下三组。参考曲、弃稿、早期对照版均不纳入。

| 曲目 | REAPER 工程 | 可编辑轨道 |
|---|---|---|
| 灰狼 D9 战斗曲第二版 | [D9 灰狼战斗曲](<../../exports/dawn/music/REAPER/灰狼/D9 灰狼战斗曲.rpp>) | 7 条试听音频、8 条 MIDI。混响、失真和采样演奏细节留在音频 |
| 《Little Red》第六版 | [Little Red](<../../exports/dawn/music/REAPER/小红帽/Little Red.rpp>) | 1 条试听音频、15 条 MIDI，原谱变速保存在工程和同名 MIDI |
| 牧场系列 | [牧场清晨](../../exports/dawn/music/REAPER/牧场系列/牧场清晨.rpp) · [牧场至灰狼初遇](../../exports/dawn/music/REAPER/牧场系列/牧场至灰狼初遇.rpp) | 清晨 6 条实机音频与 6 条 MIDI，初遇及离场 2 条音频与 7 条 MIDI。牧场回归的织体保存在音频 |

工程使用相对媒体路径。试听音频默认开启，MIDI 片段默认静音，挂载虚拟乐器后可取消片段静音。导出脚本为 `py tools/dawn_music_reaper_collection.py`。

## 第一幕 · 清晨出门到牧场

**实机循环版** · [第一幕试玩](../../第一幕·通往外婆家的路.bat) · [游戏混音录音](../../exports/dawn/music/live/Morning_in_game.mp3)

第二稿改成 20 小节，每圈约 33.3 秒。末小节留下半句，交给开头的钢琴接住。六轨同时起拍，按走过的最远位置改变音量。门口先听钢琴的三拍底音和旋律，走向牧场时大提琴拨弦、竖琴、长笛、高弦依次渐入。停下仍会循环，折返保留已加入的乐器。进林时按拍淡入灰狼初遇，离场尾声结束时脚步恢复原音量。

用 `py tools/dawn_music_loop.py` 从第二稿重建 [六条循环音轨](../../godot_project/opening/morning/)，尾音叠回开头。淡入和淡出位置见 [morning_music.gd](../../godot_project/opening/morning_music.gd)。

### 第二稿存档

[第二稿 37 秒](../../exports/dawn/music/morning_v2/Morning.mp3) · [无损](../../exports/dawn/music/morning_v2/Morning.wav) · [六轨及源码](../../exports/dawn/music/morning_v2/Morning_stems.zip)。用 `py tools/dawn_music_morning.py --v2` 重建。考虑移动速度，出门到牧场共用一段音乐，不按地标换曲。3.65 秒主题起句，约 17 秒长笛接唱，30 秒前完成问答。竖琴先轻声重叠钢琴和弦，移除中提琴短弓。收尾供试听。

### 第一稿存档

[《清晨的篮子》暂名，64 秒试听](../../exports/dawn/music/morning/Morning.mp3) · [无损](../../exports/dawn/music/morning/Morning.wav) · [七轨 MIDI](../../exports/dawn/music/morning/Morning.mid) · [分轨与源码](../../exports/dawn/music/morning/Morning_stems.zip)

每分钟 108 拍，36 小节。钢琴先独奏，约 7 秒大提琴拨弦、14 秒竖琴、20 秒长笛、26 秒中提琴短弓、34 秒高弦依次加入。约 24 秒钢琴在长笛下方引用《Little Red》起句，低一个八度。先运行 `py tools/dawn_music_samples.py`，再运行 `py tools/dawn_music_morning.py`。音源同[管弦乐记录](orchestra.md)。

第一稿把牧场停留拉长供试听。实机采用第二稿。

## 第一幕 · 初遇灰狼《一位有礼貌的陌生人》暂名

[新版过渡录音](../../exports/dawn/music/wolf_meeting/Smooth_transitions.mp3) · [旧版实机录音](../../exports/dawn/music/wolf_meeting/First_meeting_in_game.mp3) · [原小样](../../exports/dawn/music/wolf_meeting/First_meeting.mp3) · [无损](../../exports/dawn/music/wolf_meeting/First_meeting.wav)。原小样 74.6 秒，每分钟 108 拍。第一幕长按 T 一秒选「风车牧场」后向右走，可试听完整过渡。

实机在最远位置达到 6720 后等清晨钢琴下一小节的第一拍。牧场旋律和长笛用三拍退场，拨弦和竖琴分别用四拍、五拍，钢琴底音和高弦用六拍。wolf_visit.wav 用四拍渐入。大管引子六拍只播一遍，之后循环 16 小节（约 35.56 秒）。嗅篮、同行、停留时均延续。

fork.departed 为真后，下一小节启动一次性 wolf_farewell.wav。大管用一整小节退场，竖琴接过尾音，约 2.22 秒后牧场长笛回归。离场段共约 21 秒。传送按落点重置，灰狼离开后不会因折返重触发。

开头使用实机清晨六轨。约 14 秒拨弦悄悄改走四拍，17 秒大管试探，20 秒大管轻奏 D9。小红帽用长笛接话。约 43 秒大提琴在长笛下奏出 D9 的下行句，提醒玩家灰狼的危险。56 秒牧场长笛先回到三拍，拨弦继续走三小节四拍，约 63 秒完全回归。两次交接各用 12 拍。

先运行 `py tools/dawn_music_bassoon.py` 单独缓存 VSCO 2 CE 大管音源，再运行 `py tools/dawn_music_wolf_meeting.py`。使用现有清晨分轨与管弦乐缓存。运行 `py tools/dawn_music_meeting_cues.py` 重建两条游戏音轨，保留 PCM 导入设置。原小样时间点仅供参考。

## 第一幕 · 黄昏配乐构想（待讨论）

沿用清晨三拍底音。狼离开后的竖琴尾句可以成为黄昏第一句，长笛交给中提琴，放宽旋律间的空隙。跟随日照和玩家最远位置渐变，花坡到桥面共用一段音乐。镜头拉远时让弦乐展开《Little Red》，过桥后逐层减去乐器，保留鸟飞和门前呼唤的空间。暂未制作。

## 灰狼 Boss 战 · D9 乐队实验二

灰狼主旋律确定为 D9。战斗曲暂定第二版。初遇变奏沿用起句和低音答句。

[第二版](../../exports/dawn/music/wolf_band/Wolf_D9_v2.mp3) · [无损](../../exports/dawn/music/wolf_band/Wolf_D9_v2.wav) · [三段对照](../../exports/dawn/music/wolf_band/Wolf_D9_v1_vs_v2.mp3)。对照从 0、33、52 秒起依次比较开头、中段和高潮，每组先旧后新，保留实际音量变化。

独奏混响加大，合奏时收短听感。约 7 秒电贝斯进入，每小节一个低音长音。50 秒、65 秒和 97 秒起穿插快速钢琴，弦乐接唱。底鼓加重，高潮增加鼓点和电吉他重击。运行 `py tools/dawn_music_wolf_band_v2.py` 重建，依赖 D9.wav、第一版 Wolf_D9_live.wav 和项目采样。第二版分轨缓存为 RedhoodMusic/wolf_band_2。暂未循环或接入游戏。

## 灰狼 Boss 战 · D9 乐队实验一

选定 D9 为灰狼战斗旋律。[约两分钟试听](../../exports/dawn/music/wolf_band/Wolf_D9_live.mp3) · [无损](../../exports/dawn/music/wolf_band/Wolf_D9_live.wav) · [贝斯对照](../../exports/dawn/music/wolf_band/Bass_AB.mp3)。对照截取末轮同六小节，先无贝斯，约 11.3 秒后加入贝斯，输出增益相同。

全曲 66 小节，四四拍，每分钟 134 拍。7 秒钢琴加密，11 秒鼓铺垫，14 秒底鼓和电贝斯进入。22 秒低弦渐入，36 秒提琴接唱，40 秒起电吉他从短音转向长和弦。约 65 秒鼓和吉他退出，弦乐与钢琴回到开头。约 83 秒重返合奏，104 秒最后一次主题回归。带收尾，未做循环或实机接入。

运行 `py tools/dawn_music_wolf_band.py` 重建。依赖原 D9.wav 和项目的 VSCO 2 CE 音源。钢琴沿用 D9，弦乐、军鼓、通鼓与镲用采样，电吉他、电贝斯、底鼓和踩镲用合成音色。分轨缓存位于本机 RedhoodMusic/wolf_band_1。仅调混音或重做贝斯可追加 `mix`。

## 灰狼个人战斗曲 · D9

[D4 与 D9 对听](../../exports/dawn/music/wolf_battle/D4_vs_D9.mp3) · [D9 全段](../../exports/dawn/music/wolf_battle/D9.mp3) · [主旋律](../../exports/dawn/music/wolf_battle/D9_solo.mp3)。运行 `py tools/dawn_music_wolf_ninth.py` 重建。沿用 D4 起句、钢琴伴奏、速度与旋律最高音，低音答句在主题回归时重现。对听文件分别从 0、8、16、27 秒左右播放 D4 开头、D9 开头、D4 中段、D9 中段。

## 灰狼个人战斗曲 · D8 与 D7

[D8 完整版](../../exports/dawn/music/wolf_battle/D8.mp3) · [单旋律](../../exports/dawn/music/wolf_battle/D8_solo.mp3) · [D7 对照](../../exports/dawn/music/wolf_battle/D7.mp3)。运行 `py tools/dawn_music_wolf_weight.py` 重建。沿用每分钟 134 拍，D7 保留 D6 长句，去掉高八度叠奏。D8 加回 D4 的回升短句和结尾。两版低音按 3、3、2 分组，间隙逐步填入快音。约 21 秒停顿，约 22 秒主题回归。仅供试听。

## 灰狼个人战斗曲 · D 版主旋律对比

[45 秒短对比](../../exports/dawn/music/wolf_battle/D456_short.mp3) · [完整连听](../../exports/dawn/music/wolf_battle/D456.mp3) · [去伴奏连听](../../exports/dawn/music/wolf_battle/D456_solo.mp3)。用 `py tools/dawn_music_wolf_lines.py` 重建。三版共用 D3 的钢琴、每分钟 134 拍和伴奏。D4 抬高答句，D5 提前重音并留空，D6 将主句向上拉长。短对比每段 15 秒。未定稿。

## 灰狼个人战斗曲 · 格里格旋律改编（已弃用）

[三版连听](../../exports/dawn/music/wolf_grieg/Grieg_compare.mp3)。取材于格里格《培尔·金特》第一组曲第四乐章[彼得斯版 9563 第 16 页](https://s9.imslp.org/files/imglnks/usimg/c/ca/IMSLP66080-PMLP02533-Grieg_Peer_Gynt_Suite_I_Op_46_Peters_9563.pdf#page=16)。拆分、移调、倒序并重排短句，固定每分钟 134 拍。G1 重复变尾，G2 错开重音，G3 先压低再抬高。只听单声部钢琴，未叠加 D3。用 `py tools/dawn_music_grieg.py` 重建。

## 灰狼个人战斗曲 · 高速钢琴与 Funk

运行 `py tools/dawn_music_wolf_drive.py` 重建本轮 MP3 和 WAV。[D2 与 E2 连听](../../exports/dawn/music/wolf_battle/D2_E2.mp3)。

- [D2](../../exports/dawn/music/wolf_battle/D2.mp3) 与 [D3](../../exports/dawn/music/wolf_battle/D3.mp3) 都用纯钢琴，每分钟 134 拍。开头两小节重复两轮，约 7.4 秒起下方加入连续十六分音符。约 21.7 秒主句加高八度。D3 加重低音，后半改用低音与和弦音交替快速弹奏。
- [E2 Funk](../../exports/dawn/music/wolf_battle/E2_Funk.mp3) 将 E 的每分钟 150 拍放宽至 116 拍，保留两次短重音。合成拨弦贝斯、带哇音的键盘和架子鼓互相穿插。用于比较角色气质，尚未选定风格。

## 灰狼个人战斗曲 · 节拍与重音试写

[钢琴三版连听](../../exports/dawn/music/wolf_battle/DEF.mp3) · 每版 16 小节，运行 `py tools/dawn_music_wolf_battle.py` 重建。保留前一轮素材，暂未加入小红帽旋律或接入实机。

- [D 逼近](../../exports/dawn/music/wolf_battle/D.mp3) · 0:00，四四拍。八个小拍分成 3、3、2，旋律回到同一个起句，低音逐渐加密。
- [E 破门](../../exports/dawn/music/wolf_battle/E.mp3) · 0:31，四四拍。两下短重音接一次上跳。约 13 秒前留出一拍半，回来时用两个八度一起弹。[单声部](../../exports/dawn/music/wolf_battle/E_melody.mp3)和[架子鼓对照](../../exports/dawn/music/wolf_battle/E_kit.mp3)均从头开始，速度相同，后半段军鼓加密。
- [F 追猎](../../exports/dawn/music/wolf_battle/F.mp3) · 0:58，六八拍。两组各三下的奔跑节奏，转折时变成三组各两下。

## 灰狼主题 · 第一轮旋律试写

[三版连听](../../exports/dawn/music/wolf_motifs/ABC.mp3) · 每段 16 小节，钢琴与大提琴，运行 `py tools/dawn_music_wolf.py` 重建。未定稿，未接入游戏。

- [A 绅士](../../exports/dawn/music/wolf_motifs/A.mp3) · 0:00 起。下行短句接长音，第二遍交给大提琴，句尾抬高。
- [B 猎手](../../exports/dawn/music/wolf_motifs/B.mp3) · 0:30 起。重复音、错开的重拍与短暂停顿，后半加速。
- [C 月下之狼](../../exports/dawn/music/wolf_motifs/C.mp3) · 0:52 起。与《Little Red》共享开头两音，低音逐步下行，重复同一句时换和弦。

灰狼与小红帽的主题同等重要。选句后先用两条单音旋律试奏决战的交织段，确认同时演奏仍能各自辨认，再考虑初遇和战斗的配器。

## 标题主题曲《Little Red》

[Little Red · MP3](../../exports/dawn/music/full_v6/Little%20Red.mp3) · [WAV](../../exports/dawn/music/full_v6/Little%20Red.wav)。原工作名《半个钟头》，历史版本、工程与重建路径沿用旧名。

**2026-12-19 当前选定版本为第六稿加强鼓点完整版。** 保留第二轮钢琴延音与小提琴三连音。用户决定暂时停在这里，后续再谈改动。

[高潮 38 秒](../../exports/dawn/music/full_v6/Crest.mp3) · [弱鼓对照](../../exports/dawn/music/full_v6/Light.mp3) · [单听鼓点](../../exports/dawn/music/full_v6/Drums.mp3) · [第二轮原句与变奏](../../exports/dawn/music/full_v6/Variation_AB.mp3) · [全曲](../../exports/dawn/music/full_v6/Half_an_Hour.mp3) · [制作包](../../exports/dawn/music/full_v6/Half_an_Hour_session.zip)

两次重音一低一高，鼓点由疏到密，反向镲接到高潮。第二轮只在一小节延长钢琴音，让小提琴接三连音。对听片段先原句后变奏。见[重建和分轨](orchestra.md)。

## 《半个钟头》第五稿 · 三次重音

[38 秒试听](../../exports/dawn/music/full_v5/Crest.mp3) · [上一稿对照](../../exports/dawn/music/full_v5/Previous.mp3) · [钢琴分轨](../../exports/dawn/music/full_v5/Piano.mp3) · [全曲](../../exports/dawn/music/full_v5/Half_an_Hour.mp3) · [制作包](../../exports/dawn/music/full_v5/Half_an_Hour_session.zip)。听第 4–6 秒的三次和弦及第 11 秒小提琴下行。第二轮保留第四稿写法。

## 《半个钟头》第四稿 · 钢琴主奏

用户选定第三稿钢琴主题变奏。[第四稿完整版](../../exports/dawn/music/full_v4/Half_an_Hour.mp3)保留旋律，将入口改为两记宽和弦，补低八度与内声部，清理钢琴高音的低频闷响。等响度近似对照可听[上一稿](../../exports/dawn/music/full_v4/Previous.mp3)、[第四稿](../../exports/dawn/music/full_v4/Crest.mp3)和[单独钢琴](../../exports/dawn/music/full_v4/Piano.mp3)。[分轨与源码](../../exports/dawn/music/full_v4/Half_an_Hour_session.zip)

## 《半个钟头》第三稿 · 高潮对听

三段各 40 秒，音量按平均能量匹配。约 8 秒进入高潮，22 秒第二轮，37 秒回到原主题。先比较[钢琴主奏](../../exports/dawn/music/full_v3p/Crest.mp3)和[合成手风琴主奏](../../exports/dawn/music/full_v3a/Crest.mp3)的同一变奏，再比较[另写的高音起句](../../exports/dawn/music/full_v3b/Crest.mp3)。完整版本与重建见[编曲记录](orchestra.md)。均为候选，未替换第二稿。

## 《半个钟头》完整管弦乐第二稿

另有[末段无词哼唱试验](../../exports/dawn/music/full_v2/Wordless_preview.mp3)，用 `py tools/dawn_music_voice.py` 合成。仅在 1:47 主题归来和尾声加入。独立于器乐版和分轨包，尚未选用。合成音仍有木管感。

[试听](../../exports/dawn/music/full_v2/Half_an_Hour.mp3) · [无损](../../exports/dawn/music/full_v2/Half_an_Hour.wav) · [乐谱](../../exports/dawn/music/full_v2/Half_an_Hour.mid) · [分轨和源文件](../../exports/dawn/music/full_v2/Half_an_Hour_session.zip)

[0:41 木管下方的三拍子与跳音](../../exports/dawn/music/full_v2/woods_compare.mp3)和[1:30 圆号与小提琴接唱](../../exports/dawn/music/full_v2/crest_compare.mp3)均先放第一稿，再放第二稿。借鉴《一步之遥》的长线条与短重音对比、《Call your name》的情绪铺陈。旋律材料来自第八版。见[时间表与重建](orchestra.md)。

## 《半个钟头》完整管弦乐第一稿

[试听](../../exports/dawn/music/full/Half_an_Hour.mp3) · [无损](../../exports/dawn/music/full/Half_an_Hour.wav) · [乐谱](../../exports/dawn/music/full/Half_an_Hour.mid) · [分轨和源文件](../../exports/dawn/music/full/Half_an_Hour_session.zip) · [时间表与重建](orchestra.md)

第八版旋律的首次完整编排。听过用户提供的 Miniature Waltz、Whispering Birch、Woodland Destiny，采用木管接唱、低弦推动和高潮后收回钢琴的处理。新写中段与尾声，未截取三首参考录音。当前为完整收尾版本，进度变奏和游戏内循环待定。

## 同一条路，同一句歌

当前试写方向（2026-12-18）是温暖、有一点牵挂的童话。空林和红帽可以引人好奇，不必暗示结局已经注定。下文的凄美与孤独是早期设想，保留画面，放轻失落感。

标题画面里，林间小径上空无一人，草地上落着一顶红帽子。第一次听，像有人在等她回来。最后，玩家和小红帽一起救下这个故事。通关后再回到标题，画面和音乐可以一起改变。希望玩家还没听完第一句，就知道自己又回到了哪里。

钢琴版保留沉稳的强弱弱，前四小节只听伴奏，第五小节进主旋律。八音盒版单听旋律，检验能否跟哼和自然循环。

## 让旋律跟着玩家经历故事

把一小句旋律与一个人、一件事或一处地方联系起来，以后再让它出现，称为主导动机。先让玩家记住它，再让玩家发现它还可以有另一层意思。

《Undertale》提供了两个值得分开听的例子。以下时间参照社区整理的[旋律对照表](https://undertale.wiki/w/Leitmotifs)，归类存在听辨上的解释空间。

- [《Memory》](https://undertale.wiki/w/Memory)里，玩家给雨中的雕像撑伞，听见八音盒。到了回忆出现的时刻，[《His Theme》](https://undertale.wiki/w/His_Theme)展开了这段旋律。同名曲《Undertale》里也能听见它，开头听吉他，约 5 分 20 秒留意背景里的轻声钢琴。一段熟悉的旋律也可以藏在另一段旋律底下。
- 先听《Undertale》约 0:37，再听[《Hopes and Dreams》](https://undertale.wiki/w/Hopes_and_Dreams)开头。两处都能认出《Once Upon a Time》。战斗让人想起故事起点，这份熟悉感来自多首曲子之间共享的乐句。

## 在《小红帽》里试什么

下面是待试听的设想。先挑一句，为它保留相同的起伏和长短。每次重现都要能回答，玩家此时会想起哪一刻？

| 时刻 | 玩家听见什么 | 想唤回的记忆 |
| --- | --- | --- |
| 初次标题 | 钢琴唱两次相同的开头，第一遍等一等，第二遍才收住 | 空林里那顶红帽子 |
| 走上车桥，又看见外婆家的红屋顶 | 只弹开头，放进伴奏，余下的地方留给河水 | 标题里缺席的人，此刻正在赶路 |
| 最后的赛跑 | 让伴奏跑快，保留旋律原来的长短比例。在最初看见红屋顶的位置，让藏过的那句回到最响亮的一层 | 走过同一条路，这次玩家知道怎么抢先一步 |
| 通关后标题 | 试着保留前四小节和起句。把原先第一句结束后的空白，交给另一个声部轻声回应 | 当初以为无人应答的呼唤，终于有人听见 |

不必每逢小红帽出场就弹主题。让初遇灰狼等段落保留自己的声音，把重现留给玩家能认出前后呼应的地方。

## 标题旋律试听

[第八版模型参考包](../../exports/dawn/music/half_hour_08_kit.zip)含[46 秒钢琴参考](../../exports/dawn/music/half_hour_08_reference.wav)、MP3、双轨 MIDI、单旋律 WAV 与[四组提示词](model_prompts_08.md)。用 `py tools/dawn_music_reference.py` 生成参考录音和 MIDI。沿用早期四小节前奏，第八版主题两遍，新增一个收尾和弦，仅用于模型参考。

**当前基准为第八版钢琴和弦版**（[三遍试听](../../exports/dawn/music/half_hour_08_chords_3x.mp3) · [单轮循环](../../exports/dawn/music/half_hour_08_chords_loop.wav)）。用户觉得第九版节奏有点乱，暂留作对照。后续从第八版继续，尚未定稿。

[第八、九版钢琴和弦对听](../../exports/dawn/music/half_hour_08_09_compare.mp3)，16.36 秒换到第九版。同一组 26 个音，同样的三拍子和弦和速度。第九版开头晚半拍，两个乐句的高音提前，句尾多等半拍再落下。可分别连听[第八版](../../exports/dawn/music/half_hour_08_chords_3x.mp3)与[第九版](../../exports/dawn/music/half_hour_09_chords_3x.mp3)。用 `py tools/dawn_music_piano_solo.py --chords` 重建试听和单轮 WAV。

| 版本 | 试什么 |
| --- | --- |
| [第三版之二](../../exports/dawn/music/half_hour_03b.mp3) | 已选的情绪起点。保留凄美和稳稳的低音。 |
| [第四版](../../exports/dawn/music/half_hour_04.mp3) | 第五小节进入，一下跳高，随即下落。用户觉得还不够抓耳。 |
| [第五版](../../exports/dawn/music/half_hour_05.mp3) | 伴奏、速度和音色沿用第四版。先往上唱，轻轻重复同一个音，再去最高处。问句停住，答句往上收。待选。 |
| [第六版八音盒连听三遍](../../exports/dawn/music/half_hour_06_3x.mp3) | 用户觉得下行的几音不舒服，两句后半节奏过于相似。 |
| [第七版八音盒连听三遍](../../exports/dawn/music/half_hour_07_3x.mp3) | 保留第五版前四音，第一句拉长高音，轻落后回升，第二句向上展开，轻声接回开头。用 `py tools/dawn_music_box.py --loop 7` 重建[单轮 WAV](../../exports/dawn/music/half_hour_07_loop.wav)和试听。用户希望再灵动些。 |
| [第八版钢琴独奏](../../exports/dawn/music/half_hour_08_piano_3x.mp3) | 对照[第七版同音色](../../exports/dawn/music/half_hour_07_piano_3x.mp3)，每轮从 17 音增至 26 音，听 3–6 秒的短音和 11–14 秒的上行回落。用 `py tools/dawn_music_piano_solo.py` 重建两版及[第八版单轮](../../exports/dawn/music/half_hour_08_piano_loop.wav)。 |

用 `py tools/dawn_music_box.py --loop` 重建[第六版单轮 WAV](../../exports/dawn/music/half_hour_06_loop.wav)及试听。单轮八小节，末音余响绕回开头，仅三遍试听末尾淡出。

单听主旋律可对比[第四版八音盒](../../exports/dawn/music/half_hour_04_box.mp3)和[第五版八音盒](../../exports/dawn/music/half_hour_05_box.mp3)。各 20 秒，去掉前奏和伴奏，约 8.5 秒进入答句。用 `py tools/dawn_music_box.py` 从同一份曲谱重建，保留音高和起音节奏，合成金属簧片自然衰减。

第五版可以跟着哼「嗯，啦——啦，啊——呀」。第二个「啦」短而轻。约 8.5 秒第一次出现，约 16.7 秒再来。听到第二遍前试着接唱，再隔几分钟试试能否记住。若只记得伴奏，继续改开头。若开头能哼、后面却拗口，保留开头，只改句尾。

用 `py tools/dawn_music_phrases.py --title` 重建第四版，`--echo` 重建第五版。钢琴采样为 Alexander Holm 的 [Salamander Grand Piano](https://archive.org/details/SalamanderGrandPianoV3)，经 Tone.js 分发，按 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 使用，做了移调、滤波和混音。
