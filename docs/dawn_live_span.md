# 第一幕主路的石桥与日照

按住 T 一秒，检查家门口、花坡、白桦林、西桥头、桥中央和东桥头。太阳跟随本次最远路程，折返保持时刻。solar_clock.gd 的早晨视向从 164° 平滑转到 180°。daylight.gd 处理坡面投影，sun_ground.gdshader 在侧光时为角色轮廓补深度。林间光束由树冠遮罩近似，支线旧石阶独立。

## 重建桥

仓库根目录执行下列命令。需要原始 Blender 文件和 exports/dawn/ford_rework/bake 的 alpha、albedo、occlusion、plate 四个 npy 文件。日常运行只需保留生成的 opening/bridge_mesh.res、bridge_paint.res 和 bridge_visible.res。

```powershell
blender -b -t 4 --disable-autoexec art/dawn_crossing.blend --python-exit-code 1 -P tools/dawn_live_span.py
py tools/dawn_live_pigment.py
& (Get-Content godot_path.txt -Raw).Trim() --path godot_project --headless -s ../tools/dawn_pack_span.gd
```

live_bridge.gd 采用与河水同轴的正交相机，左上角 (20320, -320)，每米 100 单位。主网格 118276 三角形，灯光方向或强度变化才重绘。桥体移动或改相机需同步重做底色、近距离遮蔽和河岸裁切。两侧各 232 单位保留旧土路过渡。桥下水面反射和岸石仍有绘制成分。

## 本地验证

exports/dawn/live 下 e14、eno_shadow、ereverse 三张 PNG 是桥中同机位的正常、关阴影、改光向对照。e.log 记录主路 16 点，walk2.log 记录 1198 帧模拟行走和折返，pick2.log 记录采花路线。rootcheck.log 验证两个花草网格在 x 20800 到 22400 内均无顶点。固定步长配合抽帧不能评估实机帧率。
