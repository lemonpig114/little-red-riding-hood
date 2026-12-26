# 白花幽林 · 钢针刺猬

[Blender 工程](SteelHedgehog.blend)　[姿态图册](poses.html#guard)　[同尺度三姿对照](guard_compare.png)　[三姿原画](../steel_hedgehog_01.png)　[体型对照](../whiteflower_scale_01.png)　[战斗设计与接入](combat.md)

## 查看模型

Blender 5.2，打开后在时间轴选择标记，按 F12 查看 Cycles 材质和光照。工作视图默认隐藏辅助线，需要查看骨架和挂点时在视口右上角打开叠加层。时间轴为 24 fps 的姿态试片，各段之间留有回位帧，正式玩法的前摇和判定仍待调试。

| 帧 | 姿态 | 查看重点 |
| --- | --- | --- |
| 1 | [自然站姿](idle.png) · [斜前近景](portrait.png) | 低头嗅闻，额头、耳后和侧腹有一层深色粗毛埋住针根 |
| 10 | [警戒](alert.png) | 竖刺分开长短层，侧刺向后斜展，避开耳朵 |
| 17 → 19 | [压低](load.png) → [近身刺击](sting.png) | 背针快速张开，过渡硬毛同步竖起 |
| 35 → 39 → 42 | 张嘴 → [探头](bite.png) → 咬合 | 四掌保持落点，颈部前伸，头骨和下颌分开 |
| 59 → 65 → 72 | 压低 → 内收 → [贴地防御](guard.png) | 直接收成半椭圆形，头脚收起，下层短刺向两边撑地 |
| 80 → 82 → 92 | [防御蓄力](guard_load.png) → [防御中刺击](burst_ball.png) → 回防 | 上层针收紧后弹出，支撑点和重心高度保持稳定 |
| 92 → 98 → 104 | [收成圆球](ball.png) → 反向预摆 | 底部收拢后向后转 18°，仅用于滚撞起手 |
| 104 → 133 | 原地加速转一圈 | 保留原球形和 29 帧转角曲线。进入游戏后按路面位移驱动滚角 |

## 制作与接入

- 这是高精度离线渲染源文件。主角高 304 时，刺猬静止爪底至针尖 273.6，鼻到尾刺约 394.9。横版导出按本地单位乘 129.75 做初始标定，再用正交画面和落脚点复核。防御、蓄力、防御中刺击和滚动球形采用相同的正交机位和画幅。三姿对照从左到右依次为贴地防御、防御中刺击、滚动球形，从对应帧提取外层针丛和底毛，在同一地面上渲染。
- ARM_SteelHedgehog 共 20 根骨骼。root 位于滚心，spine_01、spine_02、neck、head 控制脊柱和头颈，jaw 控制咬合。左右耳可单独转动。四个 foot 直接跟随 root，确保探头时脚掌不继承小腿转动。Contact、Bite 和 Roll 空物体给出落足、口鼻和滚心。
- Blue steel 集合中共 612 根钢针和 1224 根深色底刺。背针由三段合批网格和三根独立长针组成。Loose 为基础形，Prickle、Press、Burst、Reach、Curl、Guard、Guard load、Guard burst、Roll 由形态键驱动。修改动作时连同 Fringe 的 Alarm 一起调整。
- Pin.01 至 Pin.03 可单独隐藏。Grip.01 至 Grip.03 通过顶点父子关系跟随对应长针第 4 圈（从零计，针身约 74%）。游戏内有一枚沿 Grip.02 投影方向单独绘制的可拔长针。
- [检查脚本](../../../tools/steel_hedgehog_check.py) 读取已保存的模型，复核权重、体型、脚掌位移、挂点、蜷缩覆盖、贴地与转角。在仓库根目录可运行以下命令。重建会重写同名工程和选中的图片，有手工修改时请先另存。

```powershell
$b = 'D:/Install/blender/blender.exe'
& $b -b --factory-startup -t 10 --python-exit-code 7 -P tools/steel_hedgehog.py -- idle portrait alert load sting bite guard guard_load burst_ball ball guard_compare
& $b -b --factory-startup -t 5 art/enemies/steel_hedgehog/SteelHedgehog.blend --python-exit-code 17 -P tools/steel_hedgehog_check.py
```

重建参数加 proof 可把测试输出放入 exports/valley/hedgehog_studies。此目录下 v1 保存修改前的低采样图，v2 保存第一次补入过渡毛的对照，before_low_guard 保存防御和滚动共用球形时的完整工程与脚本。
