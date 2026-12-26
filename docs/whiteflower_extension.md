# 白花坡东段延长记录

这轮把白花坡从 `x=114m` 的东门继续延长到 `x=162m`，与根盘口共用 `x=162m` 的地形剖面。Blender 源文件是 [`art/whiteflower_pass.blend`](../art/whiteflower_pass.blend)，导出的场景在 [`godot_project/valley/grove/whiteflower_pass_bg.glb`](../godot_project/valley/grove/whiteflower_pass_bg.glb) 和 [`godot_project/valley/grove/whiteflower_pass_fg.glb`](../godot_project/valley/grove/whiteflower_pass_fg.glb)。

## 场景构造

- Hermite 地形经过凹地、白花坡脊、下层林道，最后压到 `z=5.28m`，与根盘口的接缝没有重复面。
- 下层路线保持连续可走。上层路线由四段有苔的断橡木平台组成，平台落差依次为 9.70m、10.85m、9.85m、7.45m。每段都支持跳上和按下穿回下层路线。
- 断橡木使用连续弯曲截面从树干长出，断面加裸露心材、少量菌托和向下的幼根。左右两棵树使用不同的活枝、断枝形态，避免镜像重复。
- 前景土坡加入内嵌的非步行石块、碎石、铜色落叶和沿岸根须。根须沿前景坡面取样，不再以圆盘形石块悬浮在泥坡外。
- 白花采用近景花茎、中景花带和远景六角花冠三个细节等级。东段狼迹增加压倒花茎和深色泥痕，花带在路心、树脚和根盘处留出湿土空隙。
- 东段的橡木、白桦、蕨、灌木和花朵都在 Blender 中生成，再按空间格切成 GLB。Godot 只负责材质、相机和角色碰撞。

## 实景参考

参考照片保存在 [`exports/valley/whiteflower_pass/refs`](../exports/valley/whiteflower_pass/refs)，出处、作者和许可见 [`manifest.json`](../exports/valley/whiteflower_pass/refs/manifest.json)。

- `ref06_anemone_slope_backlight.jpg` 和 `ref07_anemone_footway.jpg` 用于白花在斜坡受光带中的错落聚集、倒木横切花坡和花带间的深色落叶。
- `ref05_wistman_boulders.jpg` 用于扭曲古橡、岩石上的厚苔、根抱石和不对称断枝。
- `ref10_undercut_roots_wharfe.jpg` 与 `ref09_riverbank_path_roots.jpg` 用于被水掏空的岸唇、裸根网和根下暗色土层。
- `ref12_morning_light.jpg` 与 `ref13_morning_light.jpg` 用于树冠缺口的暖色晨光和路面冷暖对比。

项目只使用这些照片作为构图和生态形态的参考，没有把照片像素打包进游戏。

## 测试

构建命令是

```powershell
& 'D:/Install/blender/blender.exe' -b --factory-startup --python-exit-code 17 -P tools/whiteflower_pass.py
```

东段实机检查命令是

```powershell
Godot_v4.4.1-stable_win64_console.exe --path godot_project --headless --fixed-fps 60 --script ../tools/whiteflower_east_check.gd -- routes
Godot_v4.4.1-stable_win64_console.exe --path godot_project --windowed --position -3500,-2500 --resolution 1280x720 --fixed-fps 60 --script ../tools/whiteflower_east_check.gd -- survey three
```

第三轮结果如下。

- 下层路线 `x=107.50m ↔ 160.40m` 双向走通，最大贴地误差 2.13px，最大相机步长 12.79px。
- 四段高台双向跳跃 8 次全部落稳，四次下穿全部回到下层路线。
- 18 个镜头注册误差不超过 0.001px。稳定帧耗约 15.9–16.9ms，东段镜头最高约 228k 图元、423 draw calls。
- Godot 导入会报告两个已知的 dummy `texture_2d_get` 空纹理提示，正式 Vulkan 运行和路线检查没有运行时错误。退出时有现有 CanvasItem/ObjectDB 资源泄漏警告，不影响路线结果。

测试截图在 [`exports/valley/whiteflower_east/three`](../exports/valley/whiteflower_east/three)。
