# 大灰狼 · 走近与停步

## 第一幕 · 收步、眨眼和尾巴

`opening/pause_pose.gd` 配在上一版 `breath.gd` 上。位置不变时检测原步相，用约 0.28 秒收步，按原走路方向恢复。已经落地的爪保持原位；抬起的爪用 V6 镜头与双段腿解落回原站姿接地面。6 个重叠步相的远爪会从近爪后显露，因此使用 4 级真实 Blender 小图块，不用同一图片拉出原先看不到的部分。保留眼睛跟踪和原 blink 帧，新增眨眼用模型逐帧投影的眼位和眼睑方向，轻摆用 V6 四节尾骨与错相波，不与胸廓绑定。

重建（仓库根目录；先保存手工调整）：

~~~powershell
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/motion/WolfTalk.blend --python-exit-code 1 -P tools/dawn_pause.py
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/motion/WolfTalk.blend --python-exit-code 1 -P tools/dawn_pause_patches.py
py tools/pack_dawn_pause.py
godot --path godot_project --headless --import
godot --path godot_project --headless --fixed-fps 60 --script res://opening/pause_check.gd
~~~

输出 `opening/pause_track.gd` 与 `opening/art/wolf_contact.png`，保留原模型和动作。补片规格/顺序分别在绘制、打包和片号表中固定。2.5D 复用原地面切线与遮挡，并不在 Godot 中实时求解碰撞；对突变坡面或相邻脚掌严重重叠的姿态无法保证像素级贴合。样片/三连图 `exports/dawn/pause/wolf_stop_compare.mp4`、`wolf_stop_keyframes.jpg`，`capture.gd` 为录取脚本。

## 第一幕 · 停下来的呼吸

`opening/stranger.gd` 中原有 Sprite2D 的子层 `breath.gd` 使用原灰狼的绘本材质、遮挡和 UV。原始回望 rest 已有呼吸。其余站姿及原地嗅篮、听话停顿、半步松键时，只有胸背随动。三次呼吸约 10.65 秒，停步后约 0.4 秒渐入，起步约 0.18 秒收回；位置、脚掌、口鼻与原始字幕或步相时间均不变。

从仓库根目录运行：

~~~powershell
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/motion/WolfTalk.blend --python-exit-code 1 -P tools/dawn_breath.py
godot --path godot_project --headless --fixed-fps 60 --script res://opening/breath_check.gd
~~~

工具在内存中打开 WolfTalk 与 WolfListen 的 V6 原动作，绕 Spine、Chest 提起胸廓，肩胛跟随，前臂、下颌、头部与四爪反向补偿固定。用原相机投影蒙皮顶点，输出 `godot_project/opening/breath_track.gd`，每个格点存 1/16 像素的有符号 XY 位移。用 `-- --preview` 另存三张吸气极值参考图到 `exports/dawn/breath`。不覆写源 .blend 或 PNG；新增脚本首导后 Godot 会生成 .uid。测试在原场景以按键行走，检查四处松键、嗅篮两处停留、看屋顶、起步与跳跃。

## 第一幕白桦间的回望

打开 `WolfWait.blend`，直接播放 145–216 帧，24 fps。217 帧用于校验首尾。胸部由 Spine、Chest 带动，两侧 Shoulder 保持原有空间姿态。Tail0 到 Tail3 分节摆动，耳朵沿用 Listen.L 和 Listen.R。回望循环的第 145 和 181 帧都可以衔接 `wait27.png`。

从根目录用 Blender 后台模式加载 `art/grey_wolf/motion/WolfTalk.blend` 并执行 `-P tools/dawn_rest.py`，会重新生成 WolfWait.blend 及 opening/art/rest00–47。重建前先另存手工修改。用 WolfWait.blend 执行 `-P tools/check_dawn_rest.py` 检查四爪、尾尖、胸部和循环接缝。Godot 重新导入后运行 `res://opening/check.gd -- turn`。

正面待机复用 WolfMotion 的 idle 帧。转头和问好由 WolfTalk 配合 `tools/dawn_wait.py` 单独生成。第一幕 `opening/stranger.gd` 负责动作切换。

## 原版步态

Godot 4.4.1 打开 res://valley/wolf_preview.tscn，F6 播放。空格暂停，R 重播，Esc 退出。片长 6.5 秒。独立试片不写存档。向左移动时传入 wolf_motion.gd 的 sample 方法的参数依次为秒数、最终落脚中心和步态循环数。位置已含移动距离，父节点不要重复施加同一段位移。

Blender 5.2 打开 WolfMotion.blend，24 fps。默认 1–24 帧循环行走。33–104 帧待机，每四帧取样。113–124 帧收步。25、105、125 是末端校验帧。按行走、收步、待机的顺序剪辑，行走可重复。根骨只记录高度，水平位移由 Godot 驱动。脚部用平面双骨逆解生成 FK 关键帧，肩与腕独立调整。源模型 V6 未改动。

在仓库根目录重建会覆盖本版模型和帧图。先保存手工修改。

~~~powershell
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/v6/GreyWolf_V6.blend --python-exit-code 1 -P art/grey_wolf/motion/bake.py
godot --path godot_project --headless --import
godot --path godot_project --headless --script res://valley/check_motion.gd
~~~

## 林间相遇 · 说话版

根目录「大灰狼·林间相遇.bat」默认播放全身版，C 切换跟随头部的近景，空格暂停，R 重播。停步后默认追踪小红帽头部，按住左键引导视线。Godot 入口 res://valley/listen_preview.tscn 保留原文件名。传入用户参数 -- closeup 直接打开近景。

| WolfTalk.blend 帧段 | PNG 序列 | 用途 |
| --- | --- | --- |
| 101–124 | stride00–23 | 走近，连续播放三次 |
| 125–136 | brake00–11 | 收步 |
| 1–96 | talk00–95 | 听声、两句无声对白、合口 |
| 97 | 不输出 | 与第 1 帧比较循环接点 |

每秒 24 张独立渲染。第 1 帧对应说话片段的第 0 个采样点。talk.py 的 beats 是时间与下颌开度（弧度）表，可按后续配音修改。Jaw 控制下颌，四根尾骨按相位差逐节跟随。修改姿态或相机后应重新生成 talk_track.gd 的近侧眼睛坐标。check_talk.py 核验脚掌、闭眼、口型和尾尖在相机内的运动。原轻嗅版本保留 WolfListen.blend、listen.py 和 exports/valley/WolfListen.mp4。走路原试片仍使用 walk、settle、idle。

从仓库根目录重建说话版会覆盖对应的模型、纹理和眼睛坐标。先备份手工修改。

~~~powershell
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/v6/GreyWolf_V6.blend --python-exit-code 1 -P art/grey_wolf/motion/talk.py
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/motion/WolfTalk.blend --python-exit-code 1 -P art/grey_wolf/motion/check_talk.py
godot --path godot_project --headless --import
godot --path godot_project --headless --script res://valley/check_listen.gd
~~~
