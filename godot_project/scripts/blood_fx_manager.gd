extends Node2D
class_name BloodFXManager

## 世界空间的受击特效。喷流沿斩击方向展开，血滴脱离角色后独立下落。
## 墙面和地面使用同一套干涸材质，空中层按雾、泼溅、血丝、命中亮点绘制。

const BLOOD_SHADER := preload("res://shaders/blood_vfx.gdshader")
const MIST_SHADER := preload("res://shaders/blood_mist.gdshader")

const IMPACT_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_impact_0.png",
	"res://assets/vfx/blood/blood_impact_1.png",
	"res://assets/vfx/blood/blood_impact_2.png",
	"res://assets/vfx/blood/blood_impact_3.png",
]
const OLD_IMPACT_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_impact_old_0.png",
	"res://assets/vfx/blood/blood_impact_old_1.png",
	"res://assets/vfx/blood/blood_impact_old_2.png",
	"res://assets/vfx/blood/blood_impact_old_3.png",
]
const SPRAY_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_spray_0.png",
	"res://assets/vfx/blood/blood_spray_1.png",
	"res://assets/vfx/blood/blood_spray_2.png",
	"res://assets/vfx/blood/blood_spray_3.png",
	"res://assets/vfx/blood/blood_spray_4.png",
	"res://assets/vfx/blood/blood_spray_5.png",
]
const MIST_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_mist_0.png",
	"res://assets/vfx/blood/blood_mist_1.png",
	"res://assets/vfx/blood/blood_mist_2.png",
	"res://assets/vfx/blood/blood_mist_3.png",
	"res://assets/vfx/blood/blood_mist_4.png",
	"res://assets/vfx/blood/blood_mist_5.png",
]
const SPLAT_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_splat_0.png",
	"res://assets/vfx/blood/blood_splat_1.png",
	"res://assets/vfx/blood/blood_splat_2.png",
	"res://assets/vfx/blood/blood_splat_3.png", # 垂滴血痕（石墙与石砖立面）
	"res://assets/vfx/blood/blood_splat_4.png", # 细密喷点
	"res://assets/vfx/blood/blood_splat_5.png",
]
const PUDDLE_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_puddle_0.png",
	"res://assets/vfx/blood/blood_puddle_1.png",
	"res://assets/vfx/blood/blood_puddle_2.png",
	"res://assets/vfx/blood/blood_puddle_3.png",
]

const DROP_SHADER := preload("res://shaders/blood_drop.gdshader")
const MAX_JETS := 40
const IMPACT_PIVOT_X_RATIO: float = 0.234
const MAX_AIR_MISTS: int = 80
const MAX_SPECKS: int = 240
const MAX_FLOOR_STAINS: int = 120
const MAX_CURB_DRIPS: int = 42
const MAX_WALL_STAINS: int = 90
const MIN_PUDDLE_GAP: float = 34.0
const MIN_DRIP_GAP: float = 56.0
const MIN_WALL_GAP: float = 48.0
const FLOOR_SURFACE_Y: float = 180.0
const WALL_TOP_Y: float = -150.0
const DRY_DURATION: float = 6.5
const FRAME_WEIGHTS: Array[float] = [0.10, 0.14, 0.24, 0.52]
const COL_CRIMSON := Color(0.88, 0.055, 0.16)
const COL_MID := Color(0.64, 0.023, 0.095)
const COL_DARK := Color(0.165, 0.016, 0.031)

static var active_style_mode: int = 2
static var use_legacy_burst: bool = false
static var use_legacy_shader: bool = false
static var _impact_textures: Array[Texture2D] = []
static var _old_impact_textures: Array[Texture2D] = []
static var _spray_textures: Array[Texture2D] = []
static var _mist_textures: Array[Texture2D] = []
static var _splat_textures: Array[Texture2D] = []
static var _puddle_textures: Array[Texture2D] = []

var _wall_layer: _BloodWallLayer = null
var _curb_layer: _BloodCurbLayer = null
var _mist_layer: _BloodMistLayer = null
var _spray_layer: _BloodSprayLayer = null
var _drop_layer: Node2D
var _speck_layer: _BloodSpeckLayer = null

var _burst_mat: ShaderMaterial = null
var _puddle_mat: ShaderMaterial = null
var _mist_mat: ShaderMaterial = null

var _bursts: Array[Dictionary] = []
var _sprays: Array[Dictionary] = []
var _air_mists: Array[Dictionary] = []
var _specks: Array[Dictionary] = []
var _floor_stains: Array[Dictionary] = []
var _curb_drips: Array[Dictionary] = []
var _wall_stains: Array[Dictionary] = []
var _jets: Array[BloodJet] = []
var _delayed: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


static func get_or_create(host_node: Node) -> BloodFXManager:
	var tree := host_node.get_tree()
	if tree:
		var existing := tree.get_first_node_in_group("blood_fx_manager")
		if existing is BloodFXManager:
			return existing as BloodFXManager
	var mgr := BloodFXManager.new()
	mgr.name = "BloodFXManager"
	var target_parent: Node = host_node.get_tree().current_scene if (host_node.get_tree() and host_node.get_tree().current_scene) else host_node.get_parent()
	if target_parent:
		target_parent.add_child(mgr)
	return mgr


static func sync_style_mode(tree: SceneTree, mode: int) -> void:
	active_style_mode = mode
	if not tree:
		return
	for node in tree.get_nodes_in_group("blood_fx_manager"):
		if node is BloodFXManager:
			(node as BloodFXManager).set_style_mode(mode)


static func sync_legacy_burst(legacy: bool) -> void:
	use_legacy_burst = legacy


static func sync_legacy_shader(tree: SceneTree, legacy: bool) -> void:
	use_legacy_shader = legacy
	if not tree:
		return
	for node in tree.get_nodes_in_group("blood_fx_manager"):
		if node is BloodFXManager:
			(node as BloodFXManager).set_legacy_shader(legacy)


static func _load_tex_list(paths: Array[String], target: Array[Texture2D]) -> void:
	if not target.is_empty():
		return
	for path in paths:
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		if tex == null:
			var abs_p := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		if tex != null:
			target.append(tex)


static func _ensure_textures_loaded() -> void:
	_load_tex_list(IMPACT_PATHS, _impact_textures)
	_load_tex_list(OLD_IMPACT_PATHS, _old_impact_textures)
	_load_tex_list(SPRAY_PATHS, _spray_textures)
	_load_tex_list(MIST_PATHS, _mist_textures)
	_load_tex_list(SPLAT_PATHS, _splat_textures)
	_load_tex_list(PUDDLE_PATHS, _puddle_textures)


func _ready() -> void:
	add_to_group("blood_fx_manager")
	_rng.randomize()
	_ensure_textures_loaded()

	# 自身位于石砖地面(z=-10)之上、木桩(z=-2)之下，绘制 2.5D 石砖永久血泊
	z_as_relative = false
	z_index = -5

	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = BLOOD_SHADER
	_burst_mat.set_shader_parameter("style_mode", active_style_mode)
	_burst_mat.set_shader_parameter("is_floor_decal", 0.0)
	_burst_mat.set_shader_parameter("use_legacy_shader", 1 if use_legacy_shader else 0)

	_puddle_mat = ShaderMaterial.new()
	_puddle_mat.shader = BLOOD_SHADER
	_puddle_mat.set_shader_parameter("style_mode", 0)
	_puddle_mat.set_shader_parameter("is_floor_decal", 1.0)
	_puddle_mat.set_shader_parameter("use_legacy_shader", 1 if use_legacy_shader else 0)
	material = _puddle_mat

	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = MIST_SHADER
	_mist_mat.set_shader_parameter("flow_speed", 0.52)
	_mist_mat.set_shader_parameter("flow_amp", 0.036)
	_mist_mat.set_shader_parameter("core_darken", 0.46)
	_mist_mat.set_shader_parameter("erosion_strength", 0.36)

	# 1. 哥特石砖后墙泼溅血渍与墙面垂滴层（z=-8）
	_wall_layer = _BloodWallLayer.new()
	_wall_layer.manager = self
	_wall_layer.z_as_relative = false
	_wall_layer.z_index = -8
	_wall_layer.material = _puddle_mat.duplicate()
	_wall_layer.material.set_shader_parameter("clip_below", FLOOR_SURFACE_Y)
	_burst_mat.set_shader_parameter("clip_below", FLOOR_SURFACE_Y)
	add_child(_wall_layer)

	# 2. 石砖前立面垂滴血痕层（z=-6）
	_curb_layer = _BloodCurbLayer.new()
	_curb_layer.manager = self
	_curb_layer.z_as_relative = false
	_curb_layer.z_index = -6
	_curb_layer.material = _puddle_mat
	add_child(_curb_layer)

	# 3. 克制顺风柔边丝缕血雾层（z=42，专用流动侵蚀 Shader）
	_mist_layer = _BloodMistLayer.new()
	_mist_layer.manager = self
	_mist_layer.z_as_relative = false
	_mist_layer.z_index = 42
	_mist_layer.material = _mist_mat
	add_child(_mist_layer)

	# 4. 锐利手绘水彩定向泼溅层（z=43）
	_spray_layer = _BloodSprayLayer.new()
	_spray_layer.manager = self
	_spray_layer.z_as_relative = false
	_spray_layer.z_index = 43
	_spray_layer.material = _burst_mat
	add_child(_spray_layer)

	# 5. 《终焉的莉莉》式极细鲜红微粒与锐利血针飞散层（z=44，纯锐利无模糊）
	_speck_layer = _BloodSpeckLayer.new()
	_speck_layer.manager = self
	_speck_layer.z_as_relative = false
	_speck_layer.z_index = 44
	add_child(_speck_layer)

	_drop_layer = Node2D.new()
	var drop_material := ShaderMaterial.new()
	drop_material.shader = DROP_SHADER
	_drop_layer.material = drop_material
	_drop_layer.draw.connect(_draw_drops)
	_speck_layer.add_child(_drop_layer)


func set_style_mode(mode: int) -> void:
	active_style_mode = mode
	if _burst_mat:
		_burst_mat.set_shader_parameter("style_mode", mode)


func set_legacy_shader(legacy: bool) -> void:
	use_legacy_shader = legacy
	var flag := 1 if legacy else 0
	if _burst_mat:
		_burst_mat.set_shader_parameter("use_legacy_shader", flag)
	if _puddle_mat:
		_puddle_mat.set_shader_parameter("use_legacy_shader", flag)
		_wall_layer.material.set_shader_parameter("use_legacy_shader", flag)


func spawn_blood_burst(
	world_pos: Vector2,
	hit_dir: int,
	slash_angle_deg: float,
	is_heavy: bool = false,
	intensity: float = 1.0
) -> void:
	var hdir := 1 if hit_dir >= 0 else -1
	var rad := deg_to_rad(slash_angle_deg)
	var direction := Vector2(cos(rad) * float(hdir), sin(rad))
	var power := clampf(intensity, 0.85, 1.42)
	var legacy := use_legacy_burst and not _old_impact_textures.is_empty()
	var burst_scale := (0.49 if is_heavy else 0.36) * power
	_spawn_impact_sprite(world_pos, hdir, direction, burst_scale, 0.20 if is_heavy else 0.15, legacy)
	_spawn_crimson_micro_particles(world_pos, hdir, direction, is_heavy, power)
	_spawn_jet_fan(world_pos, direction, hdir, is_heavy, power)

	if not legacy:
		var scale_base := (0.48 if is_heavy else 0.36) * power
		_delayed.append({"delay": 0.022, "fn": _spawn_directional_spray.bind(
			world_pos + direction * 12.0, hdir, direction, scale_base, 0.32 if is_heavy else 0.26)})
	_delayed.append({"delay": 0.042, "fn": _spawn_air_mist.bind(world_pos, hdir, direction, is_heavy, power)})
	if is_heavy:
		_delayed.append({"delay": 0.068, "fn": _spawn_jet_fan.bind(
			world_pos + direction * 8.0, direction.rotated(-0.18 * hdir), hdir, false, power * 0.74)})


# 用同一条带阻力的抛物线采样头尾。尾端追上后，最前端的血珠继续独立飞行。
class BloodJet:
	var origin: Vector2
	var velocity: Vector2
	var width: float
	var gravity: float
	var drag: float
	var age := 0.0
	var tail_time: float
	var color: Color

	func point(t: float) -> Vector2:
		var flight := (1.0 - exp(-drag * t)) / drag
		return origin + velocity * flight + Vector2.DOWN * (gravity * (t - flight) / drag)

	func draw(canvas: CanvasItem) -> void:
		var tip := point(age)
		var body := 1.0 - smoothstep(tail_time, tail_time * 3.4, age)
		var radius := minf(width * 0.41, 2.2) * (0.52 + 0.48 * body)
		var start := maxf(0.0, age - tail_time * body)
		# Skip the ribbon at the apex of nearly vertical flights.
		if age - start > 0.003 and tip.distance_squared_to(point(start)) > radius * radius * 4.0:
			var edge := PackedVector2Array()
			var other := PackedVector2Array()
			var highlights := PackedVector2Array()
			for index in range(11):
				var u := index / 10.0
				var t := lerpf(start, age, u)
				var center := point(t)
				var tangent := (point(t + 0.002) - center).normalized()
				var normal := Vector2(-tangent.y, tangent.x)
				var neck := 0.75 + 0.25 * sin(14.0 * u + width + age * 17.0)
				var taper := lerpf(0.03, 1.0, smoothstep(0.0, 0.64, u)) * neck
				var offset := normal * radius * taper
				edge.append(center + offset)
				other.append(center - offset)
				if index >= 5:
					highlights.append(center - offset * 0.55)
			other.reverse()
			var ribbon := edge + other
			if not Geometry2D.triangulate_polygon(ribbon).is_empty():
				canvas.draw_colored_polygon(ribbon, color)
			if radius > 1.8:
				canvas.draw_polyline(highlights, Color(0.99, 0.24, 0.24, 0.48 * body), 0.85, true)
		canvas.draw_circle(tip, radius * (1.0 - 0.55 * body), color, true, -1.0, true)


func _add_jet(pos: Vector2, velocity: Vector2, width: float, tail: float) -> void:
	var jet := BloodJet.new()
	jet.origin = pos
	jet.velocity = velocity
	jet.width = width
	jet.gravity = _rng.randf_range(1120.0, 1480.0)
	jet.drag = _rng.randf_range(1.65, 2.5)
	jet.tail_time = tail
	jet.color = COL_CRIMSON.lerp(COL_MID, _rng.randf_range(0.08, 0.9))
	if _jets.size() >= MAX_JETS:
		_jets.pop_front()
	_jets.append(jet)


func _spawn_jet_fan(pos: Vector2, direction: Vector2, facing: int, heavy: bool, power: float) -> void:
	var count := 7 if heavy else 4
	for i in range(count):
		var spread := lerpf(-0.52, 0.20, float(i) / (count - 1)) + _rng.randf_range(-0.05, 0.05)
		var axis := direction.rotated(spread * facing)
		var speed := _rng.randf_range(720.0, 1230.0) * (1.13 if heavy else 1.0)
		var width := _rng.randf_range(2.2, 4.8) * power
		_add_jet(pos, axis * speed, width, _rng.randf_range(0.035, 0.073))


func _advance_jets(dt: float) -> void:
	for i in range(_jets.size() - 1, -1, -1):
		var jet := _jets[i]
		jet.age += dt
		var head := jet.point(jet.age)
		if head.y >= FLOOR_SURFACE_Y:
			var previous := jet.point(jet.age - dt)
			var t := clampf((FLOOR_SURFACE_Y - previous.y) / maxf(head.y - previous.y, 0.001), 0.0, 1.0)
			var decay := exp(-jet.drag * (jet.age - dt + dt * t))
			var impact := jet.velocity * decay + Vector2.DOWN * jet.gravity * (1.0 - decay) / jet.drag
			_add_floor_splatter(lerpf(previous.x, head.x, t), FLOOR_SURFACE_Y, impact, jet.width * 0.19, jet.width > 4.6)
			_jets.remove_at(i)
		elif jet.age >= 2.5:
			_jets.remove_at(i)
		elif jet.width > 3.2 and jet.age - dt < jet.tail_time and jet.age >= jet.tail_time:
			# A bead breaks off the liquid neck once, keeping its momentum.
			var neck_time := jet.tail_time * 0.58
			var neck := jet.point(neck_time)
			var velocity := (jet.point(neck_time + 0.002) - neck) / 0.002
			_push_speck({
				"kind": 2, "pos": neck, "vel": velocity * 0.77,
				"size": jet.width * 0.43, "color": jet.color, "gravity": jet.gravity,
				"drag": jet.drag * 1.3, "age": 0.0, "life": 1.25,
				"can_splat": true, "splat_scale": 0.37, "allow_drip": false,
			})


func _spawn_impact_sprite(pos: Vector2, hit_dir: int, dir: Vector2, scale_base: float, duration: float, is_legacy: bool = false) -> void:
	var frames := _old_impact_textures if (is_legacy and not _old_impact_textures.is_empty()) else _impact_textures
	if frames.is_empty():
		return
	var spr := Sprite2D.new()
	spr.texture = frames[0]
	spr.centered = false
	var tex_sz := frames[0].get_size()
	spr.offset = Vector2(-10.0, -tex_sz.y * 0.5) if is_legacy else Vector2(-tex_sz.x * IMPACT_PIVOT_X_RATIO, -tex_sz.y * 0.5)

	var dir_n := dir.normalized()
	var perp := Vector2(-dir_n.y, dir_n.x)
	var flip_y := (-1.0 if hit_dir < 0 else 1.0) * (-1.0 if _rng.randf() < 0.5 else 1.0)
	var init_x := scale_base * (0.94 if is_legacy else 1.04)
	var init_y := scale_base * (0.94 if is_legacy else 0.90)
	spr.transform = Transform2D(dir_n * init_x, perp * (init_y * flip_y), pos)
	spr.material = _burst_mat
	spr.z_as_relative = false
	spr.z_index = 43
	add_child(spr)

	_bursts.append({
		"sprite": spr,
		"pos": pos,
		"dir": dir_n,
		"age": 0.0,
		"duration": duration,
		"base_scale": scale_base,
		"flip_y": flip_y,
		"is_legacy": is_legacy,
		"drift_vel": dir_n * _rng.randf_range(58.0, 125.0),
	})


func _spawn_directional_spray(pos: Vector2, hit_dir: int, dir: Vector2, scale_base: float, duration: float) -> void:
	if _spray_textures.is_empty():
		return
	var dir_n := dir.normalized()
	_sprays.append({
		"tex_idx": _rng.randi_range(0, _spray_textures.size() - 1),
		"pos": pos,
		"dir": dir_n,
		"vel": dir_n * _rng.randf_range(390.0, 545.0),
		"base_scale": scale_base,
		"flip_y": (-1.0 if hit_dir < 0 else 1.0) * (-1.0 if _rng.randf() < 0.5 else 1.0),
		"age": 0.0,
		"duration": duration,
	})


func _stamp_wall(tex: Texture2D, pose: Transform2D, pivot: Vector2) -> void:
	if pose.origin.y < WALL_TOP_Y or pose.origin.y >= FLOOR_SURFACE_Y:
		return
	for stain in _wall_stains:
		if Vector2(stain.pos).distance_to(pose.origin) < MIN_WALL_GAP:
			stain.merge({"texture": tex, "pose": pose, "pos": pose.origin, "pivot": pivot, "age": 0.0}, true)
			return
	_wall_stains.append({"texture": tex, "pose": pose, "pos": pose.origin, "pivot": pivot, "age": 0.0})
	if _wall_stains.size() > MAX_WALL_STAINS:
		_wall_stains.pop_front()


func _spawn_air_mist(pos: Vector2, hit_dir: int, dir: Vector2, is_heavy: bool, intensity: float) -> void:
	if _mist_textures.is_empty():
		return
	var n := 3 if is_heavy else 2
	for i in range(n):
		var tid: int = _rng.randi_range(0, _mist_textures.size() - 1)
		var base_s := _rng.randf_range(0.20, 0.34 if is_heavy else 0.26) * intensity
		var mdir := dir.rotated(_rng.randf_range(-0.32, 0.32)).normalized()
		var is_ink := (i % 3 == 1)
		if _air_mists.size() >= MAX_AIR_MISTS:
			_air_mists.remove_at(0)
		_air_mists.append({
			"tex_idx": tid,
			"pos": pos + mdir * float(i) * 16.0 + Vector2(0.0, _rng.randf_range(-12.0, 12.0)),
			"vel": mdir * _rng.randf_range(260.0, 520.0 if is_heavy else 380.0) + Vector2(0.0, _rng.randf_range(-42.0, 18.0)),
			"s0": base_s * 0.68,
			"s1": base_s * 1.48,
			"stretch": _rng.randf_range(1.42, 1.88), # 锐利横扫拉丝感，贴合《终焉的莉莉》图 2！
			"rot": mdir.angle() + _rng.randf_range(-0.22, 0.22),
			"rot_vel": _rng.randf_range(-0.75, 0.75),
			"flip_y": -1.0 if hit_dir < 0 else 1.0,
			"drag": _rng.randf_range(2.6, 3.6),
			"color": Color(0.10, 0.014, 0.045, 0.40) if is_ink else Color(0.34, 0.030, 0.095, 0.32),
			"age": 0.0,
			"life": _rng.randf_range(0.60, 0.90),
		})


func _spawn_crimson_micro_particles(pos: Vector2, hit_dir: int, spray_dir: Vector2, is_heavy: bool, intensity: float) -> void:
	var needle_n := int(round((16 if is_heavy else 10) * intensity))
	for i in range(needle_n):
		var t := (float(i) / maxf(float(needle_n - 1), 1.0)) * 2.0 - 1.0 # -1..1 沿弧位置
		var launch_dir := spray_dir.rotated((t * 0.36 + _rng.randf_range(-0.08, 0.08)) * hit_dir)
		var spd := _rng.randf_range(720.0, 1380.0 if is_heavy else 1080.0) * (1.0 - absf(t) * 0.25)
		var col := COL_CRIMSON if (i % 3 != 2) else COL_MID
		col.a = 0.95
		_push_speck({
			"kind": 0,
			"pos": pos + spray_dir * _rng.randf_range(3.0, 19.0),
			"vel": launch_dir * spd,
			"len": _rng.randf_range(12.0, 26.0 if is_heavy else 20.0),
			"width": _rng.randf_range(1.2, 2.2),
			"gravity": _rng.randf_range(380.0, 640.0),
			"drag": _rng.randf_range(2.4, 3.6),
			"color": col,
			"can_splat": (_rng.randf() < 0.32),
			"splat_scale": _rng.randf_range(0.55, 0.85),
			"allow_drip": false,
			"age": 0.0,
			"life": _rng.randf_range(0.30, 0.50),
		})

	# B. 大血滴（4~6px，带泪滴尾巴，必落地成血泊并溅起小点）
	var drop_n := roundi((5 if is_heavy else 3) * intensity)
	for d in range(drop_n):
		var spread := lerpf(-0.58, 0.32, (d + _rng.randf()) / drop_n)
		var ld := spray_dir.rotated(spread * hit_dir)
		var col_d := COL_MID.lerp(COL_DARK, _rng.randf_range(0.1, 0.4))
		col_d.a = 0.97
		_push_speck({
			"kind": 2,
			"pos": pos + Vector2(float(hit_dir) * _rng.randf_range(4.0, 14.0), _rng.randf_range(-8.0, 8.0)),
			"vel": ld * _rng.randf_range(320.0, 620.0) + Vector2(0.0, -_rng.randf_range(80.0, 220.0)),
			"size": _rng.randf_range(2.0, 3.0), # 半径 → 直径 4~6px
			"gravity": _rng.randf_range(900.0, 1150.0),
			"drag": _rng.randf_range(1.0, 1.6),
			"color": col_d,
			"can_splat": true,
			"splat_scale": _rng.randf_range(0.8, 1.15),
			"allow_drip": is_heavy and (_rng.randf() < 0.35),
			"age": 0.0,
			"life": 1.85,
		})

	# C. 中粒（2~3px）+ D. 微尘（~1px，数量最多），大小对比出层次
	var mid_n := int(round((14 if is_heavy else 9) * intensity))
	var dust_n := int(round((30 if is_heavy else 18) * intensity))
	for j in range(mid_n + dust_n):
		var is_dust := j >= mid_n
		var spread := _rng.randf_range(-1.0, 0.65)
		var launch_dir := spray_dir.rotated(spread if hit_dir >= 0 else -spread)
		var spd := _rng.randf_range(260.0, 1100.0 if is_heavy else 820.0)
		var col: Color
		var roll := _rng.randf()
		if roll < 0.35:
			col = COL_CRIMSON
		elif roll < 0.8:
			col = COL_MID
		else:
			col = COL_DARK
		col.a = 0.80 if is_dust else 0.93
		_push_speck({
			"kind": 1,
			"pos": pos + Vector2(float(hit_dir) * _rng.randf_range(-4.0, 18.0), _rng.randf_range(-16.0, 16.0)),
			"vel": launch_dir * spd + Vector2(0.0, _rng.randf_range(-220.0, 60.0)),
			"size": _rng.randf_range(0.6, 0.9) if is_dust else _rng.randf_range(1.2, 1.7),
			"aspect": _rng.randf_range(1.2, 2.0),
			"rot": _rng.randf_range(0.0, TAU),
			"rot_vel": _rng.randf_range(-8.0, 8.0),
			"gravity": _rng.randf_range(120.0, 320.0) if is_dust else _rng.randf_range(380.0, 700.0),
			"drag": _rng.randf_range(2.4, 3.8) if is_dust else _rng.randf_range(1.4, 2.6),
			"color": col,
			"can_splat": (not is_dust) and (_rng.randf() < 0.38),
			"splat_scale": _rng.randf_range(0.5, 0.8),
			"allow_drip": false,
			"age": 0.0,
			"life": _rng.randf_range(0.55, 0.95) if is_dust else _rng.randf_range(0.40, 0.75),
		})


func emit_wound_drops(pos: Vector2, direction: Vector2, strength: float) -> void:
	var axis := direction.lerp(Vector2.DOWN, 0.56 * (1.0 - strength)).normalized()
	if strength > 0.48:
		_add_jet(pos, axis * 710.0 * strength, 3.6 * strength, 0.085)
	for i in range(roundi(lerpf(3.0, 7.0, strength))):
		var jet := axis.rotated(_rng.randf_range(-0.18, 0.18))
		_push_speck({
			"kind": 2, "pos": pos, "vel": jet * _rng.randf_range(380.0, 830.0) * strength,
			"size": _rng.randf_range(1.3, 3.5), "color": COL_MID if i % 3 else COL_CRIMSON,
			"gravity": 1140.0, "drag": 1.65, "age": 0.0, "life": 1.3,
			"can_splat": i == 0, "splat_scale": 0.5, "allow_drip": false,
		})


func _push_speck(entry: Dictionary) -> void:
	if _specks.size() >= MAX_SPECKS:
		_specks.remove_at(0)
	_specks.append(entry)


func _add_floor_splatter(x: float, y: float, impact: Vector2, splat_scale: float, allow_curb_drip: bool) -> void:
	if _puddle_textures.is_empty():
		return
	var vx := impact.x
	var floor_y := y + _rng.randf_range(1.5, 11.5)

	var merged := false
	for st in _floor_stains:
		var sp: Vector2 = st["pos"]
		if absf(sp.x - x) < MIN_PUDDLE_GAP and absf(sp.y - floor_y) < 10.0:
			st["age"] = minf(float(st["age"]), 0.9)
			merged = true
			break

	var flip_x := -1.0 if (vx < 0.0 or (absf(vx) < 25.0 and _rng.randf() < 0.5)) else 1.0
	if not merged:
		var tex_idx := _rng.randi_range(0, _puddle_textures.size() - 1)
		var sx := _rng.randf_range(0.095, 0.190) * clampf(splat_scale, 0.45, 1.30)
		var y_persp := 0.65 if tex_idx >= 2 else 0.94
		var sy := sx * y_persp * _rng.randf_range(0.88, 1.12)
		_floor_stains.append({
			"tex_idx": tex_idx,
			"pos": Vector2(x, floor_y),
			"scale": Vector2(sx * flip_x, sy),
			"age": 0.0,
		})
		if _floor_stains.size() > MAX_FLOOR_STAINS:
			_floor_stains.remove_at(0)

	if allow_curb_drip and _splat_textures.size() > 3:
		var drip_too_close := false
		for cd in _curb_drips:
			if absf((cd["pos"] as Vector2).x - x) < MIN_DRIP_GAP:
				drip_too_close = true
				break
		if not drip_too_close:
			var drip_s := _rng.randf_range(0.09, 0.15) * clampf(splat_scale, 0.75, 1.20)
			_curb_drips.append({
				"pos": Vector2(x + _rng.randf_range(-6.0, 6.0), FLOOR_SURFACE_Y + 2.0),
				"scale": Vector2(drip_s * flip_x, drip_s),
				"age": 0.0,
			})
			if _curb_drips.size() > MAX_CURB_DRIPS:
				_curb_drips.remove_at(0)

	# 由下落速度和水滴大小决定回溅力度，二次小滴不再生成血泊。
	var bounce := smoothstep(100.0, 540.0, impact.y) * minf(splat_scale, 1.0)
	if bounce > 0.24:
		for i in range(1 + roundi(bounce * 2.0)):
			var side := (1.0 if i % 2 == 0 else -1.0) * flip_x
			var horizontal := vx * 0.23 + side * _rng.randf_range(40.0, 135.0) * bounce
			var lift := _rng.randf_range(85.0, 185.0) * sqrt(bounce)
			_push_speck({
				"kind": 2, "pos": Vector2(x, y - 1.0),
				"vel": Vector2(horizontal, -lift),
				"size": _rng.randf_range(0.8, 1.55), "color": COL_MID.lerp(COL_CRIMSON, bounce * 0.55),
				"gravity": 1050.0, "drag": 2.2, "age": 0.0, "life": 0.36,
				"can_splat": false,
			})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	_advance_jets(dt)
	for i in range(_delayed.size() - 1, -1, -1):
		_delayed[i]["delay"] -= dt
		if _delayed[i]["delay"] <= 0.0:
			var fn: Callable = _delayed[i]["fn"]
			_delayed.remove_at(i)
			fn.call()

	# 2. 推进 4 帧手绘爆血花（兼容新水彩与旧原版爆血实时切换对比）
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		var spr: Sprite2D = b["sprite"]
		if not is_instance_valid(spr):
			_bursts.remove_at(i)
			continue
		b["age"] = float(b["age"]) + dt
		var p := clampf(float(b["age"]) / maxf(float(b["duration"]), 0.05), 0.0, 1.0)
		if p >= 1.0:
			if bool(b.is_legacy):
				_stamp_wall(spr.texture, spr.transform, spr.offset)
			spr.queue_free()
			_bursts.remove_at(i)
			continue
		var is_leg: bool = bool(b.get("is_legacy", false))
		var frames := _old_impact_textures if (is_leg and not _old_impact_textures.is_empty()) else _impact_textures
		var tex_cnt := frames.size()
		if tex_cnt > 0:
			# 前短后长：炸开快，末帧长停
			var f_idx := tex_cnt - 1
			var acc := 0.0
			for k in range(tex_cnt):
				acc += float(FRAME_WEIGHTS[mini(k, FRAME_WEIGHTS.size() - 1)])
				if p < acc:
					f_idx = k
					break
			spr.texture = frames[f_idx]
		# 爆点由窄到宽展开
		var punch := 1.0 if is_leg else lerpf(0.78, 1.0, smoothstep(0.0, 0.14, p))
		var grow_x := lerpf(0.92, 1.18, pow(p, 0.48)) if is_leg else lerpf(1.00, 1.22, pow(p, 0.45)) * punch
		var grow_y := lerpf(0.92, 1.18, pow(p, 0.48)) if is_leg else lerpf(0.88, 1.02, pow(p, 0.50)) * punch
		var bs: float = float(b["base_scale"])
		var dir_n: Vector2 = b["dir"]
		var perp := Vector2(-dir_n.y, dir_n.x)
		b["pos"] = (b["pos"] as Vector2) + (b["drift_vel"] as Vector2) * dt * (1.0 - p * 0.65)
		spr.transform = Transform2D(dir_n * (bs * grow_x), perp * (bs * grow_y * float(b["flip_y"])), b["pos"])
		if is_leg:
			spr.modulate = Color(1.0, 1.0, 1.0, 1.0 - smoothstep(0.56, 1.0, p))
		else:
			# g = 1-侵蚀，b = 核心高光（仅前 2 帧），a 在 75% 后才开始淡出
			var erode := smoothstep(0.58, 1.0, p)
			var hot := 1.0 - smoothstep(0.10, 0.30, p)
			spr.modulate = Color(1.0, 1.0 - erode, hot, 1.0 - smoothstep(0.75, 1.0, p))

	# 3. 推进极速锐刺定向泼溅
	for i in range(_sprays.size() - 1, -1, -1):
		var sp: Dictionary = _sprays[i]
		sp["age"] = float(sp["age"]) + dt
		var progress := float(sp.age) / float(sp.duration)
		if progress >= 1.0:
			_sprays.remove_at(i)
			continue
		if not sp.has("stamped"):
			var velocity: Vector2 = sp.vel
			velocity *= exp(-6.5 * dt)
			sp.pos += velocity * dt
			sp.vel = velocity
			if progress >= 0.65:
				var tex: Texture2D = _spray_textures[int(sp.tex_idx)]
				_stamp_wall(tex, _spray_pose(sp, 0.65), tex.get_size() * Vector2(-0.18, -0.5))
				sp.stamped = true

	# 4. 推进克制顺风柔边丝缕血雾
	for i in range(_air_mists.size() - 1, -1, -1):
		var m: Dictionary = _air_mists[i]
		m["age"] = float(m["age"]) + dt
		if float(m["age"]) >= float(m["life"]):
			_air_mists.remove_at(i)
			continue
		var vel: Vector2 = m["vel"]
		vel *= exp(-float(m["drag"]) * dt)
		vel.y -= 20.0 * dt
		m["pos"] = (m["pos"] as Vector2) + vel * dt
		m["vel"] = vel
		m["rot"] = float(m["rot"]) + float(m["rot_vel"]) * dt

	# 5. 推进极细鲜红微粒与血针飞散
	var any_air := (not _specks.is_empty()) or (not _air_mists.is_empty()) or (not _sprays.is_empty())
	# Bounces can evict the oldest particle. Defer them until the iteration is done.
	var landings: Array[Dictionary] = []
	for i in range(_specks.size() - 1, -1, -1):
		var s: Dictionary = _specks[i]
		s["age"] = float(s["age"]) + dt
		if float(s["age"]) >= float(s["life"]):
			_specks.remove_at(i)
			continue
		var vel: Vector2 = s["vel"]
		# 与喷流使用相同的阻力公式，避免低帧率下飞行距离缩短。
		var drag := float(s["drag"])
		var terminal := Vector2.DOWN * (float(s["gravity"]) / drag)
		var decay := exp(-drag * dt)
		var next_pos: Vector2 = s["pos"] + terminal * dt + (vel - terminal) * ((1.0 - decay) / drag)
		vel = terminal + (vel - terminal) * decay
		if next_pos.y >= FLOOR_SURFACE_Y:
			_specks.remove_at(i)
			if bool(s["can_splat"]):
				var prev: Vector2 = s["pos"]
				var fraction := clampf((FLOOR_SURFACE_Y - prev.y) / maxf(next_pos.y - prev.y, 0.001), 0.0, 1.0)
				s["pos"] = prev.lerp(next_pos, fraction)
				s["vel"] = vel
				landings.append(s)
			continue
		s["pos"] = next_pos
		s["vel"] = vel
		if int(s["kind"]) == 1:
			s["rot"] = float(s["rot"]) + float(s["rot_vel"]) * dt

	for s in landings:
		_add_floor_splatter(s["pos"].x, FLOOR_SURFACE_Y, s["vel"], float(s["splat_scale"]), bool(s["allow_drip"]))

	# 6. 推进地面血泊、石墙血渍与立面垂滴的自然氧化干涸
	var need_floor := false
	for st in _floor_stains:
		if float(st["age"]) < DRY_DURATION + 0.5:
			st["age"] = float(st["age"]) + dt
			need_floor = true
	var need_curb := false
	for cd in _curb_drips:
		if float(cd["age"]) < DRY_DURATION + 0.5:
			cd["age"] = float(cd["age"]) + dt
			need_curb = true
	var need_wall := false
	for ws in _wall_stains:
		if float(ws["age"]) < DRY_DURATION + 0.5:
			ws["age"] = float(ws["age"]) + dt
			need_wall = true

	if any_air or need_floor:
		queue_redraw()
	if (any_air or need_curb) and _curb_layer:
		_curb_layer.queue_redraw()
	if (any_air or need_wall) and _wall_layer:
		_wall_layer.queue_redraw()
	if _mist_layer:
		_mist_layer.queue_redraw()
	if _spray_layer:
		_spray_layer.queue_redraw()
	if _speck_layer:
		_speck_layer.queue_redraw()
		_drop_layer.queue_redraw()


func _draw() -> void:
	if _puddle_textures.is_empty():
		return
	for st in _floor_stains:
		var idx: int = int(st["tex_idx"])
		if idx < 0 or idx >= _puddle_textures.size():
			continue
		var tex: Texture2D = _puddle_textures[idx]
		var age: float = float(st["age"])
		var spread := lerpf(0.68, 1.0, smoothstep(0.0, 0.42, age))
		var dry := smoothstep(0.35, DRY_DURATION, age)
		var shrink := lerpf(1.0, 0.94, dry)
		var tint := Color(
			lerpf(1.04, 0.54, dry),
			lerpf(0.92, 0.40, dry),
			lerpf(0.82, 0.34, dry),
			lerpf(0.95, 0.82, dry)
		)
		var sz := tex.get_size()
		var base_sc: Vector2 = st["scale"] * (spread * shrink)
		draw_set_transform_matrix(Transform2D(Vector2(base_sc.x, 0.0), Vector2(0.0, base_sc.y), st["pos"]))
		draw_texture(tex, -sz * 0.5, tint)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_wall_stains(canvas: CanvasItem) -> void:
	for stain in _wall_stains:
		var dry := smoothstep(0.4, DRY_DURATION, float(stain.age))
		canvas.draw_set_transform_matrix(stain.pose)
		canvas.draw_texture(stain.texture, stain.pivot, Color(0.86, 0.78, 0.65, lerpf(0.62, 0.42, dry) * smoothstep(0.0, 0.07, float(stain.age))))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_curb_drips(canvas: CanvasItem) -> void:
	if _splat_textures.size() <= 3:
		return
	var tex: Texture2D = _splat_textures[3]
	var sz := tex.get_size()
	for cd in _curb_drips:
		var age: float = float(cd["age"])
		var flow_y := lerpf(0.35, 1.0, smoothstep(0.0, 0.75, age))
		var dry := smoothstep(0.45, DRY_DURATION, age)
		var tint := Color(
			lerpf(1.02, 0.52, dry),
			lerpf(0.90, 0.38, dry),
			lerpf(0.78, 0.32, dry),
			lerpf(0.92, 0.78, dry)
		)
		var sc: Vector2 = cd["scale"]
		canvas.draw_set_transform_matrix(Transform2D(Vector2(sc.x, 0.0), Vector2(0.0, sc.y * flow_y), cd["pos"]))
		canvas.draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y * 0.08), tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_air_mists(canvas: CanvasItem) -> void:
	if _mist_textures.is_empty():
		return
	for m in _air_mists:
		var idx: int = int(m["tex_idx"])
		if idx < 0 or idx >= _mist_textures.size():
			continue
		var tex: Texture2D = _mist_textures[idx]
		var p := clampf(float(m["age"]) / float(m["life"]), 0.0, 1.0)
		var fade := sin(minf(p * 6.0, 1.0) * PI * 0.5) * pow(1.0 - p, 1.15)
		if fade <= 0.008:
			continue
		var sc := lerpf(float(m["s0"]), float(m["s1"]), pow(p, 0.44))
		var stretch := lerpf(float(m["stretch"]), 1.12, p * 0.55)
		var sz := tex.get_size()
		var ang: float = float(m["rot"])
		var d := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-d.y, d.x)
		var col: Color = m["color"]
		col.a *= fade
		canvas.draw_set_transform_matrix(Transform2D(d * (sc * stretch), perp * (sc * float(m["flip_y"])), m["pos"]))
		canvas.draw_texture(tex, -sz * 0.5, col)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _spray_pose(sp: Dictionary, progress: float) -> Transform2D:
	var axis: Vector2 = sp.dir
	var normal := Vector2(-axis.y, axis.x)
	var unfold := 1.0 - pow(1.0 - minf(progress / 0.65, 1.0), 3.0)
	var length := float(sp.base_scale) * lerpf(0.42, 1.28, unfold)
	var width := float(sp.base_scale) * lerpf(0.36, 0.68, unfold)
	return Transform2D(axis * length, normal * width * float(sp.flip_y), sp.pos)


func _draw_directional_sprays(canvas: CanvasItem) -> void:
	if _spray_textures.is_empty():
		return
	for sp in _sprays:
		var idx: int = int(sp["tex_idx"])
		if idx < 0 or idx >= _spray_textures.size():
			continue
		var tex: Texture2D = _spray_textures[idx]
		var p := clampf(float(sp["age"]) / float(sp["duration"]), 0.0, 1.0)
		var alpha := sin(minf(p * 8.5, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.72, 1.0, p)) * 0.94
		var sp_erode := smoothstep(0.45, 1.0, p)
		var sp_hot := 1.0 - smoothstep(0.05, 0.25, p)
		if alpha <= 0.01:
			continue
		var sz := tex.get_size()
		canvas.draw_set_transform_matrix(_spray_pose(sp, p))
		canvas.draw_texture(tex, Vector2(-sz.x * 0.18, -sz.y * 0.5), Color(1.0, 1.0 - sp_erode, sp_hot, alpha))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


# 四边形的 UV 以滴头为原点，单位为血滴半径。纹理种子只取初始尺寸，避免逐帧跳动。
func _draw_drops() -> void:
	for s in _specks:
		if int(s.kind) != 2:
			continue
		var fade := 1.0 - smoothstep(0.72, 1.0, float(s.age) / float(s.life))
		if fade < 0.01:
			continue
		var vel: Vector2 = s.vel
		var stretch := smoothstep(65.0, 680.0, vel.length())
		var radius := float(s["size"]) * (0.75 + 0.35 * fade)
		var seed_value := fposmod(float(s["size"]) * 7.31, 1.0)
		var left := -1.5 - 3.2 * stretch
		var uv := PackedVector2Array([Vector2(left, -1.5), Vector2(1.5, -1.5),
			Vector2(1.5, 1.5), Vector2(left, 1.5)])
		var pose := Transform2D(vel.angle(), Vector2.ONE * radius, 0.0, s.pos)
		var col: Color = s.color
		var data := Color(col.r, stretch, seed_value, col.a * fade)
		_drop_layer.draw_colored_polygon(pose * uv, data, uv)


func _draw_crimson_specks(canvas: CanvasItem) -> void:
	for jet in _jets:
		jet.draw(canvas)
	for s in _specks:
		if int(s.kind) == 2:
			continue
		var p := clampf(float(s["age"]) / float(s["life"]), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.62, 1.0, p)
		if fade <= 0.01:
			continue
		var pos: Vector2 = s["pos"]
		var vel: Vector2 = s["vel"]
		var col: Color = s["color"]
		col.a *= fade
		if int(s["kind"]) == 0:
			# 极细锐利高速血针（两端收尖的细长菱形，比直线更有锋锐刀气血丝感！）
			var dir := vel.normalized() if vel.length_squared() > 1.0 else Vector2.RIGHT
			var perp := Vector2(-dir.y, dir.x)
			var spd_k := clampf(vel.length() / 760.0, 0.35, 1.35)
			var hl: float = float(s["len"]) * spd_k * (0.45 + 0.55 * fade)
			var hw: float = float(s["width"]) * (0.45 + 0.55 * fade)
			canvas.draw_colored_polygon(PackedVector2Array([
				pos + dir * hl,
				pos + perp * hw,
				pos - dir * (hl * 1.15),
				pos - perp * hw,
			]), col)
		else:
			# 《终焉的莉莉》极小鲜红碎粒子（1.2~3.1px 锐利微屑，高速时沿速度微拉长，低速时自转飘散）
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
			var sz: float = float(s["size"]) * (0.42 + 0.58 * (1.0 - p * 0.45))
			var rx := sz * stretch
			var ry := sz * 0.72
			canvas.draw_colored_polygon(PackedVector2Array([
				pos + dir * rx,
				pos + perp * ry,
				pos - dir * rx,
				pos - perp * ry,
			]), col)


class _BloodWallLayer extends Node2D:
	var manager: BloodFXManager = null

	func _draw() -> void:
		if manager:
			manager._draw_wall_stains(self)


class _BloodCurbLayer extends Node2D:
	var manager: BloodFXManager = null

	func _draw() -> void:
		if manager:
			manager._draw_curb_drips(self)


class _BloodMistLayer extends Node2D:
	var manager: BloodFXManager = null

	func _draw() -> void:
		if manager:
			manager._draw_air_mists(self)


class _BloodSprayLayer extends Node2D:
	var manager: BloodFXManager = null

	func _draw() -> void:
		if manager:
			manager._draw_directional_sprays(self)


class _BloodSpeckLayer extends Node2D:
	var manager: BloodFXManager = null

	func _draw() -> void:
		if manager:
			manager._draw_crimson_specks(self)
