# 《小红帽》工程交接 · 第一幕与鹿眠谷入口

**2026-12-16 · 本轮实装、验证和遗留项。** 先看这页与 [开发进度](../PROGRESS.md)。早期 [战斗与角色交接](handoff.md) 保留，不是本轮入口说明。本文路径以项目根目录为基准；`exports/` 和 `参考素材/` 为本地、已忽略目录，换电脑不会由 Git 自动带过去。

## 入口与现状

| 入口 | 接手时要知道的事 |
|---|---|
| [第一幕·通往外婆家的路.bat](../第一幕·通往外婆家的路.bat) | 正式试玩对应 [dawn.tscn](../godot_project/opening/dawn.tscn)。开门后 A/D；空格跳，Shift 慢走，E 只在对应提示处互动。和狼赛跑后，大路可采花或直接进林至 x19490；也可在断栏 E 入支路、走下坡到荆棘、向左原路返回。首访无剑，荆棘不可穿。 |
| [白花幽林·荆棘缺口.bat](../白花幽林·荆棘缺口.bat) | 独立 `first` 试玩入口，对应 [valley.tscn](../godot_project/valley/valley.tscn)。可用原玩法验证斩棘与旧邮桥上下路；这不等于第一幕已接入正式取剑。旧邮桥在谷内，第一幕大路绕山，不走旧邮桥。 |
| [本机音乐室](../TOOL/RedHood-Music-Studio/README.md) | 已解压到大写 `TOOL/RedHood-Music-Studio/`，不在游戏内。与历史游戏工具 `tools/` 分开；今后的项目音乐和独立辅助工具放在 `TOOL/`。 |

工作树有尚未提交的项目版本和其他工作。可先用 `git -c core.quotepath=false status --short` 和 `git diff -- <相关文件>` 确认现场，再读未跟踪的相关文件。`opening/`、`valley/` 等在当前 Git 基线之后可能整目录显示未跟踪；这不等于本轮新建整目录。保留已有更改，勿清理或回退不明文件，不要用旧场景覆盖现在的入口。只写交接时不重启游戏；下次验收要开新实例，正在运行的窗口不一定读到新资源。

## 这轮改了什么

### 开场到牧场

- **木屋**：最初在 [opening/dawn.gd](../godot_project/opening/dawn.gd) 加脚下草坡及前后层，开门镜头稍放宽、降低构图后再自然跟随，沿原 `PATH`，不动碰撞。初版资源是 `godot_project/opening/art/cottage_shoulder.png` 和 `cottage_slope_front.png`，来源 [tools/dawn_cottage_slope.py](../tools/dawn_cottage_slope.py)。后续按要求冻结前坡与开场镜头，只在原肩坡与右后院之间加 `cottage_back_terrace.png`（[tools/dawn_back_terrace.py](../tools/dawn_back_terrace.py)）：连续草冠承托屋后与树根，斜向土石露头、墙根有树荫，到晾衣架降低以露出远村。两块菜圃停止实例化，`opening/art/produce1.png`、`produce2.png` 原素材保留；[opening/field.gd](../godot_project/opening/field.gd) 收成四小簇庭院花，开门处和晾晒区留白，院外播种序列保留。四株可采花在后面的花坡，是另一回事。
- **风车前白桦**：原位 x4630（矮墙和风车之间）仅换 `pasture_birch` 独立变体，根脚和主干定位保留。细枝渐细、叶扇有空隙，细梢与树冠随风，去掉旧垂直叶链。源 [tools/dawn_pasture_birch.py](../tools/dawn_pasture_birch.py)，产物 `godot_project/opening/art/tree_pasture_birch.png`、`tree_pasture_birch_leaf.png` 和 `tree_pasture_birch_canopy.gd`，没有全局替换白桦。
- **第一幕草地**：[opening/road_growth.gd](../godot_project/opening/road_growth.gd) 供 `field.gd` 与 [opening/flower_hill.gd](../godot_project/opening/flower_hill.gd) 共享。屋前、牧场、林缘、断栏和花坡按路肩地形让根高错落，分细立叶、弧叶和贴地宽叶，留疏密和空路肩；保留庭院四簇、花坡四朵、白桦与路碰撞。[tools/dawn_fork.py](../tools/dawn_fork.py) 的 `--verge-only` 只重烘 `opening/art/hollow_lane.png`、`fork_lane0.png`、`fork_lane1.png`、`fork_rail.png`。实机 13 机位做同状态配对，两段网格顶点合计 **344,415 → 154,983**；断栏河景同帧 Canvas 图元 **129,249 → 66,105**，绘制 **74 → 74**。这是图元证据，不是帧率结论。原鹿眠谷用独立植被，未改它的草；新下坡自身的小草是坡面生成的一部分。
- **已有验证**：木屋两版均有 Vulkan 启动和 `check.gd -- turn` / `-- walk` 至 x12180；最终后坡七个同帧角色 x 差小于 0.1。白桦 19 机位位置、缩放一致，走至 x8560。共享草合并后的直走及采满四朵均到 x19490，无断言错误。对照看 [木屋初版](../exports/dawn/cottagehill_compare.jpg)、[木屋后坡](../exports/dawn/yardbank_compare.jpg)、[白桦](../exports/dawn/birch/birch_detail.jpg)、[路肩草](../exports/dawn/grass/grass_route_compare.jpg)；草统计原始记录 [paired_final.log](../exports/dawn/grass/paired_final.log)。

### 灰狼 V6 与小红帽同行手感

- **呼吸与松键**：[opening/stranger.gd](../godot_project/opening/stranger.gd) 接 [breath.gd](../godot_project/opening/breath.gd) / `breath_track.gd`，只在待机、听话、嗅篮停顿等原帧上投影胸背呼吸，接缝渐入渐出。新增 [pause_pose.gd](../godot_project/opening/pause_pose.gd) / `pause_track.gd`、`opening/art/wolf_contact.png`，接 [valley/wolf.gdshader](../godot_project/valley/wolf.gdshader)：松键约 **0.28–0.30 秒**按步相收步落爪，六种远近爪重叠步相有独立补片；站稳后低频眨眼，尾巴与呼吸错相轻摆。保留 V6 源模型和原走、回望、跳、嗅篮。这里是 2.5D 投影和局部补片，不是 Godot 实时逐爪地形 IK；突变坡及严重遮叠不保证像素级贴合。生成工具 `tools/dawn_breath.py`、`dawn_pause.py`、`dawn_pause_patches.py`、`pack_dawn_pause.py` 的重建方法见 [灰狼源说明](../art/grey_wolf/motion/README.md)。呼吸验证有 1,243 个对齐物理帧；收步验过 8 次松键续走、5 个站定步相、530 个补片处理帧。对照 [呼吸](../exports/dawn/breath/wolf_breath_compare.jpg) 与 [收步](../exports/dawn/pause/wolf_stop_keyframes.jpg)。
- **普通字幕掉速已修**：[opening/story_pace.gd](../godot_project/opening/story_pace.gd) 供 `stranger.gd::pace` 和 [fork.gd](../godot_project/opening/fork.gd) 的 `pace/locked` 共用，同行目标约 170 px/s，进出各渐变一次，Shift 保留。移除五处把普通对白当移动门槛的误限速，十五句仍按原顺序和阅读时长。只保留有动作的四站：x11420 嗅篮、x13280 看屋顶、x13910 回头约赛、x14410 花坡狼起跳。经原入口连续 D 的普通对白横向约 166–170 px/s，无低于 96 px/s 的误刹；四次松键再按也过。见 [走速曲线](../exports/dawn/pace/pace_by_position.jpg) 和 [pace_check.log](../exports/dawn/pace/pace_check.log)。四个有意停点不要误当成新卡顿。
- **真实慢帧仍未定位**：另做 8 次同素材早段 Vulkan A/B，均从木屋到 x5381.339。草、草分片、窗玻璃与院草、树冠、预取和探针隔离都没得到可靠正式修复；原样也有波动。正式 VSync、帧上限、渲染设置未改；没有屏幕呈现或撕裂的证据，也没有测跨视口进谷瞬间。已备 `sync,cap,sync -Raw` 短诊断，当时有普通试玩窗口所以没运行；仅在机器空闲、确有需要时再做。看 [慢帧结论](../exports/dawn/perf/findings.md) 和 [复测说明](../exports/dawn/perf/README.md)，不要把隐藏草树、关 VSync 或测试分片当补丁。

### 第四场《两条路》、第五场《鲜花》

- 以 [第一章剧本](opening_story.md) 为当前第一幕路线依据。对白、站位、镜头和狼的入路由 `opening/fork.gd` 负责；远景三橡树、榛篱下的外婆家红屋顶，大路转弯、断栏与花坡由 `opening/flower_hill.gd`、[fork_profile.gd](../godot_project/opening/fork_profile.gd) 和 `opening/art/fork_*` 配合。[格林 1857 年版第 2、3 节](../参考素材/小红帽_格林兄弟1857_中德对照.html) 提供半小时脚程、三橡树和榛篱、鸟鸣鲜花以及想让病外婆高兴的动机。本作改编保留妈妈“走大路”的叮嘱，加入岔口约赛、“你有四条腿”、狼让她先走；供终章“看来，这一次是你赢了”呼应。对白随走位并保留阅读时间，半小时不是倒计时。
- 两种走法都能看到狼越篱。花坡四朵各有 E；首次实际摘花才出现“前面还有更漂亮的一朵”，直走时该段只留鸟鸣。狼的越篱动作源是 `art/grey_wolf/motion/WolfBound.blend`（150–181 帧、32 张 `opening/art/bound00…31.png`，由 [tools/dawn_bound.py](../tools/dawn_bound.py) 从 `WolfTalk.blend` 制成）；新版落地后按真实坡剖面走，不改原跃起动作。剧情当前只到花坡后入林。测试直走 127.38 秒、四花 130.78 秒为该轮固定步进结果，不是自然试玩时长；[屋顶构图](../exports/dawn/fork/reveal.jpg) 是当时证据，支路现状以最终下坡片为准。
- [故事与时间](story_and_time.md) 是待联调设计：第六场与屋内、正式第二幕回访/银绣取剑、高侧林径、庄园送餐道和终章前坡均未接入当前第一幕。终章设计是狼走熟悉林径、小红帽走庄园送餐道，分别抵达屋前山坡；现有画面说明狼进入近路，不证明后半段已连外婆家，也不要擅把旧邮桥接回大路或指定庄园位置。旧原型中的共桥说法不沿用。

### 可探索支路与鹿眠谷 Room0

- **以最终真坡为准**：狼沿原越断栏动作落在玩家能走的同一旧阶，跑过坡边树间、从树背后退场，不朝屋顶方向淡出。小红帽在断栏 E 选择下阶，经过一段可停、可回头的连续石阶和泥路，沿真正的碰撞走进暖光中的鹿眠谷，终点是原 Room0 同一丛荆棘。碎木栏提示和第一朵花不会抢同一个 E；向左沿原坡回到 x14278 的同一断栏，再采花或继续，重复进出不重播狼和字幕。
- [opening/spur_profile.gd](../godot_project/opening/spur_profile.gd) 是唯一世界剖面：旧阶顶 y≈−155，谷脚 y=328，下降 **483** 世界单位；x14348 合入支路、x14990 是坡中视口衔接、`(16280,328)` 对应原 Room0 局部原点。狼落地和折向、两边碰撞及 [spur_terrain.gd](../godot_project/opening/spur_terrain.gd) / [spur_soil.gdshader](../godot_project/opening/spur_soil.gdshader) 共用这条线。坡面是贴脚石级、土、层叠泥岩截面及小植物，谷侧截面承托到画外并接原草地，无巨型入口切片。[opening/spur.gd](../godot_project/opening/spur.gd) 用独立 SubViewport 和世界坐标转换接入 [valley/valley.gd](../godot_project/valley/valley.gd)。首访沿用同一角色/篮子，保持速度、朝向和相机位置；草花、白桦等近景在交接帧重合，到坡里才随视线转换。正常大路剖面和独立谷地入口未移。
- **同一真实荆棘**：[valley/portal.gd](../godot_project/valley/portal.gd) 保持暖日光，未斩时只有根脚局部冷绿影，撤掉原先满屏的深蓝罩层。[tools/dawn_bramble.py](../tools/dawn_bramble.py) 生成 `godot_project/valley/briar.png` 与 `briar_roots.png`，两头顺石缝和橡根扎实生长，斩开主丛、原地留断根。同一试玩会话内斩后返回、再进不重生；开场借用谷地不读写其存档。独立 Room0、原出口 1/51/23 及旧邮桥上下路保留。
- **首访与开发验证分开**：正常首访试按 J/K/空格也过不了荆棘，无剑、无冲刺。最终正常回放走两趟且无重播，回大路摘花至 x19490；下坡 259 个采样帧着地，脚底与剖面最大偏差 1.90，四次世界坐标/镜头衔接误差都小于 0.03。开发参数 `dawn-spur-blade` 才能在第一幕测试用原 J 清棘，过原 Room0 到 x2180.10；此前暖光/棘图专项也验过本会话斩后折返、再进无重生。正式第二幕并没有用开发参数接线。
- **当前证据**：[下坡实机 MP4](../exports/dawn/spur/redhood_valley_descent.mp4)（35.37 秒，先给屋顶方位，之后越栏、着地、下坡、到棘、回坡为连续正常试玩，无开发清棘、无音轨）、[最终关键帧](../exports/dawn/spur/valley_descent_keyframes.jpg)、[地形接脚](../exports/dawn/spur/descent_groundproof.jpg)。最终日志：[正常 Vulkan](../exports/dawn/spur/descent-polished.log)、[开发 J](../exports/dawn/spur/descent-vulkan-blade.log)、[独立旧邮桥](../exports/dawn/spur/descent-valley.log)、[荆棘及光色对照](../exports/dawn/bramble/briar_compare.jpg)。旧 `redhood_spur_demo.mp4`、`spur_keyframes.jpg` 是废弃版本；原 `tools/dawn_spur.py`、`opening/art/spur_{root,tread,shoulder}.png` 和 `spur_feather.gdshader` 只供追溯，别重烘当现版本，也别拿旧黑片/竖岩方案替代真坡。

## 如何复测

用 Godot **4.4.1**，在项目根目录运行。下例 `godot` 指本机 Godot 控制台程序（路径查根目录的本机配置 `godot_path.txt`）；自动脚本装的是正式场景，固定 FPS 只验流程和截图，不评估实时卡顿。先确认没有普通试玩窗口、并行导入、录屏或渲染。不需要为了看文档重跑全部。

```powershell
# 开场、屋后、牧场、提篮，直到林中嗅篮
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/check.gd -- walk
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/check.gd -- turn
# 呼吸、收步、持续 D 与四次松键再按
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/breath_check.gd
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/pause_check.gd
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/pace_check.gd
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/pace_check.gd -- tap
# 第一幕大路两种走法；真坡首访和仅开发 J 走通原 Room0
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/fork_check.gd -- straight
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/fork_check.gd -- pick
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/spur_check.gd -- normal
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://opening/spur_check.gd -- dawn-spur-blade
# 独立谷地荆棘与原邮桥上下路
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://valley/briar_check.gd -- test first
godot --path godot_project --headless --fixed-fps 60 --audio-driver Dummy --script res://valley/first_check.gd -- test first
```

要看最新正常坡路实机的连续画面，运行普通 BAT，或把上面的下坡脚本改为 `--windowed --resolution 960x540 --disable-render-loop --fixed-fps 60 --audio-driver Dummy`，用户参数用 `-- normal film`。后者会写 `exports/dawn/spur/descent_polished/` 和关键帧，先备份旧对照。固定帧录像不验外放音频，已有截图进程退出的 ObjectDB 清理警告；本次交接只读核验上述已有记录，未重跑 Godot。如果确实要修改并重烘素材，先另存手修原稿；Python 地形工具用 NumPy/Pillow，白桦和狼的烘焙用 Blender 5.2。新/重命名贴图之后再跑 `godot --path godot_project --headless --import`，不要为重测去全景重烘。

## 独立音乐工具

双击 [start-windows.bat](../TOOL/RedHood-Music-Studio/start-windows.bat)，打开只在本机 127.0.0.1 监听的音乐室，可试听、改谱、导出。已带 [预览视频](../TOOL/RedHood-Music-Studio/examples/RedHood-preview.mp4)、[MIDI](../TOOL/RedHood-Music-Studio/examples/RedHood-preview.mid)、[审阅稿](../TOOL/RedHood-Music-Studio/examples/score-review.md) 和 [score.json](../TOOL/RedHood-Music-Studio/score.json)。Python 3.9+，无需第三方 Python 包；仅 MP4 导出需带 `libx264`、`aac` 的 FFmpeg，现成视频、编辑试听和 MIDI 不受影响。要重验，在工具目录运行 `py -3 test_tool.py`；另有可选 Node 18+ 客户端测试，见 [README](../TOOL/RedHood-Music-Studio/README.md)。此轮只核对解压和各文件存在，未启动 Windows 音乐室，也未把配乐接进游戏。

## 下一位先做什么

1. 如果任务是试玩验收，打开**新的**第一幕窗口：先核对门口不再动、屋后接地和草坡留白，再看断栏是否清楚；亲自从同一石阶走到棘前、回坡、采一朵花继续。用最新正常视频对照，不用历史片。只发现慢帧时，先报清地点与走法，等电脑空闲再用 [已备诊断](../exports/dawn/perf/README.md)。若卡在小路交接，另测 SubViewport 初始化，不改走速或 VSync 掩盖。
2. 如果任务是续作，先确认用户要第六场还是正式第二幕；需要取剑时，沿原荆棘和 Room0 做全流程，复用岔路取景与状态。不要用 `dawn-spur-blade` 当玩家能力，不要再画巨幅入口，勿把鹿眠谷和大路的旧桥拓扑合回去。狼最终如何接回外婆家前坡仍要验证，不在这次地图上预填。
