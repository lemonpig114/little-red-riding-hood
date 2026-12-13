# 外婆的后院 · 场景制作验证

本轮建议保留 **有碰撞的三维场景、原角色骨骼和分层绘制的植被**。以中景作为定色基准，再用全景检查落脚处，用近景检查影子和接缝。这里只验证白天后院，童年人物、外婆对白、卧室转场和完整取剑戏留在剧本阶段。

## 试玩

双击根目录的「外婆的后院.bat」，或在 Godot 4.4.1 打开 `res://courtyard/yard.tscn` 后按 F6。主游戏入口未改。起点在晾布左边，先按 2，再按 J。往左跳上台阶去家门，往右跳上井台。按 R 可以带回起点。

| 操作 | 效果 |
|---|---|
| A、D 或左右方向键，空格或 W | 行走、跳跃。走开或跳起可中断影子的独立动作 |
| 1、2、3 | 同一个透视相机移动到全景、中景和近景 |
| J、Z 或鼠标左键 | 晾布左侧触发约五秒的独立影子表演 |
| F | 切换原色和统一光色。保留投影和碰撞 |
| H、R、Esc | 隐藏或恢复提示、复位、退出 |

## 下一张地图怎么做

1. 先拿现有小红帽在灰盒中跑一遍，按脚下的接触点标记地面。平台的可见边和碰撞共用 `set.gd` 的 STEPS。先定路线再安排前景枝叶。此版屋前两级和井侧三级均有实体碰撞。
2. 对镜头推进时会露出侧面的物体建模。房屋使用 `cottage.gd` 里的梁柱、瓦檐、凸窗和门洞。低矮花草、树冠和远山按深度分层。椅子、井和苹果树仍为平面素材。若以后改成大幅绕拍，优先重做井与树干。
3. 先在中景对照角色的发色、披风与裙摆。初版金色房树合图已舍弃。新树与花草通过 `paint.gdshader` 压缩亮点，把中间色分配给灰绿与旧木色，降低重复的金黄。窗户留暖，远景偏灰蓝。树影使用 `sun.gdshaderinc` 的统一世界坐标。两种模式的对照是整组渲染处理的差别，不能单独归因给某一个参数。
4. 布面用网格和固定上缘的风动着色器。角色与影子分别渲染一套原骨骼，影子按世界坐标投到布面。它能在人物放下手时自行举剑。F 对照不改变这段交互。当前为风动近似，没有做物理布料碰撞。
5. 检查全景角色能否从房前、枝叶和井边分离，再看中景红披风是否仍然抢眼，最后看近景有没有纹理拉伸。当前中景最适合这场戏。近景能看出山墙边缘规整，全景有重复的篱笆和草簇，精修应先处理这两处。暂不批量生产。

## 复验

在项目根目录用 PowerShell 运行。截图与录像输出目录为本地的 exports。对照页与 MP4 也在该目录中，属于本地交付文件。

```powershell
$g = (Get-Content .\godot_path.txt -Raw).Trim() -replace '\.exe$', '_console.exe'
New-Item -ItemType Directory -Force exports | Out-Null
& $g --headless --path godot_project --import
& $g --headless --path godot_project --fixed-fps 60 --script res://tests/courtyard_check.gd
& $g --path godot_project --windowed --resolution 1600x900 --fixed-fps 24 res://courtyard/yard.tscn -- stills
& $g --path godot_project --windowed --resolution 1600x900 --fixed-fps 24 --write-movie ../exports/yard_take.avi res://courtyard/yard.tscn -- reel
ffmpeg -n -i exports/yard_take.avi -t 16.666667 -pix_fmt yuv420p -vcodec libx264 -crf 17 -af "afade=t=out:st=16.0:d=0.6" -c:a aac -b:a 160k -movflags +faststart exports/GrandmasYard.mp4
```

## 美术素材与原始提示词

使用内置 ImageGen。以下四份入选素材存放于 [godot_project/assets/courtyard](../godot_project/assets/courtyard/)。apple 和 kit 参考现有的 `godot_project/assets/silver_stitch/memory.png`。谷地为不透明远景，其余三项保留透明通道。以下文字对应生成时的源素材，实际色彩由 Godot 着色器重新处理。没有把原始回忆插画放进后院。

### valley.png

Use case: stylized-concept. Create a production asset for our original side-scrolling fairytale game. Style guide: richly detailed vintage European illustrated book: elegant fine dark sepia line accents, painterly washes and broken drybrush tempera, nuanced pigments, warm honey rim light from upper LEFT and cool desaturated mauve shadows, muted sage and old gold, fine natural edge detail. NO characters, silhouettes of people, lettering, interface, logos or borders. Level front view from the side of a platformer. Wide cinematic landscape background, 16:9, full bleed opaque. A distant hazy wooded valley in early summer with gentle golden morning sunlight filtering from upper left, overcast luminous buttercream sky with pale blue breaks, receding layers of blue-grey hazy hills, distant clusters of tall deciduous woodland and cypresses disappearing in pearl and ochre mist, a few tiny rooftops of a remote hamlet on far right. Muted low contrast, light and luminous center. Distant scenery only, entire bottom third is mid-distance cool shadowed blue sage treetops, open tops. No nearby objects, no foreground, no framing trunk, no big buildings, no yard, no laundry.

### kit.png

Use case: stylized-concept. Create a production asset for our original side-scrolling fairytale game. Image 1 only guides painting technique, time of day and palette. Match that richly detailed vintage European illustrated book: elegant fine dark sepia line accents, painterly washes and broken drybrush tempera, nuanced pigments, warm honey rim light from upper LEFT and cool desaturated mauve shadows, muted sage and old gold, fine natural edge detail. NO characters, silhouettes of people, lettering, interface, logos or borders. Level front view from the side of a platformer. Landscape 3:2 TRANSPARENT BACKGROUND game prop sprite atlas, exactly THREE separate horizontal rows of cutout assets. Leave clear transparent gaps between rows. TOP THIRD one horizontal long uninterrupted side elevation of a low garden retaining wall made of uneven mossy muted umber fieldstone bricks in 4-5 courses, straight grassy horizontal top edge with tiny daisies, creeping ivy, dark brown earth bottom. Spans entire width of canvas to the left and right edges; NO perspective. MIDDLE THIRD separate long horizontal uninterrupted wild hedgerow of lush sunlit overgrown meadow grasses, little wild white daisies, small lavender spikes and tangled dark brambles, dense near bottom, very delicate irregular transparent top. BOTTOM THIRD exactly three completely separate isolated objects with transparent space between them: left an empty weathered blue-grey wooden rocking chair seen in profile facing right, center an old rustic wooden split rail fence section covered in climbing roses, right a round squat stone garden well with wooden crank and small bucket, no roof. Absolutely no other objects. No text, horizontal lines or divisions, no swatches. Arrange in three rows as specified.

### linen.png

Use case: stylized-concept. Create a production asset for our original side-scrolling fairytale game. Style guide: richly detailed vintage European illustrated book: elegant fine dark sepia line accents, painterly washes and broken drybrush tempera, nuanced pigments, warm honey rim light from upper LEFT and cool desaturated mauve shadows, muted sage and old gold, fine natural edge detail. NO characters, silhouettes of people, lettering, interface, logos or borders. Level front view from the side of a platformer. Transparent alpha background, one complete freestanding object, no scenery behind it, no floor or drop shadow underneath, no outline halo, no cropping. Use nearly all canvas. A single empty unpatterned warm ivory rectangular white linen bedsheet for the washing line, hanging vertically, viewed straight on orthographic elevation. Aspect ratio of the sheet about 1.35 wide to 1 tall, nearly fills the image. Thin fine tiny scalloped openwork lace bottom hem, stitched edges. Mostly smooth, subtle vertical drape creases along sides, soft finely visible linen weave, cream highlights and muted warm apricot shadows. The TOP edge spans straight horizontally and almost touches the upper frame. Make interior plain and luminous to receive a shadow in the game. No visible cast shadow on fabric. No rope, no clips, no flowers, no people, no body or object shadows, no drawings or motifs.

### apple.png

Use case: stylized-concept. Create a production asset for our original side-scrolling fairytale game. Image 1 only guides painting technique, time of day and palette. Match that richly detailed vintage European illustrated book: elegant fine dark sepia line accents, painterly washes and broken drybrush tempera, nuanced pigments, warm honey rim light from upper LEFT and cool desaturated mauve shadows, muted sage and old gold, fine natural edge detail. NO characters, silhouettes of people, lettering, interface, logos or borders. Level front view from the side of a platformer. Transparent alpha background, one complete freestanding object, no scenery behind it, no floor or drop shadow underneath, no outline halo, no cropping. Use nearly all canvas. Wide, majestic ancient asymmetric apple tree. A whole, gently twisted, dark gnarled trunk a little right of center with twisting exposed roots, branches reaching left, many individual dainty olive and green gold leaf clusters with pockets of light and small muted red apples here and there. Open areas of true transparency between the branches, dappled edges. Silhouette wider than tall. Weighty, richly shaded. No buildings, no ground plane.
