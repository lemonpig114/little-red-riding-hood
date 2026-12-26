# 外婆家门前与侧院

2026-12-19。今后以第一幕现有外婆家为准。旧《外婆的后院》和《银绣与篱笆》是独立试片，保留原样。后续重做回忆时，先复用本场景，再按童年时期调整陈设和人物。

## 行走与机位

主路从左边下坡。玩家走到前门下方 x26900 停步，能折返。不要引导玩家去找后院入口。门的右边依次是菱格窗、屋角、花盆、空椅、晾白布的绳子。井在更右边，首访镜头不必露全。正门前不挂衣物，侧院保留整幅白布作回忆地标。

重做回忆时，建议从同一扇菱格窗向右移动，让空椅进入画面中央，再降低机位。孩子可以从椅边跑向白布，外婆从门侧或白布后出现。保留椅背弧度、花盆高低关系和布的花边。白天与黄昏的差别交给色温、风和人物动作。首访不出现剑影或交互提示。

## 场景基准

- Godot 入口为 opening/threshold.gd，三维部分在 opening/yard_corner.gd。piv 下使用米，X 向右、Y 向上、Z 朝镜头。每米为主路 100 单位，原点对应 (26980,190)。CHAIR、RACK 定义椅子和晾布相对屋门的位置。
- 当前主路用原有二维角色和碰撞。侧院可见部分是布景。回忆若开放行走，需补侧院地表碰撞、相机范围、人物走位和遮挡，避免沿用旧试片的台阶坐标。
- 小屋按墙体、瓦顶、门廊、门扇、窗和藤花分为六个网格表面。项目根目录执行 `blender -b -P tools/granny_model.py -P tools/granny_export.py -- --layers`，再用 `godot --headless --path godot_project -s ../tools/granny_pack.gd`。单独运行 granny_model.py 可重制 art/granny_dusk.blend 和原视角投影色。门固定半开，回忆近拍或开门前要补室内、门轴和背面材质。
- 橡树和灌木用 `godot --headless --path godot_project -s ../tools/oak_grove.gd` 生成 garden_oaks.res，命令后加 `-- forest` 生成三排林木 yard_forest.res。主路坡面由 tools/dawn_threshold.py 生成。旧 threshold_woods 和 fork_threshold_oaks 已退出场景。前景用石块和常春藤网格搭配随风摆动的局部植物贴片。
