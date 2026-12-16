# 大灰狼 V5 · 头部精修

打开 compare.html 拖动比较 V4 与 V5 的七组同机位渲染。保留相邻 v4 目录。沿用 V4 的口吻长度与躯干，抬高颅顶，调整眉弓、颊部和下颌，增加眉须、内眼角、下睑细边并调整眼周毛流、虹膜和鼻翼。

在 Blender 5.2 打开 GreyWolf_V5.blend，数字小键盘 0 进入相机，Z 菜单选择渲染模式查看颜色。时间轴 1 至 6 帧依次为侧面、斜前方、面部特写、正脸、转头、站姿。模型保存为宽画幅，单张渲染按视角调整留白。encounter.png 中的小红帽取自项目的分层原画，仅作比例参考。

主体 Forehead • neck • saddle 由 277 圈横截面沿鼻梁连续延伸至臀部。转动 Nod 时，几何节点组 Cervical falloff 按 turn 属性衰减转角造成的位移。Continuous coat 中每根毛发继承其根部的转动权重。编辑头部姿态时保留 Nod 的位置和缩放，只改旋转。眼、耳、鼻、下颌依然独立。四肢和尾巴是分件，未绑定全身动作。

从项目根目录验证或重建。重建会覆盖当前版本的同名模型与渲染图，请先另存手工修改。生成同框图需保留项目中的 red_riding_hood 资产。
 
```powershell
D:/Install/blender/blender.exe -b --factory-startup art/grey_wolf/v5/GreyWolf_V5.blend --python-exit-code 1 -P art/grey_wolf/v5/check.py
D:/Install/blender/blender.exe -b --factory-startup --python-exit-code 1 -P art/grey_wolf/v5/build.py -- final
```
