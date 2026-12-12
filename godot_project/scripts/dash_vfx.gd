extends Node2D
class_name DashVFX

## 血红残影冲刺特效：按原绘制层序扁平化快照小红帽当前所有部件的世界姿态，
## 全部以 z_index=0 放入 CanvasGroup 合批渲染，再经血红残影 Shader 染出无接缝黑红剪影 + 鲜红边缘光！

const AFTERIMAGE_SHADER := preload("res://shaders/dash_afterimage.gdshader")

static var hk_clean_vfx_mode: bool = true

var _target: Node2D = null
var _facing: int = 1
var _tracking: bool = true
var _elapsed: float = 0.0
var _spawn_accum: float = 0.0
var _spawn_interval: float = 0.038

var _burst_origin: Vector2 = Vector2.ZERO
var _burst_duration: float = 0.24
var _ghosts: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func start_trail(target: Node2D, facing: int) -> void:
	_rng.randomize()
	_target = target
	_facing = facing
	_tracking = true
	_burst_origin = target.global_position
	global_position = Vector2.ZERO
	z_index = 4

	if hk_clean_vfx_mode:
		_burst_duration = 0.16
		_spawn_interval = 0.064
		_spawn_particles(_burst_origin, 8, true)
	else:
		_spawn_afterimage(0.28)
		_spawn_particles(_burst_origin, 14, true)


func stop_tracking() -> void:
	if _tracking and is_instance_valid(_target) and not hk_clean_vfx_mode:
		_spawn_afterimage(0.22)
	_tracking = false


func _collect_visual_parts(node: Node, out: Array[Dictionary]) -> void:
	if node is Sprite2D or node is Polygon2D:
		var ci := node as CanvasItem
		if ci.is_visible_in_tree():
			var depth := ci.z_index
			var parent := ci
			while parent.z_as_relative and parent.get_parent() is CanvasItem:
				parent = parent.get_parent() as CanvasItem
				depth += parent.z_index
			out.append({
				"node": ci,
				"z": depth,
				"order": out.size(),
			})
	for child in node.get_children():
		_collect_visual_parts(child, out)


func _spawn_afterimage(life: float) -> void:
	if not is_instance_valid(_target):
		return
	var rig := _target.get_node_or_null("RigRoot") as Node2D
	if rig == null:
		return

	var parts: Array[Dictionary] = []
	_collect_visual_parts(rig, parts)
	if parts.is_empty():
		return

	# 按原始 z_index 从小到大排序，确保扁平化后层叠顺序 100% 还原原画！
	parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["z"]) != int(b["z"]):
			return int(a["z"]) < int(b["z"])
		return int(a["order"]) < int(b["order"])
	)

	var group := CanvasGroup.new()
	group.global_position = _target.global_position
	group.z_index = 0
	group.z_as_relative = false
	group.fit_margin = 90.0
	group.clear_margin = 40.0

	var mat := ShaderMaterial.new()
	mat.shader = AFTERIMAGE_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("facing", float(_facing))
	if hk_clean_vfx_mode:
		mat.set_shader_parameter("dark_body_color", Color(0.15, 0.12, 0.21))
		mat.set_shader_parameter("crimson_rim_color", Color(0.64, 0.55, 0.72))
		mat.set_shader_parameter("opacity", 0.38)
	group.material = mat

	var inv_group := Transform2D(0.0, _target.global_position).affine_inverse()
	for entry in parts:
		var src := entry["node"] as Node2D
		var copy: Node2D = null
		if src is Polygon2D:
			var sp := src as Polygon2D
			var cp := Polygon2D.new()
			cp.texture = sp.texture
			cp.polygon = sp.polygon
			cp.uv = sp.uv
			cp.polygons = sp.polygons
			cp.color = sp.color
			if sp.material is ShaderMaterial:
				# 克隆并定格当前瞬间的披风/裙摆/长发风动弯曲！
				cp.material = sp.material.duplicate()
			copy = cp
		elif src is Sprite2D:
			var ss := src as Sprite2D
			var cs := Sprite2D.new()
			cs.texture = ss.texture
			cs.offset = ss.offset
			cs.centered = ss.centered
			cs.flip_h = ss.flip_h
			cs.flip_v = ss.flip_v
			cs.modulate = ss.modulate
			copy = cs
		if copy != null:
			# 全部 z_index = 0，100% 归入 CanvasGroup 离屏合批，整身零接缝染红！
			copy.z_index = 0
			copy.z_as_relative = true
			copy.transform = inv_group * src.global_transform
			group.add_child(copy)

	add_child(group)
	_ghosts.append({
		"node": group,
		"mat": mat,
		"age": 0.0,
		"life": life,
		"drift_x": -float(_facing) * _rng.randf_range(35.0, 68.0),
	})


func _spawn_particles(origin: Vector2, count: int, is_burst: bool) -> void:
	var f := float(_facing)
	for i in range(count):
		var kind := i % 3 # 0 = 细血红风丝, 1 = 暗墨滴, 2 = 暗红花瓣
		var y_off := _rng.randf_range(-195.0, -24.0)
		var spd := _rng.randf_range(240.0, 540.0) if (is_burst and kind == 0) else _rng.randf_range(80.0, 260.0)
		_particles.append({
			"kind": kind,
			"pos": origin + Vector2(_rng.randf_range(-18.0, 18.0), y_off),
			"vel": Vector2(-f * spd, _rng.randf_range(-65.0, 45.0)),
			"age": 0.0,
			"life": _rng.randf_range(0.16, 0.36 if kind != 0 else 0.22),
			"size": _rng.randf_range(26.0, 66.0) if kind == 0 else _rng.randf_range(4.5, 9.5),
			"width": _rng.randf_range(1.4, 2.5) if kind == 0 else _rng.randf_range(3.5, 6.5),
			"rot": _rng.randf_range(0.0, TAU),
			"rot_vel": _rng.randf_range(-9.0, 9.0),
		})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt

	if _tracking and is_instance_valid(_target):
		_spawn_accum += dt
		if _spawn_accum >= _spawn_interval:
			_spawn_accum -= _spawn_interval
			if not hk_clean_vfx_mode:
				_spawn_afterimage(0.24)
				_spawn_particles(_target.global_position, 3, false)
			else:
				_spawn_afterimage(0.145)
				_spawn_particles(_target.global_position, 3, false)

	for i in range(_ghosts.size() - 1, -1, -1):
		var g: Dictionary = _ghosts[i]
		g["age"] += dt
		var p := clampf(float(g["age"]) / float(g["life"]), 0.0, 1.0)
		var gnode: Node2D = g["node"]
		if p >= 1.0:
			if is_instance_valid(gnode):
				gnode.queue_free()
			_ghosts.remove_at(i)
		else:
			if is_instance_valid(gnode):
				gnode.position.x += float(g["drift_x"]) * dt
			(g["mat"] as ShaderMaterial).set_shader_parameter("progress", p)

	var alive_p := 0
	for pt in _particles:
		pt["age"] += dt
		if pt["age"] < pt["life"]:
			alive_p += 1
			pt["pos"] += pt["vel"] * dt
			pt["vel"] *= exp(-5.4 * dt)
			if pt["kind"] == 1:
				pt["vel"].y -= 35.0 * dt
			elif pt["kind"] == 2:
				pt["vel"].y += 145.0 * dt
				pt["rot"] += pt["rot_vel"] * dt

	queue_redraw()
	if not _tracking and _ghosts.is_empty() and alive_p == 0 and _elapsed >= _burst_duration:
		queue_free()


func _draw() -> void:
	var f := float(_facing)

	if hk_clean_vfx_mode:
		# 极简减淡纯白破风环 + 轻薄银白风丝（呼应白刃剑光，不抢眼！）
		if _elapsed < _burst_duration:
			var bp := clampf(_elapsed / _burst_duration, 0.0, 1.0)
			var fade := pow(1.0 - bp, 1.45)
			var center := _burst_origin + Vector2(-f * lerpf(6.0, 32.0, bp), -110.0)
			var rx := lerpf(10.0, 38.0, pow(bp, 0.45))
			var ry := lerpf(32.0, 108.0, pow(bp, 0.45))
			var rpts := PackedVector2Array()
			for k in range(25):
				var a := float(k) / 24.0 * TAU
				rpts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
			draw_polyline(rpts, Color(0.72, 0.77, 0.88, fade * 0.32), 1.8 * fade, true)

		for pt in _particles:
			if pt["age"] >= pt["life"]:
				continue
			var t := 1.0 - float(pt["age"]) / float(pt["life"])
			var pos: Vector2 = pt["pos"]
			var v: Vector2 = pt["vel"]
			var dir := v.normalized() if v.length_squared() > 1.0 else Vector2(-f, 0.0)
			var l: float = float(pt["size"]) * (1.2 if int(pt["kind"]) == 0 else 2.4) * t
			draw_line(pos - dir * l * 0.3, pos + dir * l, Color(0.90, 0.95, 1.0, 0.50 * t), 1.8 * t, true)
		return

	# 1. 起步单道克制的黑红立体破空环
	if _elapsed < _burst_duration:
		var bp := clampf(_elapsed / _burst_duration, 0.0, 1.0)
		var fade := pow(1.0 - bp, 1.4)
		var center := _burst_origin + Vector2(-f * lerpf(6.0, 26.0, bp), -110.0)
		var rx := lerpf(10.0, 42.0, pow(bp, 0.48))
		var ry := lerpf(36.0, 118.0, pow(bp, 0.48))
		var rpts := PackedVector2Array()
		for k in range(33):
			var a := float(k) / 32.0 * TAU
			rpts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(rpts, Color(0.02, 0.004, 0.008, fade * 0.88), 8.5 * fade, true)
		draw_polyline(rpts, Color(1.15, 0.05, 0.09, fade * 0.90), 3.4 * fade, true)
		draw_polyline(rpts, Color(1.62, 0.34, 0.38, fade * 0.78), 1.2 * fade, true)

	# 2. 黑红风丝 / 暗墨滴 / 暗红花瓣
	for pt in _particles:
		if pt["age"] >= pt["life"]:
			continue
		var t := 1.0 - float(pt["age"]) / float(pt["life"])
		var pos: Vector2 = pt["pos"]
		var kind: int = pt["kind"]
		if kind == 0:
			var v: Vector2 = pt["vel"]
			var dir := v.normalized() if v.length_squared() > 1.0 else Vector2(-f, 0.0)
			var l: float = float(pt["size"]) * t
			draw_line(pos - dir * l * 0.3, pos + dir * l, Color(1.22, 0.07, 0.12, 0.90 * t), float(pt["width"]) * t, true)
		elif kind == 1:
			draw_circle(pos, float(pt["size"]) * (0.45 + 0.55 * t), Color(0.02, 0.004, 0.008, 0.88 * t))
		else:
			var r: float = float(pt["size"]) * (0.6 + 0.4 * t)
			var rot: float = pt["rot"]
			var fwd := Vector2(cos(rot), sin(rot))
			var side := Vector2(-fwd.y, fwd.x)
			draw_colored_polygon(PackedVector2Array([
				pos + fwd * r,
				pos + side * (r * 0.46),
				pos - fwd * (r * 0.72),
				pos - side * (r * 0.46),
			]), Color(1.05, 0.05, 0.10, 0.92 * t))
