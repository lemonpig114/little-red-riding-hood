# 第一幕 · 花坡、林缘与上游车桥

2026-12-17 实机接入。[原始委托](dawn_crossing_brief.md) · [第一幕文本](opening_story.md) · [实机原声](../exports/dawn/upper_ford/01_Upper_Ford.mp4) · [三处前后对照](../exports/dawn/upper_ford/02_before_after.jpg)

本页为首次接入留档。[现行制作与验收](dawn_crossing_rework_integration.md)。第二轮已取消第一幕 R 重演；本页中首轮的旧 R 回归仅是历史记录。

从根目录双击 **第一幕·通往外婆家的路.bat**。按 D 从家门沿大路走，在断栏听完狼与小红帽的对话。越过花坡继续向右，不必采花。大约第 135 秒到桥心；松开键就可以停下看屋顶。A 回走，Shift 慢走，空格跳跃，E 采花或从断栏走旧驿道。需要清晨时关闭窗口后重新启动，R 无操作。没有新增操作、剧情停顿或碰撞，终点仍在东岸 x23650。

## 看哪几秒

[87.23 秒原声片](../exports/dawn/upper_ford/01_Upper_Ford.mp4) 取自一次从开局出发的连续实机。开头能看见断栏外的老屋，随后镜头随人走。片内不切镜、不改速、不插帧。手动启动的游戏不读这段录像。

|片内时间|看什么|
|---|---|
|00:04–00:13|两次停在花坡。看树脚的暗部和灌木；小红帽回头时，花带沿着地势从树后穿出来。|
|00:20–00:33|在林间与最后一组白桦处停下、慢走、起跳。先露暖天和一线河湾，再见桥灯。|
|00:35–00:41|西岸。土路上的车辙穿过半埋的铺石，路肩到前沿的交接位置各不相同。|
|00:43–00:46|桥心。穿过门前树篱的窄径、橡树与屋脊都落在对岸的缓坡上。|
|00:49–00:56|东岸。桥翼墙收进坡下，湿岸有水面、石脚与芦苇的前后遮挡。|
|00:57–01:27|在终点转身，沿同一座桥回到花坡，保留暮色。|

## 取舍：先让石桥能遮光，再画出它受光的样子

[首轮西岸小样](../exports/dawn/upper_ford/study/west_ab.png) · [最终同帧 A/B 与放大](../exports/dawn/upper_ford/04_bridge_AB.png) · [斜侧与分层](../exports/dawn/upper_ford/05_work_view.jpg) · [原尺寸斜侧](../exports/dawn/upper_ford/bake/oblique.png)

最能区分两版的是灯脚和洞口。A 把手绘贴图分进三档柔和明暗。缩小时轮廓干净，但明暗相近的台座和地面连成一块，拱下读起来像一面棕色石墙。B 将受光、接触暗部、投影与深度分开处理。灯柱的短影压在石面上，翼墙回折处只留一截金边；洞内偏冷，拱腹最暗，水面仍能接进洞口。选 **B**。放大看，砌缝有宽窄，朝阳的棱也不全发亮。保留了原人物的笔触和明度。

- [可编辑模型](../art/dawn_crossing.blend) 在 Blender 5.2 LTS 重开验证：1,279 个网格、66 个材质、4 张内嵌画材、一个太阳、两架相机、十路输出。网格校验未改动任何一个网格。GAME 相机正交宽 32，一单位对应 100 游戏绘图单位，横向偏角约 7.3°，用相机滚转校平可走轴；WORK 相机看两面翼墙和灯座。渲染 4800 × 1680 后登记到 3200 × 1120，左上世界坐标 (20000,−420)，桥心脚下 (21600,14)。
- 模型做了前后拱圈、31 块分楔的拱圈石、向洞口张开的拱腹、错缝拱肩、路面和边石、斜向收进土里的翼墙、柱脚和铁箍、灯罩和玻璃、两岸不同剖面与浅水承影床。画材沿各个构件的局部坐标铺设，不在屏幕上加纸纹。工作镜头中灰色水床只用于接收投影。
- 画材是脚本生成的干笔纹理。Cycles 输出固有色、直射、环境光遮蔽、深度、法线、位置、材质号、图层号、彩色底片与透明度。用暖日光与冷天光的色差从直射里估算可见日照，再拿表面法线的理论受光减去它，得到投影遮罩。投影并非额外手画的黑边。分层合成时补土、砂砾、旧车辙、苔色、冷反光与少量断边。远坡、天空、花野和水光另画。
- 在 Godot 原场景 x21040 暂停同一次物理状态，只在外部测试脚本中交换六张注册图层。A、B 的人物位置 (21040.89,13.93)、相机 (21176.48,−150.87)、缩放 0.929788、光色、树与地面都相同。[A 原帧](../exports/dawn/upper_ford/print/finish_A.png) · [B 原帧](../exports/dawn/upper_ford/print/finish_B.png)。

## 现场定位与改法

### 树脚和花坡

先在旧场景逐层隐藏，[旧版记录](../exports/dawn/upper_ford/before_layers.log) 和 [拆层图](../exports/dawn/upper_ford/isolation.jpg) 保留。去掉 fork_copse 后，树干和被擦淡的叶团一起消失。该画层本身在 x16380 列的最大 Alpha 已只有 102/255，x16419 剩 7/255。原 fork_drift 花带又沿固定深度范围撒花。x16430 附近另一套回程林子的整组透明度约为 0.264，且源图也带入场渐变。这几件事叠在一起，不能只延长淡出的距离。

现在弯曲树干、根部、压在坡面的阴影、前后小灌木在同一张 ford_copse 上，以世界坐标移动。树后是另一层完整起伏的花田；花丛按坡脊、坡腹分组，疏处能看见下一道坡。走进林子，近处白桦与一段有厚度的坡肩先收住视线，树隙渐暖，地平线和河道没有第二套轮廓浮进来。

### 两端接缝和水线

原版 fork_lane1 的最后一列 x20759 还有 798 个不透明像素，下一列整幅消失；东侧 x22600 是另一张图的起点，旧桥岸与东路的半透明边缘也曾叠在一起。新模型覆盖这两条旧裁线，路面后沿、磨亮的车辙、前沿、土层和翼墙按不同轮廓交接。东岸更长、更低，有一小块冲刷后的湿土，没有翻转复制西岸。

实际接图改在 **x20233 和 x23012**。生成时先将原路面的两段外缘逐像素登记到新岸，再向里面渐次露出埋石。运行时只裁掉已替换的路段。对两个接点各取 33 列 × 863 行比对，Alpha 和全不透明部分的 RGB 最大差值都为 0。原路面纹理不被改写。

[六层位置](../godot_project/opening/ford_plates.gd)：水面 z−10、拱腹 z−8、桥后栏杆 z−7、桥体 z−6、西岸和东岸各 z−5。较远层在被遮处向内压两三个像素，避免线性采样露出白缝。十张新纹理启用 mipmap 与透明边修正。草叶和芦苇共用一个三角网格、一个随时间推进的风场；根坐标写在每个顶点的 UV，风量按离根高度的平方增长。水光只加在水面层，越入桥洞越弱。静物没有跟随草风移动的着色器。

### 两次眺望与时段

[双眺与屋顶近裁](../exports/dawn/upper_ford/03_two_views.png) · [首眺原帧](../exports/dawn/upper_ford/print/vista.png) · [桥心原帧](../exports/dawn/upper_ford/print/x21600.png) · [行走顺序](../exports/dawn/upper_ford/07_route.jpg)

最远的 ford_vale 延用原 fork_bank 的断栏构图，屋脚在画内 (1313,597)。桥上回望时，第二个视角把屋脚放在 ford_downs 的 (4510,492)。两处复用同一组橡树的偏移、比例与房屋朝向。桥上的墙、檐底、窗洞先压低反差；夕阳在画面左边，杏金色只落在屋脊和零星朝阳叶缘，长瓦面偏铜红，背侧偏红紫。房子、三棵树、篱笆和坡道都在同一张远坡上，不会追着屏幕移动。没有叠加第二盏全屏夕照。

三层长卷相对镜头横向位移的比例依次为 0.43、0.69、0.86。断栏前的首次眺望仍按原节奏打开；相机 x13250 以后，这三层全程实显。旧的回程林组件和夕景全幅渐显都退出这一段。时段单独读取当前行程的 furthest；回走不降，新开进程初始化。支路自己的画布承接同一光色。明暗变化不切人物、碰撞、篮子或相机。

## 重建

仓库根目录用 PowerShell 执行。这里实测 Godot 4.4.1、Blender 5.2 LTS、Python 3.13、NumPy、Pillow、FFmpeg。只想玩不必安装 Blender、Python 或 FFmpeg，入口直接使用已生成的 PNG。将下面的 Blender 路径替换成自己的安装位置。脚本里用的双斜杠相对路径从 .blend 所在的 art 目录算起。

~~~powershell
$b = 'D:\Install\blender\blender.exe'
$g = (Get-Content -Encoding utf8 godot_path.txt -Raw).Trim() -replace '\.exe$', '_console.exe'
$o = Join-Path (Get-Location) 'exports/dawn/upper_ford'
$qa = Join-Path (Get-Location) 'tools/dawn_crossing_check.gd'

# 复用手工修改过的现有 .blend：只重渲染，不重建几何。
& $b -b 'art/dawn_crossing.blend' -t 10 --python-exit-code 17 -P tools/dawn_span.py -- --edited --view
py tools/dawn_span_grade.py
py tools/dawn_riverside.py
& $g --headless --path godot_project --import
~~~

如要**从零重建模型**，先另存已有手工修改。用以下两句替换上面第一条 Blender 命令。这会重写 art/dawn_crossing.blend 和四张画材。只改树林时直接运行 `py tools/dawn_riverside.py bank copse`；只改河湾或屋顶用 `py tools/dawn_riverside.py downs`。这几种情况都不用重新生成角色、旧驿道或其他区域。

~~~powershell
py tools/dawn_patinas.py
& $b -b --factory-startup -t 10 --python-exit-code 17 -P tools/dawn_span.py -- --view
~~~

1. dawn_patinas.py 生成石灰岩、草甸、橡木、褐土四张画材。dawn_span.py 构建或读取模型，保留相机与灯，输出分层 EXR 和便于复合的浮点 NPY。
2. dawn_span_grade.py 读取分层及原有 fork_lane1.png、east_lane.png，输出 A/B 样段与最终 B 的六张裁片和 ford_plates.gd。可给 Blender 脚本再传 `--draft`，然后 `py tools/dawn_span_grade.py --study` 做快速样段。`--study` 或 `--images-only` 不更新实机贴图。实机比较时在 `compare` 后追加 `study` 可读小样目录。
3. dawn_riverside.py 复用 dawn_fork.py、dawn_grove.py 中的绘制函数和 fork_bank.png、fork_field.png，单独生成 ford_vale、ford_downs、ford_bank、ford_copse。新图都在 godot_project/opening/art/ford_*.png。旧 dawn_crossing.py 不生成这些文件；不要为了更新新桥批量重跑旧脚本。若前人改了旧路或首眺画幅，重新执行本节对应的接图步骤，并复核接口。
4. 上游新环境的运行时脚本集中在 opening/flower_hill.gd、crossing.gd、ford_plates.gd、ford_reeds.gd 及三个 ford_*.gdshader。spur.gd 只更新新树丛的副本识别和旧驿道画布的时段承接。原版背景、脚本与 [Meadow.mp4](../exports/dawn/crossing/Meadow.mp4) 没有删除。新证据另放 exports/dawn/upper_ford/。

## 复查实机

从项目根目录接着上面的变量运行。测试脚本只向原场景送行走、慢走和按键输入，不设出生点，不改人物和相机坐标。`compare` 唯一额外操作是在西桥头暂停实机，换两套同模型画层各截一帧，再还原；录像和帧耗不用它。`before` 是改图前的留底，勿覆盖。

~~~powershell
$flags = @('--path','godot_project','--windowed','--resolution','1280x720')
$still = @('--audio-driver','Dummy','--disable-render-loop','--fixed-fps','60','--script')
& $g @flags @still $qa -- print compare
& $g @flags @still $qa -- verified stability clock
& $g @flags @still 'res://opening/fork_check.gd' -- pick
& $g --path godot_project --headless --fixed-fps 60 --script 'res://opening/spur_check.gd'
& $g @flags --audio-driver Dummy --script $qa -- realtime bench

# Godot 原生 Movie Maker。正式导出用新文件名以免覆盖留底。
& $g @flags --write-movie "$o/replay.avi" --fixed-fps 30 --disable-vsync --script $qa -- replay take
ffmpeg -ss 110.2 -i "$o/replay.avi" -t 87.233333 -map 0:v -map 0:a -vf 'scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p' -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:v libx264 -crf 16 -preset medium -c:a aac -b:a 160k -movflags +faststart "$o/replay.mp4"
py -X utf8 tools/dawn_ford_proofs.py
~~~

姿态与轨迹使用物理帧，真实帧耗使用 process_frame，两者在报告里分开。上面复查支路的无头命令避免覆盖旧证据；本次实际运行旧 fork_check.gd、spur_check.gd 时，只在输出目录复制测试器并把截图路径分别改为 flowers/ 和 branch/，用 Vulkan 取得原图。证据脚本读取 before、print、verified、bake 和 01_Upper_Ford.mp4，可单独传 `sheets`、`stop` 或 `movie`。

## 验证范围

以下记录相对于 [exports/dawn/upper_ford/](../exports/dawn/upper_ford/)。

|检查|实测结果与依据|
|---|---|
|原入口|launcher.log：原 BAT 启动 1280 × 720 的 res://opening/dawn.tscn，Vulkan 窗口响应正常，确认后正常关闭。后续走位由外部测试器加载同一场景，不是在 BAT 窗口人工按键。|
|实机前后对照|before_layers.log、print_compare.log 与两份 track.csv。扣除 A/B 暂停的重复采样，6,298 个同一游戏时刻的人物位置、相机位置、缩放与落地标志逐项完全相同。comparisons/ 保存 x15980、16430、20760、21040、22600、23080 的同位原尺寸配对；未把用户的局部截图拉伸充作全景。|
|正反走与暮色|verified_stability_clock.log：从家门出发，在 x15980、16430、18550、19780、20900、21675、22580 各做原地停步、Shift 小幅往返、跳起和落地。到达 x23650 后原路返回；镜头与人物实例没有更换。主路贴地高度与地面函数偏差峰值 1.004，镜头位移峰值每物理帧 5.357，缩放步幅峰值 0.00318。|
|旧路和重开|暮色下 E 进出旧驿道，再回到家门 x218。首轮曾用 R 重开验证光色复位；第二轮已经取消这个按键。verified/dusk_*.png、downstream_*.png 和 morning.png 是对应帧。|
|花与狼|pick.log：E 依次采四朵，四个选择点和旁白均走到，狼跃过断栏，终点 x23650。直行不采花也到达。branch.log：旧驿道两次往返，荆棘阻挡、原角色、四次交接连续，坡面接触误差峰值 1.90，返回后仍能采花、过桥、到终点。|
|静物与风|[站定对照](../exports/dawn/upper_ford/08_stability.jpg)、stability.json：同镜位隔 1.2 秒，所取石纹、栏杆和屋顶区域变化像素都是 0。树脚前 21 个变化像素来自飞过的花瓣。芦苇、水光仍动。实测一个网格中 70 个不同芦苇根坐标均落在不透明岸层。|
|画面|[25% 灰度](../exports/dawn/upper_ford/06_values.png)、[回放抽帧](../exports/dawn/upper_ford/09_playback.jpg)：脸、披风和拱形可辨。核对停步、缓行、跳跃、正反走画面，抽查的旧裁线没有透出水面、白边或整片淡入。|
|录像|movie_take.log、movie_probe.json：原生实机从开局记录 5,931 帧；片头片尾各只截去外部区间，交付 2,617 帧、1280 × 720、30 fps，双声道 48 kHz。全片解码无错误，逐帧缩查无相邻重复帧。[聊天版](../exports/dawn/upper_ford/01_Upper_Ford_chat.mp4) 双遍压缩至 16.52 MiB，与原片同帧数、同时长，AAC 码流哈希一致。|


## 正常渲染帧耗

Windows，Intel Arc，Godot 4.4.1 Forward+ / Vulkan，1280 × 720 窗口，同路直行。每遍都从家门开始，到 x15100 开始采样，x23650 停止，区间约 30.4 秒。音频均为 Dummy，保留正常渲染与系统同步设置，没有用 Movie Maker、固定帧步长、关渲染循环或截图。这里的时间是相邻 process_frame 的墙钟间隔，包含等待显示的时间，不是单独的 GPU 毫秒。

|样本|间隔数|均值 ms|P50|P95|P99|最慢|终点纹理监视值 MiB|
|---|---:|---:|---:|---:|---:|---:|---:|
|原版 baseline_bench.log|1825|16.659|16.661|16.919|17.084|21.145|1106.51|
|接入后、尚未剔除旧天空 after_bench.log|1740|17.476|16.694|23.602|31.613|39.757|1176.75|
|最终版 culled_bench.log|1825|16.666|16.667|17.328|17.831|19.474|1176.75|

第一次接入后的长尾明显，所以增补了一个只对完全被遮住的旧天空生效的判断。相机越过 x16400 且不透明长卷完整包住视窗和外侧 32 个单位时，暂不绘制后面的旧天空与村庄，不卸载资源；窗口伸出时仍保留。直行及回程实测长卷到视窗四边的最小余量约 275 个单位。剔除前后用原脚本重走；51 对实机 PNG 有 48 对哈希完全相同，另外 3 对只在小红帽眼睛位置变化，共 185 像素，逐一核对是眨眼。环境像素没有变化，见 cull_deltas.txt 和 [眨眼局部](../exports/dawn/upper_ford/blink.png)。另以 nightQA_stability_clock.log 重跑七次停跳、暮色支路、回家以及当时的 R 复位，全部通过；复核的 94 对图像差异只在眼睛和支路脚边粒子。新版终点纹理监视值多约 70.2 MiB。每版只有一次同路采样，后台负载与温度没有严格控制，不能把差值全归因于一处修改。

## 限制和提示

- 改前及改后若干截图回归在退出时都有 Godot 的 ObjectDB instances leaked 警告。带详细日志的一次显示为 RefCounted，未定位具体持有者，未改项目全局生命周期。最终实时回归也在打印完成功结果后出现同一警告；原 BAT 正常关闭时未报脚本错误。
- 从 PowerShell 7 再经 cmd 套 Windows PowerShell 时，继承的模块路径一度使既有启动器找不到 Get-FileHash。用 Windows PowerShell 原生模块路径启动原 BAT 已通过；没有更改系统设置、BAT 和既有启动脚本。若在相同嵌套终端遇到它，可直接从资源管理器打开原 BAT。
- Blender 默认用户配置重开时提示本机附加组件 gls_blender_exp 不存在，生成过程不依赖它。Blender 5.2 对 use_nodes 有弃用提示。FFmpeg 读取 Godot 的全范围 MJPEG 报旧像素格式提示，转码时已显式处理输入范围和输出矩阵。
- 本轮只验证本机的 16:9 Windows 场景，没有测试其他显卡、超宽屏、打包版和长时间连续重开。没有进入外婆家、旧邮桥或主谷残桥。下一段剧情与是否继续延长路线仍等单独委托。

