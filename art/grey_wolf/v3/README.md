# 大灰狼 V3 · 全身与头部精修

使用 Blender 5.2 打开 GreyWolf_V3.blend。小键盘 0 进入相机，左右方向键逐帧切换。查看毛色可按 Z 选择渲染模式。Cycles 的原生毛发曲线较多，快速检查体态时可先看同目录 PNG。

| 帧 | 图片 | 内容 |
| --- | --- | --- |
| 1 | profile.png | 全身侧面，头略向镜头转 |
| 2 | three_quarter.png | 斜前方全身 |
| 3 | portrait.png | 头部斜前方 |
| 4 | front.png | 头部正面 |
| 5 | listening.png | 转头倾听 |
| 6 | stance.png | 近正面站姿 |

六帧用于查看造型。模型内相机统一使用横幅，导出的独立图片按各自构图收窄了左右留白。encounter.png 单独用于比例比较，采用项目中的小红帽分层原画。狼头略低，耳尖略高于帽顶。

## 分件

- 00 至 04 包含头部枢轴、下颌、面部曲面、独立耳廓、鼻翼、胡须、眼睑和虹膜。Nod 控制头部转向，Mandible 用于轻微张嘴。头部和相机已有关键帧。
- 05 是从颈部到臀部的连续主体，06 为尾巴。07 与 08 包含近侧和远侧四肢、脚掌、脚趾与趾甲。
- 09 包含相机、灯光和地面。地面使用适合当前站姿的接触阴影，如需改变脚的位置，可同步修改脚本中 wash 的坐标。

这是分件造型模型。毛发已生成为可编辑的 Hair Curves，未绑定到变形表面。身体未绑定步行动作。进入游戏前还需处理拓扑、骨骼和实时毛发。

## 重建

请先另存手工改动。在项目根目录执行下列命令会覆盖本目录中的模型和 PNG。省略 final 时只输出低分辨率的同名预览。完整重建同框图需要保留项目原有的 godot_project/assets/character/red_riding_hood 文件夹。

```powershell
D:/Install/blender/blender.exe -b --factory-startup --python-exit-code 1 -P art/grey_wolf/v3/build.py -- final
```
