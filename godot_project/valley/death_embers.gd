extends Node2D

# Hand-painted watercolor death shatter + refined high-impact fluid blood + lingering aftermath.
# Uses the project's full hand-painted fluid architecture (matched to bridge_blood.gd's fine scale):
#   - Ghost thorn pocket watch + delicate spiderweb glass-fracture cracks during 0.14s freeze
#   - 48 irregular watercolor broken glass splinters (death_shard.gdshader + paper_grain.png)
#   - Refined, natural, high-impact fluid blood (whip-ejection -> suspended slow-mo fluid arcs):
#       * 1 tight 4-frame hand-painted impact splash + 2 offset sleek eroding sprays via blood_vfx.gdshader
#       * 7 well-separated curved tearing wine-crimson liquid ribbons via blood_sheet.gdshader
#       * 24 curved parabolic liquid filaments (DeathBloodJet) with dark ink edge, specular spine & neck breakup
#       * 6 brief hair-thin launch accents + 125 delicate micro-beads for crisp scale contrast
#       * 74 razor-crisp tapered watercolor teardrops via blood_drop.gdshader (curved tails + ink rim)
#       * 4 soft translucent wine-crimson ink-mist wisps behind hero via blood_mist.gdshader
#       * Real hand-painted watercolor ground puddles (blood_puddle_0..3.png + blood_vfx.gdshader) + bounce droplets
#   - Rising pale gold & moon-blue embers

const PAPER_TEX := preload("res://opening/midground/textures/paper_grain.png")
const WATCH_TEX := preload("res://opening/bed/briar_watch.png")
const SHARD_SHADER := preload("death_shard.gdshader")
const BLOOD_SHEET_SHADER := preload("blood_sheet.gdshader")
const BLOOD_MIST_SHADER := preload("res://shaders/blood_mist.gdshader")
const BLOOD_VFX_SHADER := preload("res://shaders/blood_vfx.gdshader")
const BLOOD_DROP_SHADER := preload("res://shaders/blood_drop.gdshader")

const WATCH_PIVOT := Vector2(624.0, 746.0)
const IMPACT_PIVOT_X_RATIO := 0.234
const FRAME_WEIGHTS: Array[float] = [0.10, 0.14, 0.24, 0.52]
const COL_CRIMSON := Color(0.80, 0.042, 0.130)
const COL_MID := Color(0.54, 0.018, 0.082)
const COL_DARK := Color(0.16, 0.010, 0.030)

var QUAD_UV := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])

var real_age := 0.0
var sim_age := 0.0
var floor_y := 0.0
var hit_dir := -1.0
var hero_offset := Vector2.ZERO
var _burst_spawned := false
var _rng := RandomNumberGenerator.new()

var _watch_ghost: Sprite2D
var _puddle_layer: Node2D
var _mist_layer: Node2D
var _blood_vfx_layer: Node2D
var _blood_sheet_layer: Node2D
var _blood_jet_layer: Node2D
var _blood_drop_layer: Node2D
var _crack_layer: Node2D
var _shard_layer: Node2D
var _ember_layer: Node2D

var _mist_mat: ShaderMaterial
var _vfx_mat: ShaderMaterial
var _puddle_mat: ShaderMaterial
var _sheet_mat: ShaderMaterial
var _drop_mat: ShaderMaterial
var _shard_mat: ShaderMaterial

var _mist_textures: Array[Texture2D] = []
var _spray_textures: Array[Texture2D] = []
var _impact_textures: Array[Texture2D] = []
var _puddle_textures: Array[Texture2D] = []

var _cracks: Array[Dictionary] = []
var _shards: Array[Dictionary] = []
var _impact_bursts: Array[Dictionary] = []
var _sprays: Array[Dictionary] = []
var _sheets: Array[Dictionary] = []
var _mists: Array[Dictionary] = []
var _jets: Array[DeathBloodJet] = []
var _specks: Array[Dictionary] = []
var _puddles: Array[Dictionary] = []


class DeathBloodJet:
	var origin: Vector2
	var velocity: Vector2
	var width: float
	var gravity: float
	var drag: float
	var age := 0.0
	var tail_time: float
	var color: Color
	var pinched := false

	func point(t: float) -> Vector2:
		var flight := (1.0 - exp(-drag * t)) / drag
		return origin + velocity * flight + Vector2.DOWN * (gravity * (t - flight) / drag)

	func draw(canvas: CanvasItem, master_alpha: float) -> void:
		var tip := point(age)
		var body := 1.0 - smoothstep(tail_time, tail_time * 3.6, age)
		var radius := minf(width * 0.44, 2.55) * (0.48 + 0.52 * body)
		var start := maxf(0.0, age - tail_time * body)
		var col := Color(color.r, color.g, color.b, color.a * master_alpha)
		var ink := Color(0.14, 0.008, 0.030, 0.72 * color.a * master_alpha)
		if age - start > 0.0025 and tip.distance_squared_to(point(start)) > radius * radius * 3.0:
			var edge := PackedVector2Array()
			var other := PackedVector2Array()
			var ink_edge := PackedVector2Array()
			var ink_other := PackedVector2Array()
			var highlights := PackedVector2Array()
			for index in range(13):
				var u := float(index) / 12.0
				var t := lerpf(start, age, u)
				var center := point(t)
				var tangent := (point(t + 0.002) - center).normalized()
				var normal := Vector2(-tangent.y, tangent.x)
				var neck := 0.70 + 0.30 * sin(13.0 * u + width * 1.4 + age * 14.0)
				var taper := lerpf(0.04, 1.0, smoothstep(0.0, 0.62, u)) * neck
				var offset := normal * radius * taper
				var ink_off := normal * (radius * taper + 0.58 * smoothstep(0.08, 0.55, u))
				edge.append(center + offset)
				other.append(center - offset)
				ink_edge.append(center + ink_off)
				ink_other.append(center - ink_off)
				if index >= 6:
					highlights.append(center - offset * 0.52)
			other.reverse()
			ink_other.reverse()
			var ink_ribbon := ink_edge + ink_other
			if not Geometry2D.triangulate_polygon(ink_ribbon).is_empty():
				canvas.draw_colored_polygon(ink_ribbon, ink)
			var ribbon := edge + other
			if not Geometry2D.triangulate_polygon(ribbon).is_empty():
				canvas.draw_colored_polygon(ribbon, col)
			if radius > 1.20 and body > 0.12:
				canvas.draw_polyline(highlights, Color(0.96, 0.38, 0.40, 0.42 * body * master_alpha), 0.75, true)
		var tip_r := radius * (1.0 - 0.50 * body)
		canvas.draw_circle(tip, tip_r + 0.45, ink, true, -1.0, true)
		canvas.draw_circle(tip, tip_r, col, true, -1.0, true)


func setup(origin_pos: Vector2, ground_y: float, direction: float) -> void:
	position = origin_pos
	floor_y = ground_y
	hit_dir = -1.0 if direction == 0.0 else signf(direction)
	_rng.seed = 20261226 + int(absf(origin_pos.x) * 3.0)
	_load_textures()
	_build_layers()
	_build_cracks()


func _load_series(prefix: String, count: int, out: Array[Texture2D]) -> void:
	out.clear()
	for i in count:
		var path := "%s%d.png" % [prefix, i]
		if ResourceLoader.exists(path):
			var t := ResourceLoader.load(path) as Texture2D
			if t != null:
				out.append(t)


func _load_textures() -> void:
	_load_series("res://assets/vfx/blood/blood_mist_", 6, _mist_textures)
	_load_series("res://assets/vfx/blood/blood_spray_", 6, _spray_textures)
	_load_series("res://assets/vfx/blood/blood_impact_", 4, _impact_textures)
	_load_series("res://assets/vfx/blood/blood_puddle_", 4, _puddle_textures)


func _build_layers() -> void:
	# 1. Ghost thorn pocket-watch silhouette behind Little Red
	_watch_ghost = Sprite2D.new()
	_watch_ghost.texture = WATCH_TEX
	_watch_ghost.centered = false
	_watch_ghost.offset = -WATCH_PIVOT
	_watch_ghost.position = Vector2(0.0, -108.0)
	_watch_ghost.scale = Vector2.ONE * 0.34
	_watch_ghost.modulate = Color(0.95, 0.86, 0.72, 0.0)
	_watch_ghost.z_index = -3
	add_child(_watch_ghost)

	# 2. Hand-painted watercolor ground puddles (blood_vfx.gdshader floor decal mode)
	_puddle_mat = ShaderMaterial.new()
	_puddle_mat.shader = BLOOD_VFX_SHADER
	_puddle_mat.set_shader_parameter("style_mode", 0)
	_puddle_mat.set_shader_parameter("is_floor_decal", 1.0)
	_puddle_mat.set_shader_parameter("use_legacy_shader", 0)
	_puddle_layer = Node2D.new()
	_puddle_layer.material = _puddle_mat
	_puddle_layer.z_index = -2
	_puddle_layer.draw.connect(_draw_puddles)
	add_child(_puddle_layer)

	# 3. Restrained translucent scarlet ink-mist wisps behind hero (blood_mist.gdshader)
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = BLOOD_MIST_SHADER
	_mist_mat.set_shader_parameter("erosion_strength", 0.34)
	_mist_mat.set_shader_parameter("flow_speed", 0.42)
	_mist_mat.set_shader_parameter("flow_time", 0.0)
	_mist_mat.set_shader_parameter("floor_y", floor_y)
	_mist_layer = Node2D.new()
	_mist_layer.material = _mist_mat
	_mist_layer.z_index = -1
	_mist_layer.draw.connect(_draw_mists)
	add_child(_mist_layer)

	# 4. Crisp ink-outlined, edge-eroding impact burst + sleek directional spray (blood_vfx.gdshader)
	_vfx_mat = ShaderMaterial.new()
	_vfx_mat.shader = BLOOD_VFX_SHADER
	_vfx_mat.set_shader_parameter("style_mode", 2)
	_vfx_mat.set_shader_parameter("is_floor_decal", 0.0)
	_vfx_mat.set_shader_parameter("use_legacy_shader", 0)
	_vfx_mat.set_shader_parameter("clip_below", floor_y + 4.0)
	_blood_vfx_layer = Node2D.new()
	_blood_vfx_layer.material = _vfx_mat
	_blood_vfx_layer.z_index = 44
	_blood_vfx_layer.draw.connect(_draw_blood_vfx)
	add_child(_blood_vfx_layer)

	# 5. Separated tearing wine-crimson liquid ribbons (blood_sheet.gdshader)
	_sheet_mat = ShaderMaterial.new()
	_sheet_mat.shader = BLOOD_SHEET_SHADER
	_sheet_mat.set_shader_parameter("deck", floor_y + 2.0)
	_blood_sheet_layer = Node2D.new()
	_blood_sheet_layer.material = _sheet_mat
	_blood_sheet_layer.z_index = 46
	_blood_sheet_layer.draw.connect(_draw_blood_sheets)
	add_child(_blood_sheet_layer)

	# 6. Razor-fine curved liquid jets (BloodJet), needles (kind 0) & micro-specks (kind 1)
	_blood_jet_layer = Node2D.new()
	_blood_jet_layer.z_index = 47
	_blood_jet_layer.draw.connect(_draw_blood_jets_and_specks)
	add_child(_blood_jet_layer)

	# 7. Crisp tapered watercolor teardrops (blood_drop.gdshader: curved tails + ink rim + wet catchlight)
	_drop_mat = ShaderMaterial.new()
	_drop_mat.shader = BLOOD_DROP_SHADER
	_blood_drop_layer = Node2D.new()
	_blood_drop_layer.material = _drop_mat
	_blood_drop_layer.z_index = 48
	_blood_drop_layer.draw.connect(_draw_blood_drops)
	add_child(_blood_drop_layer)

	# 8. Spiderweb glass-fracture crack web (etched during freeze)
	_crack_layer = Node2D.new()
	_crack_layer.z_index = 50
	_crack_layer.draw.connect(_draw_cracks)
	add_child(_crack_layer)

	# 9. Hand-painted watercolor broken glass splinters (death_shard.gdshader)
	_shard_mat = ShaderMaterial.new()
	_shard_mat.shader = SHARD_SHADER
	_shard_mat.set_shader_parameter("paper", PAPER_TEX)
	_shard_layer = Node2D.new()
	_shard_layer.material = _shard_mat
	_shard_layer.z_index = 54
	_shard_layer.draw.connect(_draw_shards)
	add_child(_shard_layer)

	# 10. Pale gold & ice-blue rising embers
	_ember_layer = Node2D.new()
	_ember_layer.z_index = 56
	_ember_layer.draw.connect(_draw_embers)
	add_child(_ember_layer)


func _build_cracks() -> void:
	_cracks.clear()
	var center := Vector2(0.0, -108.0)
	var rays := 13
	var ring_pts_inner: Array[Vector2] = []
	var ring_pts_mid: Array[Vector2] = []
	for i in rays:
		var base_ang := (float(i) / float(rays)) * TAU + _rng.randf_range(-0.16, 0.16)
		var total_len := _rng.randf_range(95.0, 162.0) * (1.12 if i % 4 == 0 else 0.86)
		var pts: Array[Vector2] = [center + Vector2.from_angle(base_ang) * _rng.randf_range(5.0, 12.0)]
		var cur_ang := base_ang
		var segs := 5
		for s in range(1, segs + 1):
			var f := float(s) / float(segs)
			cur_ang += _rng.randf_range(-0.18, 0.18)
			var p := pts[s - 1] + Vector2.from_angle(cur_ang) * (total_len / float(segs)) * _rng.randf_range(0.84, 1.14)
			pts.append(p)
			if s == 2:
				ring_pts_inner.append(p)
			elif s == 3:
				ring_pts_mid.append(p)
			if s == 2 or (s == 3 and i % 2 == 0):
				var br_ang := cur_ang + (_rng.randf_range(0.34, 0.68) * (1.0 if (i + s) % 2 == 0 else -1.0))
				var br_len := total_len * _rng.randf_range(0.18, 0.34)
				var b1 := p + Vector2.from_angle(br_ang) * (br_len * 0.54)
				var b2 := b1 + Vector2.from_angle(br_ang + _rng.randf_range(-0.22, 0.22)) * (br_len * 0.46)
				_cracks.append({"pts": [p, b1, b2], "w": 0.85, "delay": 0.025 + f * 0.035, "warm": i % 3 == 0})
		_cracks.append({"pts": pts, "w": 1.35 if i % 3 == 0 else 1.0, "delay": float(i % 4) * 0.010, "warm": i % 2 == 0})

	for i in ring_pts_inner.size():
		if i % 2 == 0 or i % 3 == 0:
			var a := ring_pts_inner[i]
			var b := ring_pts_inner[(i + 1) % ring_pts_inner.size()]
			var mid := a.lerp(b, 0.5) + (a.lerp(b, 0.5) - center).normalized() * _rng.randf_range(-6.0, 8.0)
			_cracks.append({"pts": [a, mid, b], "w": 0.85, "delay": 0.032 + float(i % 3) * 0.012, "warm": true})
	for i in ring_pts_mid.size():
		if i % 3 != 1:
			var a := ring_pts_mid[i]
			var b := ring_pts_mid[(i + 1) % ring_pts_mid.size()]
			var mid := a.lerp(b, 0.5) + (a.lerp(b, 0.5) - center).normalized() * _rng.randf_range(-5.0, 9.0)
			_cracks.append({"pts": [a, mid, b], "w": 0.75, "delay": 0.048 + float(i % 4) * 0.010, "warm": false})


func _add_jet(pos: Vector2, vel: Vector2, w: float, tail: float, grav: float, drag: float) -> void:
	var jet := DeathBloodJet.new()
	jet.origin = pos
	jet.velocity = vel
	jet.width = w
	jet.gravity = grav
	jet.drag = drag
	jet.tail_time = tail
	jet.color = COL_CRIMSON.lerp(COL_MID, _rng.randf_range(0.08, 0.82))
	_jets.append(jet)


func _add_puddle(x: float, impact_vel: Vector2, splat_scale: float) -> void:
	var y_pos := floor_y + _rng.randf_range(-2.0, 4.0)
	var merged := false
	for st in _puddles:
		if absf(float(st["pos"].x) - x) < 20.0:
			merged = true
			break
	var flip_x := -1.0 if (impact_vel.x < 0.0 or (absf(impact_vel.x) < 20.0 and _rng.randf() < 0.5)) else 1.0
	if not merged and not _puddle_textures.is_empty() and _puddles.size() < 38:
		var tid := _rng.randi_range(0, _puddle_textures.size() - 1)
		var sx := _rng.randf_range(0.085, 0.195) * clampf(splat_scale, 0.48, 1.42)
		var sy := sx * (0.34 if tid >= 2 else 0.44) * _rng.randf_range(0.86, 1.14)
		_puddles.append({
			"tex_idx": tid,
			"pos": Vector2(x, y_pos),
			"scale": Vector2(sx * flip_x, sy),
			"age": 0.0,
		})
	# Subtle physical micro-bounce droplets on heavy stone impact
	var bounce := smoothstep(130.0, 520.0, impact_vel.y) * minf(splat_scale, 1.05)
	if bounce > 0.22 and _specks.size() < 340:
		for i in range(1 + roundi(bounce * 2.0)):
			var side := (1.0 if i % 2 == 0 else -1.0) * flip_x
			_specks.append({
				"kind": 2,
				"pos": Vector2(x, floor_y - 2.0),
				"vel": Vector2(impact_vel.x * 0.24 + side * _rng.randf_range(45.0, 145.0) * bounce, -_rng.randf_range(95.0, 210.0) * sqrt(bounce)),
				"size": _rng.randf_range(1.0, 1.8),
				"color": COL_MID.lerp(COL_CRIMSON, bounce * 0.6),
				"gravity": 1050.0,
				"drag": 2.1,
				"age": 0.0,
				"life": 0.42,
				"can_splat": false,
				"splat_scale": 0.3,
			})


func trigger_burst() -> void:
	if _burst_spawned:
		return
	_burst_spawned = true
	var chest := Vector2(0.0, -108.0)
	var spray_base := Vector2(hit_dir, -0.26).normalized()

	# A. 48 Irregular hand-painted broken watch-glass splinters in 3 tiers
	_shards.clear()
	for i in 48:
		var tier := 0 if i < 11 else (1 if i < 30 else 2)
		var ang := (float(i) / 48.0) * TAU + _rng.randf_range(-0.24, 0.24)
		var dir := Vector2.from_angle(ang)
		var speed := _rng.randf_range(520.0, 940.0) if tier == 0 else (_rng.randf_range(380.0, 980.0) if tier == 1 else _rng.randf_range(240.0, 780.0))
		var vel := dir * speed + Vector2(hit_dir * _rng.randf_range(35.0, 145.0), -_rng.randf_range(55.0, 210.0))
		var r0 := _rng.randf_range(16.0, 52.0) if tier < 2 else _rng.randf_range(22.0, 82.0)
		var sz := _rng.randf_range(13.0, 22.0) if tier == 0 else (_rng.randf_range(7.5, 13.5) if tier == 1 else _rng.randf_range(3.5, 7.0))
		var shape: PackedVector2Array
		var variant := i % 3
		if variant == 0:
			var w_base := sz * _rng.randf_range(0.18, 0.34)
			shape = PackedVector2Array([
				Vector2(_rng.randf_range(-0.15, 0.15) * sz, -sz * 1.18),
				Vector2(w_base * _rng.randf_range(0.85, 1.35), sz * _rng.randf_range(0.05, 0.42)),
				Vector2(_rng.randf_range(-0.35, 0.25) * w_base, sz * _rng.randf_range(0.68, 1.05)),
				Vector2(-w_base * _rng.randf_range(0.45, 0.95), -sz * _rng.randf_range(0.05, 0.35)),
			])
		elif variant == 1:
			var w1 := sz * _rng.randf_range(0.28, 0.56)
			shape = PackedVector2Array([
				Vector2(-sz * 0.25, -sz * 1.02),
				Vector2(w1, -sz * _rng.randf_range(0.08, 0.48)),
				Vector2(w1 * _rng.randf_range(0.25, 0.78), sz * _rng.randf_range(0.55, 0.92)),
				Vector2(-w1 * _rng.randf_range(0.55, 1.05), sz * _rng.randf_range(0.18, 0.62)),
			])
		else:
			var wa := sz * _rng.randf_range(0.22, 0.44)
			var wb := sz * _rng.randf_range(0.32, 0.62)
			shape = PackedVector2Array([
				Vector2(-wa, -sz * 0.84),
				Vector2(wa * _rng.randf_range(0.7, 1.4), -sz * _rng.randf_range(0.42, 0.78)),
				Vector2(wb, sz * _rng.randf_range(0.45, 0.88)),
				Vector2(-wb * _rng.randf_range(0.45, 0.92), sz * _rng.randf_range(0.22, 0.68)),
			])
		var style := 0.0
		if i % 4 == 0:
			style = 0.5
		elif i % 6 == 0:
			style = 0.92
		_shards.append({
			"pos": chest + dir * r0,
			"vel": vel,
			"poly": shape,
			"rot": _rng.randf_range(0.0, TAU),
			"spin": _rng.randf_range(-6.8, 6.8) * (0.68 if tier == 0 else 1.15),
			"flip": _rng.randf_range(0.0, TAU),
			"flip_spd": _rng.randf_range(2.8, 7.6),
			"gleam_off": _rng.randf(),
			"drag": _rng.randf_range(3.3, 4.9) if tier < 2 else _rng.randf_range(4.4, 6.4),
			"grav": _rng.randf_range(95.0, 185.0) if tier < 2 else _rng.randf_range(40.0, 105.0),
			"style": style,
			"life": _rng.randf_range(2.40, 3.00),
			"age": 0.0,
			"settled": false,
		})

	# B. 1 Tight 4-frame ink-outlined impact splash + 2 offset sleek eroding sprays (bridge_blood.gd fine scale!)
	#    Swift paper-erosion clears the wound core cleanly so curved ribbons & droplets shine!
	_impact_bursts.clear()
	_sprays.clear()
	if not _impact_textures.is_empty():
		_impact_bursts.append({
			"pos": chest + spray_base * 4.0,
			"dir": spray_base,
			"drift_vel": spray_base * 105.0,
			"base_scale": 0.27,
			"flip_y": -1.0 if hit_dir < 0.0 else 1.0,
			"age": 0.0,
			"duration": 0.17,
		})
	if not _spray_textures.is_empty():
		var sp_dir := spray_base.rotated(hit_dir * -0.10)
		_sprays.append({
			"tex_idx": 0,
			"pos": chest + sp_dir * 12.0,
			"dir": sp_dir,
			"vel": sp_dir * 485.0,
			"base_scale": 0.34,
			"flip_y": -1.0 if hit_dir < 0.0 else 1.0,
			"age": -0.010,
			"duration": 0.25,
		})
		var sp_dir2 := spray_base.rotated(hit_dir * -0.44)
		_sprays.append({
			"tex_idx": mini(2, _spray_textures.size() - 1),
			"pos": chest + sp_dir2 * 10.0,
			"dir": sp_dir2,
			"vel": sp_dir2 * 410.0,
			"base_scale": 0.24,
			"flip_y": 1.0 if hit_dir < 0.0 else -1.0,
			"age": -0.028,
			"duration": 0.26,
		})

	# C. 7 Well-separated, gracefully sweeping tearing liquid ribbons (blood_sheet.gdshader)
	#    Includes a low sweeping arc (+0.34) and a staggered second fluid wave (-0.20) for lush volume
	#    while preserving crisp air gaps between ribbons!
	_sheets.clear()
	var sheet_angles: Array[float] = [0.34, 0.14, -0.06, -0.22, -0.46, -0.76, -1.08]
	var sheet_speeds: Array[float] = [1180.0, 1400.0, 1540.0, 1290.0, 1180.0, 960.0, 760.0]
	var sheet_lifts: Array[float] = [-22.0, -52.0, -88.0, -108.0, -135.0, -162.0, -172.0]
	var sheet_widths: Array[float] = [20.0, 26.0, 34.0, 25.0, 23.0, 19.0, 16.0]
	var sheet_delays: Array[float] = [0.000, 0.009, 0.016, 0.044, 0.025, 0.036, 0.048]
	for i in sheet_angles.size():
		var ray := spray_base.rotated((sheet_angles[i] + _rng.randf_range(-0.04, 0.04)) * hit_dir)
		_sheets.append({
			"origin": chest + ray * _rng.randf_range(4.0, 14.0),
			"vel": ray * sheet_speeds[i] * _rng.randf_range(0.94, 1.06) + Vector2(0.0, sheet_lifts[i]),
			"grav": _rng.randf_range(1140.0, 1480.0),
			"drag": _rng.randf_range(1.22, 1.72),
			"width": sheet_widths[i],
			"seed": _rng.randf(),
			"age": -sheet_delays[i],
			"life": _rng.randf_range(0.56, 0.82),
		})

	# D. 24 Ink-rimmed curved parabolic liquid filaments (DeathBloodJet) sweeping boldly across the bridge!
	_jets.clear()
	for i in 24:
		var axis: Vector2
		var spd: float
		var lift: float
		var w: float
		if i < 19:
			var u := float(i) / 18.0
			var spread := lerpf(0.38, -0.94, u) + _rng.randf_range(-0.05, 0.05)
			axis = spray_base.rotated(spread * hit_dir)
			spd = _rng.randf_range(860.0, 1680.0) * (1.14 if i % 3 == 1 else 0.92)
			lift = lerpf(-28.0, -205.0, u)
			w = _rng.randf_range(1.8, 4.8)
		elif i < 22:
			var up_a := lerpf(-2.26, -1.04, float(i - 19) / 2.0)
			axis = Vector2.from_angle(up_a)
			spd = _rng.randf_range(540.0, 920.0)
			lift = -_rng.randf_range(95.0, 180.0)
			w = _rng.randf_range(1.6, 3.0)
		else:
			# Subtle opposite-side counter-splash filaments for natural 360-degree arterial release
			var back_dir := Vector2(-hit_dir, -0.35).normalized().rotated(_rng.randf_range(-0.35, 0.35))
			axis = back_dir
			spd = _rng.randf_range(440.0, 740.0)
			lift = -_rng.randf_range(65.0, 145.0)
			w = _rng.randf_range(1.6, 2.8)
		_add_jet(
			chest + axis * _rng.randf_range(3.0, 15.0),
			axis * spd + Vector2(0.0, lift),
			w,
			_rng.randf_range(0.064, 0.122),
			_rng.randf_range(1260.0, 1680.0),
			_rng.randf_range(1.15, 1.80)
		)

	# E. Fine-grain multi-scale flying particles (zero spiky starburst clutter — lush fluid teardrops + mist dust!)
	_specks.clear()
	_puddles.clear()
	# E1. 6 brief hair-thin dark-crimson launch whips (kind 0, vanish by 0.09s blood_age)
	for i in 6:
		var t := (float(i) / 5.0) * 2.0 - 1.0
		var launch_dir := spray_base.rotated((t * 0.36 + _rng.randf_range(-0.06, 0.06)) * hit_dir)
		var spd := _rng.randf_range(1080.0, 1580.0) * (1.0 - absf(t) * 0.16)
		var col := COL_MID.lerp(COL_DARK, 0.25 if i % 2 == 0 else 0.08)
		col.a = 0.82
		_specks.append({
			"kind": 0,
			"pos": chest + launch_dir * _rng.randf_range(8.0, 20.0),
			"vel": launch_dir * spd + Vector2(0.0, -_rng.randf_range(15.0, 65.0)),
			"len": _rng.randf_range(6.0, 11.5),
			"width": _rng.randf_range(0.60, 0.92),
			"gravity": _rng.randf_range(680.0, 960.0),
			"drag": _rng.randf_range(2.8, 3.8),
			"color": col,
			"can_splat": false,
			"splat_scale": 0.45,
			"age": 0.0,
			"life": _rng.randf_range(0.06, 0.09),
		})

	# E2. 74 Custom-shader tapered watercolor teardrops (kind 2 -> blood_drop.gdshader: curved tails + ink rim!)
	for d in 74:
		var ld: Vector2
		var spd: float
		var lift: float
		var rad: float
		if d < 54:
			var u := (float(d) + _rng.randf()) / 54.0
			var spread := lerpf(0.40, -0.96, u)
			ld = spray_base.rotated(spread * hit_dir)
			spd = _rng.randf_range(580.0, 1540.0)
			lift = lerpf(-25.0, -220.0, u)
			rad = _rng.randf_range(1.30, 3.95)
		elif d < 68:
			ld = Vector2.from_angle(_rng.randf_range(-2.55, -0.68))
			spd = _rng.randf_range(390.0, 920.0)
			lift = -_rng.randf_range(95.0, 225.0)
			rad = _rng.randf_range(1.20, 2.70)
		else:
			ld = Vector2(-hit_dir, -0.35).normalized().rotated(_rng.randf_range(-0.55, 0.45))
			spd = _rng.randf_range(280.0, 680.0)
			lift = -_rng.randf_range(65.0, 165.0)
			rad = _rng.randf_range(1.25, 2.55)
		var col_d := COL_CRIMSON.lerp(COL_DARK, _rng.randf_range(0.12, 0.58))
		col_d.a = 0.97
		_specks.append({
			"kind": 2,
			"pos": chest + Vector2(hit_dir * _rng.randf_range(-6.0, 22.0), _rng.randf_range(-18.0, 14.0)),
			"vel": ld * spd + Vector2(0.0, lift),
			"size": rad,
			"gravity": _rng.randf_range(900.0, 1320.0),
			"drag": _rng.randf_range(0.84, 1.50),
			"color": col_d,
			"can_splat": true,
			"splat_scale": clampf(rad * 0.35, 0.48, 1.25),
			"age": 0.0,
			"life": _rng.randf_range(1.50, 2.40),
		})

	# E3. 125 Delicate aerosol mist beads & fine droplets (kind 1: 0.60..1.65px crisp sparkle contrast!)
	for j in 125:
		var is_dust := j >= 46
		var spread := _rng.randf_range(-1.18, 0.52)
		var ld := spray_base.rotated(spread * hit_dir)
		var spd := _rng.randf_range(340.0, 1420.0) if not is_dust else _rng.randf_range(220.0, 1240.0)
		var roll := _rng.randf()
		var col := COL_CRIMSON if roll < 0.38 else (COL_MID if roll < 0.80 else COL_DARK)
		col.a = 0.82 if is_dust else 0.94
		_specks.append({
			"kind": 1,
			"pos": chest + Vector2(hit_dir * _rng.randf_range(-10.0, 24.0), _rng.randf_range(-22.0, 16.0)),
			"vel": ld * spd + Vector2(0.0, _rng.randf_range(-195.0, 40.0)),
			"size": _rng.randf_range(0.60, 1.00) if is_dust else _rng.randf_range(1.10, 1.65),
			"aspect": _rng.randf_range(1.15, 2.00),
			"rot": _rng.randf_range(0.0, TAU),
			"rot_vel": _rng.randf_range(-8.0, 8.0),
			"gravity": _rng.randf_range(140.0, 360.0) if is_dust else _rng.randf_range(460.0, 860.0),
			"drag": _rng.randf_range(1.85, 3.15) if is_dust else _rng.randf_range(1.12, 2.12),
			"color": col,
			"can_splat": (not is_dust) and _rng.randf() < 0.38,
			"splat_scale": _rng.randf_range(0.45, 0.78),
			"age": 0.0,
			"life": _rng.randf_range(0.88, 1.65) if is_dust else _rng.randf_range(0.68, 1.30),
		})

	# F. 4 Translucent wine-crimson watercolor ink-mist wisps curling behind Little Red's cloak
	_mists.clear()
	if not _mist_textures.is_empty():
		for i in 4:
			var outer := i >= 2
			var ang_off := lerpf(-0.62, 0.28, float(i) / 3.0) * hit_dir
			var dir := spray_base.rotated(ang_off)
			var col := Color(0.70, 0.046, 0.138, 0.46) if outer else (Color(0.24, 0.018, 0.064, 0.54) if i == 1 else Color(0.58, 0.034, 0.115, 0.50))
			_mists.append({
				"tex": _mist_textures[_rng.randi_range(0, _mist_textures.size() - 1)],
				"pos": chest + dir * (46.0 if outer else 20.0),
				"vel": dir * (_rng.randf_range(350.0, 520.0) if outer else _rng.randf_range(200.0, 330.0)) + Vector2(0.0, -45.0),
				"s0": 0.24 if outer else 0.20,
				"s1": 0.88 if outer else 0.62,
				"stretch": 1.90 if outer else 1.56,
				"rot": dir.angle(),
				"rot_vel": _rng.randf_range(-0.42, 0.42),
				"flip_y": -1.0 if i % 2 == 1 else 1.0,
				"drag": 2.85,
				"color": col,
				"age": -0.018 - float(i) * 0.020,
				"life": _rng.randf_range(1.20, 1.72),
			})


func _jet_point(item: Dictionary, t: float) -> Vector2:
	var k: float = float(item["drag"])
	var e := (1.0 - exp(-k * t)) / k
	var v: Vector2 = item["vel"]
	var g: float = float(item["grav"])
	var origin: Vector2 = item["origin"]
	return origin + v * e + Vector2(0.0, g * (t - e) / k)


func step_fx(real_dt: float, sim_dt: float, r_age: float, s_age: float, local_floor_y: float) -> void:
	real_age = r_age
	sim_age = s_age
	floor_y = local_floor_y
	var global_floor_y := to_global(Vector2(0.0, floor_y)).y
	if _mist_mat:
		_mist_mat.set_shader_parameter("flow_time", sim_age * 1.15)
		_mist_mat.set_shader_parameter("floor_y", global_floor_y)
	if _sheet_mat:
		_sheet_mat.set_shader_parameter("deck", global_floor_y + 2.0)
	if _vfx_mat:
		_vfx_mat.set_shader_parameter("clip_below", global_floor_y + 4.0)

	if is_instance_valid(_watch_ghost):
		if real_age < 0.14:
			var f_in := smoothstep(0.0, 0.055, real_age)
			_watch_ghost.scale = Vector2.ONE * (0.33 + 0.025 * f_in)
			_watch_ghost.modulate = Color(0.96, 0.88, 0.72, 0.36 * f_in)
		else:
			var u := clampf((real_age - 0.14) / 0.34, 0.0, 1.0)
			_watch_ghost.scale = Vector2.ONE * (0.355 + 0.11 * smoothstep(0.0, 1.0, u))
			_watch_ghost.modulate = Color(0.95, 0.86, 0.74, 0.36 * pow(1.0 - u, 1.8))

	var shard_dt := sim_dt * 0.72 + real_dt * 0.28
	if _burst_spawned and shard_dt > 0.0:
		for s in _shards:
			s["age"] = float(s["age"]) + real_dt
			if not bool(s["settled"]):
				var vel: Vector2 = s["vel"]
				vel *= exp(-shard_dt * float(s["drag"]))
				vel.y += float(s["grav"]) * shard_dt
				vel.x += sin(real_age * 2.4 + float(s["gleam_off"]) * TAU) * 14.0 * shard_dt
				var pos: Vector2 = s["pos"] + vel * shard_dt
				if pos.y >= floor_y - 2.0:
					pos.y = floor_y - 2.0
					if absf(vel.y) > 45.0:
						vel.y = -absf(vel.y) * 0.20
						vel.x *= 0.42
						s["spin"] = float(s["spin"]) * 0.35
					else:
						vel = Vector2.ZERO
						s["settled"] = true
				s["pos"] = pos
				s["vel"] = vel
				s["rot"] = float(s["rot"]) + float(s["spin"]) * shard_dt
				s["flip"] = float(s["flip"]) + float(s["flip_spd"]) * shard_dt

	# Cinema slow-mo whip curve: explosive initial ejection on shatter release (0.14..0.30s)
	# so curved ribbons & droplets fling cleanly across 160-360px, then suspend gracefully in slow-motion!
	var after := maxf(0.0, real_age - 0.14)
	var whip := 1.0 - smoothstep(0.0, 0.18, after)
	var blood_dt := maxf(sim_dt, real_dt * lerpf(0.28, 1.38, whip * whip))
	if _burst_spawned and blood_dt > 0.0:
		# 1. Advance 4-frame impact bursts
		for i in range(_impact_bursts.size() - 1, -1, -1):
			var b: Dictionary = _impact_bursts[i]
			b["age"] = float(b["age"]) + blood_dt
			var p := float(b["age"]) / float(b["duration"])
			if p >= 1.0:
				_impact_bursts.remove_at(i)
				continue
			b["pos"] = Vector2(b["pos"]) + Vector2(b["drift_vel"]) * blood_dt * (1.0 - p * 0.65)

		# 2. Advance sleek eroding directional spray
		for i in range(_sprays.size() - 1, -1, -1):
			var sp: Dictionary = _sprays[i]
			sp["age"] = float(sp["age"]) + blood_dt
			if float(sp["age"]) >= float(sp["duration"]):
				_sprays.remove_at(i)
				continue
			if float(sp["age"]) > 0.0:
				var sv: Vector2 = sp["vel"]
				sv *= exp(-6.2 * blood_dt)
				sp["pos"] = Vector2(sp["pos"]) + sv * blood_dt
				sp["vel"] = sv

		# 3. Advance separated tearing blood ribbons + break off droplets mid-flight!
		for i in range(_sheets.size() - 1, -1, -1):
			var sh: Dictionary = _sheets[i]
			var prev_a: float = float(sh["age"])
			sh["age"] = prev_a + blood_dt
			var a: float = float(sh["age"])
			if a >= float(sh["life"]):
				_sheets.remove_at(i)
				continue
			if a > 0.0:
				var head := _jet_point(sh, a)
				if head.y >= floor_y:
					_add_puddle(head.x, Vector2(sh["vel"]), 0.92)
					_sheets.remove_at(i)
					continue
				var split: float = float(sh["life"]) * 0.54
				if a >= split and prev_a < split:
					var v_now := (head - _jet_point(sh, maxf(0.0, a - 0.004))) / 0.004
					_add_jet(head, v_now * 0.96, 3.1, 0.052, 1260.0, 1.9)
					_add_jet(_jet_point(sh, a * 0.74), v_now.rotated(0.18 * hit_dir) * 0.82, 2.4, 0.038, 1220.0, 2.0)
					_add_jet(_jet_point(sh, a * 0.54), v_now.rotated(-0.14 * hit_dir) * 0.72, 1.9, 0.030, 1180.0, 2.1)

		# 4. Advance curved BloodJets + natural neck pinch-off into blood_drop.gdshader beads!
		for i in range(_jets.size() - 1, -1, -1):
			var jet: DeathBloodJet = _jets[i]
			var prev_age := jet.age
			jet.age += blood_dt
			var head := jet.point(jet.age)
			if head.y >= floor_y:
				var prev := jet.point(prev_age)
				var frac := clampf((floor_y - prev.y) / maxf(head.y - prev.y, 0.001), 0.0, 1.0)
				var decay := exp(-jet.drag * (prev_age + blood_dt * frac))
				var impact := jet.velocity * decay + Vector2.DOWN * jet.gravity * (1.0 - decay) / jet.drag
				_add_puddle(lerpf(prev.x, head.x, frac), impact, jet.width * 0.24)
				_jets.remove_at(i)
				continue
			if jet.age >= 2.2:
				_jets.remove_at(i)
				continue
			if not jet.pinched and jet.width > 2.4 and jet.age >= jet.tail_time:
				jet.pinched = true
				var neck_t := jet.tail_time * 0.58
				var neck := jet.point(neck_t)
				var nv := (jet.point(neck_t + 0.002) - neck) / 0.002
				_specks.append({
					"kind": 2,
					"pos": neck,
					"vel": nv * 0.78,
					"size": jet.width * 0.46,
					"color": jet.color,
					"gravity": jet.gravity,
					"drag": jet.drag * 1.25,
					"age": 0.0,
					"life": 1.35,
					"can_splat": true,
					"splat_scale": 0.48,
				})

		# 5. Advance needles, fine specks & blood_drop teardrops with exact exponential drag
		var landings: Array[Dictionary] = []
		for i in range(_specks.size() - 1, -1, -1):
			var s: Dictionary = _specks[i]
			s["age"] = float(s["age"]) + blood_dt
			if float(s["age"]) >= float(s["life"]):
				_specks.remove_at(i)
				continue
			var vel: Vector2 = s["vel"]
			var drag: float = float(s["drag"])
			var terminal := Vector2.DOWN * (float(s["gravity"]) / drag)
			var decay := exp(-drag * blood_dt)
			var next_pos: Vector2 = Vector2(s["pos"]) + terminal * blood_dt + (vel - terminal) * ((1.0 - decay) / drag)
			vel = terminal + (vel - terminal) * decay
			if next_pos.y >= floor_y:
				_specks.remove_at(i)
				if bool(s["can_splat"]):
					var prev_p: Vector2 = s["pos"]
					var frac := clampf((floor_y - prev_p.y) / maxf(next_pos.y - prev_p.y, 0.001), 0.0, 1.0)
					s["pos"] = prev_p.lerp(next_pos, frac)
					s["vel"] = vel
					landings.append(s)
				continue
			s["pos"] = next_pos
			s["vel"] = vel
			if int(s["kind"]) == 1:
				s["rot"] = float(s["rot"]) + float(s["rot_vel"]) * blood_dt
		for l in landings:
			_add_puddle(float(l["pos"].x), Vector2(l["vel"]), float(l["splat_scale"]))

		# 6. Advance airy ink-mist wisps & ground puddles
		for m in _mists:
			m["age"] = float(m["age"]) + blood_dt
			if float(m["age"]) > 0.0:
				var mv: Vector2 = m["vel"]
				mv *= exp(-blood_dt * float(m["drag"]))
				mv.y -= 18.0 * blood_dt
				m["vel"] = mv
				m["pos"] = Vector2(m["pos"]) + mv * blood_dt
				m["rot"] = float(m["rot"]) + float(m["rot_vel"]) * blood_dt
		for st in _puddles:
			st["age"] = float(st["age"]) + real_dt

	_puddle_layer.queue_redraw()
	_mist_layer.queue_redraw()
	_blood_vfx_layer.queue_redraw()
	_blood_sheet_layer.queue_redraw()
	_blood_jet_layer.queue_redraw()
	_blood_drop_layer.queue_redraw()
	_crack_layer.queue_redraw()
	_shard_layer.queue_redraw()
	_ember_layer.queue_redraw()


func _draw_puddles() -> void:
	if _puddle_textures.is_empty():
		return
	var fade := 1.0 - smoothstep(1.62, 2.14, real_age)
	if fade <= 0.005:
		return
	for st in _puddles:
		var tid: int = int(st["tex_idx"])
		var tex: Texture2D = _puddle_textures[tid]
		var a: float = float(st["age"])
		var spread := lerpf(0.65, 1.0, smoothstep(0.0, 0.34, a))
		var tint := Color(0.86, 0.74, 0.72, 0.90 * fade)
		var sz := tex.get_size()
		var sc: Vector2 = Vector2(st["scale"]) * spread
		_puddle_layer.draw_set_transform_matrix(Transform2D(Vector2(sc.x, 0.0), Vector2(0.0, sc.y), st["pos"]))
		_puddle_layer.draw_texture(tex, -sz * 0.5, tint)
	_puddle_layer.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_mists() -> void:
	var night_fade := 1.0 - smoothstep(1.60, 2.20, real_age)
	for m in _mists:
		var a: float = float(m["age"])
		var life: float = float(m["life"])
		if a <= 0.0 or a >= life:
			continue
		var p := a / life
		var fade := sin(minf(p * 5.5, 1.0) * PI * 0.5) * pow(1.0 - p, 1.25) * night_fade
		if fade <= 0.006:
			continue
		var tex: Texture2D = m["tex"]
		var sc := lerpf(float(m["s0"]), float(m["s1"]), pow(p, 0.48))
		var stretch := lerpf(float(m["stretch"]), 1.15, p * 0.50)
		var ang: float = float(m["rot"])
		var d := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-d.y, d.x)
		var col: Color = m["color"]
		col.a *= fade
		var sz := tex.get_size()
		_mist_layer.draw_set_transform_matrix(Transform2D(d * (sc * stretch), perp * (sc * float(m["flip_y"])), m["pos"]))
		_mist_layer.draw_texture(tex, -sz * 0.5, col)
	_mist_layer.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_blood_vfx() -> void:
	# 1. Crisp 4-frame hand-painted impact burst through blood_vfx.gdshader (ink rim + erosion)
	if not _impact_textures.is_empty():
		for b in _impact_bursts:
			var p := clampf(float(b["age"]) / maxf(float(b["duration"]), 0.04), 0.0, 1.0)
			if p >= 1.0:
				continue
			var f_idx := _impact_textures.size() - 1
			var acc := 0.0
			for k in _impact_textures.size():
				acc += float(FRAME_WEIGHTS[mini(k, FRAME_WEIGHTS.size() - 1)])
				if p < acc:
					f_idx = k
					break
			var tex: Texture2D = _impact_textures[f_idx]
			var punch := lerpf(0.76, 1.0, smoothstep(0.0, 0.14, p))
			var gx := lerpf(1.0, 1.24, pow(p, 0.45)) * punch
			var gy := lerpf(0.88, 1.02, pow(p, 0.50)) * punch
			var bs: float = float(b["base_scale"])
			var dir_n: Vector2 = b["dir"]
			var perp := Vector2(-dir_n.y, dir_n.x)
			var sz := tex.get_size()
			var erode := smoothstep(0.52, 1.0, p)
			var hot := 1.0 - smoothstep(0.08, 0.28, p)
			var alpha := 1.0 - smoothstep(0.72, 1.0, p)
			_blood_vfx_layer.draw_set_transform_matrix(Transform2D(dir_n * (bs * gx), perp * (bs * gy * float(b["flip_y"])), b["pos"]))
			_blood_vfx_layer.draw_texture(tex, Vector2(-sz.x * IMPACT_PIVOT_X_RATIO, -sz.y * 0.5), Color(1.0, 1.0 - erode, hot, alpha))

	# 2. Sleek fast-eroding directional spray through blood_vfx.gdshader
	if not _spray_textures.is_empty():
		for sp in _sprays:
			var a: float = float(sp["age"])
			if a <= 0.0:
				continue
			var p := clampf(a / float(sp["duration"]), 0.0, 1.0)
			var alpha := sin(minf(p * 8.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.68, 1.0, p)) * 0.90
			if alpha <= 0.01:
				continue
			var sp_erode := smoothstep(0.38, 1.0, p)
			var sp_hot := 1.0 - smoothstep(0.05, 0.22, p)
			var tex: Texture2D = _spray_textures[int(sp["tex_idx"])]
			var sz := tex.get_size()
			var axis: Vector2 = sp["dir"]
			var normal := Vector2(-axis.y, axis.x)
			var unfold := 1.0 - pow(1.0 - minf(p / 0.65, 1.0), 3.0)
			var length := float(sp["base_scale"]) * lerpf(0.45, 1.32, unfold)
			var width := float(sp["base_scale"]) * lerpf(0.34, 0.62, unfold)
			_blood_vfx_layer.draw_set_transform_matrix(Transform2D(axis * length, normal * width * float(sp["flip_y"]), sp["pos"]))
			_blood_vfx_layer.draw_texture(tex, Vector2(-sz.x * 0.18, -sz.y * 0.5), Color(1.0, 1.0 - sp_erode, sp_hot, alpha))
	_blood_vfx_layer.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_blood_sheets() -> void:
	for item in _sheets:
		var a: float = float(item["age"])
		var life: float = float(item["life"])
		if a <= 0.0 or a >= life:
			continue
		var t := a / life
		var head := _jet_point(item, a)
		var tail := _jet_point(item, maxf(0.0, a - 0.18 * (1.0 - smoothstep(0.42, 1.0, t) * 0.82)))
		var seg := head - tail
		if seg.length_squared() < 4.0:
			continue
		var roll := 0.30 + 0.70 * absf(sin(float(item["seed"]) * 3.0 + t * 5.2))
		var side := seg.normalized().orthogonal() * float(item["width"]) * roll * smoothstep(0.0, 0.20, t)
		_blood_sheet_layer.draw_primitive(
			PackedVector2Array([tail - side, head - side, head + side, tail + side]),
			PackedColorArray([Color(t, float(item["seed"]), 0.0)]),
			QUAD_UV
		)


func _draw_blood_jets_and_specks() -> void:
	var night_fade := 1.0 - smoothstep(1.88, 2.26, real_age)
	if night_fade <= 0.005:
		return
	for jet in _jets:
		jet.draw(_blood_jet_layer, night_fade)
	for s in _specks:
		if int(s["kind"]) == 2:
			continue
		var p := clampf(float(s["age"]) / float(s["life"]), 0.0, 1.0)
		var fade := (1.0 - smoothstep(0.62, 1.0, p)) * night_fade
		if fade <= 0.01:
			continue
		var pos: Vector2 = s["pos"]
		var vel: Vector2 = s["vel"]
		var col: Color = s["color"]
		col.a *= fade
		if int(s["kind"]) == 0:
			var dir := vel.normalized() if vel.length_squared() > 1.0 else Vector2.RIGHT
			var perp := Vector2(-dir.y, dir.x)
			var spd_k := clampf(vel.length() / 760.0, 0.35, 1.35)
			var hl: float = float(s["len"]) * spd_k * (0.45 + 0.55 * fade)
			var hw: float = float(s["width"]) * (0.45 + 0.55 * fade)
			_blood_jet_layer.draw_colored_polygon(PackedVector2Array([
				pos + dir * hl,
				pos + perp * hw,
				pos - dir * (hl * 1.15),
				pos - perp * hw,
			]), col)
		else:
			var spd := vel.length()
			var dir: Vector2
			var stretch: float
			if spd > 220.0:
				dir = vel / spd
				stretch = clampf(spd / 260.0, 1.2, 2.8)
			else:
				var ang: float = float(s["rot"])
				dir = Vector2(cos(ang), sin(ang))
				stretch = float(s["aspect"])
			var perp := Vector2(-dir.y, dir.x)
			var sz: float = float(s["size"]) * (0.44 + 0.56 * (1.0 - p * 0.45))
			var rx := sz * stretch
			var ry := sz * 0.72
			_blood_jet_layer.draw_colored_polygon(PackedVector2Array([
				pos + dir * rx,
				pos + perp * ry,
				pos - dir * rx,
				pos - perp * ry,
			]), col)


func _draw_blood_drops() -> void:
	var night_fade := 1.0 - smoothstep(1.90, 2.26, real_age)
	if night_fade <= 0.005:
		return
	for s in _specks:
		if int(s["kind"]) != 2:
			continue
		var fade := (1.0 - smoothstep(0.72, 1.0, float(s["age"]) / float(s["life"]))) * night_fade
		if fade < 0.01:
			continue
		var vel: Vector2 = s["vel"]
		var stretch := smoothstep(65.0, 680.0, vel.length())
		var radius := float(s["size"]) * (0.76 + 0.34 * fade)
		var seed_value := fposmod(float(s["size"]) * 7.31, 1.0)
		var left := -1.5 - 3.2 * stretch
		var uv := PackedVector2Array([
			Vector2(left, -1.5),
			Vector2(1.5, -1.5),
			Vector2(1.5, 1.5),
			Vector2(left, 1.5),
		])
		var pose := Transform2D(vel.angle(), Vector2.ONE * radius, 0.0, s["pos"])
		var col: Color = s["color"]
		var data := Color(col.r, stretch, seed_value, col.a * fade)
		_blood_drop_layer.draw_colored_polygon(pose * uv, data, uv)


func _draw_cracks() -> void:
	if real_age > 0.44:
		return
	var shatter_flare := exp(-pow((real_age - 0.145) / 0.045, 2.0))
	var fade := 1.0 if real_age < 0.14 else pow(1.0 - smoothstep(0.14, 0.44, real_age), 1.6)
	if fade <= 0.005:
		return
	var center := Vector2(0.0, -108.0)
	var arc_a := smoothstep(0.015, 0.08, real_age) * fade * (0.48 + 0.36 * shatter_flare)
	if arc_a > 0.01:
		_crack_layer.draw_arc(center, 74.0 + maxf(0.0, real_age - 0.14) * 85.0, -2.5, 2.1, 48, Color(0.96, 0.90, 0.76, arc_a * 0.55), 1.5, true)
		_crack_layer.draw_arc(center, 118.0 + maxf(0.0, real_age - 0.14) * 120.0, 0.4, 4.3, 48, Color(0.78, 0.89, 1.0, arc_a * 0.40), 1.2, true)

	for cr in _cracks:
		var prog := smoothstep(float(cr["delay"]), float(cr["delay"]) + 0.075, real_age)
		if prog <= 0.005:
			continue
		var pts: Array = cr["pts"]
		var expand := maxf(0.0, real_age - 0.14) * 55.0
		var w0: float = float(cr["w"]) * (1.0 + 0.35 * shatter_flare)
		var warm: bool = bool(cr["warm"])
		var gleam_col := Color(0.96, 0.89, 0.74, (0.58 + 0.34 * shatter_flare) * fade) if warm else Color(0.80, 0.90, 0.98, (0.54 + 0.34 * shatter_flare) * fade)
		var ink_col := Color(0.09, 0.07, 0.12, 0.74 * fade)
		var total_segs := pts.size() - 1
		var max_f := prog * float(total_segs)
		for s in total_segs:
			if float(s) >= max_f:
				break
			var local_u := clampf(max_f - float(s), 0.0, 1.0)
			var p0: Vector2 = pts[s]
			var p1: Vector2 = p0.lerp(pts[s + 1], local_u)
			if expand > 0.0:
				var d0 := (p0 - center).normalized()
				var d1 := (p1 - center).normalized()
				p0 += d0 * expand
				p1 += d1 * expand
			var taper := 1.0 - (float(s) / float(total_segs)) * 0.62
			_crack_layer.draw_line(p0, p1, ink_col, (w0 + 1.3) * taper, true)
			_crack_layer.draw_line(p0, p1, gleam_col, w0 * taper, true)


func _draw_shards() -> void:
	if not _burst_spawned:
		return
	var curtain_keep := 1.0 - smoothstep(2.08, 2.30, real_age)
	if curtain_keep <= 0.005:
		return
	for s in _shards:
		var a: float = float(s["age"])
		var life: float = float(s["life"])
		if a >= life:
			continue
		var t := a / life
		var disperse := smoothstep(0.58, 1.0, t)
		var alpha := smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.84, 1.0, t)) * curtain_keep
		if alpha <= 0.008:
			continue
		var poly: PackedVector2Array = s["poly"]
		var rot: float = float(s["rot"])
		var flip_scale := clampf(absf(cos(float(s["flip"]))), 0.20, 1.0)
		var gleam_phase := fposmod(float(s["gleam_off"]) + real_age * 0.55 + absf(sin(float(s["flip"]))) * 0.45, 1.0)
		var meta := Color(gleam_phase, disperse, float(s["style"]), alpha)
		_shard_layer.draw_set_transform(s["pos"], rot, Vector2(flip_scale, 1.0))
		_shard_layer.draw_primitive(poly, PackedColorArray([meta, meta, meta, meta]), QUAD_UV)
	_shard_layer.draw_set_transform(Vector2.ZERO)


func _draw_embers() -> void:
	var glow := smoothstep(0.52, 1.05, real_age) * (1.0 - smoothstep(1.92, 2.28, real_age))
	if glow <= 0.0:
		return
	var local_age := maxf(0.0, real_age - 0.14)
	for i in 37:
		var phase := float(i) * 2.39996
		var u := clampf((local_age - 0.34 - fposmod(phase, 0.75)) / 1.12, 0.0, 1.0)
		if u <= 0.0 or u >= 1.0:
			continue
		var swirl := phase + u * 0.93
		var r := (33.0 + fposmod(float(i) * 47.2, 97.0)) * (1.0 + 0.62 * u)
		var p := hero_offset + Vector2(cos(swirl) * r, -24.0 - fposmod(float(i) * 17.0, 106.0) - u * u * (95.0 + r))
		var ink := Color("ffe2a3") if i % 4 == 0 else Color("c8e3fb")
		var a := sin(PI * u) * glow
		_ember_layer.draw_circle(p, 5.0, Color(ink, 0.08 * a))
		_ember_layer.draw_line(p, p + Vector2(-sin(swirl) * 2.0, -3.0 - 6.0 * u), Color(ink, 0.92 * a), 2.0, true)
