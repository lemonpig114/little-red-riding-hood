# 《半个钟头》· 银绣与篱笆 · 影子口袋

本轮依据[第五稿分镜](silver_stitch_board_v5.html)制作。入口为项目根目录的「银绣与篱笆·影子口袋.bat」。旧导演版、后院和主游戏入口保留。

## 游玩

使用 Godot 4.4.1。开头等狼离开，按 D 接近荆棘。A、D 左右移动，空格跳跃。走到荆棘前落地会触发回忆。等「我来」说完，重新按 J 或鼠标左键，命中后继续向右走。输入没有倒计时。P 暂停，H 开关文字，Tab 从回忆提前回到两只手交叠的段落，R 重来，Esc 退出。无配音，保留风声、衣料和铃声等音效。

## 审片

时间从碰到荆棘算起，不包括狼和玩家走路的时间。

| 时间 | 看点 |
| --- | --- |
| 0–10 秒 | 放篮子，衣角被挂住，向上摘下，向左抚平 |
| 10–18 秒 | 衣边的线结保持在同一位置，背景换成白天的后院，幼年的披风上还没有口袋 |
| 18–35 秒 | 手里拿着树枝，床单上是剑影。外婆拉开床单，俯身抱住孩子 |
| 35–52 秒 | 叠床单需要两只手。外婆先把布放下，在披风里缝口袋 |
| 52–65 秒 | 分叉树枝的影子沉入口袋，实物留在手上。手掌按住袋口，回到现实 |
| 65–80 秒 | 剑影从口袋抽出，转为实体，等待玩家行动 |

## 继续制作

核心目录为 godot_project/silver_stitch/fable。story.tscn 可以单独运行。guide.gd 管段落时间，story.gd 管输入和镜头，lining.gd 管布面近景与手部，actor.gd 驱动原 player.tscn 的骨骼，walkway.gd 提供与地形对应的碰撞。外婆使用[分层图集与制作提示词](fable_build/art.md)。本次只为这段演出添加了从口袋取剑的动作，常规战斗的出剑方式未改。

衣角与手部近景为独立的实时绘制层。远近景交接时仍可看见衣角轮廓变化。外婆的手和孩子的手共用同一张基础手部图，袖口、掌形和抓握还需另做。童年步态、拥抱手位、横版地形和场景统一留待后续打磨。

在项目根目录运行以下命令复查。将 godot 换成本机可执行文件。若从备份恢复，请先解压到新目录并做首次导入。备份包含 Godot 项目、启动脚本和本段说明，不含 Godot 程序、导入缓存、Krita 源稿与录屏。

~~~powershell
godot --audio-driver Dummy --path godot_project --import
godot --headless --path godot_project --fixed-fps 60 --script res://tests/fable_motion_check.gd
godot --headless --path godot_project --fixed-fps 60 --script res://tests/fable_check.gd -- test
godot --path godot_project --windowed --resolution 1280x720 res://silver_stitch/fable/story.tscn -- reel
~~~

reel 只在录制时自动给出行走和挥剑输入。正常启动时玩家自己决定何时挥剑。
