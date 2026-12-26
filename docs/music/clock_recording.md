# 怀表机芯录音

两份源录音保存在 `sfx_library_raw/bed_clock/`，仅使用真实钟表的拨动声。未使用波形合成器、蜂鸣或旋律音色。

| 录音 | 录音者与许可 | 用途 |
|---|---|---|
| [Clock ticking.ogg](https://commons.wikimedia.org/wiki/File:Clock_ticking.ogg) | natalie，PDSounds 216，公有领域 | 近距离录制的中型时钟，截取 18 次机械动作的起音、主响、回落 |
| [Watch tick.ogg](https://commons.wikimedia.org/wiki/File:Watch_tick.ogg) | Marble Toast，[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 手表单次滴答声，夹在时钟的机械动作间 |

运行 `py tools/bed_clock_recording.py`，依赖 FFmpeg、NumPy 和 SoundFile。将机芯瞬态与 `godot_project/opening/watch_teeth.gd` 中的 84 个触点对齐，保留原录音音高，调整音量和剪辑边缘。输出 48 kHz 双声道 PCM16。

- `real_clock.wav` 时长 5.36 秒，最后一齿在 4.524 秒，4.576 秒机芯落停，4.642 秒轻响，最后留白。
- `real_latch.wav` 时长 0.38 秒，取时钟动作与手表轻响搭配，表现机芯咬合。它是钟表录音剪辑，没有额外录制表盖开合。
