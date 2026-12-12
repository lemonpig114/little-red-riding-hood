extends Node2D
class_name TrainingDummy

## 会复活的 7 组件暗影哥特测试靶：
## - 偏黑暗黑童话敌人剪影 + 动态血条
## - 《终焉的莉莉》式优雅消散：7 个肢体组件按次序在原地缓缓变淡化开（清晰可见身体轮廓逐渐虚化），
##   从边缘化作轻薄通透的暗红/炭黑血雾与细腻血粒子，顺着克制的刀风余流与轻涡旋飘散，绝不糊屏！

const BLOOD_FX_SCRIPT := preload("res://scripts/blood_fx_manager.gd")
const SFX_MANAGER_SCRIPT := preload("res://scripts/sfx_manager.gd")
const MIST_SHADER := preload("res://shaders/blood_mist.gdshader")
const MIST_TEX_PATHS: Array[String] = [
	"res://assets/vfx/blood/blood_mist_0.png",
	"res://assets/vfx/blood/blood_mist_1.png",
	"res://assets/vfx/blood/blood_mist_2.png",
	"res://assets/vfx/blood/blood_mist_3.png",
	"res://assets/vfx/blood/blood_mist_4.png",
	"res://assets/vfx/blood/blood_mist_5.png",
]

static var hk_clean_vfx_mode: bool = true
static var _mist_textures: Array[Texture2D] = []

@export var dummy_height: float = 216.0
@export var dummy_half_width: float = 44.0
@export var max_hp: int = 100
@export var infinite_hp: bool = false
@export var respawn_wait_sec: float = 0.90

var _hp: int = 100
var _hp_trail: float = 100.0
var _state: String = "alive" # alive / dying / dead_wait / respawning
var _state_timer: float = 0.0
var _death_wind_dir: float = 1.0
var _components: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

# 克制柔和的 2D 刀风余流场（刀口略快、周围轻柔卷吸，告别夸张龙卷风）
var _wounds: Array[Dictionary] = []
var _flow_active: bool = false
var _flow_age: float = 0.0
var _flow_duration: float = 1.80
var _flow_origin: Vector2 = Vector2.ZERO
var _flow_dir: Vector2 = Vector2.RIGHT
var _flow_strength: float = 1.0

var _flash_timer: float = 0.0
var _white_flash_timer: float = 0.0
var _recoil_x: float = 0.0
var _recoil_vel: float = 0.0
var _tremor_timer: float = 0.0
var _tremor_amp: float = 0.0
var _tilt: float = 0.0
var _tilt_vel: float = 0.0
var _squash_t: float = 0.0

var _slash_marks: Array[Dictionary] = []
var _pierce_rings: Array[Dictionary] = []
var _impact_flashes: Array[Dictionary] = []
var _ink_droplets: Array[Dictionary] = []
var _hit_sparks: Array[Dictionary] = []
var _damage_pops: Array[Dictionary] = []
var _pending_pops: Array[Dictionary] = []

# 柔边丝缕血雾（专用流动侵蚀 Shader 图层）与细腻血粒子
var _mist_layer: _DummyMistLayer = null
var _feedback := Node2D.new()
var _dissolve_mists: Array[Dictionary] = []
var _dissolve_particles: Array[Dictionary] = []
const MAX_DISSOLVE_MISTS := 56
const MAX_DISSOLVE_PARTICLES := 115


static func _ensure_mist_textures() -> void:
	if not _mist_textures.is_empty():
		return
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


@export var warden_art: Texture2D
var _warden: Sprite2D
var _paint := ShaderMaterial.new()


func _ready() -> void:
	if warden_art:
		_warden = Sprite2D.new()
		_warden.texture = warden_art
		_warden.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_warden.offset.y = -warden_art.get_height() * 0.5
		_paint.shader = preload("res://shaders/warden.gdshader")
		_paint.set_shader_parameter("phase", position.x * 0.13)
		_warden.material = _paint
		add_child(_warden)
	_rng.randomize()
	_ensure_mist_textures()
	add_to_group("enemies")
	z_index = -2
	_hp = max_hp
	_hp_trail = float(max_hp)
	_init_components()

	# 柔边丝缕血雾独立子节点（位于木桩主体背后，启用流动 + fBm 噪波侵蚀 Shader）
	_mist_layer = _DummyMistLayer.new()
	_mist_layer.owner_dummy = self
	_mist_layer.z_as_relative = true
	_mist_layer.z_index = -1
	var mmat := ShaderMaterial.new()
	mmat.shader = MIST_SHADER
	mmat.set_shader_parameter("flow_speed", 0.48)
	mmat.set_shader_parameter("flow_amp", 0.042)
	mmat.set_shader_parameter("core_darken", 0.50)
	mmat.set_shader_parameter("erosion_strength", 0.38)
	_mist_layer.material = mmat
	add_child(_mist_layer)
	_feedback.z_as_relative = false
	_feedback.z_index = 50
	_feedback.draw.connect(_draw_feedback)
	add_child(_feedback)


func is_alive() -> bool:
	return _state == "alive"


func get_hit_center() -> Vector2:
	return global_position + Vector2(0.0, -dummy_height * 0.52)


func get_hit_extents() -> Vector2:
	return Vector2(dummy_half_width, dummy_height * 0.52)


func _init_components() -> void:
	# 7 个独立暗黑哥特组件：死亡时从上到下/从刀口向外缓缓虚化，持续 ~1.25s，清晰保留肢体化雾过程！
	_components = [
		{"id": "crown_horns",     "center": Vector2(0.0, -dummy_height * 1.01), "radius": 20.0, "delay": 0.00, "dur": 0.85, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.42, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": "head_mask",       "center": Vector2(0.0, -dummy_height * 0.89), "radius": 24.0, "delay": 0.14, "dur": 0.92, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.35, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": "shoulder_mantle", "center": Vector2(0.0, -dummy_height * 0.72), "radius": 34.0, "delay": 0.28, "dur": 0.95, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.28, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": "cross_arms",      "center": Vector2(0.0, -dummy_height * 0.64), "radius": 40.0, "delay": 0.40, "dur": 0.92, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.22, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": "cloak_torso",     "center": Vector2(0.0, -dummy_height * 0.45), "radius": 36.0, "delay": 0.54, "dur": 1.02, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.14, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": "tattered_hem",    "center": Vector2(0.0, -dummy_height * 0.22), "radius": 38.0, "delay": 0.68, "dur": 0.95, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.07, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
		{"id": "iron_stake",      "center": Vector2(0.0, -dummy_height * 0.12), "radius": 22.0, "delay": 0.82, "dur": 0.88, "dissolve": 0.0, "emit_acc": 0.0, "rev_delay": 0.00, "drift": Vector2.ZERO, "vel": Vector2.ZERO},
	]


## 采样凌厉宽广的 2D 刀风空气动力学流场（迅猛顺风扫射 + 宽域低压卷吸 + 舒展双涡旋，绝不软绵绵！）
func _sample_slash_airflow(pos: Vector2) -> Vector2:
	if not _flow_active:
		return Vector2.ZERO
	var p := clampf(_flow_age / maxf(_flow_duration, 0.1), 0.0, 1.0)
	var time_decay := pow(1.0 - p, 1.05) * _flow_strength
	if time_decay <= 0.01:
		return Vector2.ZERO

	var d := _flow_dir
	var perp := Vector2(-d.y, d.x)
	var rel := pos - _flow_origin
	var s := rel.dot(d)
	var n := rel.dot(perp)

	# 1. 迅猛宽域刀锋射流（沿刀锋方向干脆抽拉飘远，覆盖 400~620px 宽广范围！）
	var jet_front := 45.0 + _flow_age * 420.0
	var jet_axial := exp(-pow((s - jet_front * 0.55) / (190.0 + _flow_age * 165.0), 2.0))
	var jet_radial := exp(-pow(n / (96.0 + _flow_age * 58.0), 2.0))
	var v_jet := d * (520.0 * jet_axial * jet_radial * time_decay)

	# 2. 宽范围伯努利低压卷吸（把周围 300px 内的轻雾与血粒明显卷入刀道并高速带飞！）
	var abs_n := absf(n)
	var entrain_band := smoothstep(18.0, 82.0, abs_n) * exp(-abs_n / 310.0) * exp(-absf(s - jet_front * 0.45) / 310.0)
	var v_entrain := (-signf(n) * perp * 145.0 + d * 195.0) * entrain_band * time_decay

	# 3. 舒展 Lamb-Oseen 上下反向双涡旋（带出有气势的弧形卷散轨迹）
	var v_vortex := Vector2.ZERO
	var vortex_sep := 68.0 + _flow_age * 88.0
	var vortex_adv := 55.0 + _flow_age * 260.0
	var core_r := 62.0 + _flow_age * 42.0
	var core_sq := core_r * core_r
	var gamma := 18500.0 * time_decay
	for sign_v in [-1.0, 1.0]:
		var vc := _flow_origin + d * vortex_adv + perp * (float(sign_v) * vortex_sep)
		var rv := pos - vc
		var r2 := rv.length_squared()
		if r2 > 4.0 and r2 < 360.0 * 360.0:
			var tang := Vector2(-rv.y, rv.x) * (-float(sign_v))
			v_vortex += tang * (gamma / (r2 + core_sq))

	var v_lift := Vector2(_death_wind_dir * 95.0, -52.0) * time_decay
	return v_jet + v_entrain + v_vortex + v_lift


func _spawn_2d_blood_mist(
	pos: Vector2,
	vel: Vector2,
	scale_start: float,
	scale_end: float,
	life: float,
	is_black_ink: bool,
	alpha_mult: float = 1.0
) -> void:
	if _dissolve_mists.size() >= MAX_DISSOLVE_MISTS:
		_dissolve_mists.remove_at(0)
	var tex_idx := _rng.randi_range(0, maxi(_mist_textures.size() - 1, 0))
	# 纯白柔边丝缕烟雾贴图直接染色：《终焉的莉莉》沉郁暗酒红血雾 × 炭黑污秽烟雾
	var col := Color(0.08, 0.016, 0.028, 0.74 * alpha_mult) if is_black_ink else Color(0.54, 0.042, 0.064, 0.66 * alpha_mult)
	_dissolve_mists.append({
		"tex_idx": tex_idx,
		"pos": pos,
		"vel": vel,
		"s0": scale_start,
		"s1": scale_end,
		"age": 0.0,
		"life": life,
		"rot": _rng.randf_range(0.0, TAU),
		"rot_vel": _rng.randf_range(-1.9, 1.9),
		"flip_x": -1.0 if _rng.randf() < 0.5 else 1.0,
		"drag": _rng.randf_range(0.88, 1.42),
		"color": col,
	})


func _spawn_blood_mote(pos: Vector2, vel: Vector2, radius: float, life: float, is_black_ink: bool) -> void:
	if _dissolve_particles.size() >= MAX_DISSOLVE_PARTICLES:
		_dissolve_particles.remove_at(0)
	# 细腻小巧的 2D 扁平暗酒红血点/灰烬碎屑（沉郁不刺眼）
	var col := Color(0.05, 0.016, 0.024, 0.88) if is_black_ink else (Color(0.56, 0.042, 0.062, 0.90) if _rng.randf() < 0.68 else Color(0.36, 0.024, 0.038, 0.86))
	_dissolve_particles.append({
		"pos": pos,
		"vel": vel,
		"radius": radius,
		"aspect": _rng.randf_range(1.15, 1.85),
		"rot": _rng.randf_range(0.0, TAU),
		"rot_vel": _rng.randf_range(-4.5, 4.5),
		"drag": _rng.randf_range(0.85, 1.48),
		"age": 0.0,
		"life": life,
		"color": col,
	})


## 返回值：true 表示本刀触发了「击杀终结」
func _clamp_hit_point(point: Vector2, pierce: bool) -> Vector2:
	var width := 26.0 if pierce else dummy_half_width * 0.65
	return Vector2(clampf(point.x, -width, width), clampf(point.y,
		-dummy_height * (0.84 if pierce else 0.88), -dummy_height * (0.24 if pierce else 0.20)))


func take_hit(
	damage: int,
	hit_dir: int,
	slash_angle_deg: float,
	is_heavy: bool = false,
	hit_index: int = 0,
	hit_world_pos: Vector2 = Vector2.INF,
	wound_scale: float = 1.0
) -> bool:
	if _state != "alive":
		return false

	if not infinite_hp:
		_hp = maxi(_hp - maxi(damage, 1), 0)
	var is_kill := (_hp <= 0)
	var heavy_eff := is_heavy or is_kill

	_flash_timer = 0.20 if is_kill else (0.16 if is_heavy else 0.105)
	_white_flash_timer = 0.11 if is_kill else (0.075 if is_heavy else 0.052)
	_squash_t = 1.25 if is_kill else (1.0 if is_heavy else 0.74)
	_tremor_timer = 0.16 if is_kill else (0.095 if is_heavy else 0.070)
	_tremor_amp = 10.5 if is_kill else (7.8 if is_heavy else 5.2)

	var push := (340.0 if is_kill else (295.0 if is_heavy else 195.0)) * float(hit_dir)
	_recoil_vel += push
	_tilt_vel += (6.2 if is_kill else (5.2 if is_heavy else 3.4)) * float(hit_dir)

	var mark_pos := Vector2(0.0, -dummy_height * 0.54)
	if hit_world_pos.is_finite():
		mark_pos = _clamp_hit_point(to_local(hit_world_pos), false)
	else:
		mark_pos = Vector2(_rng.randf_range(-12.0, 12.0), -dummy_height * _rng.randf_range(0.42, 0.68))

	var raw_rad := deg_to_rad(slash_angle_deg)
	var slash_dir := Vector2(cos(raw_rad) * float(hit_dir), sin(raw_rad)).normalized()
	var aligned_angle := slash_dir.angle()
	var duration := 0.58 if heavy_eff else 0.34
	_wounds.append({"pos": _body_transform().affine_inverse() * mark_pos, "dir": slash_dir,
		"age": 0.0, "next": 0.055, "duration": duration})

	_death_wind_dir = float(hit_dir) if hit_dir != 0 else 1.0
	if is_kill:
		_flow_active = true
		_flow_age = 0.0
		_flow_origin = mark_pos
		_flow_dir = Vector2(float(hit_dir) * maxf(absf(slash_dir.x), 0.76), clampf(slash_dir.y * 0.55 - 0.22, -0.58, 0.24)).normalized()
		_flow_duration = 1.95
		_flow_strength = 1.0

	if hk_clean_vfx_mode:
		var base_len := 394.0 if is_kill else (308.0 if is_heavy else 214.0)
		var base_w := (15.0 if is_kill else (11.0 if is_heavy else 8.0)) * wound_scale
		_slash_marks.append({
			"pos": mark_pos,
			"angle": aligned_angle,
			"len": base_len * clampf(wound_scale, 0.92, 1.32),
			"width": base_w,
			"age": 0.0,
			"life": 0.13 if is_kill else (0.10 if is_heavy else 0.074),
			"hk_white": true,
			"is_kill": is_kill,
		})
		var blood_mgr := BLOOD_FX_SCRIPT.get_or_create(self)
		if blood_mgr:
			# 锐利爆发比例：单次调用清晰分层，重击/击杀更有张力！
			var main_scale := wound_scale * (1.42 if is_kill else (1.24 if is_heavy else 1.06))
			blood_mgr.spawn_blood_burst(to_global(mark_pos), hit_dir, slash_angle_deg, heavy_eff, main_scale)

		_impact_flashes.append({
			"pos": mark_pos,
			"angle": aligned_angle,
			"radius": (220.0 if is_kill else (181.0 if is_heavy else 145.0)) * clampf(wound_scale, 0.9, 1.3),
			"ring_r": (161.0 if is_kill else (130.0 if is_heavy else 102.0)) * clampf(wound_scale, 0.9, 1.3),
			"age": 0.0,
			"life": 0.18 if is_kill else (0.14 if is_heavy else 0.115),
			"hk_white": true,
		})

		# Throw petals out of the wound in world space, independent of knockback.
		for i in range(9 if heavy_eff else 5):
			var launch := Vector2(hit_dir, -0.45).rotated(_rng.randf_range(-1.0, 0.85))
			_hit_sparks.append({
				"petal": true, "pos": to_global(mark_pos), "vel": launch * _rng.randf_range(360, 760),
				"age": 0.0, "life": _rng.randf_range(0.42, 0.78), "spin": _rng.randf_range(-9, 9),
				"len": _rng.randf_range(6, 12), "color": Color("a33949") if i % 2 else Color("632434")
			})
		var spark_n := 11 if is_kill else (9 if is_heavy else 6)
		for i in range(spark_n):
			var spread := TAU * (i + _rng.randf_range(-0.29, 0.29)) / spark_n
			var dir_vec := slash_dir.rotated(spread)
			var forward := smoothstep(-0.8, 0.9, cos(spread))
			var power := (1.32 if heavy_eff else 1.0) * lerpf(0.67, 1.15, forward)
			_hit_sparks.append({
				"pos": mark_pos + dir_vec * _rng.randf_range(13.0, 31.0) * power,
				"vel": dir_vec * _rng.randf_range(820.0, 1410.0) * power,
				"age": 0.0,
				"life": _rng.randf_range(0.105, 0.185),
				"len": _rng.randf_range(29.0, 72.0) * power,
				"shard": true,
				"color": Color(1.0, 0.98, 0.92, 0.97) if i % 4 else Color(0.77, 0.87, 1.0, 0.9),
			})
	else:
		var base_len := _rng.randf_range(138.0, 178.0) if heavy_eff else _rng.randf_range(96.0, 132.0)
		var base_w := (24.0 if heavy_eff else 16.5) * wound_scale
		_slash_marks.append({
			"pos": mark_pos,
			"angle": aligned_angle,
			"len": base_len * clampf(wound_scale, 0.85, 1.35),
			"width": base_w,
			"age": 0.0,
			"life": 0.25 if heavy_eff else 0.19,
			"hk_white": false,
		})
		var blood_mgr := BLOOD_FX_SCRIPT.get_or_create(self)
		if blood_mgr:
			blood_mgr.spawn_blood_burst(to_global(mark_pos), hit_dir, slash_angle_deg, heavy_eff, wound_scale * (1.45 if is_kill else 1.0))
		_impact_flashes.append({
			"pos": mark_pos,
			"angle": aligned_angle,
			"radius": (64.0 if heavy_eff else 44.0) * clampf(wound_scale, 0.85, 1.35),
			"ring_r": (54.0 if heavy_eff else 36.0) * clampf(wound_scale, 0.85, 1.35),
			"age": 0.0,
			"life": 0.16 if heavy_eff else 0.125,
			"hk_white": false,
		})
		var spark_n := 10 if heavy_eff else 5
		for i in range(spark_n):
			var spread := _rng.randf_range(-0.42, 0.42)
			var dir_vec := slash_dir.rotated(spread)
			if i % 3 == 0:
				dir_vec = -dir_vec
			_hit_sparks.append({
				"pos": mark_pos + slash_dir * _rng.randf_range(-14.0, 14.0),
				"vel": dir_vec * _rng.randf_range(300.0, 620.0 if heavy_eff else 460.0),
				"age": 0.0,
				"life": _rng.randf_range(0.11, 0.20),
				"len": _rng.randf_range(22.0, 42.0),
				"is_ember": false,
				"color": Color(1.95, 0.90, 0.86, 0.98) if (i % 2 == 0) else Color(1.38, 0.14, 0.16, 0.96),
			})

	var pop_x := _rng.randf_range(-12.0, 4.0) + float(hit_index) * 15.0
	var pop_y := -dummy_height - 64.0 - float(hit_index) * 14.0
	_damage_pops.append({
		"text": str(damage),
		"pos": Vector2(pop_x, pop_y),
		"vel": Vector2(float(hit_dir) * _rng.randf_range(18.0, 46.0), -135.0 if is_kill else (-115.0 if is_heavy else -85.0)),
		"age": 0.0,
		"life": 0.68 if is_kill else (0.58 if is_heavy else 0.45),
		"is_heavy": heavy_eff,
	})

	if is_kill:
		_begin_death(hit_dir, mark_pos)
	return is_kill


func _begin_death(hit_dir: int, hit_local_pos: Vector2) -> void:
	_state = "dying"
	_state_timer = 0.0
	_death_wind_dir = float(hit_dir) if hit_dir != 0 else 1.0
	_pending_pops.clear()

	# 1. 按“上部优先 + 靠近刀口先开散”排定 7 个肢体的缓慢消散顺序（总过程 ~1.55s，清晰看到身体一步步化开！）
	var min_d := 99.0
	for c in _components:
		var dist_y := absf(Vector2(c["center"]).y - hit_local_pos.y)
		var base_order := (float(c["delay"]) * 0.72) + clampf(dist_y / dummy_height, 0.0, 1.0) * 0.22
		c["dissolve"] = 0.0
		c["emit_acc"] = 0.0
		c["drift"] = Vector2.ZERO
		c["vel"] = Vector2.ZERO
		c["delay"] = base_order
		min_d = minf(min_d, base_order)
	for c in _components:
		c["delay"] = maxf(float(c["delay"]) - min_d, 0.0)

	# 2. 刀口处刚切开瞬间，顺刀风高速甩出 6 缕真水彩轻薄血雾与迅捷血点（拉宽拉快飘飞范围！）
	for i in range(6):
		var mv := _flow_dir.rotated(_rng.randf_range(-0.50, 0.50)) * _rng.randf_range(340.0, 640.0)
		_spawn_2d_blood_mist(hit_local_pos + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-18.0, 18.0)), mv, _rng.randf_range(0.20, 0.30), _rng.randf_range(0.52, 0.78), _rng.randf_range(0.78, 1.32), (i % 2 == 0), 0.92)
	for j in range(18):
		var sv := _flow_dir.rotated(_rng.randf_range(-0.72, 0.72)) * _rng.randf_range(320.0, 680.0)
		_spawn_blood_mote(hit_local_pos + Vector2(_rng.randf_range(-18.0, 18.0), _rng.randf_range(-22.0, 22.0)), sv, _rng.randf_range(2.2, 5.0), _rng.randf_range(0.65, 1.30), (j % 5 < 2))

	# 3. 周围环境空气卷吸微粒（分布在四周 90~270px 的血尘，被刀风余流迅速吸卷着大范围飘飞！）
	for a_i in range(22):
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(85.0, 265.0)
		var amb_pos := Vector2(0.0, -dummy_height * 0.54) + Vector2(cos(ang) * dist, sin(ang) * dist * 0.80)
		_spawn_blood_mote(amb_pos, Vector2.ZERO, _rng.randf_range(2.0, 4.0), _rng.randf_range(0.95, 1.65), (a_i % 2 == 0))


func take_pierce_burst(
	damages: Array,
	hit_dir: int,
	slash_angle_deg: float,
	is_thrust: bool = true,
	hit_world_pos: Vector2 = Vector2.INF,
	wound_scale: float = 1.15
) -> bool:
	if damages.is_empty() or _state != "alive":
		return false
	var ring_local := Vector2(0.0, -dummy_height * 0.54)
	if hit_world_pos.is_finite():
		ring_local = _clamp_hit_point(to_local(hit_world_pos), true)
	if is_thrust:
		_pierce_rings.append({
			"pos": ring_local,
			"dir": float(hit_dir),
			"age": 0.0,
			"life": 0.26,
		})
	var killed := take_hit(int(damages[0]), hit_dir, slash_angle_deg, true, 0, hit_world_pos, wound_scale)
	if not killed:
		for idx in range(1, damages.size()):
			_pending_pops.append({
				"delay": float(idx) * 0.042,
				"damage": int(damages[idx]),
				"hit_dir": hit_dir,
				"angle": slash_angle_deg + float(idx) * (3.5 if is_thrust else 5.0),
				"is_heavy": (idx == damages.size() - 1),
				"hit_index": idx,
				"hit_world_pos": hit_world_pos,
				"wound_scale": wound_scale,
			})
	return killed


func _spawn_component_blood_mist(comp: Dictionary, burst_mult: float = 1.0) -> void:
	var cpos: Vector2 = comp["center"]
	var rad: float = float(comp["radius"])
	var drift: Vector2 = comp["drift"]
	var origin := Vector2(_recoil_x * 0.5, 0.0) + cpos + drift
	var local_flow := _sample_slash_airflow(origin)

	# 每个正在化开的肢体边缘迅猛剥落真手绘水彩血雾 + 血粒，迅速拉宽飘向远处，绝不软绵绵！
	var mist_cnt := 1 if burst_mult < 1.3 else 2
	for _i in range(mist_cnt):
		var off := Vector2(_rng.randf_range(-rad * 0.65, rad * 0.65), _rng.randf_range(-rad * 0.52, rad * 0.52))
		var init_v := local_flow * _rng.randf_range(0.55, 1.05) + _flow_dir * _rng.randf_range(165.0, 340.0) + Vector2(0.0, _rng.randf_range(-58.0, 18.0))
		_spawn_2d_blood_mist(
			origin + off,
			init_v,
			_rng.randf_range(0.18, 0.28),
			_rng.randf_range(0.46, 0.72),
			_rng.randf_range(0.75, 1.32),
			(_rng.randf() < 0.44),
			0.88
		)

	var mote_cnt := maxi(int(roundf(4.0 * burst_mult)), 2)
	for _j in range(mote_cnt):
		var off := Vector2(_rng.randf_range(-rad * 0.78, rad * 0.78), _rng.randf_range(-rad * 0.65, rad * 0.65))
		var init_v := local_flow * _rng.randf_range(0.65, 1.15) + _flow_dir * _rng.randf_range(190.0, 440.0) + Vector2(0.0, _rng.randf_range(-78.0, 26.0))
		_spawn_blood_mote(
			origin + off,
			init_v,
			_rng.randf_range(2.0, 4.6),
			_rng.randf_range(0.68, 1.38),
			(_rng.randf() < 0.42)
		)


func _spawn_respawn_gather_vfx() -> void:
	for comp in _components:
		var cpos: Vector2 = comp["center"]
		for _i in range(3):
			var ang := _rng.randf_range(0.0, TAU)
			var dist := _rng.randf_range(45.0, 105.0)
			var start := cpos + Vector2(cos(ang) * dist, sin(ang) * dist * 0.75)
			var to_center := (cpos - start)
			_spawn_blood_mote(start, to_center * 2.1, _rng.randf_range(2.0, 3.8), 0.45, (_i % 2 == 0))


func _body_transform() -> Transform2D:
	var tremor := sin(float(Time.get_ticks_msec()) * 0.115) * _tremor_amp if _tremor_timer > 0.0 else 0.0
	var scale_xy := Vector2(1.0 - _squash_t * 0.11, 1.0 + _squash_t * 0.08)
	return Transform2D(_tilt, scale_xy, 0.0, Vector2(_recoil_x + tremor, 0.0))


func _update_wounds(dt: float) -> void:
	for i in range(_wounds.size() - 1, -1, -1):
		var wound := _wounds[i]
		wound.age += dt
		var progress := float(wound.age) / float(wound.duration)
		if progress >= 1.0 or _state == "dead_wait" or _state == "respawning":
			_wounds.remove_at(i)
		elif float(wound.age) >= float(wound.next):
			var pos := to_global(_body_transform() * Vector2(wound.pos))
			var pulse := 0.82 + 0.18 * cos(progress * TAU * 2.0)
			var strength := lerpf(1.0, 0.23, progress) * pulse
			var axis := Vector2(wound.dir).rotated(_tilt * 0.5)
			BLOOD_FX_SCRIPT.get_or_create(self).emit_wound_drops(pos, axis, strength)
			wound.next += lerpf(0.045, 0.085, progress)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.015), 0.04)

	if _flow_active:
		_flow_age += dt
		if _flow_age >= _flow_duration:
			_flow_active = false

	for i in range(_pending_pops.size() - 1, -1, -1):
		_pending_pops[i]["delay"] -= dt
		if _pending_pops[i]["delay"] <= 0.0:
			var item: Dictionary = _pending_pops[i]
			_pending_pops.remove_at(i)
			if _state == "alive":
				take_hit(
					item["damage"],
					item["hit_dir"],
					item["angle"],
					item["is_heavy"],
					item["hit_index"],
					item.get("hit_world_pos", Vector2.INF),
					float(item.get("wound_scale", 1.0))
				)

	_hp_trail = move_toward(_hp_trail, float(_hp), maxf(85.0, absf(_hp_trail - float(_hp)) * 3.8) * dt)

	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - dt, 0.0)
	if _white_flash_timer > 0.0:
		_white_flash_timer = maxf(_white_flash_timer - dt, 0.0)
	if _squash_t > 0.0:
		_squash_t = maxf(_squash_t - dt * 8.5, 0.0)
	if _tremor_timer > 0.0:
		_tremor_timer = maxf(_tremor_timer - real_dt, 0.0)

	var acc_x := -_recoil_x * 260.0 - _recoil_vel * 18.0
	_recoil_vel += acc_x * dt
	_recoil_x = clampf(_recoil_x + _recoil_vel * dt, -34.0, 34.0)

	var acc_t := -_tilt * 220.0 - _tilt_vel * 15.0
	_tilt_vel += acc_t * dt
	_tilt = clampf(_tilt + _tilt_vel * dt, -0.42, 0.42)

	# 死亡 -> 7 个肢体在原地缓缓虚化、轻轻顺风飘散 -> 等待 -> 重塑复活
	_update_wounds(dt)
	if _state == "dying":
		_state_timer += dt
		var all_gone := true
		for comp in _components:
			var delay: float = float(comp["delay"])
			var dur: float = float(comp["dur"])
			var prev_d: float = float(comp["dissolve"])
			var cur_d := clampf((_state_timer - delay) / dur, 0.0, 1.0)
			comp["dissolve"] = cur_d
			if cur_d < 1.0:
				all_gone = false
			if cur_d > 0.001:
				# 组件本体仅轻轻顺风微飘 15~38px，让你清清楚楚看见整个身体的轮廓一步步化作轻雾！
				var sample_pos: Vector2 = Vector2(comp["center"]) + Vector2(comp["drift"])
				var flow_v := _sample_slash_airflow(sample_pos)
				var cvel: Vector2 = comp["vel"]
				var target_v := (flow_v * 0.16 + Vector2(_death_wind_dir * 22.0, -14.0)) * cur_d
				cvel = cvel.lerp(target_v, 1.0 - exp(-4.0 * dt))
				comp["vel"] = cvel
				comp["drift"] = Vector2(comp["drift"]) + cvel * dt
			if prev_d <= 0.001 and cur_d > 0.001:
				_spawn_component_blood_mist(comp, 1.35)
			elif cur_d > 0.05 and cur_d < 0.90:
				comp["emit_acc"] = float(comp["emit_acc"]) + dt
				if float(comp["emit_acc"]) >= 0.145:
					comp["emit_acc"] = 0.0
					_spawn_component_blood_mist(comp, 0.85)
		if all_gone:
			_state = "dead_wait"
			_state_timer = 0.0
	elif _state == "dead_wait":
		_state_timer += dt
		if _state_timer >= respawn_wait_sec:
			_state = "respawning"
			_state_timer = 0.0
			_flow_active = false
			_recoil_x = 0.0
			_recoil_vel = 0.0
			_tilt = 0.0
			_tilt_vel = 0.0
			for comp in _components:
				comp["drift"] = Vector2.ZERO
				comp["vel"] = Vector2.ZERO
			_spawn_respawn_gather_vfx()
			var sfx := SFX_MANAGER_SCRIPT.get_or_create(self)
			if sfx and sfx.has_method("play"):
				sfx.play("respawn", -8.0, 0.06)
	elif _state == "respawning":
		_state_timer += dt
		var all_reformed := true
		for comp in _components:
			var rd: float = float(comp["rev_delay"])
			var p := clampf((_state_timer - rd) / 0.34, 0.0, 1.0)
			comp["dissolve"] = 1.0 - p
			if p < 1.0:
				all_reformed = false
		if all_reformed:
			_state = "alive"
			_state_timer = 0.0
			_hp = max_hp
			_hp_trail = float(max_hp)
			_init_components()

	# 推进轻薄 2D 血雾（顺刀风与涡旋自然飘散，速度平滑克制）
	for i in range(_dissolve_mists.size() - 1, -1, -1):
		var ms: Dictionary = _dissolve_mists[i]
		ms["age"] = float(ms["age"]) + dt
		if float(ms["age"]) >= float(ms["life"]):
			_dissolve_mists.remove_at(i)
			continue
		var pos: Vector2 = ms["pos"]
		var vel: Vector2 = ms["vel"]
		var flow_v := _sample_slash_airflow(pos)
		vel = vel * exp(-float(ms["drag"]) * dt) + flow_v * (1.25 * dt)
		pos += vel * dt
		ms["pos"] = pos
		ms["vel"] = vel
		ms["rot"] = float(ms["rot"]) + float(ms["rot_vel"]) * dt

	# 推进细腻 2D 血粒子/灰烬微粒
	for i in range(_dissolve_particles.size() - 1, -1, -1):
		var pt: Dictionary = _dissolve_particles[i]
		pt["age"] = float(pt["age"]) + dt
		if float(pt["age"]) >= float(pt["life"]):
			_dissolve_particles.remove_at(i)
			continue
		var pos: Vector2 = pt["pos"]
		var vel: Vector2 = pt["vel"]
		if _state != "respawning":
			var flow_v := _sample_slash_airflow(pos)
			vel = vel * exp(-float(pt["drag"]) * dt) + flow_v * (1.45 * dt)
		pos += vel * dt
		pt["pos"] = pos
		pt["vel"] = vel
		pt["rot"] = float(pt["rot"]) + float(pt["rot_vel"]) * dt

	# 顿帧中让冲击波与碎光先散开，血迹和剑痕仍跟随动作时间。
	var flash_dt := maxf(dt, real_dt * 0.48) if Engine.time_scale < 0.05 else dt
	for i in range(_impact_flashes.size() - 1, -1, -1):
		_impact_flashes[i]["age"] += flash_dt if _impact_flashes[i].get("hk_white", false) else dt
		if _impact_flashes[i]["age"] >= _impact_flashes[i]["life"]:
			_impact_flashes.remove_at(i)

	for i in range(_ink_droplets.size() - 1, -1, -1):
		_ink_droplets[i]["age"] += dt
		_ink_droplets[i]["pos"] += _ink_droplets[i]["vel"] * dt
		_ink_droplets[i]["vel"] *= exp(-3.2 * dt)
		_ink_droplets[i]["vel"].y += 680.0 * dt
		if _ink_droplets[i]["age"] >= _ink_droplets[i]["life"]:
			_ink_droplets.remove_at(i)

	for i in range(_slash_marks.size() - 1, -1, -1):
		_slash_marks[i]["age"] += dt
		if _slash_marks[i]["age"] >= _slash_marks[i]["life"]:
			_slash_marks.remove_at(i)

	for i in range(_pierce_rings.size() - 1, -1, -1):
		_pierce_rings[i]["age"] += dt
		if _pierce_rings[i]["age"] >= _pierce_rings[i]["life"]:
			_pierce_rings.remove_at(i)

	for i in range(_hit_sparks.size() - 1, -1, -1):
		var spark_dt := flash_dt if _hit_sparks[i].get("shard", false) else dt
		_hit_sparks[i]["age"] += spark_dt
		_hit_sparks[i]["pos"] += _hit_sparks[i]["vel"] * spark_dt
		if _hit_sparks[i].get("petal", false):
			_hit_sparks[i]["vel"] *= exp(-4.6 * spark_dt)
			_hit_sparks[i]["vel"].y += 520.0 * spark_dt
			if _hit_sparks[i]["age"] >= _hit_sparks[i]["life"]:
				_hit_sparks.remove_at(i)
			continue
		_hit_sparks[i]["vel"] *= exp((-4.0 if _hit_sparks[i].get("is_ember", false) else -8.0) * spark_dt)
		if _hit_sparks[i].get("is_ember", false):
			_hit_sparks[i]["vel"].y += 180.0 * dt
		if _hit_sparks[i]["age"] >= _hit_sparks[i]["life"]:
			_hit_sparks.remove_at(i)

	for i in range(_damage_pops.size() - 1, -1, -1):
		_damage_pops[i]["age"] += dt
		_damage_pops[i]["pos"] += _damage_pops[i]["vel"] * dt
		_damage_pops[i]["vel"].y += 180.0 * dt
		if _damage_pops[i]["age"] >= _damage_pops[i]["life"]:
			_damage_pops.remove_at(i)

	queue_redraw()
	_feedback.queue_redraw()
	if _mist_layer:
		_mist_layer.queue_redraw()


func _draw_base(bc: Color, dc: Color, rc: Color) -> void:
	draw_rect(Rect2(-8.0, -dummy_height * 0.82, 16.0, dummy_height * 0.82), dc)
	var base_pts := PackedVector2Array([
		Vector2(-26.0, 0.0), Vector2(-18.0, -18.0), Vector2(18.0, -18.0), Vector2(26.0, 0.0)
	])
	draw_colored_polygon(base_pts, bc)
	draw_polyline(base_pts + PackedVector2Array([base_pts[0]]), rc, 1.8, true)


func _draw_component(comp: Dictionary, body_col: Color, dark_col: Color, rim_col: Color, eye_col: Color, base_xform_pos: Vector2, base_tilt: float, base_scale: Vector2) -> void:
	var d: float = float(comp["dissolve"])
	if d >= 0.995:
		return

	# 前 75% 瓦解过程保持清晰轮廓渐淡，让你一直能看清肢体在风中慢慢化开的样子！
	var alpha := pow(1.0 - d, 1.15)
	var drift: Vector2 = comp["drift"] if _state == "dying" else Vector2(0.0, d * 10.0)
	var stretch_x := 1.0 + (d * 0.14 if _state == "dying" else 0.0)
	var shrink_y := 1.0 - (d * 0.08 if _state == "dying" else 0.0)

	var bc := body_col.lerp(Color(0.14, 0.015, 0.024, 1.0), clampf(d * 0.95, 0.0, 1.0))
	var dc := dark_col.lerp(Color(0.08, 0.010, 0.016, 1.0), clampf(d * 0.95, 0.0, 1.0))
	var rc := rim_col.lerp(Color(0.76, 0.06, 0.09, 1.0), clampf(d * 1.25, 0.0, 1.0))
	bc.a *= alpha
	dc.a *= alpha
	rc.a *= alpha

	var comp_rot := base_tilt + (_death_wind_dir * d * 0.09 if _state == "dying" else 0.0)
	draw_set_transform(base_xform_pos + drift, comp_rot, Vector2(base_scale.x * stretch_x, base_scale.y * shrink_y))

	var cid: String = String(comp["id"])
	if cid == "iron_stake":
		_draw_base(bc, dc, rc)
	elif cid == "tattered_hem":
		var hem_pts := PackedVector2Array([
			Vector2(-36.0, -dummy_height * 0.34),
			Vector2(36.0, -dummy_height * 0.34),
			Vector2(46.0, -dummy_height * 0.12),
			Vector2(28.0, -dummy_height * 0.18),
			Vector2(14.0, -dummy_height * 0.08),
			Vector2(-2.0, -dummy_height * 0.19),
			Vector2(-18.0, -dummy_height * 0.09),
			Vector2(-32.0, -dummy_height * 0.17),
			Vector2(-46.0, -dummy_height * 0.11),
		])
		draw_colored_polygon(hem_pts, dc)
		draw_polyline(hem_pts + PackedVector2Array([hem_pts[0]]), rc, 1.8, true)
	elif cid == "cloak_torso":
		var torso_pts := PackedVector2Array([
			Vector2(-28.0, -dummy_height * 0.68),
			Vector2(28.0, -dummy_height * 0.68),
			Vector2(38.0, -dummy_height * 0.30),
			Vector2(14.0, -dummy_height * 0.25),
			Vector2(0.0, -dummy_height * 0.31),
			Vector2(-16.0, -dummy_height * 0.25),
			Vector2(-38.0, -dummy_height * 0.31),
		])
		draw_colored_polygon(torso_pts, bc)
		draw_polyline(torso_pts + PackedVector2Array([torso_pts[0]]), rc, 2.1, true)
		draw_line(Vector2(0.0, -dummy_height * 0.60), Vector2(0.0, -dummy_height * 0.38), Color(0.68, 0.04, 0.06, 0.72 * alpha), 2.0, true)
		draw_line(Vector2(-11.0, -dummy_height * 0.52), Vector2(11.0, -dummy_height * 0.52), Color(0.68, 0.04, 0.06, 0.72 * alpha), 2.0, true)
	elif cid == "cross_arms":
		draw_rect(Rect2(-52.0, -dummy_height * 0.67, 104.0, 9.0), dc)
		var rag_l := PackedVector2Array([
			Vector2(-48.0, -dummy_height * 0.63), Vector2(-34.0, -dummy_height * 0.63),
			Vector2(-39.0, -dummy_height * 0.42), Vector2(-50.0, -dummy_height * 0.48),
		])
		var rag_r := PackedVector2Array([
			Vector2(34.0, -dummy_height * 0.63), Vector2(48.0, -dummy_height * 0.63),
			Vector2(50.0, -dummy_height * 0.46), Vector2(38.0, -dummy_height * 0.40),
		])
		draw_colored_polygon(rag_l, bc)
		draw_colored_polygon(rag_r, bc)
		draw_polyline(rag_l, rc, 1.5, true)
		draw_polyline(rag_r, rc, 1.5, true)
	elif cid == "shoulder_mantle":
		var mantle := PackedVector2Array([
			Vector2(0.0, -dummy_height * 0.80),
			Vector2(38.0, -dummy_height * 0.72),
			Vector2(44.0, -dummy_height * 0.58),
			Vector2(20.0, -dummy_height * 0.62),
			Vector2(0.0, -dummy_height * 0.57),
			Vector2(-20.0, -dummy_height * 0.62),
			Vector2(-44.0, -dummy_height * 0.58),
			Vector2(-38.0, -dummy_height * 0.72),
		])
		draw_colored_polygon(mantle, bc)
		draw_polyline(mantle + PackedVector2Array([mantle[0]]), rc, 2.2, true)
	elif cid == "head_mask":
		var hc := Vector2(0.0, -dummy_height * 0.89)
		draw_circle(hc, 23.0, dc)
		draw_arc(hc, 23.0, 0.0, TAU, 24, rc, 2.2, true)
		var ec := Color(eye_col.r, eye_col.g, eye_col.b, eye_col.a * alpha)
		draw_circle(Vector2(-8.0, -dummy_height * 0.895), 3.3, ec)
		draw_circle(Vector2(8.0, -dummy_height * 0.895), 3.3, ec)
	elif cid == "crown_horns":
		var crown := PackedVector2Array([
			Vector2(-18.0, -dummy_height * 0.96),
			Vector2(-24.0, -dummy_height * 1.11),
			Vector2(-9.0, -dummy_height * 1.00),
			Vector2(0.0, -dummy_height * 1.15),
			Vector2(9.0, -dummy_height * 1.00),
			Vector2(24.0, -dummy_height * 1.11),
			Vector2(18.0, -dummy_height * 0.96),
		])
		draw_colored_polygon(crown, bc)
		draw_polyline(crown, rc, 1.9, true)


func _draw_dissolve_mists(canvas: CanvasItem) -> void:
	# 使用 6 张纯白柔边丝缕烟雾 (blood_mist_0..5.png) + blood_mist.gdshader 绘制
	if _mist_textures.is_empty():
		return
	for ms in _dissolve_mists:
		var mp := clampf(float(ms["age"]) / float(ms["life"]), 0.0, 1.0)
		var fade := sin(minf(mp * 4.5, 1.0) * PI * 0.5) * pow(1.0 - mp, 0.96)
		if fade <= 0.008:
			continue
		var idx: int = clampi(int(ms.get("tex_idx", 0)), 0, _mist_textures.size() - 1)
		var tex: Texture2D = _mist_textures[idx]
		var sz := tex.get_size()
		var sc := lerpf(float(ms["s0"]), float(ms["s1"]), pow(mp, 0.48))
		var pos: Vector2 = ms["pos"]
		var vel: Vector2 = ms["vel"]
		var spd := vel.length()
		var stretch := clampf(1.0 + spd / 540.0, 1.0, 1.55)
		var ang: float = vel.angle() if spd > 40.0 else float(ms["rot"])
		var ax := Vector2(cos(ang), sin(ang))
		var ay := Vector2(-ax.y, ax.x)
		var bc: Color = ms["color"]
		bc.a *= fade
		var fx: float = float(ms.get("flip_x", 1.0))
		canvas.draw_set_transform_matrix(Transform2D(ax * (sc * stretch), ay * (sc * fx), pos))
		canvas.draw_texture(tex, -sz * 0.5, bc)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _shadow_height() -> float:
	return 0.0


func _draw() -> void:
	var white_flash := _white_flash_timer > 0.0
	var flash := _flash_timer > 0.0
	var body_col := Color(0.18, 0.15, 0.21, 0.98) if white_flash else (Color(0.18, 0.08, 0.12, 0.98) if flash else Color(0.085, 0.075, 0.105, 0.98))
	var dark_col := Color(0.12, 0.10, 0.15, 0.98) if white_flash else (Color(0.12, 0.05, 0.08, 0.98) if flash else Color(0.048, 0.042, 0.062, 0.98))
	var rim_col := Color(0.84, 0.78, 0.86, 0.94) if white_flash else (Color(0.85, 0.22, 0.28, 0.92) if flash else Color(0.42, 0.14, 0.20, 0.86))
	var eye_col := Color(1.45, 0.14, 0.20, 1.0)

	var avg_alive := 0.0
	for c in _components:
		avg_alive += (1.0 - float(c["dissolve"]))
	avg_alive /= maxf(float(_components.size()), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if avg_alive > 0.02:
		var height := _shadow_height()
		var shadow := avg_alive * (1.0 - 0.55 * smoothstep(0.0, 105.0, height))
		draw_ellipse_custom(Vector2(_recoil_x * 0.4, height), 48.0 * (0.65 + 0.35 * shadow), 9.5, Color(0.015, 0.010, 0.022, 0.72 * shadow))

	# 底层柔边血雾已交给带 blood_mist.gdshader 的 _mist_layer 子节点绘制！

	# 主体：7 个暗黑哥特组件（清晰可见每个肢体原地慢慢虚化、化作轻烟飘走）
	var pose := _body_transform()
	var base_pos := pose.origin
	var base_scale := pose.get_scale()
	var draw_order := ["iron_stake", "tattered_hem", "cloak_torso", "cross_arms", "shoulder_mantle", "head_mask", "crown_horns"]
	if _warden:
		var art_scale := dummy_height * 1.12 / warden_art.get_height()
		_warden.transform = pose.scaled_local(Vector2.ONE * art_scale)
		_paint.set_shader_parameter("dissolve", 1.0 - avg_alive)
		_paint.set_shader_parameter("flash", smoothstep(0.0, 0.05, _white_flash_timer))
		_paint.set_shader_parameter("ember", smoothstep(0.0, 0.11, _flash_timer))
	else:
		for cname in draw_order:
			for c in _components:
				if String(c["id"]) == cname:
					_draw_component(c, body_col, dark_col, rim_col, eye_col, base_pos, pose.get_rotation(), base_scale)
					break

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 前景：小巧细腻的 2D 扁平血粒子与暗黑灰烬（绝不拉成长细线！）
	for pt in _dissolve_particles:
		var pp := clampf(float(pt["age"]) / float(pt["life"]), 0.0, 1.0)
		var pf := sin(minf(pp * 4.0, 1.0) * PI * 0.5) * pow(1.0 - pp, 0.85)
		if pf <= 0.01:
			continue
		var pos: Vector2 = pt["pos"]
		var ang: float = float(pt["rot"])
		var dvec := Vector2(cos(ang), sin(ang))
		var pvec := Vector2(-dvec.y, dvec.x)
		var r: float = float(pt["radius"]) * (0.45 + 0.55 * (1.0 - pp * 0.5))
		var rx := r * float(pt["aspect"])
		var ry := r * 0.72
		var col: Color = pt["color"]
		col.a *= pf
		draw_colored_polygon(PackedVector2Array([
			pos + dvec * rx,
			pos + pvec * ry,
			pos - dvec * rx,
			pos - pvec * ry,
		]), col)


func _draw_feedback() -> void:
	for m in _slash_marks:
		var prog := clampf(float(m["age"]) / float(m["life"]), 0.0, 1.0)
		var grow := lerpf(0.78, 1.0, pow(clampf(prog * 8.5, 0.0, 1.0), 0.35))
		var outer_fade := pow(1.0 - prog, 1.15)
		var core_fade := pow(1.0 - clampf(prog * 1.65, 0.0, 1.0), 1.35)
		var p: Vector2 = m["pos"] + Vector2(_recoil_x * 0.65, 0.0)
		var dir := Vector2(cos(m["angle"]), sin(m["angle"]))
		var side := Vector2(-dir.y, dir.x)
		var half_l: float = float(m["len"]) * 0.5 * grow
		var half_w: float = float(m["width"]) * 0.5 * (0.28 + 0.72 * outer_fade)

		if bool(m.get("hk_white", false)):
			var is_kill_mark := bool(m.get("is_kill", false))
			# Keep the entry flash close to the wound, projecting the tip forward.
			var entry := minf(half_l * 0.68, 68.0)
			var slim_w := half_w * pow(outer_fade, 0.75)
			# 末帧宽度趋零时两侧顶点会重合，无法三角化。
			if slim_w < 0.01:
				continue
			var outer_col := Color(0.80, 0.06, 0.09, outer_fade * 0.52) if is_kill_mark else Color(0.56, 0.62, 0.70, outer_fade * 0.36)
			_feedback.draw_colored_polygon(PackedVector2Array([
				p - dir * (entry * 1.08),
				p - dir * (entry * 0.18) + side * (slim_w * 1.22),
				p + dir * (half_l * 0.18) + side * (slim_w * 1.22),
				p + dir * (half_l * 1.08),
				p + dir * (half_l * 0.18) - side * (slim_w * 1.22),
				p - dir * (entry * 0.18) - side * (slim_w * 1.22),
			]), outer_col)
			_feedback.draw_colored_polygon(PackedVector2Array([
				p - dir * entry,
				p - dir * (entry * 0.14) + side * (slim_w * 0.64),
				p + dir * (half_l * 0.14) + side * (slim_w * 0.64),
				p + dir * half_l,
				p + dir * (half_l * 0.14) - side * (slim_w * 0.64),
				p - dir * (entry * 0.14) - side * (slim_w * 0.64),
			]), Color(0.92, 0.94, 0.98, outer_fade * (0.88 if is_kill_mark else 0.78)))
		else:
			_feedback.draw_colored_polygon(PackedVector2Array([
				p - dir * (half_l * 1.12),
				p - dir * (half_l * 0.25) + side * (half_w * 1.48),
				p + dir * (half_l * 0.25) + side * (half_w * 1.48),
				p + dir * (half_l * 1.12),
				p + dir * (half_l * 0.25) - side * (half_w * 1.48),
				p - dir * (half_l * 0.25) - side * (half_w * 1.48),
			]), Color(0.015, 0.002, 0.006, outer_fade * 0.94))
			_feedback.draw_colored_polygon(PackedVector2Array([
				p - dir * half_l,
				p - dir * (half_l * 0.22) + side * (half_w * 0.86),
				p + dir * (half_l * 0.22) + side * (half_w * 0.86),
				p + dir * half_l,
				p + dir * (half_l * 0.22) - side * (half_w * 0.86),
				p - dir * (half_l * 0.22) - side * (half_w * 0.86),
			]), Color(1.18, 0.04, 0.08, outer_fade * 0.96))
			if core_fade > 0.02:
				_feedback.draw_colored_polygon(PackedVector2Array([
					p - dir * (half_l * 0.86),
					p + side * (half_w * 0.28 * core_fade),
					p + dir * (half_l * 0.86),
					p - side * (half_w * 0.28 * core_fade),
				]), Color(1.75, 0.42, 0.46, core_fade * 0.98))

	for pr in _pierce_rings:
		var rp := clampf(float(pr["age"]) / float(pr["life"]), 0.0, 1.0)
		var fade := pow(1.0 - rp, 1.35)
		var center: Vector2 = pr["pos"] + Vector2(_recoil_x * 0.5 + float(pr["dir"]) * lerpf(6.0, 42.0, rp), 0.0)
		var rx := lerpf(6.0, 24.0, pow(rp, 0.45))
		var ry := lerpf(16.0, 74.0, pow(rp, 0.45))
		var rpts := PackedVector2Array()
		for k in range(25):
			var a := float(k) / 24.0 * TAU
			rpts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		_feedback.draw_polyline(rpts, Color(0.02, 0.004, 0.008, fade * 0.92), 8.5 * fade, true)
		_feedback.draw_polyline(rpts, Color(1.20, 0.05, 0.09, fade * 0.94), 4.2 * fade, true)
		_feedback.draw_polyline(rpts, Color(1.72, 0.40, 0.44, fade), 1.4 * fade, true)

	for im in _impact_flashes:
		var ip := clampf(float(im["age"]) / float(im["life"]), 0.0, 1.0)
		var fade := pow(1.0 - ip, 1.35)
		var pos: Vector2 = im["pos"] + Vector2(_recoil_x * 0.55, 0.0)
		var is_hk := bool(im.get("hk_white", false))
		var rr := lerpf(8.0, float(im["ring_r"]), pow(ip, 0.38))
		if is_hk:
			var axis: float = im["angle"]
			var radius := float(im["ring_r"])
			rr = radius * (0.37 + 0.63 * (1.0 - pow(1.0 - ip, 3.5)))
			var core := (1.0 - smoothstep(0.04, 0.48, ip))
			if core > 0.01:
				_feedback.draw_circle(pos, radius * 0.31, Color(1.0, 0.85, 0.75, 0.21 * core), true, -1.0, true)
				_feedback.draw_circle(pos, radius * 0.17 * core, Color(1.0, 1.0, 0.98, core), true, -1.0, true)
			for j in [-1, 1]:
				var ray := Vector2.from_angle(axis + j * 0.21) * rr
				var tip := pos + ray * (1.32 if j > 0 else 0.84)
				var root := pos + ray * ip * 0.55
				var mid := root.lerp(tip, 0.32)
				var normal := ray.normalized().orthogonal() * 2.8
				_feedback.draw_colored_polygon(PackedVector2Array([root, mid + normal, tip, mid - normal]), Color(1.0, 0.91, 0.77, fade))
		else:
			_feedback.draw_arc(pos, rr, 0.0, TAU, 24, Color(0.02, 0.015, 0.02, fade * 0.85), 5.5 * fade, true)
			_feedback.draw_arc(pos, rr * 0.92, 0.0, TAU, 24, Color(1.85, 0.92, 0.88, fade * 0.95), 2.2 * fade, true)
		var ang: float = float(im["angle"])
		var r_main: float = float(im["radius"]) * lerpf(0.65, 1.22, pow(ip, 0.32))
		var r_back := minf(r_main, 76.0) if is_hk else r_main
		var r_perp: float = r_main * (0.59 if is_hk else 0.42)
		var d1 := Vector2(cos(ang), sin(ang))
		var d2 := Vector2(-d1.y, d1.x)
		var w1 := (6.0 if is_hk else 5.2) * fade
		var w2 := (4.5 if is_hk else 3.4) * fade
		_feedback.draw_colored_polygon(PackedVector2Array([
			pos - d1 * r_back, pos + d2 * w1, pos + d1 * r_main, pos - d2 * w1
		]), Color(0.86, 0.89, 0.94, fade * 0.78) if is_hk else Color(1.95, 0.94, 0.90, fade))
		_feedback.draw_colored_polygon(PackedVector2Array([
			pos - d2 * r_perp, pos + d1 * w2, pos + d2 * r_perp, pos - d1 * w2
		]), Color(0.95, 0.98, 1.0, fade * 0.96) if is_hk else Color(1.55, 0.22, 0.26, fade * 0.92))

	for sp in _hit_sparks:
		var t := 1.0 - float(sp["age"]) / float(sp["life"])
		var p: Vector2 = sp["pos"]
		var col: Color = sp["color"]
		col.a *= t
		if sp.get("petal", false):
			var spin := float(sp["spin"]) * float(sp["age"])
			var a := Vector2.from_angle(spin) * float(sp["len"])
			var b := a.orthogonal() * (0.16 + 0.41 * absf(cos(spin * 1.4)))
			p = to_local(p) + Vector2(sin(spin * 2.0) * 6.0, 0.0)
			col.a = smoothstep(0.0, 0.5, t)
			_feedback.draw_colored_polygon(PackedVector2Array([p-a, p+b, p+a*0.67+b*0.8, p+a, p-b*0.8]), col)
			_feedback.draw_line(p-a*0.7, p+a*0.8+b*0.45, Color(0.98,0.51,0.48,col.a*0.82), 1.25, true)
		elif sp.get("is_ember", false):
			_feedback.draw_circle(p, float(sp["len"]) * 0.45 * t, col)
		else:
			var v: Vector2 = sp["vel"]
			var dir := v.normalized() if v.length_squared() > 1.0 else Vector2.RIGHT
			if sp.get("shard", false):
				var length := float(sp["len"]) * t
				var side := dir.orthogonal() * length * 0.062
				_feedback.draw_colored_polygon(PackedVector2Array([
					p - dir * length * 0.24, p + side, p + dir * length, p - side
				]), col)
				continue
			_feedback.draw_line(p - dir * float(sp["len"]) * 0.35 * t, p + dir * float(sp["len"]) * t, col, 2.5 * t, true)

	# 暗黑哥特血条
	if _state == "alive" and _hp < max_hp:
		var bar_w := 76.0
		var bar_h := 6.0
		var bx := -bar_w * 0.5 + _recoil_x * 0.45
		var by := -dummy_height - 46.0
		var hp_ratio := clampf(float(_hp) / float(max_hp), 0.0, 1.0)
		var trail_ratio := clampf(_hp_trail / float(max_hp), 0.0, 1.0)
		_feedback.draw_rect(Rect2(bx - 2.0, by - 2.0, bar_w + 4.0, bar_h + 4.0), Color(0.03, 0.02, 0.04, 0.85))
		if trail_ratio > hp_ratio:
			_feedback.draw_rect(Rect2(bx, by, bar_w * trail_ratio, bar_h), Color(0.88, 0.78, 0.80, 0.82))
		_feedback.draw_rect(Rect2(bx, by, bar_w * hp_ratio, bar_h), Color(0.80, 0.05, 0.08, 0.96))
		_feedback.draw_rect(Rect2(bx - 1.5, by - 1.5, bar_w + 3.0, bar_h + 3.0), Color(0.42, 0.24, 0.30, 0.75), false, 1.2)
	var font := ThemeDB.fallback_font
	for pop in _damage_pops:
		var t := 1.0 - float(pop["age"]) / float(pop["life"])
		var size := 28 if pop["is_heavy"] else 21
		var col := Color(1.65, 0.16, 0.22, t) if pop["is_heavy"] else Color(0.95, 0.82, 0.84, t)
		_feedback.draw_string_outline(font, pop["pos"], pop["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, size, 4, Color(0.045, 0.018, 0.045, t))
		_feedback.draw_string(font, pop["pos"], pop["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, size, col)


func draw_ellipse_custom(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := float(i) / 20.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


class _DummyMistLayer extends Node2D:
	var owner_dummy: TrainingDummy = null

	func _draw() -> void:
		if owner_dummy:
			owner_dummy._draw_dissolve_mists(self)
