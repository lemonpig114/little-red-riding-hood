extends "res://scripts/training_dummy.gd"

# 正交视口 10 x 5，缩小一半显示。每个模型单位对应 80 个世界像素。
const PIXELS := 80.0
# 头、鬃毛、胸腹、后胯、四足、尾根和尾尖。每次攻击最多返回一个接触点。
const ZONES: Array[Rect2] = [
	Rect2(-295, -165, 77, 52), Rect2(-222, -206, 76, 84),
	Rect2(-166, -256, 132, 147), Rect2(-119, -301, 66, 51),
	Rect2(-34, -235, 125, 81), Rect2(76, -225, 72, 113),
	Rect2(-145, -117, 36, 69), Rect2(-175, -50, 39, 47),
	Rect2(-69, -110, 36, 104), Rect2(75, -116, 34, 110),
	Rect2(132, -111, 39, 109), Rect2(149, -205, 42, 64),
	Rect2(185, -150, 37, 84), Rect2(215, -89, 86, 58)
]

@export var ink_shader: Shader
@onready var portrait: SubViewport = $Portrait
var _ink := ShaderMaterial.new()
var _reacting := false


func _ready() -> void:
	super._ready()
	_ink.shader = ink_shader
	var model := $Portrait/Model.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in model:
		part.material_override = _ink
		part.lod_bias = 128.0
	$View.texture = portrait.get_texture()
	# Cache the portrait after the imported model and camera have settled.
	portrait.msaa_3d = Viewport.MSAA_4X
	portrait.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await RenderingServer.frame_post_draw
	portrait.render_target_update_mode = SubViewport.UPDATE_ONCE


func get_hit_extents() -> Vector2:
	return Vector2(302.0, dummy_height * 0.52)


func melee_contact(area: Rect2, origin_x: float, hit_y: float, facing: int) -> Vector2:
	var best := Vector2.INF
	var cost := INF
	var aim := Vector2(origin_x + facing * 30.0, hit_y)
	for zone in ZONES:
		var overlap := area.intersection(Rect2(zone.position + global_position, zone.size))
		if not overlap.has_area():
			continue
		var inset := overlap.size.min(Vector2(32, 18)) * 0.45
		var point := aim.clamp(overlap.position + inset, overlap.end - inset)
		var score := point.distance_squared_to(aim)
		if score < cost:
			cost = score
			best = point
	return best


func _clamp_hit_point(point: Vector2, _pierce: bool) -> Vector2:
	# 已按分区求出命中点，不再向人形靶中心收缩。
	return point


func take_hit(damage: int, hit_dir: int, slash_angle_deg: float, is_heavy: bool = false,
		hit_index: int = 0, hit_world_pos: Vector2 = Vector2.INF, wound_scale: float = 1.0) -> bool:
	var killed := super.take_hit(damage, hit_dir, slash_angle_deg, is_heavy, hit_index, hit_world_pos, wound_scale)
	var hit := to_local(hit_world_pos) if hit_world_pos.is_finite() else Vector2(0, -170)
	_ink.set_shader_parameter("impact", hit * Vector2(1, -1) / PIXELS)
	_reacting = true
	_refresh_pose()
	return killed


func _process(delta: float) -> void:
	super._process(delta)
	if _reacting:
		_reacting = _flash_timer > 0.0 or absf(_recoil_x) > 0.06 or absf(_recoil_vel) > 1.0
		_refresh_pose()


func _refresh_pose() -> void:
	var bend := (_recoil_x + _tilt * 63.0) / PIXELS if _reacting else 0.0
	_ink.set_shader_parameter("recoil", clampf(bend, -0.51, 0.51))
	_ink.set_shader_parameter("compression", _squash_t)
	_ink.set_shader_parameter("flash", smoothstep(0.0, 0.052, _white_flash_timer))
	_ink.set_shader_parameter("ember", smoothstep(0.0, 0.11, _flash_timer))
	# 静止时保留最后一帧，避免每帧重画毛发。
	portrait.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	draw_ellipse_custom(Vector2.ZERO, 211.0, 11.0, Color(0.01, 0.005, 0.02, 0.39))
	for x in [-154.0, -44.0, 86.0, 161.0]:
		draw_ellipse_custom(Vector2(x, 0.0), 35.0, 5.5, Color(0.008, 0.005, 0.01, 0.64))
