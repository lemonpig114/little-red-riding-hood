# 旧邮桥缝合兔命中音效素材与授权清单（V4 对标空洞骑士/终焉莉莉低沉质感版）

本页记录 `godot_project/valley/stitch/` 当前接入的缝合兔命中音效（`soft_cut.wav`、`soft_cut_b.wav`、`deep_cut.wav`）的参考音频标定数据、原始素材来源、授权协议、分层说明与样式切换/回退方式。

- **导出对照参考音频（`exports/stitch_hit_v4/ref_extract/`）**：
  - 从 `参考素材/战斗参考/` 抽取隔离出真《空洞骑士》命中（`Ref_HK_Hit_1..6.wav` 与 `Ref_HK_Montage.wav`）与真《终焉的莉莉》挥刀（`Ref_EL_Slash_1..4.wav` 与 `Ref_EL_Montage.wav`）供直接 A/B 盲听与八度频谱标定。
  - **V3 → V4（含低音压水声精修）关键修正**：V3 的频谱质心高达 `1914–2087 Hz`、`1.2–5 kHz` 占了 `65%` 能量且 `320–640 Hz` 被挖成 `-21~-25 dB` 黑洞，听感偏高偏薄缺质感；V4 首轮对照真《空洞骑士》把质心压低后，用户又进一步点出湿肉尾音略带“水声”、希望**保留微弱润泽但加强低音盖过水声**。当前定稿收短并压低了 `qubodupImpactMeat02` / `522091` 湿肉层（仅保留 `15–24 ms` 极短微润），将 `soft_cut` 后段尾音由湿肉改为干爽低音量 `757519` 纤维脱离，同时为轻/重击增补 `46–185 Hz` 实心肉感低音（`524950` + `879268` + 降调弹性体 `178→76 Hz` / `154→60 Hz`），让厚实低音牢牢领跑并盖住微弱水感。
- **双风格重建与一键切换**：
  - **当前默认已部署主版（`hk_dense`，对标空洞骑士·厚重低音盖水声版）**：`py tools/stitch_hit_build.py --style hk_dense --deploy`
  - **终焉莉莉沉润丝绒重刃挥切融合版（`el_slash`，借挥刀厚丝绒质感承接命中）**：`py tools/stitch_hit_build.py --style el_slash --deploy`
- **原始素材授权**：全部新增 Freesound 录音逐条核验为 **Creative Commons 0 (CC0 1.0)**（见 `sfx_library_raw/stitch_hit_recordings/manifest.json`），复用项目既有 OpenGameArt CC0 / Public Domain 素材库 `oga_3_melee_sounds/`、`oga_impact/qubodupImpact/` 与 `oga_swishes-sound-pack/`。

## 游戏内交付素材（当前部署：`hk_dense` 厚低音压水声版）

| 游戏资源 | 用途与触发点 | 规格、频谱质心与响度 | 核心分层构成 |
|---|---|---|---|
| `valley/stitch/soft_cut.wav` | 轻击命中变体 1（普攻、冲刺刺击，与 `soft_cut_b.wav` 交替，走 `SFX` 总线，`-2.2 dB`） | 44.1 kHz / 16-bit / Mono / `0.215 s`；峰值 `-1.7 dBFS`，有效 RMS `-12.6 dBFS`，质心 **`226 Hz`**（`40–160 Hz` 占 `76.2%`） | `0 ms` 干爽厚实皮肉撞击与极短刃口（`348242` + 压量 `15 ms` 微润 `522091` + 短包络 `574820`）+ `+3–4.5 ms` 强实心低频承托（降速 `animal melee sound` + `276600` + `46–185 Hz` `524950` + `178→76 Hz` 弹性体）+ 极轻干爽纤维收束（`757519`），厚实低音稳盖微弱水感 |
| `valley/stitch/soft_cut_b.wav` | 轻击命中变体 2（相邻第二刀自动切换，减轻机械重复感，走 `SFX` 总线，`-2.2 dB`） | 44.1 kHz / 16-bit / Mono / `0.215 s`；峰值 `-1.5 dBFS`，有效 RMS `-12.6 dBFS`，质心 **`278 Hz`**（`40–160 Hz` 占 `58.6%`） | 同等深沉低频重量，微调紧致皮肉与冲击素材（`melee sound` + `653910` + `524950` 低频锚 + `321810` + 压量 `15 ms` 微润 `qubodupImpactMeat02` + 短包络 `574820` + 极轻 `757519` 收尾） |
| `valley/stitch/deep_cut.wav` | 蓄力重击命中（`Impact.Force.HEAVY` 及以上，走 `SFX` 总线，`-1.6 dB`） | 44.1 kHz / 16-bit / Mono / `0.345 s`；峰值 `-1.7 dBFS`，有效 RMS `-12.1 dBFS`，质心 **`301 Hz`**（`40–160 Hz` 占 `64.9%`） | 帧零重刃深劈锋口（截去破风 `547042` + 短包络 `574820` + 压量短 `522091`）+ 强胸腔低频重撞（`524950` + `879268` + 降速 `animal melee sound` + `154→60 Hz` 弹性核）+ 干爽纤维脱离尾（`757519`），沉实有穿透力且不盖兔子 `scrape.wav`/`stomp.wav` 预警 |

## 原始素材与授权溯源（全部核验为 CC0 1.0 / Public Domain）

| 本地文件 | 作品与作者 | 授权 | 使用部位与处理 |
|---|---|---|---|
| `sfx_library_raw/oga_3_melee_sounds/melee sounds/animal melee sound.wav` & `melee sound.wav` | OpenGameArt `3 Melee Sounds` by `qubodup` (Iwan Gabovitch) & `remaxim` | CC0 / Public Domain | 项目既有素材库（见同目录 `melee.txt`）；跳过前段破风从 `0.074–0.088 s` 截取，作为对标空洞骑士的连续饱满 `80–640 Hz` 实体打击底盘 |
| `sfx_library_raw/oga_impact/qubodupImpact/qubodupImpactMeat01.flac` & `Meat02.flac` | OpenGameArt `qubodupImpact` by `qubodup` (Iwan Gabovitch) | CC0 / Public Domain | 项目既有素材库；取干净紧致肉感瞬态作轻击变体 2 核心质感及变体 1 轻润尾音 |
| `sfx_library_raw/oga_swishes-sound-pack/swishes/swish-{1,7,9}.wav`（仅 `el_slash` 备选版） | OpenGameArt `Swishes Sound Pack` by `artisticdude` | CC0 1.0 | 项目既有素材库；仅用于 `el_slash` 终焉莉莉丝绒挥切版的中低频厚润扫风主体 |
| `sfx_library_raw/stitch_hit_recordings/pound_of_flesh_1_522091.mp3` | [Pound of Flesh 1](https://freesound.org/people/magnuswaker/sounds/522091/) by `magnuswaker` | CC0 1.0 | 降速 `0.80–0.90×` + `20–42 ms` 短包络塑形，作轻/重击前缘皮肉咬合与厚实质感 |
| `sfx_library_raw/stitch_hit_recordings/punch_boxing_03_wav_348242.mp3` | [PUNCH-BOXING-03.wav](https://freesound.org/people/newagesoup/sounds/348242/) by `newagesoup` | CC0 1.0 | 从 `0.006 s` 截取，补充轻击变体 1 在 `300–1500 Hz` 的厚实皮肉撞击材质感 |
| `sfx_library_raw/stitch_hit_recordings/body_hit_wav_276600.mp3` | [body_hit.wav](https://freesound.org/people/insanity54/sounds/276600/) by `insanity54` | CC0 1.0 | 从 `0.219 s` 截取并低通至 `460 Hz`，支撑轻击变体 1 扎实下潜体量 |
| `sfx_library_raw/stitch_hit_recordings/soft_hit_wav_653910.mp3` | [soft-hit.wav](https://freesound.org/people/Krokulator/sounds/653910/) by `Krokulator` | CC0 1.0 | 从 `0.008 s` 截取并低通至 `440 Hz`，支撑轻击变体 2 紧致软体下潜 |
| `sfx_library_raw/stitch_hit_recordings/blocking_arm_with_hand_321810.mp3` | [Blocking Arm With Hand](https://freesound.org/people/mmasonghi/sounds/321810/) by `mmasonghi` | CC0 1.0 | 从 `0.097 s` 截取，补足轻击变体 2 真实皮肉受力纹理 |
| `sfx_library_raw/stitch_hit_recordings/slash2_ogg_574820.mp3` | [Slash2.ogg](https://freesound.org/people/Wenpire/sounds/574820/) by `Wenpire` | CC0 1.0 | 严格从 `0.091 s` 截去破风前缀并施加 `15–26 ms` 短衰减，仅提供前缘利刃锋口（`el_slash` 降速作丝绒刃切层） |
| `sfx_library_raw/stitch_hit_recordings/hit_impact_sword_3_547042.mp3` | [Hit Impact Sword 3](https://freesound.org/people/CogFireStudios/sounds/547042/) by `CogFireStudios` | CC0 1.0 | 从 `0.095 s` 截取纯重刃咬切段（剔除前段挥风），强化重击深劈厚度 |
| `sfx_library_raw/stitch_hit_recordings/punch_hard_1_524950.mp3` | [Punch Hard 1](https://freesound.org/people/magnuswaker/sounds/524950/) by `magnuswaker` | CC0 1.0 | 从 `0.024 s` 截取，`80–680 Hz` 带通提供重击饱满中低频体量而不浑浊 |
| `sfx_library_raw/stitch_hit_recordings/heavy_slam_impact_879268.mp3` | [Heavy Slam Impact](https://freesound.org/people/Qvantor/sounds/879268/) by `Qvantor` | CC0 1.0 | 从 `0.011 s` 截取，`54–220 Hz` 适度压量衬底重击下潜感 |
| `sfx_library_raw/stitch_hit_recordings/ripping_a_cloth_757519.mp3` | [Ripping a cloth](https://freesound.org/people/greenlinker/sounds/757519/) by `greenlinker` | CC0 1.0 | 低音量用于轻击变体 2 与重击后段顺滑纤维脱离收尾 |

## 对照试听与原版回退方式

- **V4 对照试听目录（`exports/stitch_hit_v4/`）**：
  - `ref_extract/Ref_HK_Montage.wav`、`Ref_EL_Montage.wav`（从参考视频隔离导出的真《空洞骑士》命中与真《终焉的莉莉》挥刀）
  - `Compare_1_Direct_vs_HK_and_EL.wav`（等响直接对照：真空洞骑士 → 我方 `V4_HK_Dense` → 真终焉莉莉 → 我方 `V4_EL_Slash` → 旧版 V3 `SweetHK`）
  - `Audition_V4_HK_Dense.wav`、`Audition_V4_EL_Slash.wav`（各自独立的干声 + 旧邮桥实景全战斗试听）
  - `Compare_2_BridgeCtx_V4HK_vs_V4EL_vs_Legacy.wav`（及 `exports/stitch_hit_final/Verify_2_Bridge_FullCombat.wav`）
- **原版备份与回退**：第三阶段原版保留在 `exports/stitch_hit_legacy/{soft_cut,deep_cut}.wav`，复制回 `godot_project/valley/stitch/` 并让 `valley/player.gd` 仅播 `CUT_LIGHT` 后重新导入即可完整回退。
