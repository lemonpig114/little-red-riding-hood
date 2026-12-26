# 《小红帽》第一幕中景真实 3D 化改造与验收记录

对应委托：[docs/dawn_midground_brief.md](dawn_midground_brief.md) · 实机入口：[第一幕·通往外婆家的路.bat](../第一幕·通往外婆家的路.bat)

## 1. 范围划分与图层替换清单

严格遵循 `docs/midground_refs/01_forest.png` 与 `02_bridge_original.png` 的绘本构图和景别边界，逐层核对并移除了被替换的旧二维树林/山坡图层（关闭三维中景后不会在背后残留第二套二维树林）：

| 原图层 / 模块 | 原 z_index | 处理方式 | 原因与边界说明 |
|---|---:|---|---|
| `ford_bank.png` | -38 | **已完全替换为真实 3D（Layer 1）** | 对应 `01_forest.png` 亮白桦背后整片草坡、花带、深绿灌丛、右林粗干主枝、林缘岸坡及东岸林带，运行时隐藏旧图层。 |
| `ford2_downs.png` | -60 | **已完全替换为真实 3D（Layer 2）** | 对应 `01_forest.png` 更深一层树林、对岸河滩缓坡、外婆家红顶木屋、三棵老橡树、榛树篱笆、弯曲小径、木栅栏及东侧远山坡，运行时隐藏旧图层。 |
| `ford_copse.png` | -13 | **已完全替换为真实 3D（Layer 1）** | 花坡林下橡树与灌丛，已无缝接入花坡—白桦林连续 3D 地形，运行时隐藏旧图层。 |
| `grove_entry1/2` + `grove1/2` | -70 | **已替换为真实 3D 晨林（Layer 1 & 2）** | 森林入口、灰狼初遇与幽林中段可独立辨认的中景树干、树冠、灌丛与林下草坡；狼背后保留通透柔和的林间空地。 |
| `valley_sky` (`ford_clouds`) | -66 | 保留 2D 动态天空 | 动态日轮、双层云与九只飞鸟（远景天空，共用 `solar_clock.gd`）。 |
| `ford_hills.png` | -65 | 保留 2D 远山 | 退入大气的远山剪影与断栏远眺处的极远庄园/钟楼/沉眠湖色带。 |
| `grove_entry0` + `grove0` | -70 | 保留 2D 远林雾层 | 前段森林最远端仅读成色带与雾气的远林底色。 |
| `sky_air/village/field` + 羊群/风车 | -100 | 保留 2D 远村与动态牧场 | 保留 28 只吃草动画羊与转动风车；仅在篱笆外缘补充 3D 中景树丛与坡肩。 |
| `ford_backwater.gd` | -36 | 保留 2D 动态远水 | 夹在 Layer 2 远岸（`z=-58`）与 Layer 1 近林（`z=-34`）之间；关闭旧 `ford_bank` 贴图遮罩，由真实 3D 树干与枝隙直接自然遮挡河面。 |
| 近景亮白桦、苹果树、道路、路缘花草、四朵可摘花、石桥、小红帽、灰狼、旧石阶 | -18..+40 | 保留原 2D 前景与玩法 | 作为透视、尺度、遮挡与手绘水粉画风的基准；原碰撞、路线、采花、狼表演与鹿眠谷衔接全部不变。 |

## 2. 三维技术架构与水粉着色方案

- **统一三维世界与双层透明视口合成**：`godot_project/opening/midground/midground_3d.gd` 建立单个共享 `World3D`、单平行日光 `DirectionalLight3D` 与两台同步弱透视相机（`FOV_BASE = 22°`，道路平面距离 `D_ROAD = 27.7834 m`，`1 m = 100` 二维绘图单位）：
  - **Layer 2 远岸中景（`z_index = -58`）**：位于 `ford_hills` 之前、`ford_backwater` 之后，渲染深层树林、对岸河滩与外婆家三橡树缓坡（约 `z = -12.5 m` 自然形成 `0.69` 真实透视视差）。
  - **Layer 1 近林中景（`z_index = -34`）**：位于 `ford_backwater` 之前、近景白桦与石桥之后，渲染花坡、白桦林背后整片树林草坡花带及东岸林带（约 `z = -4.5 m` 自然形成 `0.86` 真实透视视差）。
  - 随 2D `Camera2D` 缩放同步光学调整 `FOV`，平移/跳跃/折返/T 传送/旧石阶支路均严格对齐，无双重视差偏移。
- **手绘水粉童话风格（杜绝低模/写实/塑料感）**：
  - 全部树干均采用有机弯曲样条+纵棱截面+外扩入土树根+不对称三维分叉主枝；树冠与灌木由内部暗色体核与多朝向曲面干刷叶团网格组成，并在 Blender 中将法线平滑传递自球顶包络面，形成大块可读的水粉明暗面与锯齿断边轮廓。
  - 自定义空间着色器（`godot_project/opening/midground/shaders/midground_*.gdshader`）：全哑光无塑料高光、物体空间锚定冷压水彩纸纹（`paper_grain.png`，移动镜头笔触不游走）、4 阶柔边水粉明暗分级、冷暖色阴影（绝不压成纯黑）、受光金边与树冠背光透光、随深度递增的柔和空气感、以及与 `breeze.gdshaderinc` 同步的低幅风摆（阴影同步随风轻摆）。
  - 晨光与黄昏共用同一套中性底色，由 `solar_clock.gd` / `daylight.gd` 的统一 3D 太阳方向 `view_to_sun` 与暮色进度实时驱动。
- **实时性能优化**：通过将 3D 噪声纸纹替换为单次 `paper_grain.png` 贴图采样、改用单张 `1536 px` 正交软阴影图、远/近透明子视口采用分层画家分辨率（`0.72×` / `0.85×`，关闭 MSAA）、非阴影投射面剔除、MultiMesh 实例化草花（`visibility_range_end = 46 m`）及全区常驻硬件视锥剔除消除跨段着色器编译卡顿，实机在 Intel Arc 核显上稳定 60 FPS。

## 3. 可编辑资产源与重建步骤

- **Blender 5.2 可编辑源文件**：
  - `art/dawn_midground_forest.blend`（花坡、白桦林 01_forest 核心林地、河岸林隙、东岸林带与 3D 簇草资产）
  - `art/dawn_midground_cottage.blend`（外婆家红顶木屋、三棵老橡树、榛树篱笆、弯曲小径、木栅栏与对岸连续缓坡）
  - `art/dawn_midground_early.blend`（森林入口、灰狼初遇晨林、断栏林缘及牧场外缘树丛）
- **脚本与运行时文件**：
  - 纹理生成：`tools/dawn_midground_textures.py` → `godot_project/opening/midground/textures/`
  - 建模导出：`tools/dawn_midground_forest.py`、`tools/dawn_midground_cottage.py`、`tools/dawn_midground_early.py` → `godot_project/opening/midground/assets/`
  - 运行时接入：`godot_project/opening/midground/midground_3d.gd`、`shaders/*.gdshader`，以及对 `dawn.gd`、`flower_hill.gd`、`crossing.gd`、`ford_backwater.gdshader`、`grove_entry.gd`、`spur.gd` 的最小接入。
- **一键重建命令（仓库根目录 PowerShell）**：

```powershell
$b = 'D:\Install\blender\blender.exe'
$g = (Get-Content -Encoding utf8 godot_path.txt -Raw).Trim() -replace '\.exe$', '_console.exe'

py tools/dawn_midground_textures.py
& $b -b --factory-startup --python-exit-code 17 -P tools/dawn_midground_forest.py
& $b -b --factory-startup --python-exit-code 17 -P tools/dawn_midground_cottage.py
& $b -b --factory-startup --python-exit-code 17 -P tools/dawn_midground_early.py
& $g --headless --path godot_project --import
```

## 4. 实机验证、性能对比与交付证据

- **对照拼图与三维证据（`exports/dawn/midground/sheets/` 及原始无损帧 `exports/dawn/midground/final/`）**：
  - `01_compare_forest_full.jpg`：**主展示图**，`01_forest.png` 同机位改前/改后全幅对照。
  - `02_forest_25pct_and_100pct_detail.jpg`：25% 缩略图明暗重心核对 + 100% 林下根部/灌丛/花草细节裁切。
  - `03_forest_3d_proofs.jpg`：林地 3D 证据八连图（隐藏近景白桦全貌、关闭 3D 无重复旧林验证、左/右偏转 20°、灰模、GPU 线框、物体分色、线性深度）。
  - `04_compare_bridge_cottage.jpg` & `05_cottage_3d_proofs.jpg`：桥心外婆家与三棵橡树同机位对照 + 完整八连三维证据。
  - `06_compare_route_second_half.jpg` & `07_compare_route_first_half.jpg`：初见河水、东桥头、东岸终点、花坡、森林入口、灰狼初遇、断栏远眺、风车牧场全路段对照。
  - `08_lighting_angles_and_calibration.jpg`：林地与外婆家同机位晨光/夕照双角度变光、3 米直杆投影校准与暮色折返不变向验证（`sun_dot = 1.000000`）。
- **实机连续录像**：`exports/dawn/midground/act1_midground_3d_tour.mp4`（1280×720 / 30 FPS / 22.20 秒 / 666 帧 / 25.9 MiB，真实 Vulkan 实机录制：白桦林走、停、跳、树隙见河水、过桥观外婆家与三橡树、东桥头折返暮色桥景）。
- **原入口实测**：已验证通过 `第一幕·通往外婆家的路.bat`（`tools/launch_godot.ps1 -Mode dawn`）直接秒开 `res://opening/dawn.tscn`（退出码 `0`，无重复导入）。
- **同规格性能跑分**（本机 Intel Arc Graphics / Godot 4.4.1 Vulkan Forward+ / 1280×720 / 家门步行至 `x=23650`，采样 `x=15100..23650` 连续 1,826 帧，默认 VSync）：

| 版本 | 样本帧 | 平均帧耗 | P50 / P95 / P99 | 最大峰值 | >33ms 卡顿帧 | 平均 / 峰值 Draw | 纹理显存 |
|---|---:|---:|---:|---:|---:|---:|---:|
| 改造前（纯 2D 基线） | 1,826 | 16.670 ms | 16.657 / 17.894 / 18.683 ms | 21.508 ms | — | 148.6 / 264 | 1213.29 MiB |
| 改造后（优化前初版 3D） | 684 | 48.169 ms | 33.427 / 136.287 / 197.737 ms | 1288.838 ms | 344 | 164.6 / 294 | 1366.96 MiB |
| **改造后（最终优化版 3D）** | **1,826** | **16.669 ms** | **16.669 / 17.074 / 17.392 ms** | **19.616 ms** | **0** | **165.4 / 283** | **1289.24 MiB** |

- **功能与玩法回归（全部 PASS，零脚本错误）**：
  - `res://opening/fork_check.gd -- straight`：直走至 `x=23650`（142.30s），`errors=[]`。
  - `res://opening/fork_check.gd -- pick`：采全四朵花至 `x=23650`（145.70s，picked=4），`errors=[]`。
  - `res://opening/spur_check.gd -- normal`：断栏旧石阶往返鹿眠谷荆棘两次再走大路采花至 `x=23650`，`errors=[]`。
  - `exports/dawn/solar/check.gd`：11 站点太阳角度、折返、跳跃与 T 面板控制全部通过（`solar checks passed`）。
  - 已知既有提示：测试脚本退出时偶见既有 `ObjectDB instances leaked at exit` 引擎清理提示，非本次改造引入；打包版及超宽屏尚未单独实测。

## 5. 2026-12-18 纵深、草甸与实测河岸精修（对应 [docs/neno_riverbank.md](neno_riverbank.md)）

- **水系测绘接口对齐（只读直引 `tools/dawn_fluvial.py`）**：
  - `tools/dawn_midground_forest.py` 与 `tools/dawn_midground_cottage.py` 直接 `from dawn_fluvial import MEAN, survey, limits, bed`（桥轴 `X = 216.00 m`，`MEAN = -2.92 m`，零复制控制点）。
  - 岸线两侧加密至 `0.18–0.20 m` 网格步长：`gap <= 0` 沉至 `min(MEAN - 0.22, bed(u,d) - 0.08)` 以下，消除旧版 `-2.95` 平台；`0..1.2 m` 保持垂向重叠并贴合 `bed(u,d) - 0.06`；`1.2..3.8 m` 平滑过渡为泥/浅砾/苔草并自然汇入草甸。
  - **直接 GLB 顶点抽检结果**：
    - `forest_near_woods_terrain.glb`（3,738 顶点）：`subwater_violations = 0`（`max_margin = -0.0400 m`），210 个岸线样本最大高程误差 `0.0000 m`。
    - `forest_near_east_terrain.glb`（3,948 顶点）：`subwater_violations = 0`（`max_margin = -0.0400 m`），210 个岸线样本最大高程误差 `0.0000 m`。
    - `cottage_far_terrain.glb`（21,583 顶点，延伸至 `X = 182..268 m, d = 4.5..52.0 m` 沿西弯河道展开远岸）：`subwater_violations = 0`（`max_margin = -0.0400 m`），948 个岸线样本最大高程误差 `0.0000 m`。
    - 全场景 3,035 株散点（`forest` 2,161 / `cottage` 225 / `early` 649）：零落水/悬空（最小岸距 `1.47 m`）。
- **外婆家纵深、远岸金色草甸与早段/花坡精修**：
  - 外婆家与三橡树/低矮榛篱/木栅栏整组后退至 `(X=223.90, d=23.20, Z=3.62)`（横移视差 `0.688 → 0.545`），桥心房屋投影宽度 `130 → 98 px`（`-24.6%`），三橡树高度 `276 → 208 px`（相对基脚 `-24.6%`，`top_y = 103`），落日右侧留出宽阔天光空隙；`cottage_atlas.png` 柔化瓦缝/窗/烟囱高频反差，凸显温暖浅色正面墙与红瓦屋脊；远岸恢复至少两道错落金色缓坡，移除密集灌木墙与直通桥面的小径。
  - 早段（`tools/dawn_midground_early.py`）消除森林入口浅绿荧光平面，增加坡面微起伏、树根土包/凹陷与苔土接触色、成簇长短草岛/碎叶与稀疏野花，保留小红帽与灰狼轮廓呼吸的安静背景区；花坡改暖橄榄金绿并衔接脚下草沿，保留林下冷暖分区；同时在 `x19240` 初见河水与 `x19100–20900` 西岸平顺收坡以展示 3D 河水窗口。
- **三联对照、连续步行与同屏性能验证**：
  - 新增原版 2D / 改前 3D / 改后 3D 三联对照图：`exports/dawn/midground/sheets/09_riverbank_3way_compare.jpg`、`10_early_and_flowerhill_3way.jpg`，以及连续步行 `x=18100 → 23650 → 折返` 缩放抽帧 `11_continuous_walk_and_return.jpg`（原有 `01–08` 拼图亦同步刷新）。
  - 与新 3D 河水同屏运行 Vulkan 1280×720 连续 1,826 帧基准：`avg_ms = 16.669 ms`、`P50 = 16.672 ms`、`P95 = 17.516 ms`、`P99 = 18.224 ms`、`max = 20.027 ms`、`spikes33 = 0`、`avg_draws = 184.8`、`peak_draws = 304`、`tex_mib = 1309.29 MiB`。
  - 回归验证全通过：`exports/dawn/solar/check.gd`、`fork_check.gd -- straight` / `pick`、`spur_check.gd -- normal` 均退出码 `0`、`errors=[]`。
