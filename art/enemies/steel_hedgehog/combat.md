# 钢针刺猬 · 战斗设计

2026-12-26 用户确定其定位为耐打、难缠、机动受限的地面敌人。已接入主线白花坡，见 [实机](../../../exports/valley/hedgehog_studies/slope.png)。

## 四个动作

| 动作 | 玩家看到的变化 | 验收要点 |
| --- | --- | --- |
| 撕咬 | 四爪撑地，头颈向前探出，顶撞或咬合 | 身体不向前滑，攻击范围跟随口鼻伸出与收回。 |
| 刺击 | 略微下蹲，短暂蓄力，钢针瞬间向外刺出 | 限于近身，静止的针尖与刺出的危险范围能清楚区分。 |
| 防御 | 身体贴地呈半椭圆，底部钢针向两侧撑开。防御中刺击时先收紧钢针，再瞬间向外弹出。 | 蓄力、出刺、收刺全程保持贴地，保留减伤与弹刀。 |
| 冲击 | 收起底部钢针，蜷成圆球，向后轻转蓄力再加速滚撞。 | 起步与高速阶段有明显速度差，滚动角度随实际位移变化，贴地不打滑。 |

对照图册中的[贴地防御](poses.html#guard) → [防御蓄力](poses.html#guard_load) → [防御中刺击](poses.html#burst_ball)，三张应能看清钢针先收后放，保持宽底轮廓。[滚动球形](poses.html#ball)单独用于冲击。

首轮暂定 156 HP，防御承受 23% 伤害，四舍五入且最低 1 点。步行每秒 80，滚撞从 95 加速到 940，锁定方向，刹车后有回位空档。两只敌人都被击败后才记清场，单独击杀一只后重建场景会重新遇到两只。已清场的旧存档可在坡上按住 P 一秒重打。见 [行动脚本](../../../godot_project/valley/steel_hedgehog.gd)。

在仓库根目录执行以下命令重烘焙 33 张姿态和 16 张四足步态，随后运行 Godot 导入。去掉 force 可跳过已有的姿态帧。

```powershell
& 'D:/Install/blender/blender.exe' -b -t 10 art/enemies/steel_hedgehog/SteelHedgehog.blend --python-exit-code 7 -P tools/steel_bake.py -- stride force
```

## 模型与战斗接入

- **尺寸与落点**　按[体型图](../whiteflower_scale_01.png)，以小红帽高 304 个场景单位计，常态含刺高约 274，鼻尖到尾刺约 395。各姿态共用横版镜头比例。记录脚底、口鼻、外侧针尖和滚动中心，左右朝向都要能对齐。防御和刺击分别控制，让同一组背刺在站姿与贴地防御时都能发力。
- **受击与弹刀**　[beast.gd](../../../godot_project/valley/beast.gd) 的 `get_hit_center()` 与 `get_hit_extents()` 提供受击范围，随蜷缩调整。防御减伤在 `take_impact()` 扣血前结算，该函数返回值表示是否击杀。命中敌人后，[scene_interact.gd](../../../godot_project/valley/scene_interact.gd) 会跳过场景弹刀。防御命中在[玩家命中反馈](../../../godot_project/valley/player.gd)里单独处理金属声、火星和反冲，避免同一剑重复触发场景弹刀。
- **拾针鸦**　背部长针和喙部夹取点已替换 [ensure_crow()](../../../godot_project/valley/valley.gd) 生成的草中临时钢针。可拔时刺猬的动作节点加入 `crow_quills` 组。`grip()` 返回相对 `world` 的夹取点。[拾针鸦](../../../godot_project/valley/needle_crow.gd) 进入啄取后不再跟随针尖，约 0.23 秒调用 `pluck()`。夹取点应保持稳定，若针已滚离或不可取则提前退组。成功时仅消耗对应长针并返回 `true`，同一根针不可重复取用。
