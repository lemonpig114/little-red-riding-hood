# 树下长椅

树下的旧存档点已经替换成长椅。长椅由 `tools/woodland_bench.py` 在 Blender 5.2 中生成，保留了可编辑的 [art/woodland_bench.blend](../art/woodland_bench.blend)，并导出为 [woodland_bench.glb](../godot_project/valley/grove/woodland_bench.glb)。Godot 端用 `bench_model.gd` 创建透明 3D 子视口，叠加木纹、金属件、倒角、螺钉、苔点、红缎带和地面接触阴影。

## 摄影参考

建模时对照了三张 Wikimedia Commons 摄影作品。这些作品只作为形体和磨损观察，不会打包进游戏。

- [Garden bench 001](https://commons.wikimedia.org/wiki/File:Garden_bench_001.jpg)，James F. Perry，CC BY-SA 2.0。用于橡木板条、卷铁扶手和固定螺钉。
- [Park bench](https://commons.wikimedia.org/wiki/File:Park_bench.JPG)，Max Ronnersjö，CC BY-SA 3.0。用于树篱内的斜拍比例和靠背层次。
- [Curvy autumn bench](https://commons.wikimedia.org/wiki/File:Curvy_autumn_bench.jpg)，Danspics，CC BY-SA 4.0。用于湿润木面、边角磨损和苔点分布。

## 交互和姿态

在荆棘缺口房间 0，角色进入长椅附近的地面范围后按 E。角色会自动走到坐标 `x=723`，然后依次完成转身、下坐、放下花篮和坐稳。坐稳时才恢复生命、记录正式歇脚点和提交主线事件。长按移动、跳跃、冲刺、攻击、R 重载在坐姿期间均不会泄露到角色控制器。

`rest_bench.gd` 管理 `FREE → WALK → SIT → REST → STAND` 状态。`bench_pose.gd` 在角色原有骨骼上约束髋部、膝盖、脚踝和双臂，裙摆使用坐姿网格插值并保留低幅风动。第二幕已拔出的剑不会在放篮时重新出现。坐稳后再次按 E 会先取回花篮，再平滑起身。相机在坐稳时拉近，在起身后恢复原缩放。

## 存档语义

落座动作在 `SIT` 完成后才调用正式歇脚接口。快照额外写入 `resume.seated_at_bench`，旧存档没有该字段时默认站立。读档时若房间为 0 且位置仍在长椅附近，会在第一帧恢复坐姿、篮子和相机。坐稳后死亡仍回到正式歇脚点，复活角色保持站立。清晨的调试和演示流程不会写入真实用户存档，也不会因为坐椅提前解锁黄昏。

## 构建和检查

重新生成 Blender 资产

```powershell
& 'D:/Install/blender/blender.exe' -b -t 4 --python-exit-code 8 -P tools/woodland_bench.py
```

运行可视化长椅检查。截图会写入 `exports/valley/bench`。

```powershell
$game=(Get-Content godot_path.txt) -replace '\.exe$', '_console.exe'
& $game --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --path godot_project --script ../tools/bench_check.gd -- survey d --save-root=exports/valley/bench/isolated
```

运行隔离的坐姿存档写入和恢复检查

```powershell
& $game --headless --audio-driver Dummy --fixed-fps 60 --path godot_project --script ../tools/bench_check.gd -- survey save --save-root=exports/valley/bench/isolated
& $game --headless --audio-driver Dummy --fixed-fps 60 --path godot_project --script ../tools/bench_check.gd -- survey load --save-root=exports/valley/bench/isolated
```

主线追狼、拔剑、斩棘、坐下、起身和重新加载检查

```powershell
& $game --headless --audio-driver Dummy --fixed-fps 60 --path godot_project --script res://opening/second_check.gd -- survey --save-root=exports/valley/bench/isolated
```

最后一次验收结果是 `BENCH d PASS`、`BENCH save PASS`、`BENCH load PASS`，以及 `second_check.gd` 退出码 0。Godot 在测试进程退出时仍报告少量已有场景的 `CanvasItem` 和 `bed_drop.gd` 资源泄漏，长椅自身没有新增脚本错误或渲染错误。
