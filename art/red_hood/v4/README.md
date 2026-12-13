# 小红帽 V4 转台

双击项目根目录的 `小红帽美术对比.bat`。V 会依次切换左侧的 2D 骨骼、V3、V2 和 V1。右侧固定为 V4。Z 在脸、上身、双手和全身之间切换。E 保持闭眼或恢复自动眨眼，H 切换两组手势。C、L 控制披风和外裙。拖动旋转，空格切换游戏尺寸，P 暂停。

- `turntable.mp4` 是 Godot 实时着色效果的双镜头预览。对比图以 `study_` 开头。其余 PNG 是 Blender 材质预览。
- `RedHood_v4.blend` 保留分件，默认松手。切换手势时只显示 OpenHands 或 Fists 其中一组。修改前可另存一份，重建会写入同名 V4 输出。
- `build.py` 从 V3 的 blend 读取服装、头发和手，重建面部和颈部，再统一调整站姿。GLB 的材质由展示场景分配。面部 UV 横向整数部分依次为脸、耳和颈，顶点绿色通道表示原画覆盖权重。
- 眼睛以原画中无遮挡的近侧眼为基础，左右镜像，半闭和闭眼使用原画分层。表情、发梢、呼吸和身体微动由 Godot 着色器驱动。当前版本用于观察造型，未绑定战斗动作骨骼。

## 重建

在项目根目录使用 Blender 5.2 和 Godot 4.4.1。下面的最后两条命令分别生成对照图和运行交互测试。

```powershell
blender --factory-startup -b --python-exit-code 1 -P art/red_hood/v4/build.py -- final
godot --path godot_project --minimized --import
godot --path godot_project --windowed --resolution 1600x900 --fixed-fps 60 res://scenes/red_hood_study.tscn -- --capture-study
godot --path godot_project --windowed --resolution 1280x720 --script res://tests/red_hood_study_check.gd --quit-after 100
```

如需重新渲染双镜头，在已有的空文件夹中输出 JPEG 序列，再用 FFmpeg 以 30 fps 编码。

```powershell
$frames = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid().ToString()))
godot --path godot_project --windowed --resolution 1600x900 --fixed-fps 30 --script "$pwd\art\red_hood\v4\turntable.gd" -- $frames.FullName
ffmpeg -n -framerate 30 -i (Join-Path $frames.FullName '%04d.jpg') -c:v libx264 -crf 17 -pix_fmt yuv420p -an -movflags +faststart art/red_hood/v4/turntable.mp4
```
