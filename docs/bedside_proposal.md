# 外婆床前 · 第一幕影戏

2026-12-20 荆棘怀表版。长按 T 一秒选外婆家门口，靠门按 E。A / D 走动，Shift 慢走，桌边 E 查看针线。第一次经过木桌自动放篮、拿起未点燃的蜡烛。床前 E 点火，点火前可从门口按 E 回院。看到猎人字幕「听得见，就敲两下」后按两次 E，第一声闷敲，第二声触发机芯。倒走后回到风车牧场 x4580，[第二次相遇](opening_story.md#重返岔路与结尾呼应)已接至斩棘。银绣暂用旧素材短演出，正式回忆待重制。

## 狼和小红帽

保留[原著四问](../参考素材/小红帽_格林兄弟1857_中德对照.html)。进屋只有窗光和炭火。火柴一响，床帐先显出外婆的高发髻、鬓发、低架的圆眼镜和前倾的肩背。发间突起尖耳，帘缝闪过眼睛的微光。伸出的手像在招呼孩子，五指错开收拢，露出爪形，最后侧影转出长吻。小红帽已起疑，拖延着退步，伸手摸向斗篷口袋。扑击只用帘上影子，先缩回蓄力，再扑近。小红帽瞳孔缩小、后仰，烛台用 0.39 秒旋转跌落，全程常速。只在采过花时散落花瓣。烛火将熄时，暗影从右向左扫过房间。

狼能伪装得很好，首访却只穿上外婆的睡衣。它确信自己已经赢了。暮钟村的目标是让猎人一直相信它，等猎人拦住真正的小红帽再露出尾巴。首访不解释这一点。终章可以在同一张桌边让真外婆及时提醒孩子小心蛋糕。

## 熄灯后的声音

以床前按 E 为 0 秒。19.05 秒在弦乐休止处收住，19.14 秒低吼，19.37 秒帘布，19.91 秒短吸气，20.04 秒松手。20.40 秒坍塌录音起，20.43 秒金属落地，20.59 秒全黑。24.97 秒远处门响，28.27 秒用回原版远枪。31.76、34.15 秒出现猎人字幕，关闭语音。36.15 秒起接受第一次敲击，两次均用原版 knock，播放速率 0.74，音量 +2 dB，单次约 0.865 秒。

## 第二次敲击

旧铜怀表从黑暗里渐显，三根指针从傍晚加速倒走到早晨。表盘轻摆，玻璃反光和残像逐渐错开，第二敲后约 6.40 秒回到林道。opening/bed_watch.gd 使用 bed/briar_watch.png 和 watch_glass.gdshader。84 个触点来自 watch_teeth.gd。第二敲后 0.38 秒起静静浮出表盘，0.94 秒后同时启动配乐、真实机芯和低频穿梭声。watch_depth.gdshader 用四层表盘刻度与光丝表现纵深。机芯启动后 4.52 秒停针时低频重击，晨光从表轴扩散，dawn.gd 以相同颜色接回林道。运行 py tools/bed_clock_recording.py 重建机芯，py tools/bed_passage.py 从房间、布料、坠落等实录生成穿越音效。

## 制作和复测

- opening/bedside.gd 控制场景、走位、字幕、拟音和第一次倒表。bed_candle.gd 的烛芯跟随手骨，bed_grade.gdshader 按景层深度、烛芯距离、窗户和炉膛位置估算明暗。bed_actor.gd 组合室内图层，nightcap.gd 生成三维剪影，bed_curtain.gdshader 将轮廓投在床帐上。室内为二维剖面，光影是绘本化近似。
- 参考图在 art/bedside。tools/bed_set.py 和 tools/bed_quilt.py 重建房间和绣花被。bed_drop.gd 处理落烛和花瓣，bed_fright.gdshader 控制瞳孔。py tools/bed_recordings.py 制作室内实录拟音，见[来源](music/bed_recordings.md)和[机芯](music/clock_recording.md)。按用户要求保留原版 far_shot.wav 和 knock.wav，其余音效仅加载 real_ 文件，猎人试配停用。
- 项目根运行 godot --headless --path godot_project -s res://opening/bedside_check.gd，末尾加 -- flower 检查采花。用例覆盖进退、针线、放篮、烛光、四问、切黑、敲击与花朵复位。实机录制见 [Knock.mp4](../exports/dawn/live/Knock.mp4) 和[敲击片段](../exports/dawn/live/Knock-Watch.mp4)，入口 opening/four_questions_take.gd，参数 -- flower。
