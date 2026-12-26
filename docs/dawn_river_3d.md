# 第一幕河水与镜头 · 2026-12-18

- 开发入口仍是第一幕 BAT，长按 T 依次看远眺外婆家、断栏、花坡、初见河水、西桥头、桥中央和东桥头。已启动的实例要重新启动后才加载脚本。
- 岸线交接见 [Neno 任务](neno_riverbank.md)。仓库根目录运行 `python tools/dawn_river_mesh.py` 从 dawn_fluvial.py 生成 river_survey.gd。217 行断面，d=-2 至 52 米，每行 39 个采样点。每行依次是下游距离、左右界、交替排列的横坐标和河床高，均为局部毫米，LEVEL 为米。材质中的水位 -2.92 也与旧桥 hydro 图绑定。若重做水位，须一起重烘焙近景、重新生成断面并复核投影。
- river.gd 在中景 build 之后注册。Layer 1 的河床与流动水面均为 ArrayMesh，共享中景 World3D 和深度测试。river_projection.gdshaderinc 将测绘坐标投到原桥的斜俯视构图，对最远河弯逐渐减弱显示。旧 ford2_backwater 仅作岸边色彩参考，运行时不再绘制原有二维远河带。下游采样远岸视口做近似倒影，随波面法线偏移。岸坡要用同一显示校正。
- 桥拱与近岸依旧是原有的 Blender 输出。Layer 4 用独立正交相机对准桥洞，绘制三维波面最前方的坡度及高度，供 ford_hydro.gdshader 计算湿边、石头折射和倒影。两个区域使用同一个 river_wave.gdshaderinc 和故事场景秒数。近景保留测绘深度图、原河底、水色、桥影和桥拱反射。不是全景实时反射或流体动力学模拟。
- 断栏保留绘本远景，远景随镜头缩放的指数降到 0.22，离开眺望区域后渐回 1。旧石阶复制景片同步缩放。林地增加第二层短笔触，花坡补齐投影和路面暖光。桥中仍是太阳时 18:39，东岸暂定 19:05，为继续下坡预留日照。
- 导出目录 exports/dawn/river。check.gd 定点核对水面高度通道和波动，walk.gd 使用方向键从白桦林往返两桥头，记录位移及缩放。分别用 Godot 参数 `--path godot_project --resolution 1280x720 --disable-render-loop --audio-driver Dummy --fixed-fps 60 -s ../exports/dawn/river/check.gd -- final` 和 `-s ../exports/dawn/river/walk.gd`。两项均为抽帧检查，不能据此推断实际游戏帧率。
