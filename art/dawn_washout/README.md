# 第一幕 · 牧场倒木

最终选用 **Blender 几何 + ImageGen 薄层色纹**。左岸留风折斜茬、撕开的木芯和卷皮，右岸用更低、更细的旧枝杈搭在泥唇。浅色木芯只出现在断口，正面留一块安静的木色给枝眼。土屑、倒伏叶和小片的接触阴影只在支点，苔藓只在背湿侧。资产不含牧场背景。

## 编辑和重建

- 模型：[`../dawn_washout.blend`](../dawn_washout.blend)。树皮壳、两端木芯、卷皮、枝眼、压岸细节均可独立编辑。GAME 相机是导出相机；CHECK 是斜视检查相机。用于帮助判断接地的局部泥点和小片阴影在 03 集合里，斜视对照不显示它们。
- 程序源：[`../../tools/dawn_washout.py`](../../tools/dawn_washout.py)。在仓库根目录用 Blender 5.2：
  ```powershell
  & 'D:\Install\blender\blender.exe' -b -t 8 --python-exit-code 17 -P tools/dawn_washout.py
  ```
  这是从生成脚本重建，会替换当前 `.blend` 和游戏 PNG。有手工编辑时，直接从已编辑的 Blend 用 GAME 相机导出 RGBA，不要先重新运行生成器。
- 加 `-- --evidence` 同时烘焙纯 Blender / 混合材质和斜视。做只读对比时再加 `--preview`，不写游戏 PNG 或 Blend。单看结构可用 `-- --blockout`。
- 最终工作贴图：`bark_uv.png`、`fracture_uv.png`，已打包进 Blend，未打包时也有相对路径。原始 `bark_raw.png`、`fracture_raw.png` 为两次 ImageGen 原图；实际输入见 [imagegen_prompts.md](imagegen_prompts.md)。`py art/dawn_washout/prepare_textures.py`（Pillow、NumPy）可选，仅在要重做 UV 工作图时运行。树皮枝眼在 UV 中注册到真实枝领；裂面贴图分别混入边材和心材。生成图不作为轮廓、场景光、法线或阴影；体积、光照和支点仍由几何与灯光决定。
- `tools/dawn_highland.py` 保留旧 Washout 集合与白桦、观石生成流程；只要独立脚本存在，其旧导出分支就不再写游戏用 `washout.png`。不要用旧 `--wood` 重建本资产。

## Godot 接口和复测

仍导出 `godot_project/opening/art/washout.png`，RGBA **1200 × 450**，游戏相机正交宽 8 单位。第一幕 `opening/dawn.tscn` 的贴图位置 `(4870,-95)`、缩放 `2/3`、单向平台 `x=4910..5630, y=55` 和 `painted.gdshader` 均不变。截图近景只在测试脚本里临时调整机位。

```powershell
$g = 'D:\Install\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe'
& $g --path godot_project --headless --editor --import
& $g --path godot_project --windowed --resolution 1280x720 --disable-render-loop --fixed-fps 60 --audio-driver Dummy --script (Join-Path (Get-Location) 'tools\dawn_washout_check.gd') -- motion
```

实机证据都在 `exports/dawn/washout_refine/`，不会覆盖原 `wood4670.png`、`wood5280.png`。按顺序看 `20_approach.png`／`21_left_landing.png`／`22_middle_panorama.png`／`23_right.png`／`24_ditch.png`；近景 `26_close.png`，同机位材质比对 `27_material_compare.png`，Blender 斜视 `12_oblique.png`。与实机同尺寸的采样帧为 `30_motion_*.png`。详见同目录 `check-vulkan.log`。


全跨度（alpha > 0.74）贴图顶缘相对平台最大偏差 **1.33 游戏像素**，粗端、中部、细端实测靴底与图像顶缘绝对偏差分别 **0.07、1.27、0.60 像素**。正常跳上、从细端下到右岸均踩实；无需跳跃的沟底路线脚底 y=189.93，也正常走上右岸。以同机位纯材质版为底，混合版保留小红帽的颜色焦点，让粗粒木纹变成较安静的长纤维，并与枝结合在一起，因此采用混合版。

近景中竖起并盖住倒木的几簇大草，是第一幕已有的前景草层（草会盖到木头上），不是倒木贴图。本资产只在两岸压几根短叶，右侧背阴处有贴皮小苔斑，木面中央没有另加草。未改共享草层。检查了原游戏缩放的连续取样；固定帧率验收不是实时帧率测试。Godot 退出保留了原有 ObjectDB 清理警告。
