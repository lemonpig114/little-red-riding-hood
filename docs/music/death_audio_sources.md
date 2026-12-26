# 白花幽林死亡演出与长混响拟音素材清单

本页记录白花幽林「三拍电影死亡演出」（定格起裂 → 慢动作名刀碎裂与水彩血迹 → 沉重跪倒与长混响余韵 → 怀表倒转）的 8 条真实 CC0 音频素材（`godot_project/valley/sfx/death_*.wav`）、分层设计、长大厅混响处理与可视化校验文件。

- **重建脚本**：`py -X utf8 tools/build_death_sfx.py`（内置立体声双频扩散大厅脉冲响应 FFT 卷积混响，RT60 `2.75 s`）
- **自听对照文件**：
  - 干声逐条试听：`exports/valley/death_audio/Audition_1_Isolated_Cues.wav`
  - 旧邮桥战斗 → 瞬抽真空定格 → 名刀崩碎与长混响余韵 → 跪倒与披风 → 唤醒表声 → 怀表倒转 → 晨光复起完整模拟：`exports/valley/death_audio/Audition_2_InContext_Bridge_Death.wav`
- **Forward+ 关键帧渲染目检**：`exports/valley/death_audio/shot_{01_freeze,02_shatter_burst,02b_blood_shards,03_slowmo_kneel,04_linger_210s}.png`
- **无画面与渲染自动化验证**：`godot_project/valley/death_audio_check.gd`（叠加 `valley/daylight_check.gd`、`opening/bedside_check.gd`、`valley/rabbit_check.gd`、`opening/pause_music_check.gd`）

## 游戏内交付素材与三拍触发时序（全部 44.1 kHz / 16-bit / Stereo PCM，走 `SFX` 总线）

| 游戏资源 | 触发点与游戏内增益 | 时长与响度 | 分层与混响设计 |
|---|---|---|---|
| `valley/sfx/death_crack.wav` | `t = 0.00 s`（第一拍 `0.14 s` 硬定格），`-2.8 dB`；同步触发 `valley_music.begin_death_fade()` 瞬抽压低 BGM，快弦/战斗表声 `0.10 s` 收束、经毡音钢琴微弱余韵 `0.72 s` 归静 | `0.48 s`；RMS `-20.7 dBFS`，峰值 `-2.8 dBFS` | 胸腔一空低沉撞击（`789096` + 极克制暗色 `qubodupImpactMeat02`）+ 冰冷清冽表镜/名刀初裂「咔——」（升调 `115916` 瞬态 + `466791` 高晶 ping + `sword_clash.4` 锐边），配 `1.45 s` 轻混响 |
| `valley/sfx/death_shatter_burst.wav` | `t = 0.14 s`（定格解开，进入 `0.20× → 0.58×` 慢动作崩碎与血迹喷涌），`-2.4 dB` | `3.02 s`；RMS `-19.9 dBFS`，峰值 `-2.5 dBFS` | 居中低沉入夜下潜（`509528`，不进混响保低频干净）+ 立体声晶脆表镜炸裂（`115916` 三频错层 + `466791`）+ 银刃/名刀清鸣（`metal-ringing.wav` + `sword_clash.7`）+ 烛火失光气声（`653911` + `826338`）；经 **RT60 `2.75 s` 暗厅立体声混响** 渲染，并在 `0.32–2.10 s`（实机 `0.46–2.24 s`）铺入 7 颗慢速下坠细晶轻响（`466791`/`471915`/`beads.wav`/`metal-small1..2.wav`），让碎裂余韵清晰萦绕过 `2.25 s` |
| `valley/sfx/death_knee1_{stone,earth,grass,wood}.wav` | `pose_age = 0.66 s`（实机约 `1.24 s`，对齐 `death_pose.gd` `FIRST_KNEE`；空中致死落地瞬间亦以 `-9.0 dB` / `0.88×` 播轻落地缓冲），`-5.5 dB` | `0.72 s`；RMS `-23.1~-23.6 dBFS`，峰值 `-6.0 dBFS` | 柔和人重落膝（`872227` + 低通 `789096`）+ 石/土/草/木地面触感 + 纯净羊毛披风下坠（`cloth-heavy.wav` + `cloth.wav`），配同空间 `1.35 s` 暗厅混响 |
| `valley/sfx/death_knee2.wav` | `pose_age = 0.86 s`（实机约 `1.46 s`，对齐 `BOTH_KNEES` 与衣摆静落），`-6.0 dB`（按材质微调音高 `0.93–1.04×`） | `1.06 s`；RMS `-24.8 dBFS`，峰值 `-8.0 dBFS` | 更轻的第二膝落定 + 多层羊毛披风与裙摆顺滑归静（无杂音 `cloth-heavy.wav` 与 `cloth.wav`），配同空间 `1.35 s` 暗厅混响 |
| `valley/sfx/death_night_bridge.wav` | `real_age = 0.72 s`（横跨 `2.28 s` 黑幕与 `0.94 s` 怀表渐显，于 `3.22 s` `real_latch.wav` 弹片前精准收尽），`-4.8 dB` | `2.54 s`；RMS `-27.8 dBFS`，峰值 `-13.0 dBFS` | 暗夜空气底垫（`641306` + 极轻低通 `528944`）+ 怀表浮现时的柔和吸静与两声等距（`0.24 s`）轻表声（`Watch_tick.ogg`），精准引向 `real_latch.wav` 与 `turn_back.wav` |

## 原始素材与授权溯源（全部来自仓库既有 CC0 1.0 / Public Domain 录音库）

| 本地文件 | 作品与作者 | 授权 |
|---|---|---|
| `sfx_library_raw/title_recordings/bass_drum_509528.mp3` | Freesound #509528 (`Alfaia Hit`，见 `docs/music/title_audio_sources.md`) | CC0 1.0 |
| `sfx_library_raw/bed_recordings/glass break-7.mp3` | [Glass Hits floor, breaks, shatters.wav](https://freesound.org/people/issalcake/sounds/115916/) by `issalcake` | CC0 1.0 |
| `sfx_library_raw/bed_recordings/glass table-2.mp3` | [Glass: Picking Up 1](https://freesound.org/people/Sheyvan/sounds/471915/) by `Sheyvan` | CC0 1.0 |
| `sfx_library_raw/bed_recordings/glass table-7.mp3` | [Setting Down Glass On Table](https://freesound.org/people/HogantheLogan/sounds/466791/) by `HogantheLogan` | CC0 1.0 |
| `sfx_library_raw/bed_recordings/room tone-0-excerpt.wav` | [House Room Tone](https://freesound.org/people/aleclubin/sounds/641306/) by `aleclubin` | CC0 1.0 |
| `sfx_library_raw/bed_recordings/footstep wood-5.mp3` | [footstep on wood foley.wav](https://freesound.org/people/martian/sounds/19292/) by `martian` | CC0 1.0 |
| `sfx_library_raw/bed_clock/Watch_tick.ogg` | 项目既有怀表机芯 CC0 录音库（同 `docs/music/clock_recording.md`） | CC0 1.0 |
| `sfx_library_raw/title_recordings/candle_extinguish_653911.mp3` | [candle-extinguish.wav](https://freesound.org/people/Krokulator/sounds/653911/) by `Krokulator` | CC0 1.0 |
| `sfx_library_raw/title_recordings/candle_blown_826338.mp3` | [Candle flame flickers, blown out](https://freesound.org/people/DeqstersLab/sounds/826338/) by `DeqstersLab` | CC0 1.0 |
| `sfx_library_raw/title_recordings/gentle_wind_528944.mp3` | [Gentle wind](https://freesound.org/people/fthgurdy/sounds/528944/) by `fthgurdy` | CC0 1.0 |
| `sfx_library_raw/stitch_hit_recordings/dull_thud_789096.mp3` | [Dull Thud](https://freesound.org/people/Kataoneon/sounds/789096/) by `Kataoneon` | CC0 1.0 |
| `sfx_library_raw/stitch_hit_recordings/soft_impact_pillow_hit_872227.mp3` | [Soft Impact - Pillow Hit](https://freesound.org/people/KoimeMatsuchiya/sounds/872227/) by `KoimeMatsuchiya` | CC0 1.0 |
| `sfx_library_raw/oga_20_sword_sfx/sword_clash.{4,7}.ogg` | OpenGameArt `20 Sword Sound Effects` by `StarNinjas` | CC0 / Public Domain |
| `sfx_library_raw/oga_rpg_sound_pack/RPG Sound Pack/inventory/{beads,metal-ringing,metal-small1,metal-small2,cloth-heavy,cloth}.wav` | OpenGameArt `RPG Sound Pack` by `artisticdude` | CC0 1.0 |
| `sfx_library_raw/oga_fantozzi_footsteps/Fantozzi-footsteps/flac/Fantozzi-{StoneL1,SandL1,SandR2}.flac` | OpenGameArt `Fantozzi's Footsteps` | CC0 / Public Domain |
| `sfx_library_raw/oga_impact/qubodupImpact/qubodupImpact{Stone,Meat02}.flac` | OpenGameArt `qubodupImpact` by `qubodup` (Iwan Gabovitch) | CC0 / Public Domain |
| `sfx_library_raw/oga_35_cracks_hits/wood_impact/impactwood04.mp3.flac` | OpenGameArt `35 Wooden Cracks/Hits/Destruction` by `Independent.nu` | CC0 1.0 |
