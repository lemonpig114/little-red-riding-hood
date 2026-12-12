extends Node2D
class_name WeaponManifestVFX

## 长剑显现/消散特效：白带灰冷雾粒子（显现时向剑身急速汇聚，消散时化尘飘散）+ 局部空间折射扭曲涟漪！

const MANIFEST_DISTORT_SHADER := preload("res://shaders/manifest_distort.gdshader")

static var _white_tex: ImageTexture = null

var _elapsed: float = 0.0
var _duration: float = 0.32
var _is_summon: bool = true
var _distort_mat: ShaderMaterial = null
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


static func _get_white_tex() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color(1.0, 1.0, 1.0, 1.0))
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex


func setup(origin_world: Vector2, blade_dir: Vector2, blade_len: float, is_summon: bool) -> void:
	_rng.randomize()
	_is_summon = is_summon
	_duration = 0.17 if is_summon else 0.48
	global_position = origin_world
	z_index = 45

	var dir := blade_dir.normalized() if blade_dir.length_squared() > 0.001 else Vector2(1.0, -0.3).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var mid_pt := dir * (blade_len * 0.48)

	# 1. 收紧贴合剑身的局部空间折射涟漪（精致修长，不再是一整大坨！）
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bbc)

	_distort_mat = ShaderMaterial.new()
	_distort_mat.shader = MANIFEST_DISTORT_SHADER
	_distort_mat.set_shader_parameter("progress", 0.0)
	_distort_mat.set_shader_parameter("is_summon", 1.0 if is_summon else 0.0)
	_distort_mat.set_shader_parameter("distort_strength", 0.002 if is_summon else 0.0015)

	var quad := Polygon2D.new()
	var rx := blade_len * 0.58
	var ry := blade_len * 0.24
	quad.texture = _get_white_tex()
	quad.material = _distort_mat
	quad.position = mid_pt
	quad.rotation = dir.angle()
	quad.polygon = PackedVector2Array([
		Vector2(-rx, -ry), Vector2(rx, -ry), Vector2(rx, ry), Vector2(-rx, ry),
	])
	quad.uv = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
	])
	add_child(quad)

	# 2. 更小更细密的灰白微尘与飘渺细丝粒子（76 颗细腻尘埃，告别大圆点！）
	var count := 28 if is_summon else 76
	for i in range(count):
		var frac := _rng.randf_range(0.02, 1.0)
		var target_pt := dir * (frac * blade_len) + perp * _rng.randf_range(-6.0, 6.0)
		var is_streak := (i % 3 == 0)
		var shade := _rng.randf_range(0.60, 0.86)
		var col := Color(shade, shade * 1.01, shade * 1.04, _rng.randf_range(0.38, 0.72))
		if is_summon:
			var offset := perp * _rng.randf_range(-38.0, 38.0) + dir * _rng.randf_range(-20.0, 20.0)
			var start_pt := target_pt + offset
			var life := _rng.randf_range(0.11, 0.22)
			_particles.append({
				"pos": start_pt,
				"start": start_pt,
				"target": target_pt,
				"vel": Vector2.ZERO,
				"age": 0.0,
				"life": life,
				"size": _rng.randf_range(6.0, 13.0) if is_streak else _rng.randf_range(0.9, 2.0),
				"streak": is_streak,
				"color": col,
			})
		else:
			# 剑尖(frac=1)最先化作极细微尘飘出，剑柄(frac=0)稍晚错时消散
			var dissolve_delay := (1.0 - frac) * 0.46 + _rng.randf_range(0.0, 0.08)
			var drift := perp * _rng.randf_range(-68.0, 68.0) + dir * _rng.randf_range(-18.0, 52.0) + Vector2(0.0, _rng.randf_range(-68.0, -20.0))
			var life := _rng.randf_range(0.42, 0.84)
			_particles.append({
				"pos": target_pt,
				"start": target_pt,
				"target": target_pt,
				"vel": drift,
				"age": -dissolve_delay,
				"life": life,
				"size": _rng.randf_range(5.0, 11.5) if is_streak else _rng.randf_range(0.8, 2.1),
				"streak": is_streak,
				"color": col,
			})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	var dp := clampf(_elapsed / _duration, 0.0, 1.0)
	if _distort_mat:
		_distort_mat.set_shader_parameter("progress", dp)

	var alive := 0
	for pt in _particles:
		pt["age"] += dt
		if pt["age"] < pt["life"]:
			alive += 1
			if pt["age"] < 0.0:
				continue
			var p := clampf(float(pt["age"]) / float(pt["life"]), 0.0, 1.0)
			if _is_summon:
				var ease_p := 1.0 - pow(1.0 - p, 2.4)
				var s_pos: Vector2 = pt["start"]
				var t_pos: Vector2 = pt["target"]
				pt["pos"] = s_pos.lerp(t_pos, ease_p)
			else:
				pt["pos"] += pt["vel"] * dt
				pt["vel"] *= exp(-3.2 * dt)
				pt["vel"].y -= 28.0 * dt

	queue_redraw()
	if dp >= 1.0 and alive == 0:
		queue_free()


func _draw() -> void:
	for pt in _particles:
		var age: float = float(pt["age"])
		var life: float = float(pt["life"])
		if age < 0.0 or age >= life:
			continue
		var p := age / life
		var fade := sin(p * PI) if _is_summon else pow(1.0 - p, 1.15)
		var col: Color = pt["color"]
		col.a *= fade
		var pos: Vector2 = pt["pos"]
		if bool(pt["streak"]):
			var dir: Vector2 = (pt["target"] - pt["start"]).normalized() if _is_summon else (pt["vel"].normalized() if (pt["vel"] as Vector2).length_squared() > 1.0 else Vector2.UP)
			var l: float = float(pt["size"]) * (0.45 + 0.55 * fade)
			draw_line(pos - dir * l * 0.5, pos + dir * l * 0.5, col, maxf(1.05 * fade, 0.6), true)
		else:
			var r: float = float(pt["size"]) * (0.55 + 0.45 * fade)
			draw_circle(pos, r * 1.35, Color(col.r, col.g, col.b, col.a * 0.28))
			draw_circle(pos, r, col)
