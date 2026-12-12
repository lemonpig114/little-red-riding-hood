extends Node2D
class_name GroundDustVFX

## 贴地尘烟与砸地气浪特效（起跳 / 深屈膝落地 / 冲刺起步 / 第4段雷霆砸地）
## 使用柔边丝缕烟雾贴图 + 流动侵蚀 Shader，保持《终焉的莉莉》暗黑冷月手绘氛围！

const MIST_SHADER := preload("res://shaders/blood_mist.gdshader")
const MIST_TEX_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_mist_0.png",
	"res://assets/vfx/blood/blood_mist_1.png",
	"res://assets/vfx/blood/blood_mist_2.png",
	"res://assets/vfx/blood/blood_mist_3.png",
	"res://assets/vfx/blood/blood_mist_4.png",
	"res://assets/vfx/blood/blood_mist_5.png",
]

static var _mist_textures: Array[Texture2D] = []
static var _shared_mist_mat: ShaderMaterial = null

var _elapsed: float = 0.0
var _duration: float = 0.45
var _puffs: Array[Dictionary] = []
var _shock_waves: Array[Dictionary] = []
var _debris: Array[Dictionary] = []
var _puff_layer: _DustPuffLayer = null
var _rng := RandomNumberGenerator.new()


static func _ensure_mist_assets() -> void:
	if _mist_textures.is_empty():
		for p in MIST_TEX_PATHS:
			var tex: Texture2D = null
			if ResourceLoader.exists(p):
				tex = load(p) as Texture2D
			if tex == null:
				var abs_p := ProjectSettings.globalize_path(p)
				if FileAccess.file_exists(abs_p):
					var img := Image.load_from_file(abs_p)
					if img != null and not img.is_empty():
						tex = ImageTexture.create_from_image(img)
			if tex != null:
				_mist_textures.append(tex)
	if _shared_mist_mat == null:
		_shared_mist_mat = ShaderMaterial.new()
		_shared_mist_mat.shader = MIST_SHADER
		_shared_mist_mat.set_shader_parameter("flow_speed", 0.34)
		_shared_mist_mat.set_shader_parameter("flow_amp", 0.026)
		_shared_mist_mat.set_shader_parameter("core_darken", 0.22)
		_shared_mist_mat.set_shader_parameter("erosion_strength", 0.32)


func _ensure_puff_layer() -> void:
	_ensure_mist_assets()
	if _puff_layer == null:
		_puff_layer = _DustPuffLayer.new()
		_puff_layer.owner_vfx = self
		_puff_layer.z_as_relative = true
		_puff_layer.z_index = 0
		_puff_layer.material = _shared_mist_mat
		add_child(_puff_layer)


## 起跳 / 落地尘烟（向两侧贴地翻滚散开）
func setup_land_or_jump(strength: float = 1.0, is_land: bool = true) -> void:
	_rng.randomize()
	_ensure_puff_layer()
	z_index = 28
	_duration = 0.42 if is_land else 0.30

	var count := int(round(lerpf(6.0, 12.0, clampf(strength, 0.2, 1.3)))) if is_land else 6
	for i in range(count):
		var side := -1.0 if (i % 2 == 0) else 1.0
		var spd := _rng.randf_range(75.0, 210.0) * (0.65 + 0.50 * strength)
		_puffs.append({
			"pos": Vector2(side * _rng.randf_range(4.0, 24.0), _rng.randf_range(-6.0, 1.0)),
			"vel": Vector2(side * spd, _rng.randf_range(-42.0, -10.0) if is_land else _rng.randf_range(-28.0, -4.0)),
			"r0": _rng.randf_range(5.0, 10.0) * (0.7 + 0.35 * strength),
			"r1": _rng.randf_range(16.0, 30.0) * (0.75 + 0.40 * strength),
			"age": 0.0,
			"life": _rng.randf_range(0.24, 0.44 if is_land else 0.30),
			"color": Color(0.32, 0.36, 0.44, 0.42) if (i % 3 != 0) else Color(0.14, 0.15, 0.20, 0.50),
		})

	if is_land and strength >= 0.45:
		_shock_waves.append({
			"rx0": 14.0,
			"rx1": lerpf(58.0, 108.0, clampf(strength, 0.4, 1.2)),
			"ry0": 4.0,
			"ry1": lerpf(10.0, 18.0, clampf(strength, 0.4, 1.2)),
			"life": 0.24,
			"is_crimson": false,
		})
		for _d in range(int(round(4.0 + strength * 4.0))):
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			_debris.append({
				"pos": Vector2(side * _rng.randf_range(4.0, 20.0), -2.0),
				"vel": Vector2(side * _rng.randf_range(80.0, 240.0), _rng.randf_range(-190.0, -85.0) * strength),
				"size": _rng.randf_range(2.2, 4.4),
				"age": 0.0,
				"life": _rng.randf_range(0.26, 0.48),
				"color": Color(0.45, 0.48, 0.56, 0.85),
			})


## 冲刺起步 / 急停掠地尘烟（沿反方向喷射）
func setup_dash_kick(facing: int) -> void:
	_rng.randomize()
	_ensure_puff_layer()
	z_index = 28
	_duration = 0.36
	var back := -float(facing)
	for i in range(8):
		var spd := _rng.randf_range(120.0, 320.0)
		_puffs.append({
			"pos": Vector2(back * _rng.randf_range(0.0, 22.0), _rng.randf_range(-12.0, 0.0)),
			"vel": Vector2(back * spd, _rng.randf_range(-46.0, -8.0)),
			"r0": _rng.randf_range(5.0, 10.0),
			"r1": _rng.randf_range(16.0, 28.0),
			"age": 0.0,
			"life": _rng.randf_range(0.20, 0.38),
			"color": Color(0.26, 0.14, 0.18, 0.44) if (i % 3 == 0) else Color(0.26, 0.30, 0.38, 0.40),
		})


## 第4段雷霆砸地：干净大气的黑红地面震荡气浪 + 两侧翻滚黑墨尘烟 + 暗红飞屑
func setup_finisher_slam(facing: int) -> void:
	_rng.randomize()
	_ensure_puff_layer()
	z_index = 44
	_duration = 0.62
	var f := float(facing)

	# 1. 一道干净有力的扁椭圆贴地黑红震荡环（偏向前方落刀点）
	_shock_waves.append({
		"offset": Vector2(f * 82.0, -2.0),
		"rx0": 24.0,
		"rx1": 210.0,
		"ry0": 6.0,
		"ry1": 28.0,
		"life": 0.36,
		"is_crimson": true,
	})
	# 延迟 45ms 的第二道微弱暗墨余波
	_shock_waves.append({
		"offset": Vector2(f * 96.0, -2.0),
		"rx0": 18.0,
		"rx1": 150.0,
		"ry0": 5.0,
		"ry1": 20.0,
		"delay": 0.05,
		"life": 0.42,
		"is_crimson": false,
	})

	# 2. 沿地面向前后翻滚推开的黑墨/暗灰气浪尘团（错落生命周期）
	for i in range(14):
		var dir_x := f if (i % 3 != 0) else -f
		var spd := _rng.randf_range(110.0, 340.0) if dir_x == f else _rng.randf_range(60.0, 175.0)
		var is_ink := (i % 2 == 0)
		_puffs.append({
			"pos": Vector2(f * _rng.randf_range(12.0, 130.0), _rng.randf_range(-10.0, 2.0)),
			"vel": Vector2(dir_x * spd, _rng.randf_range(-78.0, -14.0)),
			"r0": _rng.randf_range(7.0, 14.0),
			"r1": _rng.randf_range(24.0, 44.0),
			"age": 0.0,
			"life": _rng.randf_range(0.32, 0.62),
			"color": Color(0.05, 0.015, 0.025, 0.62) if is_ink else Color(0.45, 0.08, 0.12, 0.42),
		})

	# 3. 砸地崩飞的细小碎石与暗红火星余烬（最晚熄灭，拉出参差余韵！）
	for i in range(12):
		var side := f if (i % 4 != 0) else -f
		var is_ember := (i % 2 == 0)
		_debris.append({
			"pos": Vector2(f * _rng.randf_range(20.0, 165.0), -3.0),
			"vel": Vector2(side * _rng.randf_range(95.0, 310.0), _rng.randf_range(-280.0, -110.0)),
			"size": _rng.randf_range(2.4, 4.8),
			"age": 0.0,
			"life": _rng.randf_range(0.38, 0.72),
			"color": Color(1.35, 0.14, 0.18, 0.94) if is_ember else Color(0.35, 0.38, 0.46, 0.85),
			"is_ember": is_ember,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	var alive := 0

	for pf in _puffs:
		pf["age"] += delta
		if pf["age"] < pf["life"]:
			alive += 1
			pf["pos"] += pf["vel"] * delta
			pf["vel"] *= exp(-5.2 * delta)
			pf["vel"].y -= 18.0 * delta

	for db in _debris:
		db["age"] += delta
		if db["age"] < db["life"]:
			alive += 1
			db["pos"] += db["vel"] * delta
			if db.get("is_ember", false):
				db["vel"] *= exp(-3.4 * delta)
				db["vel"].y += 160.0 * delta
			else:
				db["vel"].y += 680.0 * delta
				if db["pos"].y > 2.0:
					db["pos"].y = 2.0
					db["vel"].y *= -0.35
					db["vel"].x *= 0.65

	for sw in _shock_waves:
		var dl: float = float(sw.get("delay", 0.0))
		if _elapsed < dl + float(sw["life"]):
			alive += 1

	queue_redraw()
	if _puff_layer:
		_puff_layer.queue_redraw()
	if alive == 0 and _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	# 1. 贴地冲击涟漪环
	for sw in _shock_waves:
		var dl: float = float(sw.get("delay", 0.0))
		var t := (_elapsed - dl) / float(sw["life"])
		if t <= 0.0 or t >= 1.0:
			continue
		var fade := pow(1.0 - t, 1.45)
		var exp_t := pow(t, 0.42)
		var rx := lerpf(float(sw["rx0"]), float(sw["rx1"]), exp_t)
		var ry := lerpf(float(sw["ry0"]), float(sw["ry1"]), exp_t)
		var c: Vector2 = sw.get("offset", Vector2.ZERO)
		var pts := PackedVector2Array()
		for k in range(33):
			var a := float(k) / 32.0 * TAU
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		if sw.get("is_crimson", false):
			draw_polyline(pts, Color(0.26, 0.19, 0.27, fade * 0.38), 5.0 * fade, true)
			draw_polyline(pts, Color(0.72, 0.28, 0.34, fade * 0.54), 2.3 * fade, true)
			draw_polyline(pts, Color(0.98, 0.84, 0.78, fade * 0.48), 1.2 * fade, true)
		else:
			draw_polyline(pts, Color(0.30, 0.34, 0.44, fade * 0.55), 3.4 * fade, true)

	# 2. 柔边丝缕尘烟已由带 blood_mist.gdshader 的 _puff_layer 子节点绘制！

	# 3. 飞溅碎屑与慢熄暗红余烬
	for db in _debris:
		if db["age"] >= db["life"]:
			continue
		var t := 1.0 - float(db["age"]) / float(db["life"])
		var col: Color = db["color"]
		col.a *= t
		var s: float = float(db["size"]) * (0.45 + 0.55 * t)
		draw_circle(db["pos"], s, col)


func _draw_mist_puffs(canvas: CanvasItem) -> void:
	if _mist_textures.is_empty():
		return
	var tex_cnt := _mist_textures.size()
	for i in range(_puffs.size()):
		var pf: Dictionary = _puffs[i]
		if pf["age"] >= pf["life"]:
			continue
		var p := clampf(float(pf["age"]) / float(pf["life"]), 0.0, 1.0)
		var fade := sin(minf(p * 4.5, 1.0) * PI * 0.5) * pow(1.0 - p, 0.85)
		if fade <= 0.01:
			continue
		var r := lerpf(float(pf["r0"]), float(pf["r1"]), pow(p, 0.50))
		var tex: Texture2D = _mist_textures[i % tex_cnt]
		var sz := tex.get_size()
		var sx := (r * 3.6) / maxf(sz.x, 1.0)
		var sy := (r * 2.2) / maxf(sz.y, 1.0)
		var base_col: Color = pf["color"]
		var col := Color(base_col.r * 1.18, base_col.g * 1.18, base_col.b * 1.18, clampf(base_col.a * fade * 1.25, 0.0, 0.88))
		var pos: Vector2 = pf["pos"] + Vector2(0.0, -r * 0.35)
		var flip_x := -1.0 if (i % 2 == 1) else 1.0
		canvas.draw_set_transform_matrix(Transform2D(Vector2(sx * flip_x, 0.0), Vector2(0.0, sy), pos))
		canvas.draw_texture(tex, -sz * 0.5, col)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


class _DustPuffLayer extends Node2D:
	var owner_vfx: GroundDustVFX = null

	func _draw() -> void:
		if owner_vfx:
			owner_vfx._draw_mist_puffs(self)
