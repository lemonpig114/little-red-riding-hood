extends Node2D

## 暗黑童话风石板地面与前后景参照物（让高速奔跑、冲刺、微步走位拥有清晰锐利的速度参照系，彻底告别纯色滑冰感）


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	var left := -1800.0
	var right := 1800.0
	var top := -80.0
	var bottom := 260.0

	# 1. 深层石砌基底
	draw_rect(Rect2(left, top, right - left, bottom - top), Color(0.09, 0.10, 0.13, 1.0))
	draw_rect(Rect2(left, top, right - left, 22.0), Color(0.15, 0.17, 0.22, 1.0))

	# 2. 顶部青灰石板砖缝与高光倒角（步幅 ~96px，提供极佳的脚底贴地与滑步检测参照）
	var slab_w := 96.0
	var idx := 0
	var x := left
	while x < right:
		var w := slab_w if (idx % 3 != 1) else 72.0
		var nx := minf(x + w, right)
		var shade := 0.015 * float((idx * 7) % 3 - 1)
		draw_rect(
			Rect2(x + 1.5, top + 1.0, (nx - x) - 3.0, 18.0),
			Color(0.19 + shade, 0.21 + shade, 0.27 + shade, 1.0)
		)
		# 石板顶缘微高光
		draw_line(
			Vector2(x + 3.0, top + 1.5),
			Vector2(nx - 3.0, top + 1.5),
			Color(0.36, 0.40, 0.49, 0.78),
			2.0
		)
		# 砖间深缝
		draw_line(
			Vector2(nx, top),
			Vector2(nx, top + 22.0),
			Color(0.04, 0.05, 0.07, 0.95),
			2.5
		)
		# 下层错缝大石砖（增强镜头横移时的空间速度感）
		var row2_x := x + 36.0
		if row2_x < right:
			draw_line(
				Vector2(row2_x, top + 23.0),
				Vector2(row2_x, top + 68.0),
				Color(0.06, 0.07, 0.09, 0.75),
				2.0
			)
		# 偶尔点缀几簇暗黑哥特枯草/碎石
		if idx % 2 == 0:
			var gx := (x + nx) * 0.5
			draw_line(Vector2(gx - 4.0, top), Vector2(gx - 8.0, top - 9.0), Color(0.22, 0.25, 0.32, 0.65), 1.6)
			draw_line(Vector2(gx, top), Vector2(gx + 2.0, top - 12.0), Color(0.25, 0.28, 0.35, 0.70), 1.6)
			draw_line(Vector2(gx + 5.0, top), Vector2(gx + 10.0, top - 7.0), Color(0.20, 0.23, 0.29, 0.55), 1.5)
		x = nx
		idx += 1

	draw_line(Vector2(left, top + 22.0), Vector2(right, top + 22.0), Color(0.05, 0.06, 0.08, 0.9), 2.0)
	draw_line(Vector2(left, top + 68.0), Vector2(right, top + 68.0), Color(0.05, 0.06, 0.08, 0.65), 2.0)

	# 3. 暗黑哥特墓室石砖后墙与宽大尖拱柱廊（为血迹泼溅提供完整连续的实体墙面，彻底消除窄柱截断感！）
	var wall_top := top - 340.0
	var wall_h := 340.0
	draw_rect(Rect2(left, wall_top, right - left, wall_h), Color(0.085, 0.10, 0.135, 0.82))
	# 顶部石墙檐口横梁
	draw_rect(Rect2(left, wall_top, right - left, 14.0), Color(0.11, 0.13, 0.18, 0.90))
	draw_line(Vector2(left, wall_top + 14.0), Vector2(right, wall_top + 14.0), Color(0.04, 0.05, 0.07, 0.85), 2.0)
	# 微妙的哥特大块砌石暗纹（低对比不抢主角与刀光视线）
	var wy := wall_top + 56.0
	var row_i := 0
	while wy < top:
		draw_line(Vector2(left, wy), Vector2(right, wy), Color(0.055, 0.065, 0.09, 0.45), 1.5)
		var wx := left + (54.0 if (row_i % 2 == 1) else 0.0)
		while wx < right:
			draw_line(Vector2(wx, wy - 56.0), Vector2(wx, wy), Color(0.055, 0.065, 0.09, 0.36), 1.5)
			wx += 112.0
		wy += 56.0
		row_i += 1
	# 远景宽厚暗影哥特石柱与拱壁（自然纵深感）
	for px in [-1440.0, -1080.0, -720.0, -360.0, 0.0, 360.0, 720.0, 1080.0, 1440.0]:
		var col := Color(0.105, 0.125, 0.17, 0.65)
		draw_rect(Rect2(px - 28.0, top - 360.0, 56.0, 360.0), col)
		draw_line(Vector2(px - 28.0, top - 360.0), Vector2(px - 28.0, top), Color(0.16, 0.19, 0.25, 0.35), 1.5)
		draw_line(Vector2(px + 28.0, top - 360.0), Vector2(px + 28.0, top), Color(0.04, 0.05, 0.07, 0.65), 2.0)
		draw_rect(Rect2(px - 38.0, top - 24.0, 76.0, 24.0), Color(0.13, 0.15, 0.21, 0.78))
		draw_rect(Rect2(px - 36.0, top - 372.0, 72.0, 14.0), Color(0.13, 0.15, 0.21, 0.75))
