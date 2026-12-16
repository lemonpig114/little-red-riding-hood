# 大灰狼 V4 · 头颈与口鼻

双击 compare.html，在侧面、转头、斜前方、头部、同框五组图中拖动比较 V3 和 V4。第六组「口鼻长度」对照两版 V4，左图 long_profile.png 保留缩短前的造型，右图为正式模型。保留相邻的 v3 目录以便加载旧图。

在 Blender 5.2 打开 GreyWolf_V4.blend，数字小键盘 0 进入相机，Z 菜单选择渲染模式查看颜色。时间轴 1 至 6 帧依次为侧面、斜前方、面部特写、正脸、转头、站姿。模型保存为宽画幅，单张渲染按视角调整留白。encounter.png 中的小红帽取自项目的分层原画，仅作比例参考。

主体 Forehead • neck • saddle 由 277 圈横截面沿鼻梁连续延伸至臀部。转动 Nod 时，几何节点组 Cervical falloff 按 turn 属性衰减转角造成的位移。Continuous coat 中每根毛发继承其根部的转动权重。编辑头部姿态时保留 Nod 的位置和缩放，只改旋转。眼、耳、鼻、下颌依然独立。四肢和尾巴是分件，未绑定全身动作。

相较 V3，头部更宽，位置略向前下方移动。short_face 在眼眶前缘和鼻头之间把前后距离压缩 0.167 个头部局部单位，鼻头保留原有厚度。长口鼻版本可在副本中将 short_face 改为直接返回 p 后重建。

从项目根目录验证或重建。重建会覆盖当前版本的同名模型与渲染图，请先另存手工修改。生成同框图需保留项目中的 red_riding_hood 资产。
 
```powershell
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/v4/GreyWolf_V4.blend --python-exit-code 1 -P art/grey_wolf/v4/check.py
D:/Install/blender/blender.exe -b --factory-startup --python-exit-code 1 -P art/grey_wolf/v4/build.py -- final
```
