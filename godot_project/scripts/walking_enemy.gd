extends "res://scripts/training_dummy.gd"

const GroundDust := preload("res://scripts/ground_dust_vfx.gd")

@export var walk_speed := 155.0
@export var stop_distance := 112.0

@onready var player: Node2D = get_node("../Player")
@onready var floor_y := position.y
var launch_velocity := Vector2.ZERO
var stride := 0.0
var step_amount := 0.0
var landing := 0.0
var facing := -1.0


func _physics_process(delta: float) -> void:
	landing = move_toward(landing, 0.0, delta * 6.5)
	var walking := false
	if launch_velocity != Vector2.ZERO:
		launch_velocity.y += 1550.0 * delta
		position += launch_velocity * delta
		launch_velocity.x = move_toward(launch_velocity.x, 0.0, 350.0 * delta)
		if position.y >= floor_y:
			position.y = floor_y
			landing = clampf(launch_velocity.y / 490.0, 0.35, 1.0)
			launch_velocity = Vector2.ZERO
			var dust := GroundDust.new()
			get_parent().add_child(dust)
			dust.global_position = global_position
			dust.setup_land_or_jump(landing * 0.56, true)
	elif is_alive():
		var dx := player.global_position.x - global_position.x
		if absf(dx) > 1.0:
			facing = signf(dx)
		var travel := minf(walk_speed * (1.0 - landing) * delta, maxf(absf(dx) - stop_distance, 0.0))
		position.x += signf(dx) * travel
		stride += travel * signf(dx) / 13.0
		walking = travel > 0.0
	step_amount = move_toward(step_amount, 1.0 if walking else 0.0, 8.0 * delta)
	if _warden:
		_paint.set_shader_parameter("stride", stride)
		_paint.set_shader_parameter("walking", step_amount)


func take_hit(damage: int, hit_dir: int, slash_angle_deg: float, is_heavy: bool = false,
		hit_index: int = 0, hit_world_pos: Vector2 = Vector2.INF, wound_scale: float = 1.0) -> bool:
	if not is_alive():
		return false
	var killed := super.take_hit(damage, hit_dir, slash_angle_deg, is_heavy, hit_index, hit_world_pos, wound_scale)
	var strong := is_heavy or killed
	launch_velocity = Vector2(float(hit_dir) * (440.0 if strong else 260.0), -490.0 if strong else -295.0)
	return killed


func _shadow_height() -> float:
	return maxf(0.0, floor_y - position.y)


func _body_transform() -> Transform2D:
	var pose := super._body_transform()
	var compression := landing * 0.12 + absf(sin(stride)) * step_amount * 0.024
	pose.y *= 1.0 - compression
	pose.x *= 1.0 + compression * 0.4
	var lean := facing * step_amount * 0.042 + launch_velocity.x * 0.00023
	return pose.rotated_local(lean)


func _draw_base(body: Color, dark: Color, rim: Color) -> void:
	var airborne := smoothstep(0.0, 22.0, _shadow_height())
	for side: float in [-1.0, 1.0]:
		var phase := stride + (PI if side < 0.0 else 0.0)
		var swing := sin(phase) * step_amount
		var lift := maxf(-cos(phase), 0.0) * step_amount + airborne * (0.8 + 0.35 * side)
		var hip := Vector2(side * 9.0, -dummy_height * 0.25)
		var ankle := Vector2(side * 10.0 + swing * 14.0, -5.0 - lift * 10.0)
		ankle.x -= launch_velocity.x * 0.035
		var knee := hip.lerp(ankle, 0.52) + Vector2(facing * (3.0 + lift * 8.0 + landing * 6.0), 0.0)
		var leg := PackedVector2Array([hip, knee, ankle])
		draw_polyline(leg, dark, 11.0, true)
		draw_line(ankle, ankle + Vector2(facing * 9.0, 1.0), body, 8.0, true)
		draw_polyline(leg, rim, 1.4, true)
