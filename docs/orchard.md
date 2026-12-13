# 苹果树下的断桥

双击根目录的「苹果树下的断桥.bat」或在 Godot 4.4.1 里运行 res://orchard/orchard.tscn。主游戏入口保持原样。1、2、3 原地切换画法，H 隐藏提示，R 重来，Esc 退出。A/D 移动，空格跳跃。银线在本试片中用于验证探索路线，暂未写入正式剧情和存档。

从断口落到下层，向右拾取银线。回到中间小石台和右侧桥面之间的天井，在地面起跳，最高点再跳，向左落到小石台。再向左二段跳回树下。最后从左岸边缘向右助跑起跳，在最高点再按空格越过断口。终点在右岸桥头往右约两个身位。

## 美术结构

- orchard.gd 负责唯一的角色、相机、FLOOR 碰撞和能力。原角色由 silver_stitch/hood.gd 在透明视口中运行，显示到 2D 场景。场景切换只重绘 art.gd 的三个绘制层。
- A 用新生成的 ochre.png 树与石墙分区，复用后院 valley.png，强调纸纹和干笔。
- B 使用独立生成的 nocturne.png，另绘月亮、尖塔和山影。两张图集都由 Godot 直接选区取样。
- C 采用二维程序绘制的折面树冠、分叉树干和逐块投影的石墙，以多边形表现顶面和侧面。没有三维网格。三版共用桥墩、白花、飘尘和银线。
- 运行场景时加 -- compare 输出三个固定机位到 exports/orchard_1.png 至 orchard_3.png。测试命令为 Godot 控制台程序加 --headless --path godot_project --fixed-fps 60 --script res://tests/orchard_check.gd。去掉 --headless 并加入 --write-movie ../exports/OrchardRun.avi --resolution 1280x720 可录制脚本操控的同一路线。

比较时留意树冠与白发的细节密度、桥面亮边和角色脚底的关系、跳跃时上下层的区分。三版同时改变了图形、光色和远景，适合选方向，不能仅凭这轮判断单项因素。
