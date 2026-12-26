# 第一幕：从牧场走进白桦林

入口仍为仓库根目录的 `第一幕·通往外婆家的路.bat`（`opening/dawn.tscn`）。原来起雾一样的重影，是入口用的旧森林整组淡入叠上贴图内淡入。现在入口独用三张有实体轮廓的画片；相机走到哪就看到哪，不以进度或时间改变整组透明度。

- **远林线**沿坡从右抬高，压掉远村和偏低的牧场背景，原来的天空从树冠和山脊缺口透过。没有把远山、羊群或风车重复画进新素材。
- **中坡肩**从低处先挡牧草与羊群，再用坡脊、灌木以及有根的疏树分开层次。风车塔和叶仍是原远景里一起运动的同一件东西，随原白桦和新增林缘树前后被挡住。
- **近处林脚**保留现有白桦的框景，较快掠过的两组淡灰树干与坡下叶簇提供深度。狼所在的既有高径没动；耳尖、背线和口鼻后方留的是较安静的浅暖林侧，不用白桦干或高光切过狼脸。
- 新图右侧到林深处接回旧森林；不用全屏暗角、模糊、时间淡变或切镜。旧 `grove.gd` 与 `grove0/1/2.png` 没改，花坡末尾仍调用原回林实例。当前有多个不同速度的视差层；同一实体在回走时沿原位置重现，但动画和对白不会被视觉层倒放。

## 重建

在仓库根目录，用有 NumPy 和 Pillow 的 Python：

```powershell
py tools/dawn_grove_entry.py
$g = 'D:\Install\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe'
& $g --path godot_project --headless --editor --import
```

生成器仅写 `godot_project/opening/art/grove_entry0.png`、`grove_entry1.png`、`grove_entry2.png`。依赖同目录已有的三张旧林景作拼接边；不必运行会改写旧林景的 `tools/dawn_grove.py`。看纯剪影可加 `--outline --output exports/dawn/grove_transition/outline_preview`，不写游戏图。运行时 `opening/grove_entry.gd` 的画片偏移与 `LEFT`、`SEAM` 一起维护。场景入口延续 `stranger.gd` 分批载入：旧林继续可用于花坡，场景贴图在玩家出家门后提前开始载入（x=240），每次仍只上传一个；狼动作帧保持原 x=1400 门槛。

## 复测和证据

```powershell
$f = Join-Path (Get-Location) 'tools\dawn_grove_check.gd'
& $g --path godot_project --windowed --resolution 1280x720 --disable-render-loop --fixed-fps 60 --audio-driver Dummy --script $f -- final interactive
& $g --path godot_project --windowed --resolution 1280x720 --disable-render-loop --fixed-fps 60 --audio-driver Dummy --script $f -- final pick
```

证据在 `exports/dawn/grove_transition/`。视频 `01_Grove_Transition.mp4` 为 12.10 秒、1280×720、30 fps 的连续实机，保留游戏音轨；从牧场最后一眺走至狼高径；`02_Before_After.jpg` 对照相同位置和同一原相机。初遇狼单帧是 `03_Wolf_Reveal.jpg`，同坡位回走对照是 `04_Same_Slope_Return.jpg`。旧版原始从家门起录的素材和截取版仍在。新截图及测试日志均为此目录内的独立文件，不覆盖已有参考图。固定帧率仅验画面、路线和动作，不作为实时性能结论。


### 实机结果

- 从家门原路走到 x8671，旧版和新版记录的 13 个同位点（含 x6760、7020、7390、7810、8060、8390）角色位置、相机位置/缩放和模拟时间一致。x5280 风车塔和叶仍完整；到坡顶右侧已见林线，下坡 x7390 换成带厚度的遮挡，不再把牧场和林干淡叠在一起。最初看狼时左侧仍有可透视的林隙，走近后风车、羊群和村屋都退出视野。
- 加速脚本里林景分别在玩家 x4675.13（回走测试）和 x4773.61（采花测试）就绪；录制跑里就绪坐标 x403.56，不带固定帧率参数的正常窗口跑里为 x394.12。Shift 慢走、停两次、倒回和再前进通过。初停 x7038.34，回走 x7038.72；相机 x 差 0.51，原林隙在同一处重现。详见 `ready_interactive.log`。
- Vulkan 实测继续走过断栏、狼越栏、四处提示与采花、回林至 x19490（`ready_pick.log`）；同入口无头直行也到 x19490、0 朵（`final_straight.log`）。返林的图看 `final/pick/x18870.png`，仍是原森林，没有风车或羊群。初遇后到同行段的画片接缝也另在 x9100–11419 抽查。
- 仍有旧的 ObjectDB 退出清理警告，未见本项新增的脚本错误。未做独立实时帧时或其他窗口比例的基准测试。仅作备查的录制前迭代日志不作为最终验收记录。
