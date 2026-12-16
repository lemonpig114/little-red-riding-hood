# 小红帽开发进度

## 默认接续 · 第一幕开场｜2026-12-16

- 2026-12-16 [鹿眠谷地理志 · 交互草案](docs/world_atlas.html)｜俯视、折线剖面与断栏眺望三视图，四路线及 15 地标。拟大路过上游车桥、狼从棘前斜根走下游倒木、第二幕经暮钟村和庄园从内侧认门、终章由邮桥麦穗门穿送餐廊到旧花园。Edge 实测三视图、四路线播放暂停和进度、缩放复位及地名开关，截图 exports/world_atlas/view0–2.jpg。未动 Godot。待审地形和路线，尤其终章是否比狼快，需用实际步速与地形灰盒验证，不能据图上播放时长推断。下一步审断栏构图，隐藏地名后仍应能辨认红顶、桥拱及旧阶去向。

- 2026-12-16 评审与后续计划｜用户确定重做断栏至鹿眠谷的空间连接。先画从岔路望向红屋顶的构图、俯视路线与高差剖面，核对大路、狼径、谷内邮桥、庄园送餐道至屋前坡，确保不读字幕也能看懂为何绕行、从哪下谷、如何上岸。具体地形待审。遇狼距离可试缩短，先对照旁白实际时序。狼后续用原三维骨骼做持续注视，眼、头、颈依次跟随小红帽，闻篮、确认屋顶和起跳时短暂转移视线，避免越身跳转；补耳动、尾停和起跑重心。棘前可试小红帽自语“奇怪……狼先生是怎么过去的？” 本轮仅核对剧本与现有路线并记录计划，未改实机、未重测。

- 2026-12-16 第一幕路边草第二轮，入口 第一幕·通往外婆家的路.bat。保留现有木屋前后坡、镜头与碰撞。opening/road_growth.gd 加深根部、暖色叶尖、草丛投影，院角加低叶，门阶留空。Godot 4.4.1 Vulkan 用 exports/dawn/grass/capture.gd -- verge 跑至 x18845，13 处截图见 exports/dawn/grass/pale 与 verge 同名文件。fork_check.gd -- pick 四花到 x19490 通过。两草网格共 154983→218304 顶点，院子绘制调用仍为 142，截图退出仍有 ObjectDB 警告。下一步看 yard、garden 的草色与疏密，未测实时帧率。

- 本轮交接总索引：[第一幕与鹿眠谷入口](docs/WORK_HANDOFF.md)。含木屋至谷地改动、最新版真坡实机、复测命令、慢帧遗留与独立音乐室入口。

- 2026-12-16 旧石阶重做为连续下坡，入口 `第一幕·通往外婆家的路.bat`。opening/spur_profile.gd 是狼、脚下碰撞和两边地表的共同剖面。移除支路上一个版本的巨大斜根岩图和淡黑衔接；spur_terrain.gd 按坡生成旧石级、泥岩截面和贴地植被。共同坡段跨视口时同一角色、速度、朝向和相机沿原位置续行；主路花草与白桦保留到视野自然转开，原谷仍是暖日光。首访从断栏 E 入，连续下坡到同一丛荆棘，A 原路上坡回断栏；无剑且不重播。原大路、独立谷地旧桥和存档行为不变。
- 新坡验证：`spur_check.gd -- normal` 两次下坡及回返、回大路采花到 x19490；旧阶顶至坡脚下降约 483 单位，沿坡 259 帧踩实、脚底偏差峰值 1.90，四次衔接脚和镜头误差均 <0.03。开发参数 `-- dawn-spur-blade` 真按 J 后到 Room0 x2180.10；独立 `res://valley/first_check.gd -- test first` 两条旧桥上下路通过。Vulkan 正常与开发模式录制也通过。新实机视频 `exports/dawn/spur/redhood_valley_descent.mp4`、关键帧 `valley_descent_keyframes.jpg`；正常视频不含开发清棘。固定帧录制无音轨，仍有退出清理警告；未补后续剧情、高侧林径或外婆家。

- 2026-12-16 鹿眠谷荆棘和未斩光色｜同一真实 Room0，从第一幕断栏或 白花幽林·荆棘缺口.bat 进入。原近黑来自 portal.gd 未斩时覆盖整个房间的蓝幕；淡入仍保留，改为沿同一暖日照材质，仅荆棘脚附近有薄冷绿影。tools/dawn_bramble.py --output godot_project/valley 重绘 briar.png 与独立根脚贴图：沿石缝和橡根两头长入，中央缠满带侧刺的藤，斩后中层散开并留下原处两侧断根。未改荆棘碰撞、斩击、存档和桥。Godot 4.4.1 Vulkan 同机位验证首访停 x1400.99、可原路返回/二次进入并续花坡；开发 J 斩同一丛后到 x2183.47，再进保持通路。原谷地 briar_check / first_check 也通过。实机同帧对照和日志在 exports/dawn/bramble/（briar_compare.jpg、briar_detail.jpg，左旧右新）；截图退出有既存 ObjectDB 警告。原支路入口竖岩和离线石脚草案已由上方的连续实走下坡取代，不再续做；此节旧图仅记录荆棘与光色。

- 2026-12-16 第一幕路肩与草丛｜同一入口 第一幕·通往外婆家的路.bat。opening/road_growth.gd 供 field.gd / flower_hill.gd 使用：按真实路面前后肩带分层落根，细立叶、弧叶、贴地宽叶分别丛生，根色融入路肩、留出疏密和主路。保留原四朵可摘花的形态与位置、屋前四簇、旧石阶、白桦和碰撞。谷地用独立植被系统，未改。py tools/dawn_fork.py --verge-only 重烘 hollow_lane、fork_lane0/1、fork_rail 后 Godot --import。4.4.1 Vulkan 同一状态切换 13 个机位，实机对照 exports/dawn/grass/river_compare.jpg、grass_route_compare.jpg（左旧右新）；两草网格顶点 344415→154983，同帧断栏图元 129249→66105、74 次绘制未增。headless 直走 127.38 秒／采四花 130.78 秒至 x19490，均无测试错误；截图退出有旧 ObjectDB 警告，未测实时帧率。

- 2026-12-16 断栏后的旧石阶已可走，入口仍为 `第一幕·通往外婆家的路.bat`。狼沿原跃篱动画落在同一领脚石阶，跑过缺口，从斜根岩体后退场，不再在外婆屋方向淡出。opening/spur.gd 在断栏提供 E，第一朵花提示保持独立；顺阶绕过岩角接真实 valley.tscn 房间 0 的原荆棘。首访不发剑、不冲刺、到挡墙为止；向左原路回到同一断栏，仍可采花或直走，重复进出不重放赛跑。用独立视口接原房间，不读写谷地存档。新贴图执行 `py tools/dawn_spur.py` 后 Godot --import；未重烘房屋、白桦、草或旧狼动作。
- 验证脚本 `res://opening/spur_check.gd -- normal` 从原入口完整走两遍小路再采花：在原荆棘外缘停止 x1400.99、回到断栏 x14278、原大路终点 x19490。独立开发参数 `-- dawn-spur-blade` 才可按 J 斩同一丛荆棘，抵达真实谷肩 x2183.47（Room0 原出口 1、51、23 保留）；它不代表已接入第二幕剧情。两模式 headless 及 Vulkan 通过；另有 Vulkan `fork_check.gd -- straight`（127.38 秒、零采花、无花坡旁白）。实机 `exports/dawn/spur/redhood_spur_demo.mp4` 37.90 秒，`spur_keyframes.jpg` 六帧，正常首访和开发参数分开标注；日志 film-show.log、qa-film.log、main-straight.log。录制用固定帧与 Dummy 音频，退出仍见既有 ObjectDB 清理警告，不当做性能跑分。外婆家后段、正式取剑与高侧林径未制作。

- 2026-12-16 第四场《两条路》、第五场《鲜花》已接入 `第一幕·通往外婆家的路.bat`，同一角色和相机至 x19490 林地止，不含第六场。路线以 [第一章](docs/opening_story.md) 为准，大路绕山，不经过旧邮桥；旧草案共桥说法未同步。opening/fork.gd 按走位与最短阅读时间推进，flower_hill.gd 负责岔路、花坡和四处 E 采花。断栏后旧石阶为狼的近路，保留第二幕复用坐标，此处不让玩家进入。重建图层用 `py tools/dawn_fork.py`；跃篱用 Blender 5.2 从 art/grey_wolf/motion/WolfTalk.blend 执行 tools/dawn_bound.py，另存 WolfBound.blend（150–181 帧）和 32 张 bound 帧，再 Godot --import。
- Godot 4.4.1 Vulkan 1280×720 原入口启动及 headless check.gd -- walk / -- turn 通过。复测命令：`godot --path godot_project --windowed --resolution 1280x720 --disable-render-loop --fixed-fps 60 --audio-driver Dummy --script res://opening/fork_check.gd -- straight frames`，把 straight 换 pick 走采花线。直走 129.37 秒零采花、无花坡旁白，采四朵 132.77 秒仅首次出现旁白；两路均见狼跃过断栏、进林消失，镜头峰值平移 5.52 单位/帧。证据：`exports/dawn/fork/two_roads.jpg`、straight/、pick/ 与同名日志。截图进程退出仍有 ObjectDB 警告；仅验鸟鸣播放状态，未外放试听，未测实时帧率。下一步在首次转身和采花后复看视线、节奏及篮口落花，不提前接外婆家。

- 2026-12-16 第一幕剧情同行手感：入口 `第一幕·通往外婆家的路.bat`。opening/story_pace.gd、stranger.gd::pace、fork.gd::pace/locked 统一白桦后同行目标约 170 px/s，进入/离开各一次渐变，保留 Shift。问路、回答等普通字幕不再按每句 x 门槛减速；只有嗅篮、看屋顶、回头约赛、花坡狼起跳四个有动作的站点，释放时缓起，不动台词文本、读完时间、镜头逻辑、角色动画、狼模型动作或地形。原入口持续 D 的五处规定区间从五次小于 96 px/s（其中两次归零）变成零次；实际连续 166–170 px/s、正常步态，x11430–13260 单物理帧峰值变速 112.8→8.3 px/s。pace_check.gd 持续 D 与 4 次松/重按、check.gd -- walk/turn、breath_check.gd、pause_check.gd、fork_check.gd -- straight/pick 通过，15 句完整，127.38s 直走、130.78s 采四朵，均嗅篮、回头约赛、正常越篱，第一簇 E 可用。实机 5.93s 对照和轨迹曲线 `exports/dawn/pace/`。真实未固定 FPS 另有木屋/前半幕慢帧，详细帧时见同目录，并非五个普通字幕掉速的原因；本轮不改渲染、镜头或早段资产。

- 2026-12-16 第一幕灰狼收步和待机：入口 `第一幕·通往外婆家的路.bat`。保留原呼吸、回望、嗅篮和剧情动作；玩家松键时 V6 前后爪沿对应步相约 0.28 秒放回原接地面。6 个远近腿重叠步相补 Blender 局部贴图；站稳后独立于呼吸轻摆尾部、低频眨眼。未改路线、断栏、落地后跑向和白桦。4.4.1 Vulkan 原入口，pause_check.gd 8 次续走（含 0.10 秒短暂停）、5 个站定步相和 530 个补片帧，breath_check.gd、check.gd -- turn/walk、fork_check.gd -- straight/pick 通过。实机对照 `exports/dawn/pause/wolf_stop_compare.mp4`，三连图同目录。2.5D 收步继承现有地面倾斜，不是实时地形 IK；粒度局限和重建命令见 art/grey_wolf/motion/README.md。未重新测整幕帧率。

- 2026-12-16 第一幕灰狼静止呼吸，入口 `第一幕·通往外婆家的路.bat`。原走、停、回望、嗅篮、跃篱、字幕与镜头时序不改。opening/stranger.gd 仅在停下与交接时由 breath.gd 给原帧加 V6 胸背蒙皮投影，避免松键时 stride17 或对白间 listen24、37、talk13 长时间定格。模型原件不改，重算方法见 art/grey_wolf/motion/README.md。4.4.1 实机嗅篮前后 1243 个对齐物理帧的角色坐标、台词和原贴图帧号相同，呼吸回归 breath_check.gd、check.gd -- turn / walk、fork_check.gd -- straight / pick 通过，直走 129.37 秒、采四朵 132.77 秒，均正常跃篱退场。实机采样见 exports/dawn/breath/wolf_breath_compare.mp4；1280×720 单次实时松键窗口 P95 旧 16.72 / 新 16.69ms，最大 27.96 / 50.83ms，纹理均 924.42MiB，仍有慢帧和截帧退出 ObjectDB 警告，未做全程性能结论。待试玩确认呼吸幅度。

- 2026-12-16 第一幕牧场白桦｜第一幕·通往外婆家的路.bat 中矮墙与风车之间 x4630 的单干白桦换为 pasture_birch 独立变体，保留根脚和主干，重塑渐细的侧枝与疏密叶扇，去掉垂直叶链；细梢跟随树冠风场。仅此实例，未改其它树、镜头和路线。Blender 5.2 后台 -b --factory-startup -P tools/dawn_pasture_birch.py 单独重烘，再 Godot --import。4.4.1 Vulkan 1280×720 原入口启动和真实移动至 x8560 取景通过，19 个机位改前后坐标与缩放一致。见 exports/dawn/birch/birch_detail.jpg、birch_compare.jpg（左旧右新），同目录 capture.gd 为复测脚本。退出有既存 ObjectDB 警告，未测帧率。待看矮墙至风车段树冠透光与随风效果。

- 2026-12-16 第一幕木屋后坡与花草，入口 `第一幕·通往外婆家的路.bat`。只加厚屋后：opening/dawn.gd 在原肩坡和护栏之间加局部草冠、土层、斜向露石与墙根树荫，至晾衣架回落，露出远村。两块菜圃停用、保留原素材；field.gd 将院边杂花收成四小簇，保留院外随机序列。前坡、开场镜头、碰撞和路线沿用前版。仅重烘后坡用 `py tools/dawn_back_terrace.py` 后 Godot --import；前版底坡仍用 tools/dawn_cottage_slope.py。Godot 4.4.1 Vulkan 1280×720 启动及合并后 check.gd -- turn / -- walk 均通过。slope_capture.gd -- yardbank 同路线同帧，exports/dawn/yardbank_compare.jpg 和 yardbank_detail.jpg 左旧右新；七帧角色横坐标差均小于 0.1 像素。截图脚本退出仍有 ObjectDB 警告，未重测帧率。待试玩确认后墙接地及院子留白，不再调整前坡。

- 2026-12-16 第三场灰狼在白桦间等候。入口 `第一幕·通往外婆家的路.bat`。opening/stranger.gd 在 x9100 回望问好，女孩越过 x9440 才起步。按用户要求移除 valley/wolf.gdshader 的待机拉伸，保留绘本着色。沿用 V6 原版 idle，回望呼吸、摆尾、耳动、眨眼由 tools/dawn_rest.py 从 WolfTalk.blend 制作，见 art/grey_wolf/motion/WolfWait.blend（145–216 帧）、同目录 README.md。转头问好仍用 tools/dawn_wait.py。tools/check_dawn_rest.py 验证四爪与循环，Godot check.gd -- turn、-- walk 均通过，原地 180 帧播放 48 姿势，折返、嗅篮、十句字幕正常。forest_capture.gd -- waiting 新实录 exports/dawn/rest.mp4，旧 wait.mp4 仅供对照。未重测性能，后续按 docs/opening_story.md 接《两条路》。

- 2026-12-16 第一幕双手提篮改为站立、慢走时伸直双臂自然下垂，篮子在裙前轻摆。godot_project/opening/carry.gd 按肩位调节握点，保留单手跑和跳跃收篮。Godot check.gd -- turn、-- walk 均通过，双手握点误差小于 0.005。exports/dawn/low_compare.png 左旧右新，low270.png 为慢走实机。下一步在第一幕用 Shift+D 慢走再松 Shift，确认篮高与松手过渡是否自然。

- 2026-12-16 第一幕木屋仅换贴图，入口 `第一幕·通往外婆家的路.bat`。参考小红帽生成 exports/dawn/cottage_pigment.png，Blender 5.2 用 -b exports/dawn/cottage_3d.blend -P tools/cottage_pigment.py -P tools/cottage_bake.py，另存内嵌纹理的 cottage_painted.blend，今后从这个版本烘焙。原图备份 exports/dawn/original_finish。外墙、花草与 16 张门帧新旧 alpha 逐像素一致。Godot --import 后实机定点检查，exports/dawn/finish22.png 近景、finish25.png 远景。未改玩法或角色，待看木纹、红瓦和灰泥与小红帽是否协调。

- 2026-12-16 第三场《林间的陌生人》接入 `第一幕·通往外婆家的路.bat`。opening/dawn.gd 同场景从 x8460 延到12180，stranger.gd 在 x1400 后分批预取，保留缓存便于折返。py tools/dawn_grove.py 和 py tools/dawn_hollow.py 重建三层森林、坡和路，Godot --import。沿用灰狼 V6 原 wolf.tres 与 stride/brake/listen/talk，按路程触发十句字幕，x11420 放慢停步转身嗅篮，末三句后继续。forest_capture.gd 实录 exports/dawn/forest.mp4。check.gd -- turn 验证同角色镜头、折返、停两秒、四落点及嗅篮，-- bench 1280×720 全程58.68 FPS，林段59.14 FPS、P95 16.78ms、峰值62.55ms，见 forest_check.log、forest_bench.log。仍有个别慢帧，尚未定位。下一步看入林、停步节奏，按 docs/opening_story.md 接第四场《两条路》，不要用旧邮桥。

- 2026-12-16 第一幕水粉风格与两帧羊群已接入 `第一幕·通往外婆家的路.bat`。opening/gouache.gdshaderinc 供树干、树冠、单叶、木栏、石墙和菜地共用。py tools/dawn_sky.py 同种子重绘，原 sky_field.png 哈希一致，新增 art/sky_graze.png 和 flock.gd，horizon.gd 错时切换 28 处羊头。Godot --import、check.gd -- walk 通过，pasture_capture.gd 验证全部切过两种姿势。exports/dawn/pasture/view01.png 为院景，02–72 帧按 12 fps 导出 exports/dawn/grazing.mp4。未重测帧率，下一步看牧场近景确认两帧停顿和院子色调。

- 2026-12-16 第一幕篮子细化已接入 `第一幕·通往外婆家的路.bat`。Blender 5.2 后台执行 tools/dawn_picnic.py 输出 exports/dawn/picnic.blend 和两张独立透明图。opening/picnic.gd 用原篮子前沿遮挡红莓蛋糕与葡萄酒，跑步晃动、跳起与落地回弹由脚本驱动，无刚体掉落实体。picnic.gdshader 统一色调、加暗边纸纹，原篮图及食物启用 mipmap。check.gd -- turn / -- walk 通过，跳跃蛋糕与酒瓶峰值分别约139、61贴图像素，落地归位。carry_capture.gd -- picnic 60fps 取前13秒见 exports/dawn/picnic.mp4，待确认风格和弹起高度，未重测帧率。

- 2026-12-16 第一幕提篮已接入 `第一幕·通往外婆家的路.bat`。opening/carry.gd 在原 player.tscn 与 fable/actor.gd 的 perform 之后叠加头部、手臂与篮子，双手慢走（Shift+A/D）、单手跑、起跳收篮、落地缓冲，转向保持骨架可见，跳过空手正面图。默认速度不变。opening/check.gd -- turn、-- walk 验证共用姿势未覆盖的关节、握点和路线。近景回放 opening/carry_capture.gd 60fps 前13秒，exports/dawn/carry.mp4。下一步看 5 秒松手、6.6 秒跳跃、9–10 秒折返是否自然。院子暂定，后续场景应短，遇狼动作尚未制作。

- 2026-12-16 院子精修已接入 `第一幕·通往外婆家的路.bat`。opening/laundry.gd 与 linen.gdshader 用双夹点、细分布面与随风褶皱，未做布料碰撞。Blender 5.2 后台执行 tools/dawn_produce.py 生成 exports/dawn/produce.blend 与 produce1/2.png，dawn.gd 按坡放置。tools/cottage_bake.py 两遍渲染排除玻璃相机可见性，反光由 cottage.gd / casement.gdshader 单独处理。重新烘焙后花草层窗格采样 alpha 为 0，实机 yard83 与 yard128 正窗内部像素最大差 0，窗花有变化。check.gd -- turn 通过。opening/yard_capture.gd 60fps 取前12秒导出 exports/dawn/yard.mp4。下一步待确认床单摆幅和菜地比例，未重测帧率。

- 2026-12-16 定向风版已接入 `第一幕·通往外婆家的路.bat`。沿用下条 Blender 流程，覆盖更新 exports/dawn/cottage_3d.blend（两侧各一窗），cottage_bake.py 单独烘焙 11 组植物到 house_greens.png。地面重建执行 py tools/dawn_path.py --porch 和 --banks 两次，再 Godot --import。opening/breeze.gdshaderinc 统一从左向右传播，wind_grid.gd 分区变形，树冠、单叶、窗花、菜叶、路边草花与晾布响应。固定周期近似，未模拟建筑绕流，矮墙小草和烘焙阴影仍静态。实机 exports/dawn/breeze.mp4（wind_capture.gd 60fps 截前16秒）。check.gd -- bench 1280×720 四次落点、骨骼与终点通过，平均59.74 FPS，P95 16.69ms，见 breeze_bench.log。下一步等用户看 5–8 秒窗花、11–16 秒院子，确认阵风强度与传播节奏。

- 2026-12-16 立体木屋已接入 `第一幕·通往外婆家的路.bat`。新源文件 `exports/dawn/cottage_3d.blend`，旧 cottage.blend 为上一版。重点是坡面、出檐、窗台与真实厚度。Blender 5.2 用 `-b --factory-startup -P tools/cottage_volume.py -- final`（调用 cottage_roof.py、cottage_bloom.py 并读 kitchen.blend），再 `-b exports/dawn/cottage_3d.blend -P tools/cottage_bake.py`，`py tools/dawn_path.py --porch`，Godot --import。opening/cottage.gd 用正交烘焙和 16 张局部开门帧，额外反光用 casement.gdshader。实机不实时绘制全屋，室内仅供窗内观察。Blender 重开 2013 个网格对象无校验错误，830 片主坡与阁楼陶瓦、39 片脊瓦，铰链 0→94→0 度。Godot check.gd -- turn 通过。斜面预览 exports/dawn/cottage_3d.png，实机短片 exports/dawn/volume.mp4。未重测帧率，下一步按反馈核对主屋坡度、颜色及实机进深。

- 2026-12-15 木屋可编辑源文件 `exports/dawn/cottage.blend`。Blender 5.2 用 tools/dawn_house.py 追加 -- --source 从现有 kitchen.blend 与两张室内图导出。重开验证外观16件、室内136件、2张内嵌图，预览 exports/dawn/cottage_preview.png。横版分层外墙缺背面，窗内为静态预览，未改游戏。已交付。

- 2026-12-15 第三版，入口 `第一幕·通往外婆家的路.bat`。tools/dawn_house.py 改屋瓦、灰泥、木梁、石基及门窗镂空，tools/dawn_room.py 建同一间室内的正侧两视图（另加 -- --model-only 导出 exports/dawn/kitchen.blend）。opening/interior.gd、glass.gdshader 做窗外反光与内景视差，仅外观，不可进屋。tools/dawn_tree.py 同步输出烘焙树冠与 3 个 tree_*_canopy.gd，canopy.gd/.gdshader 按树型共享叶片网格，果树395、白桦776、双干930片表层单叶风动。重建以上三份脚本用 Blender 5.2 后执行 Godot --import。Godot 4.4.1 1280×720 同路线 check.gd -- bench 改前平均59.40 FPS、P95 26.88ms，最终59.95 FPS、P95 18.23ms，见 exports/dawn/before3.log 和 finalbench3.log。跳跃、角色姿势和终点检查通过。detail_capture.gd 的近景见 exports/dawn/detail.mp4，末段固定机位看果树。待试玩确认玻璃反光、单叶幅度和外观。狼登场仍在下一轮。

- 2026-12-15 开场第二版，仍用下方 dawn 入口。opening/dawn.gd 直接使用 scenes/player.tscn 和 silver_stitch/fable/actor.gd 的共享演出控制，撤去谷地跑姿覆盖与提篮 reach，整体等比缩放，篮柄跟随原手挂点。没有改共享角色或鹿眠谷。tools/dawn_tree.py 重做 3 种树，主枝减量、连续树皮。tools/dawn_house.py 补右侧窗墙、檐坡和沿坡石基。村口床单为普通晾衣，影子演出待定。check.gd 的 walk、jump、turn 均到林口，共享姿势和篮柄误差检查通过。新版实录 exports/dawn/dawn2.mp4。下方跑分是第一版数据。下一步先看新版提篮摆幅、树形与木屋侧墙是否合适。

- 第一轮实机入口 `第一幕·通往外婆家的路.bat`（dawn），对应 `godot_project/opening/dawn.tscn`，独立试玩，不覆盖旧 road、鹿眠谷或存档。剧本及时间表见 [第一章](docs/opening_story.md)。已接前两场，开门 2.3 秒后可 A/D、空格，R 重演，沿村口到白桦牧场再到林口约 33 秒。原骨骼与提篮、三处矮墙和浅沟木板、风动花草床单、分层远村和风车、十句字幕。Blender 5.2 重建 tools/dawn_house.py、dawn_tree.py，py 运行 tools/dawn_path.py、dawn_sky.py 重建路面和绘制远景，之后 Godot --import。
- Godot 4.4.1 `--path godot_project --headless --fixed-fps 60 --script res://opening/check.gd -- walk` 及末参 jump 都通过，四处落脚、终点停稳、末句字幕通过。1280×720 Vulkan Intel Arc，移除 headless 和 fixed-fps，添加 --disable-vsync，末参 bench，自动路线均值 59.96 FPS，P95 帧间隔 16.69 ms，见 exports/dawn/bench.log。实录 exports/dawn/opening.mp4。未人工验收。下一步按试玩意见调开场，第二轮从林口衔接狼从远景下坡、并肩交谈。大路绕山，旧邮桥仅在斩棘后的鹿眠谷，旧图共桥说明已过时，后续岔路时同步更新。

## 白花幽林与最后的山坡｜2026-12-15

- 2026-12-15 通用攀爬、吃力发力节奏与 5 秒悬挂疲劳升级（入口 `白花幽林·荆棘缺口.bat`）。移除 `portal.gd` 固定抓点预设，将 `godot_project/valley/ledge_grab.gd` 重构为全图 60 房通用的物理探测能力（`valley.gd` 在每个房间绑定，当前 `step` 接 9 参数含 `glide`、`post_step` 接 4 参数含 `glide`；`valley.gd` 结束帧传 `ledge.is_active()` 给 `portal.flex()` 且 `_finish_climb` 先竖直落脚再接速度，消除斜枝交接抖动）：实时射线 + 拐角二分 + 真实落差测量 + 胶囊净空校验，按下方净空自动切换两种动作——短落差（`115..245px`，如旧邮桥沿）触发吃力版屈膝撑攀（`MANTLE`，`1.183s`）；深落差（`≥245px`）及空中按住跳跃键（`Space`/`W`）向上触及单向枝干/浮木时触发高举双臂深坑长悬挂（`HANG`，`1.483s`，双臂张开留出清晰面部轮廓、全身垂悬摆荡、引体蹬腿翻腕上枝），挂在橡木上枝时同步通过 `portal.set_branch_hang()` 驱动树枝弯垂与回弹（`peak_bend=24.45`，松手回零）。攀爬发力改用非均匀吃力曲线（预沉蓄力 → 中段粘滞停顿 + 肩躯微颤 + 蹬腿借力 → 前倾压掌重心转移 → 重腿撑起，手部滑动保持 `0.00px`）；`HOLD` 最大悬挂时长延长至 **`5.0s`**（带呼吸加深、缓慢下坠、后期蹬脚与末段双臂发抖，中途按方向键或 `Space`/`W` 可随时拉起，按 `S`/反方向立刻松手）。
- 已验证：Godot 4.4.1 无头运行 `first_check.gd -- test`、`check.gd -- test`（60 房全检）、`briar_check.gd -- test first`、`stride_check.gd -- test` 及无头 + 窗口双环境 `ledge_check.gd -- test`（古桥 `1.183s` 慢攀、橡木树枝 `1.483s` 高悬攀爬、桥面左跳抓枝梢无缝落脚、悬挂 `2.50s` 中途按跳跃拉起、古桥/树枝双 `5.02s` 满时疲劳松手回弹、5 号房无预设浮木侧抓/头顶抓、正常跳 0 误抓、取消重试、无效接近、状态恢复与原上下路回归）全部零报错通过。新版 7 段实机视频 + 合集与 18 张关键帧见 `exports/valley/ledge/`（`ledge_demo_all.mp4`、`ledge_climb.mp4`、`ledge_closeup_slowmo.mp4`、`branch_hang.mp4`、`branch_closeup_slowmo.mp4`、`branch_long_hang.mp4`、`normal_jump.mp4`、`ledge_cancel.mp4` 及 `frames/01_approach.png`～`18_branch_5s_slip_land.png`）。下一步待实机试玩反馈确认慢速吃力手感与 5 秒悬挂疲劳节奏。

- 2026-12-15 地图与清理。唯一白花幽林入口 `白花幽林·荆棘缺口.bat`（first）。删除倒木试走、鹿眠谷两个旧 bat 与已完成的攀边任务单。四只小怪任务未核实完成，保留。核对 [区域全图](docs/whiteflower_journey.html) 和 atlas.gd，斩棘即入谷，1 旧邮桥和 23 桥腹对应第一幕同一座桥。大路还未接入。后续见 [精修清单](docs/whiteflower_valley.md)，未改实机。

- 2026-12-15 花草 V2，入口 `白花幽林·荆棘缺口.bat`。Blender 5.2 的 tools/portal_bridge.py、portal_crag.py、grove_rocks.py、grove_oak.py 追加 -- wind（榆树用 -- wind elm）经 grove_layers.py 分层渲染到 godot_project/valley/grove/。portal.gd 和 meadow.gdshader 接入坡石、阶面、桥身垂藤、树冠和枝梢风动，灯和光晕共用吊点。桥面只留 4 小簇动态花穗，桥侧藤蔓减至 24 串。Godot 4.4.1 无头 first_check、ledge_check、briar_check -- test first 通过。flora_capture.gd -- test first v2 实机固定机位四镜头见 exports/valley/flora_v2.mp4（12 秒），已核对画面。尚未量化帧耗，下一步按试玩反馈调密度、摆幅及性能，继续限定开场场景。

- 2026-12-15 花草 V1，用户要求按版本只打磨最初场景。入口 `白花幽林·荆棘缺口.bat`。portal.gd 接入 meadow.gdshader 草尖风动及 wildflowers.gd / wildflowers.gdshader 单网格 19 簇白花、蓝铃、草穗与蕨叶，行走拨动后回弹。已撤回风信台远景及提示试改，保留原有出口。Godot 4.4.1 渲染 first_check.gd -- test first 上下路往返通过，日志 exports/valley/flora_v1.log。flora_capture.gd -- test first 固定镜头录制 exports/valley/flora_v1.mp4。未测帧耗。下一版按反馈校准疏密、弯幅、回弹与性能，暂不做风信台。借风展开披风减速、上升气流与后续横风留到场景精修之后单独试玩，具体参数和按键待定。精英与技能仍属讨论。

- 入口 `白花幽林·荆棘缺口.bat`。修复 valley.gd 调攀边时多传 glide 的每帧报错，ledge_grab.gd 当前 post_step 接 3 参数、step 接 8 参数。tools/portal_briar.py 重做野蔷薇刺丛并导入 valley/briar.png。beast.gd 与 valley.gd 中碰刺短暂闪红、弹开，不扣心、不消耗邮差针，挥砍优先，斩开后解除阻挡并散叶。Godot 4.4.1 渲染运行 briar_check.gd -- test first，走近、冲刺弹开后单击斩断，直接边走边斩无误弹。first_check、ledge_check、check 均通过，四份错误日志为空。截图 exports/valley/briar_approach.png、briar_bounce.png、briar_clear.png。下一步按试玩反馈调触碰距离与后退力度。

- 已按 旧邮桥攀边需求 在原地图实装下路最高岩阶向右攀上旧邮桥左沿（`x=3880, y=-208`）的短促屈膝撑攀，原入口 `白花幽林·荆棘缺口.bat`（`godot_project/valley/valley.tscn`）可直接试玩。核心逻辑独立在 `godot_project/valley/ledge_grab.gd`，仅对 `valley/portal.gd`（导出局部抓点）、`valley/valley.gd`（单一移动控制权、受击/重置/安全落点防护）和 `valley/player.gd`（本地图手型/柔体次级联动与姿态复位）做最小接线，未改共享角色场景与存档。
- 已验证：Godot 4.4.1 无头运行 `res://valley/first_check.gd -- test` 与新增 `res://valley/ledge_check.gd -- test` 全部通过（覆盖短跳/早起满跳攀边接跑与停稳、正常跳过 0 误抓、按左/S/松手 0.2s 超时取消且同次腾空不重抓、贴墙/上升/背向/冲刺/攻击/桥上跳回/其他地形 0 误抓、M 暂停/受击无无敌/重置恢复、原上下两路回归）。连续攀边耗时 `0.483s`，贴石期世界空间手部滑动 `0.00px`，脚底与岩阶最小净空 `56.1`。实机短片与关键帧在 `exports/valley/ledge/`（`ledge_demo_all.mp4`、`normal_jump.mp4`、`ledge_climb.mp4`、`ledge_closeup_slowmo.mp4`、`ledge_cancel.mp4` 及 `frames/01_approach.png`～`10_cancel_land.png`）。
- 未解决/待用户确认：实机手感与节奏待用户亲自在 `白花幽林·荆棘缺口.bat` 试玩验收；如需继续打磨原画细节，可选补全 `大腿2.png`/`大腿1.png` 膝部下缘圆角（消除撑起瞬间 1 帧直切膝边露角）及近手专用「扶石/扣边」手型。下一步待人工试玩反馈决定是否微调触发窗/节奏或补画部件。

- 当前优先 `白花幽林·荆棘缺口.bat`，first 不写存档。只精修 0 荆棘缺口至 1 旧邮桥。tools/grove_oak.py 重做沿坡下扎的根系，渲染后复制 art/grove_oak/oak.png 为 godot_project/valley/grove_oak.png，连同 oak_profile.gd 更新。根 x2048..2672，枝 x2096..3632，按木材轮廓单向碰撞。上路斩棘后在 x1750 起跳，x2110 再跳，枝梢 x3500 跳往桥面。tools/portal_bridge.py 桥台向左扩画 300，portal.gd 保留原桥沿坐标。截图 exports/valley/2820_2180.png、2820_3690.png。
- valley/player.gd 用原骨骼做支撑脚、双腿屈伸、摆臂与低姿冲刺，未改速度、距离或共用角色。动作回放 exports/valley/stride.mp4（前 3 秒原速，后 6 秒半速）。与 Gemini 攀边接线合并后复测 Godot 4.4.1 --headless --fixed-fps 60，valley/first_check.gd、ledge_check.gd、stride_check.gd 加 -- test 均通过。上下路正常过桥零误抓，上枝下沉 19.24 后复位。未重测帧耗。下一步按实玩反馈核对根部上跳时机、斜坡脚底与空中冲刺衔接，爬树和二段跳未实装。

- Godot 独立场景 `godot_project/valley/valley.tscn`。白花幽林仅保留 `白花幽林·荆棘缺口.bat`，旧 ravine、valley 调试模式仍在脚本内。A/D、空格、S+空格下穿、J 攻击、K 冲刺、E 互动、M 地图、R 回休息点。沿用原骨骼，重点制作横溪倒木、滑石滩和浅滩。V6 经 tools/valley_wolf.py 渲染成 12 帧回头，行走另有独立试片。截图在 exports/valley/。
- Godot 4.4.1 `--path godot_project --headless --fixed-fps 60 --script res://valley/check.gd -- test` 检查 60 房间载入与出口数量、斩棘、倒木上路三跳、下穿至 41 再到 26、两处开闸和首块滑石下沉。其他房间大量共用原型，敌人、鹿王与成长待调，未全图跑通。下一步实际走完 41 上路三石取蜜，检查 35→12→36 高差、34 战后借风到 6。继续统一远景、敌人和人物笔触。主场景与剧情未改。

- 区域规划图 [鹿眠谷区域试走 02](docs/whiteflower_journey.html)。60 房间、88 连线、39 处遭遇，预览见 docs/whiteflower_journey.png、whiteflower_battles.png、whiteflower_section.png。Edge 实测上下两路均可开闸进鹿眠谷，下路已模拟胜出借风到风铃滩，可达 37→41→60。全部房间剖面可打开，拱脚往返不重复领银线。红扣、银线、绣针、鹿王与借风均为试案。仅 HTML，进度关闭即清，地形为 10 类示意。下一步待反馈后用原骨骼在 Godot 验证倒木、滑石滩、浅滩的跳距和遭遇节奏。

- 已交付区域讨论图 `docs/whiteflower_atlas.html`，预览 `docs/whiteflower_atlas.png`、`docs/whiteflower_encounters.png`。34 地点、48 连线、15 处遭遇。Edge 测试五条推荐路线相邻关系通过，开闸前仅潭底石门受水位限制，开闸后含可解锁捷径能到全图。单屏、敌群与放水机关均为规划示意。待看图反馈再进 Godot，先验横溪倒木、浅滩、河阶三处的跳落和遭遇空间。

- 已更新 `docs/game_design.md`、`docs/story_and_time.md` 和 `docs/whiteflower_valley.md`。狼保留亲历的记忆，终章小红帽经送餐道提前在山坡拦住狼。循环结束条件和普通重试的记忆边界待定。本轮只更新设定，已核对主线与文档链接，未改实机。
- 下次制作先试 C 方案的二维侧视山谷。用原骨骼走白花坡、倒木、河阶与根洞，关闭提示和俯瞰也能辨路、绕回。上下叠路可以用，重点是空间来源合理。接入邮桥时检查能否从桥腹认出第一幕的大路。

## 纵深实验 · 三棵橡树下｜2026-12-14

- 本次实验验证三维岔路与运镜。独立入口 `三棵橡树下.bat`，`godot_project/bend/crossing.tscn`。保留旧版和主游戏。实机录像 `exports/ThreeOaks.mp4`（约 38 秒，自动输入，无声）。
- 大路过石桥，橡树下 W 转入纵深小路，第二幕 J 开荆棘，上游过溪绕回外婆家。可逆行，A / D 移动，空格跳，E 进门，1 / 2 切幕，M 俯瞰，R 重置。第一幕室内仍预留，进门临时重返桥头，未接银绣剧情。
- Godot 4.4.1 `--path godot_project --headless --fixed-fps 60 --script res://bend/walk.gd` 已通过大路、回访、荆棘权限、绕行与逆行。录像已抽帧。下一步按试玩反馈复查 18–20 秒和 32–35 秒镜头，侧面骨骼转身感不足，树干短暂遮挡，验证转向时人物朝向和路线可读性。

## 上一版 · 通往外婆家的路｜2026-12-14

- 用户确认两幕共用地图，大路永远可走。第二幕走大路应再次经历第一幕，彩蛋未定。入口 `通往外婆家的路.bat`，独立场景 `godot_project/road/road.tscn`。主游戏未切换。
- path.gd 和 valley.gd 共用地形，road.gd 驱动原骨骼、双拱桥、木桥下穿、跳回树根、荆棘与树洞回环。1 / 2 切幕，M 全景，S + 空格下穿，J 斩击，E 进门或树洞，R 重置。旧试片、导演版、美术对比 BAT 已归档在 `exports/road/legacy_launchers.zip`。
- 已在 Godot 4.4.1 用 `--path godot_project --headless --fixed-fps 60 --script res://road/check.gd` 验证两幕大路、回桥头、树根往返、荆棘权限和树洞双向通行。全景见 `exports/road/overview.png`。
- 目前是可玩地形原型。门口临时回桥头，第二幕临时直接可挥剑。下一步先试玩看路线可读性，再按 `docs/story_and_time.md` 制作可重复的第一幕室内段，确保两幕从同一扇门进入同一剧情。将第二幕 J 测试改为银绣演出取得能力后才开放。树洞为本轮试验设计。
- 第五稿 `godot_project/silver_stitch/fable/story.tscn` 已录屏并通过流程与恢复测试，详见 `docs/silver_stitch_fable.md`。童年角色、披风和外婆晾床单仍待重做。

## 大灰狼 V6 · 林间相遇说话版｜2026-12-15

入口 `大灰狼·林间相遇.bat`，C 切近景。全身与近景在 `exports/valley/WolfTalk.mp4`、`WolfTalkClose.mp4`。独立预览以两句无声口型替换轻嗅，四节尾骨加大摆幅并逐节延迟，走近、收步、说话均 24 fps。原轻嗅视频保留。源文件 `art/grey_wolf/motion/WolfTalk.blend`，同目录 README.md 有帧段。Blender 检查通过，Godot 4.4.1 check_listen.gd、check_motion.gd 及双机位录制通过，已修正停步交界处计时误差。未改鹿眠谷剧情。下一步如有对白音频，按实际音节调整 talk.py 中 beats 后重新渲染。

## Gemini 外婆家独立试玩｜2026-12-14

入口 `外婆家试玩.bat`，从门前开始。Antigravity CLI 输出室内源码，整理为 `godot_project/indoor_demo/interior.gd`，demo.gd 继承大路并接入敲击音效和回桥，原版未改。Godot 4.4.1 无界面运行 `--path godot_project --fixed-fps 60 --script res://indoor_demo/check.gd` 通过重置、两次入场、对话、按键回显、间隔敲击、回桥。下一步按 docs/gemini_indoor_qa.md 人工验收画面、音效和失焦，暂停未实现。室内为绘图占位，第二次回桥暂留第二幕。
