# 拾针鸦 · Blender 模型第二版

打开 [NeedleCrow.blend](NeedleCrow.blend)，按时间线标记切换姿势和正交机位。以 [无缝线第二稿](../needle_crow_02.png) 为参考，衔刺改为不带针眼和线的钢刺。

| 帧 | 检查内容 |
| --- | --- |
| [1](01.png) | 靴底对齐爪底，侧面检查站高、眼睛和收翅轮廓 |
| [15](15.png) | 顶视平展，量翼展时使用这一帧 |
| [25](25.png) | 左右翅膀同时举高 |
| [35](35.png) | 左右翅膀同时向前下方斜扫，普通攻击不衔刺 |
| [45](45.png) | 衔钢刺，钢刺随头骨移动 |

这些是建模检查姿势。游戏动作由 [横版烘焙脚本](../../../tools/needle_crow_frames.py) 在内存中驱动同一骨架，固定正交机位与比例。起飞、悬停、下拍、俯冲、衔刺等共九组 88 帧，输出到 `godot_project/valley/crow`，不回写 Blender 工程。

## 白花坡试战

持剑越过旧邮桥，在白花坡中段（横坐标 11080）遇到一只地面睁眼休息的乌鸦。在坡上按住 P 一秒可重置这场遭遇。房间重建和主动重置会清除投射物，走出画面再返回会保留插地钢针。睡眠留待后续。

- [行动](../../../godot_project/valley/needle_crow.gd)由镜头可见性触发。主角高 304，乌鸦巡航基准离地 385，靠近时斜上方退让。连续 5 至 10 秒未受击时，基准高度逐渐降到 322，近身退让减弱。中剑后重置。躲避观察实际腾空与上升速度。
- 飞羽蓄力 0.68 秒，飞针蓄力 0.76 秒。起手后双翼后收并停顿。出手后向后上方冲起，恢复约 0.40 秒。首次掠食在开战 4 至 8 秒后可用，俯冲开始计 15 秒冷却。掠食锁定位置后保留惯性与回升空档。
- 与缝合兔共用[蓄力节奏](../../../godot_project/valley/attack_glint.gd)和[眼部材质](../../../godot_project/valley/attack_eye.gdshaderinc)。飞羽和普通扑击亮一次，掠食、飞针和蓄力踢中途回暗再亮。出手后 0.07 秒内熄灭。重做动作或改相机时，按 384 × 432 未镜像原帧重取近侧 Pupil 的投影，更新 needle_crow.gd 的 EYES，覆盖前摇和余光所用的帧。
- [钢针刺猬](../steel_hedgehog/combat.md)已替换草中临时针。第一次掠食后有机会从活着的刺猬背上拔一根钢针，刺猬会短暂解除防御。可取用时加入 `crow_quills` 组，`grip()` 返回相对 valley.world 的坐标，`pluck()` 成功后消耗这枚钢刺并返回 true。
- [飞羽](../../../godot_project/valley/crow_shot.gd)速度 940，每秒绕羽轴滚转 2.10 圈。羽尖沿弹道，翻面由 [Blender 烘焙](../../../tools/crow_feather_roll.py) 驱动。脚本提取右翅第 3 根展开的初级飞羽，保留原有羽纹与曲度，加宽羽片、区分正背面并补立体羽轴。正交渲染 32 个角度，图集 `valley/crow_fx/feather_roll.png` 为 4 列 8 行，每格 320 × 128。原 flight_feather.png 仅留作旧版对照。
- 钢针速度 2550，针尖随弹道转向。钢针沿轨迹检测碰撞，插地后无超时，挥剑可砍断。射出的针不能再拔走。钢针贴图仍由 tools/crow_projectiles.py 生成。

从仓库根目录运行以下命令重烘焙、导入并复查。最后一条从 Dawn 的山谷视口截取 12 张实机图，第一发命中后持续补护盾以观察完整循环。在 survey 后追加 moon 可从一格生命配护盾开始。图在 `exports/valley/crow_tune`，上一版实机图和脚本备份在其 before 子目录。

```powershell
$g = 'D:\Install\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe'
& 'D:\Install\blender\blender.exe' --factory-startup -b art/enemies/needle_crow/NeedleCrow.blend -t 9 --python-exit-code 7 -P tools/needle_crow_frames.py
& 'D:\Install\blender\blender.exe' --factory-startup -b art/enemies/needle_crow/NeedleCrow.blend -t 9 --python-exit-code 7 -P tools/crow_feather_roll.py
py tools/crow_projectiles.py
& $g --headless --path godot_project --import
& $g --headless --path godot_project --fixed-fps 60 --quit-after 2600 --script res://valley/crow_check.gd -- test
& $g --headless --path godot_project --fixed-fps 60 --quit-after 500 --script res://valley/crow_shot_check.gd -- test
& $g --path godot_project --windowed --resolution 1280x720 --fixed-fps 60 --quit-after 1350 --script ../tools/needle_crow_review.gd -- survey
```

仅检查飞羽时，在上面最后一条命令的 survey 后追加 roll。逐帧截图写到 `exports/valley/crow_roll/frames`，从下拍到命中。

仅检查飞针时，将最后一条命令的末尾改为 `-- survey needle`。测试从衔针末段开始，跳过等待和拔针，按正常逻辑瞄准、出手、命中和插地。截图写到 `exports/valley/needle_air/frames`。本次[五倍慢放](../../../exports/valley/needle_air/flight.gif)和[原速](../../../exports/valley/needle_air/needle_60fps.mp4)由这些帧导出。

飞羽使用原始黑羽帧，在后方单独绘制[红色气流](../../../godot_project/valley/feather_air.gdshader)。气流从羽尖分开，按当前转角下的羽片宽度贴边掠过，向后交错散开。卷动跟随投射物的模拟时间。更改羽毛模型时对照正面和侧面，复查气流宽度与羽轴弯曲程度。

飞针共用气流着色器，设置 `needle_speed` 后以针尖为原点，两股细流沿钢针向后合拢，随飞行距离展开。完全展开时从针尖到尾流末端约 415 个游戏单位。下坠时气流跟随弹道转向，插地时立即移除。衔针、刺猬背针和插地钢针保持原色，无气流。

缝合兔蓄力时原有的两处红线发亮，扑击和俯冲踢时给毛尖和爪边加短残影，爪边的柔光略微外扩。换动作后按 hop03–14 与 dive00–09 的原始贴图检查 rabbit.gd 的 HOP_SEAM 与 DIVE_SEAM，确保反光落在缝线上。无方向提示线。

运行 `& $g --path godot_project --windowed --resolution 1280x720 --fixed-fps 60 --quit-after 1450 --script ../tools/attack_eyes_review.gd -- survey danger movie` 复查。脚本在旧邮桥扑击蓄力第 16 步按下迎面闪避并核验穿过兔子且未受伤，也会输出站定扑击、飞羽、夜间蓄力踢及月下飞羽画面。见[飞羽近景慢放](../../../exports/valley/feather_bloom/flight.gif)、[缝合兔扑击](../../../exports/valley/feather_bloom/rabbit_action.png)和[原速](../../../exports/valley/feather_bloom/attacks.mp4)。去掉 danger 可沿用之前的眼部复查流程，输出在 `exports/valley/crow_glint`。

## 操作与尺寸

横版对照见 [横版下拍](valley_35.png)、[严格正侧下拍](side_35.png) 和 [严格正侧举翅](side_25.png)。第一张沿用缝合兔烘焙视线方向，后两张共用固定正侧正交镜头。运行 `blender -b art/enemies/needle_crow/NeedleCrow.blend -P tools/needle_crow_side.py` 可重渲染这三张图。

- 模型面朝局部负 X，向上为 Z。骨架 `ARM_NeedleCrow` 的 `root` 负责整体移动，`spine` 控制身体俯仰，`head` 与 `jaw` 分别负责抬头和下喙。腿与脚爪分开控制。
- `L_wing` 和 `R_wing` 绕翼根镜像转动。左右飞羽、翼膜和尾羽各有 `Fan` 形态键，0 收拢、1 全展。制作新动作时同时处理形态键与骨骼关键帧。钢刺按物体的视口和渲染可见性切换。
- 实测爪底到头顶约 1.02149 Blender 单位，翼展约 4.08591。小红帽站立为 H 时，每模型单位换算为 0.45 × H ÷ 1.02149。平展宽度为 1.80 × H，较初版加宽 20%。
- 翼羽共用四种内嵌纹理，使用随羽片形变的 Vane UV。请用材质预览或渲染模式检查。第 35 帧双翼同步前扫，最外侧飞羽尖相对翼根向前约 1.05、向下约 1.04。请优先按横版轮廓判断角度。
- [上一版横版图](../../../exports/valley/needle_crow_v1/valley_35.png)和旧工程、脚本保存在同一备份目录。新旧特写取景宽度不同，比较尺寸时请以主角身高为准。

## 重建

在仓库根目录使用 Blender 5.2。以下命令只做小图验证，输出到 `exports/valley/needle_crow_proof`。去掉末尾的 `-- proof` 会重建本目录中的模型和五张图，手工调整过的工程请先另存。

```powershell
& 'D:\Install\blender\blender.exe' -b -t 6 --factory-startup --python-exit-code 7 -P tools/needle_crow.py -- proof
```
