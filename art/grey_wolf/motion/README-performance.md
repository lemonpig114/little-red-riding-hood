# 第一幕 · V6 灰狼表演层

入口为 `第一幕·通往外婆家的路.bat`（`opening/dawn.tscn`）。仍用原 V6 灰狼的造型、毛色、渲染相机、阴影、落脚轮廓和时序。没有改独立鹿眠谷的材质、狼动作或图片。原 WolfTalk、WolfListen、WolfMotion、WolfWait、WolfBound 和 V6 骨架文件没有被覆写。

## 可编辑来源及做法

- **`WolfPerformance.blend`** 是本轮另存的已使用源。160–188 帧从原 V6 brake11 站稳姿出发，在四爪不移位的条件下，重新编排现有 `Neck`、`Head` 与左右 `Listen` 耳控，保留原蒙皮权重和骨骼层级；头先到，颈弧逐渐跟上。该帧段既可直接检查灰狼造型、耳根与肩颈，也可调骨骼关键帧。每个角度的问候补片都是同面位的真实开下颌渲染，能露出实际口腔，不拉伸毛来冒充张嘴。
- **`tools/dawn_wolf_act.py`** 导出上面的 29 个回看角度、问候补片，以及 WolfListen 原曲线之间的 16 张真三维中间帧。导出投影层时，从实际 V6 表面采样现有 `Spine / Chest / Neck / Head / Jaw`、双耳控制的姿态差；靠近篮口的附加姿态用限幅关节旋转调整鼻尖路径并锁住上下前后爪。检查四个爪骨的漂移小于 0.002 Blender 单位。毛发、骨架、约束和权重均不是换皮重绑；原绑定覆盖了这次需要的角度，未重分配蒙皮。
- **`opening/wolf_performance.gd`** 分开处理眼、头颈和耳的响应。少女实际脸部坐标驱动眼位，越过狼的颈位时沿下方转过去；反向时先等一个很短的听觉停顿。棚内固定等待至原起步点，按原步频走，原半步补片继续管脚掌。嘴、眼和呼吸在最终显示的步相上更新，停步不把瞳孔投到下一张 talk 的毛上。耳先动，尾尖再收静，胸背呼吸相位在字句切换中不停表。
- 嗅闻仍使用原篮子、原步距和点位；源动作间补中点，真三维头颈小幅伸近，不移动角色根。跟手势看屋顶时采用场景背板上红色屋顶的实际绘制坐标；随后扫断栏、回看、听四条腿，再先看落点过栏。越栏的 `bound` 姿态和原真实石阶着陆时机未重制；所有表情投影在腾空时退出。
- `wolf_act.gdshader` 是开场专用材质。双眼遮挡和实际瞳孔位置来自每张 V6 图对应的三维投影；原有闭眼帧不再叠加瞳孔生活影。没有整图朝目标缩放、转动或拉伸。原地形切线造成的整图倾角属于原站位逻辑，与表情无关。

## 一次重建

在仓库根目录。V6 原文件保留不动。重做 `--watch` 会重写 **本轮** `WolfPerformance.blend`，如果已经手动编辑，请先另存。重新烘图并派生运行时数据：

```powershell
$b = 'D:\Install\blender\blender.exe'
$g = 'D:\Install\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe'
& $b -b --factory-startup -t 8 --python-exit-code 11 -P tools/dawn_wolf_act.py -- --watch
& $b -b --factory-startup -t 8 --python-exit-code 11 -P tools/dawn_wolf_act.py -- --sniff
py tools/pack_dawn_wolf_greeting.py
& $b -b --factory-startup -t 5 --python-exit-code 11 -P tools/dawn_wolf_act.py -- --fields
& $g --path godot_project --headless --editor --import
```

其中问候图块暂存在 `exports/dawn/wolf_performance/greeting_source`，打包后进入游戏。头颈字段的烘焙只在内存副本移除不参与采样的毛发曲线来加快求值，真实着色渲染没有移除毛发。可通过 `--fields` 的日志核对眼位、图块和爪锁定。

## 实机复测与证据

```powershell
$f = Join-Path (Get-Location) 'tools\dawn_wolf_performance_check.gd'
& $g --path godot_project --windowed --resolution 1280x720 --audio-driver Dummy --script $f -- new reverse wolfperf-metrics
& $g --path godot_project --headless --fixed-fps 60 --script res://opening/breath_check.gd
& $g --path godot_project --headless --fixed-fps 60 --script res://opening/pause_check.gd
& $g --path godot_project --headless --fixed-fps 60 --script res://opening/fork_check.gd -- pick
& $g --path godot_project --headless --fixed-fps 60 --script res://opening/fork_check.gd -- straight
```

录像、前后对照、日志和 CSV 都在 `exports/dawn/wolf_performance/`，不占用原 `exports/dawn/watch/` 的证据。 `-- new reverse` 通过实际输入从家门开始，验证第一眼前停留、Shift 慢走、身下折返、半步松键和再起步；不把角色挪到测试位置，不给相机特写作弊。默认隐藏字幕供检查动作，加 `captions` 可保留原对白字幕。录制用 Godot `--write-movie` 加 `--fixed-fps 30`，保留真实过渡和游戏环境音轨。录像的固定帧率不是性能测试。

## 最终结果与限制

- Godot 4.4.1 Vulkan 从家门真实输入：持续按 D 完整经过初遇、同行、嗅篮、指屋、赛跑和落在原石阶后离场；另跑 Shift 慢走、初遇前停留、身下折返和多种步相松键，中途不移动或重放剧情对白。前后同机位比对 11 个节点，小红帽横坐标差最大 0.084 世界像素。
- `breath_check`、`pause_check`、`fork_check -- pick`、`fork_check -- straight` 及 `check.gd -- walk turn` 通过；两条主路验证到 x23650，采花 4/0。停步测试核对 5 个步相和 231 个触地补片 tick。呼吸测试用实际屋顶停留替代硬编码的 talk13 画格；旧回走测试改验停留 180 tick、持续呼吸与注视，而不是指定 48 张旧待机板；独立鹿眠谷原材质和 96 姿态回归通过。附带试跑旧跳跃 `-- turn` 时狼段通过，但旧测试仍要求并行更新地形后不存在的 -58 高度，故不算该整项通过。未动地形；录像退出仍有既存 ObjectDB 警告。
- 终版等待→起步鼻尖跳变 0.13、嗅闻→说话 0.23，单位为世界像素（模型采样，不是屏幕人工跟踪）。最明显的非腾空接点仍是嗅篮：原 WolfListen 烘焙鼻端投影约 15.69（旧帧 listen19→20，固定原根与投影，不能直接与控制器诊断比）；同一新诊断上的中间试制峰值 23.10（listen37→38），终版峰值 14.29（wolfsmell04→listen21），而 listen37 切至新插帧的值约 8.01。原越栏的腾空接点 bound07→08 仍是全程最大可见变幅，不是地面脚滑，也没有用减速修改。
- 未固定帧率的本机 Vulkan 对照路线，2041 个采样的线程内 p95：领动控制 45 μs、眼和姿态选择 54 μs、网格投影 204 μs；不是全帧比较或跨机器最低帧率保证。预载 29 张回看 + 16 张嗅闻中间帧替代 34 + 48 张旧等待；新增问候图集，投影数据包含 243 张姿态 / 740 个局部受影响网格顶点，没有用全身旋转。图集及投影缓存是维度估算，未测显卡驻留。录像固定 30 fps，不用于性能结论。
- `01_Wolf_Performance.mp4` 连续主片（含原对白字幕和游戏音轨）；`01_Wolf_Performance_Chat.mp4` 同内容轻量版，保留 1280×720、30 fps、2559 帧和逐包相同 AAC 音轨；`02_Release_and_Return.mp4` 关闭字幕的慢走、停走及折返实录；`03_Same_View_Comparison.jpg` 同机位旧/新；`04_Transitions_and_Paws.jpg` 切换前后半秒和折返组图。原始录制和各项日志同目录。
