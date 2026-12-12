# 小红帽 V2 · 服装对照

运行项目根目录的 `小红帽美术对比.bat`。左侧默认显示 2D 骨骼，右侧是 V2。按 V 将左侧换成同角度的 V1。按 C 依次查看双层披风、短肩披、无披风，按 L 开关深色外裙。两键可以组合使用。

拖动鼠标旋转，按 1、2、3 切到正面、40°、78°。空格切换游戏尺寸，B 切换背景，P 暂停。

## 模型和材质

- `RedHood_v2.blend` 按集合保存各个零件，贴图已打包。脸部网格与头发沿用 V1。
- `godot_project/assets/character/red_hood_v2.glb` 保留 12 组网格。Godot 用网格名称分配材质和控制可见性。着色器从原画 `正面.png` 取色，UV 横向的整数部分区分面料、皮肤和暗面，顶点颜色记录褶皱明暗。单独打开 GLB 不会显示游戏内的材质。
- 当前是展示模型。衣摆和呼吸用着色器驱动，尚未绑定动作骨骼，也没有布料碰撞模拟。

## 重建预览

在仓库根目录用 Blender 5.2 和 Godot 4.4.1 执行。生成脚本会重新写入此目录的 Blender 预览，带 `final` 时也会重新生成 V2 的 blend 和 GLB。手工编辑的模型应另存为其他文件名。

```powershell
blender --factory-startup -b --python-exit-code 1 -P art/red_hood/v2/build.py -- final
godot --path godot_project --minimized --import
godot --path godot_project --windowed --resolution 1600x900 --fixed-fps 60 res://scenes/red_hood_study.tscn -- --capture-study
godot --path godot_project --windowed --resolution 1280x720 --script res://tests/red_hood_study_check.gd --quit-after 80
```

`study_*.png` 是 Godot 对比截图。其余三张 PNG 为 Blender 转台预览。
