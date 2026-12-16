# 大灰狼 · 头部造型研究

使用 Blender 5.2 打开 GreyWolf_Head.blend。数字小键盘 0 切换相机视图，Z 菜单选择渲染模式查看毛色。最终外观以同目录的 Cycles 渲染图为准。模型使用程序材质和原生 Hair Curves，无需外部贴图。

时间轴各帧是独立造型检查。用左右方向键逐帧切换。

| 帧 | 图像 | 观察重点 |
|---|---|---|
| 1 | front.png | 正面略低头，眼距、眉骨、耳内绒毛 |
| 2 | profile.png | 侧面，额头至鼻梁的转折、下颌厚度 |
| 3 | portrait.png | 四分之三侧面，近侧眼睑、颧部与嘴角 |
| 4 | gaze.png | 低头注视 |
| 5 | rest.png | 闭眼，独立眼皮替换 |
| 6 | speak.png | 轻张嘴，下颌绕枢轴转动 |
| 7 | cover.png | 另一侧补充视角 |

本阶段仅制作头部。后脑下方预留接颈位置。侧面口鼻仍较秀气，耳根到颊毛的过渡和成年狼的下颌厚度可继续调整。眼睛使用弧面虹膜与高光，闭眼切换可见性。下颌只适合小幅张开，尚未制作完整口腔、连续眨眼和口型绑定。

重建时，Blender 后台执行以下命令会覆盖同一目录中的模型与展示图，请先另存手工修改。省略 final 仅生成前三张低分辨率预览。

```powershell
D:/Install/blender/blender.exe -b --factory-startup --python-exit-code 1 -P art/grey_wolf/head/build.py -- final
```
