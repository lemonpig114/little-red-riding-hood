# 主界面音乐与真实拟音素材清单

本页记录 `godot_project/title/audio/` 全部音频的原始来源、授权协议与处理方式。所有拟音均采用 Creative Commons 0 (CC0 1.0) 真实录音，经耳机与扬声器听感检核，未使用电子哔声、程序白噪声扫频、廉价合成风声或人嘴吹气录音。

重建脚本：`py tools/title_build_audio.py`

| 游戏资源 | 用途与触发点 | 原始素材与作者 | 授权 | 处理说明 |
|---|---|---|---|---|
| `title/audio/little_red_theme.ogg` | 标题主题曲（完整循环，保留尾韵后平顺回开头；开场点火后轻柔起奏，确认进游戏时以原音量延续至黑屏加载结束，场景就绪后约 1.5 秒渐隐） | 项目选定第六稿 `exports/dawn/music/full_v6/Little Red.wav`（详见 `docs/music/README.md`） | 项目内部音源与授权同 `docs/music/README.md` | 完整 150.41 秒无裁剪转码 Vorbis `-q:a 9`，保留原曲前段安静微悲、后段命运感与完整收尾余韵 |
| `title/audio/title_room_air.wav` | 待机室内轻微空气底噪（极克制循环，烛火待机保持几乎无声，无壁炉噼啪） | [Soft Room Tone](https://freesound.org/people/callmethefoo/sounds/744447/) by `callmethefoo`（本地缓存 `sfx_library_raw/bed_recordings/room tone-3.mp3`） | CC0 1.0 | 节选 8–22 秒干净段，42 Hz 高通 + 4.8 kHz 低通，2 秒等功率正余弦交叉淡化制作为 12 秒无缝循环 |
| `title/audio/title_lighter_ignite.wav` | 启动黑屏后的打火机擦火与引燃声（对齐 0.36 秒火星迸出与 0.46 秒烛火自燃） | [Lighter Ignite/Release](https://freesound.org/people/RealSquink/sounds/787500/) by `RealSquink`（本地缓存 `sfx_library_raw/title_recordings/lighter_ignite_787500.mp3`） | CC0 1.0 | 精准截取 0.195–0.645 秒单次擦火与引燃段（切除尾端 0.80 秒松手按键声），120 Hz–10.5 kHz 清理底噪，总长 0.45 秒 |
| `title/audio/title_candle_snuff.wav` | 烛火熄灭时的短气声（约 1.38 秒触发） | Freesound 653911，尾韵混入 528944，见 `sfx_library_raw/title_recordings/manifest.json` | CC0 1.0 | 复用原版 0.28 秒混音，无独立树冠阵风 |
| `title/audio/title_ui_move.wav` | 菜单焦点移动（轻触纸面感，带节流防叠音） | [paper5.wav](https://freesound.org/people/florian_reinke/sounds/63514/) by `florian_reinke`（本地缓存 `sfx_library_raw/title_recordings/paper_63514.mp3`） | CC0 1.0 | 截取起音轻触段 0.115 秒，220 Hz–3.4 kHz 柔化包络，游戏内低音量播放 |
| `title/audio/title_ui_confirm.wav` | 菜单确认（轻触木桌钝响） | [Tiny_Soft_Lay_Down_Wood_Table_12.wav](https://freesound.org/people/Joao_Janz/sounds/551921/) by `Joao_Janz`（本地缓存 `sfx_library_raw/title_recordings/wood_soft_551921.mp3`） | CC0 1.0 | 截取轻放触桌 0.19 秒，85 Hz–2.6 kHz 暖化修尾 |
| `title/audio/title_ui_cancel.wav` | 菜单返回/取消（更轻更暗的纸页轻落） | [paper5.wav](https://freesound.org/people/florian_reinke/sounds/63514/) by `florian_reinke` | CC0 1.0 | 基于轻纸触音略降速（0.92×）并 2.4 kHz 低通柔化，总长 0.125 秒 |

## 废弃候选记录

- `Alfaia Hit` 黑场大鼓（Freesound 509528）：已按转场修订彻底移除，保留原录音库。
- `Candle flame flickers, blown out` (Freesound 826338)：含明显人嘴吹气感，已排除。
- `04_Extinguishing of candle.wav` (Freesound 499020)：含沾水滋啦声，不符合穿堂风自然熄灭，已排除。
- `Match Striking and Extinguishing (1).wav` (Freesound 385174)：熄灭前带人嘴吹气音，已排除。
- `Air Puff` (Freesound 817695)：爆破感过强，已排除。
