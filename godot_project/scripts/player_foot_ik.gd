extends RefCounted
class_name PlayerFootIK

## 小红帽下肢接地投影、着陆/急刹屈膝吸震 IK 与世界锚定挥剑弓步两骨 IK 模块：
## 1. GroundContactShadow 脚底柔和接地投影
## 2. 落地冲击 / 高速急停 / 折返转身时的连续弹簧屈膝吸震（双靴底 100% 锁住地面不穿石板，跑动着陆亦自然吸震！）
## 3. 挥剑弓步与受击反冲的世界空间锁脚 IK（突进与弹刀后退时支撑靴真正咬死地面、绝不冰面滑步！）

const SwordMotion := preload("res://scripts/sword_motion.gd")

var _ground_shadow: Sprite2D = null

var _plant_w: float = 0.0
var _plant_ready: bool = false
var _plant_ground1: float = 0.0
var _plant_ground2: float = 0.0
var _plant_rest_x1: float = 0.0
var _plant_rest_x2: float = 0.0
var _plant_hip_rest: Vector2 = Vector2.ZERO
var _plant_cur_hip: Vector2 = Vector2.ZERO
var _plant_cur_hip_rot: float = 0.0
var _plant_cur_back_x: float = 0.0
var _plant_cur_front_x: float = 0.0
var _plant_cur_heel: float = 0.0
var _plant_cur_toe_pitch: float = 0.0

var _back_world_locked: bool = false
var _back_anchor_world_x: float = 0.0
var _front_world_locked: bool = false
var _front_anchor_world_x: float = 0.0
var _locked_facing: int = 1


func setup_ground_shadow(p: Node2D) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.48, 0.82, 1.0])
	g.colors = PackedColorArray([
		Color(0.01, 0.008, 0.018, 0.78),
		Color(0.015, 0.012, 0.025, 0.56),
		Color(0.02, 0.016, 0.03, 0.18),
		Color(0.02, 0.016, 0.03, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128

	_ground_shadow = Sprite2D.new()
	_ground_shadow.name = "GroundContactShadow"
	_ground_shadow.texture = tex
	_ground_shadow.z_as_relative = false
	_ground_shadow.z_index = -4
	_ground_shadow.position = Vector2(0.0, 3.0)
	_ground_shadow.scale = Vector2(1.15, 0.24)
	p.add_child(_ground_shadow)


func update_ground_shadow(p, on_floor: bool) -> void:
	if not _ground_shadow:
		return
	var floor_dist := 0.0
	if not on_floor:
		var space: PhysicsDirectSpaceState2D = p.get_world_2d().direct_space_state
		if space:
			var q := PhysicsRayQueryParameters2D.create(
				p.global_position + Vector2(0.0, -8.0),
				p.global_position + Vector2(0.0, 460.0),
				1
			)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				floor_dist = maxf((hit["position"] as Vector2).y - p.global_position.y, 0.0)
			else:
				floor_dist = 460.0

	var height_t := clampf(floor_dist / 360.0, 0.0, 1.0)
	var base_w := 1.18
	if p._is_attacking or _plant_w > 0.25:
		base_w = 1.44
	elif absf(p.velocity.x) > 80.0 and on_floor:
		base_w = 1.28
	elif p._is_dashing:
		base_w = 1.48

	var sx := lerpf(base_w, base_w * 0.42, height_t)
	var sy := lerpf(0.24, 0.11, height_t)
	var x_off := 10.0 * float(p._facing) if (p._is_attacking or absf(p.velocity.x) > 80.0) else 0.0
	_ground_shadow.position = Vector2(x_off, floor_dist + 3.0)
	_ground_shadow.scale = Vector2(sx, sy)
	_ground_shadow.modulate.a = lerpf(0.86, 0.16, height_t)


func reset_planting() -> void:
	_plant_w = 0.0
	_back_world_locked = false
	_front_world_locked = false


func _init_planting(p) -> void:
	if not (p.bone_hip and p.bone_thigh1 and p.bone_shin1 and p.bone_foot1 and p.bone_thigh2 and p.bone_shin2 and p.bone_foot2):
		return
	_plant_hip_rest = p.bone_hip.rest.origin
	var a1: Vector2 = _plant_hip_rest + p.bone_thigh1.rest.origin + p.bone_shin1.rest.origin + p.bone_foot1.rest.origin
	var a2: Vector2 = _plant_hip_rest + p.bone_thigh2.rest.origin + p.bone_shin2.rest.origin + p.bone_foot2.rest.origin
	var ground_y: float = -p.rig_root.position.y / p._rig_base_scale.y
	_plant_ground1 = ground_y - 106.0
	_plant_ground2 = ground_y - 91.0
	_plant_rest_x1 = a1.x
	_plant_rest_x2 = a2.x
	_plant_cur_hip = _plant_hip_rest
	_plant_cur_back_x = a1.x
	_plant_cur_front_x = a2.x
	_plant_ready = true


func _world_to_rig_x(p, world_x: float) -> float:
	var sx := maxf(p._rig_base_scale.x, 0.01) * float(p._facing)
	return (world_x - p.global_position.x) / sx


func _rig_to_world_x(p, rig_x: float) -> float:
	var sx := maxf(p._rig_base_scale.x, 0.01) * float(p._facing)
	return p.global_position.x + rig_x * sx


## 落地冲击 / 急刹制动 / 折返重心的连续两骨屈膝吸震 IK（兼容原地站立与全速奔跑着陆！）
func apply_grounded_cushion_ik(p, on_floor: bool, cushion_dy: float, cushion_dx: float, torso_nod: float) -> void:
	if not on_floor or p._is_dashing or _plant_w > 0.35:
		return
	if cushion_dy < 0.35 and absf(cushion_dx) < 0.35:
		return
	if not (p.bone_hip and p.bone_thigh1 and p.bone_shin1 and p.bone_foot1 and p.bone_thigh2 and p.bone_shin2 and p.bone_foot2):
		return

	var fade := 1.0 - clampf(_plant_w / 0.35, 0.0, 1.0)
	var dy := cushion_dy * fade
	var dx := cushion_dx * fade
	var ik_w := smoothstep(0.0, 10.5, dy + absf(dx) * 0.65) * fade
	if ik_w <= 0.005:
		return

	# 采样当前动画下双踝在 Skeleton2D 空间的位置与脚面世界倾角，压低骨盆后反解两骨 IK 使靴底不穿透石板
	var hip_xf := Transform2D(p.bone_hip.rotation, p.bone_hip.position)
	var k1: Vector2 = p.bone_thigh1.position + p.bone_shin1.position.rotated(p.bone_thigh1.rotation)
	var a1_rig: Vector2 = hip_xf * (k1 + p.bone_foot1.position.rotated(p.bone_thigh1.rotation + p.bone_shin1.rotation))
	var fw1: float = p.bone_hip.rotation + p.bone_thigh1.rotation + p.bone_shin1.rotation + p.bone_foot1.rotation

	var k2: Vector2 = p.bone_thigh2.position + p.bone_shin2.position.rotated(p.bone_thigh2.rotation)
	var a2_rig: Vector2 = hip_xf * (k2 + p.bone_foot2.position.rotated(p.bone_thigh2.rotation + p.bone_shin2.rotation))
	var fw2: float = p.bone_hip.rotation + p.bone_thigh2.rotation + p.bone_shin2.rotation + p.bone_foot2.rotation

	var new_hip_pos: Vector2 = p.bone_hip.position + Vector2(dx, dy)
	var new_hip_rot: float = p.bone_hip.rotation + torso_nod * 0.24 * fade

	var reach1: float = p.bone_shin1.position.length() + p.bone_foot1.position.length() - 3.5
	var reach2: float = p.bone_shin2.position.length() + p.bone_foot2.position.length() - 3.5
	for _iter in range(2):
		var hxf := Transform2D(new_hip_rot, new_hip_pos)
		var def := maxf((hxf * p.bone_thigh1.position).distance_to(a1_rig) - reach1, (hxf * p.bone_thigh2.position).distance_to(a2_rig) - reach2)
		if def <= 0.0:
			break
		new_hip_pos.y += def + 0.5

	p.bone_hip.position = new_hip_pos
	p.bone_hip.rotation = new_hip_rot
	if p.bone_torso:
		p.bone_torso.rotation += torso_nod * 0.76 * fade
	if p.bone_head:
		p.bone_head.rotation -= torso_nod * 0.62 * fade

	var inv := Transform2D(new_hip_rot, new_hip_pos).affine_inverse()
	var sol1 := SwordMotion.solve_joint(p.bone_thigh1, p.bone_shin1, p.bone_foot1.position, inv * a1_rig, -1.0)
	var ft1 := fw1 - (new_hip_rot + sol1.x + sol1.y)
	p.bone_thigh1.rotation = lerp_angle(p.bone_thigh1.rotation, sol1.x, ik_w)
	p.bone_shin1.rotation = lerp_angle(p.bone_shin1.rotation, sol1.y, ik_w)
	p.bone_foot1.rotation = lerp_angle(p.bone_foot1.rotation, clampf(ft1, -0.62, 0.68), ik_w)

	var sol2 := SwordMotion.solve_joint(p.bone_thigh2, p.bone_shin2, p.bone_foot2.position, inv * a2_rig, -1.0)
	var ft2 := fw2 - (new_hip_rot + sol2.x + sol2.y)
	p.bone_thigh2.rotation = lerp_angle(p.bone_thigh2.rotation, sol2.x, ik_w)
	p.bone_shin2.rotation = lerp_angle(p.bone_shin2.rotation, sol2.y, ik_w)
	p.bone_foot2.rotation = lerp_angle(p.bone_foot2.rotation, clampf(ft2, -0.62, 0.68), ik_w)


## 世界空间锁脚挥剑弓步 IK：前踏与命中弹退时支撑靴真正咬死石板地面
func apply_attack_foot_planting(dt: float, p, on_floor: bool) -> void:
	if not _plant_ready:
		_init_planting(p)
		if not _plant_ready:
			return

	var is_slash: bool = p._attack_kind == "slash_1" or p._attack_kind == "slash_2"
	var moving_legs: bool = absf(p.velocity.x) > 85.0 and p._hit_recoil_timer <= 0.0
	var lunging: bool = p._attack_kind in ["charged_finisher", "dash_thrust"]
	var release_time: float = p.SLASH_STEP_RELEASE if is_slash else 0.24
	var active: bool = on_floor and p._is_attacking and (is_slash or lunging) and (not p._attack_is_air) and (not p._is_dashing) \
		and (p._attack_timer < release_time or not moving_legs)
	var was_inactive := _plant_w < 0.01
	var rate := 54.0 if active else 19.5
	_plant_w = lerpf(_plant_w, 1.0 if active else 0.0, 1.0 - exp(-rate * dt))
	if not on_floor:
		reset_planting()
		return
	if _plant_w < 0.01:
		_back_world_locked = false
		_front_world_locked = false
		return

	if _locked_facing != p._facing:
		_locked_facing = p._facing
		_back_world_locked = false
		_front_world_locked = false

	var prog := clampf(p._attack_timer / maxf(p._attack_duration, 0.05), 0.0, 1.0)
	var contact := float(SwordMotion.CONTACT.get(p._attack_kind, 0.056))
	var advance := smoothstep(-SwordMotion.EXTRA_WINDUP, contact * 0.66, p._attack_timer)
	var recover := smoothstep(0.56, 0.97, prog)

	var carry := 0.0
	if active and not was_inactive and p._attack_timer < contact:
		carry = clampf((_plant_cur_front_x - _plant_rest_x2) / 242.0, 0.0, 1.0)
	var step_in := maxf(advance, carry) * (1.0 - recover)
	var impact := smoothstep(-0.01, contact, p._attack_timer) * (1.0 - smoothstep(contact + 0.045, contact + 0.17, p._attack_timer))
	var depth := 1.12 if lunging else (0.91 if p._attack_kind == "slash_2" else 1.0)

	var front_stride := 240.0 * step_in * depth
	var back_stride := -120.0 * step_in * depth
	var hip_drop := (76.0 * step_in + 26.0 * impact) * depth
	var hip_fwd := (84.0 * step_in + 28.0 * impact) * depth

	var anim_hip_pos: Vector2 = p.bone_hip.position
	var anim_hip_rot: float = p.bone_hip.rotation
	if was_inactive:
		_plant_cur_hip = anim_hip_pos
		_plant_cur_hip_rot = anim_hip_rot
		_plant_cur_back_x = _plant_rest_x1
		_plant_cur_front_x = _plant_rest_x2
		_plant_cur_heel = 0.0
		_plant_cur_toe_pitch = 0.0
		_locked_facing = p._facing
		_back_anchor_world_x = _rig_to_world_x(p, _plant_rest_x1)
		_back_world_locked = true
		_front_world_locked = false

	# 后支撑靴世界坐标锚定：突进与反冲期间脚尖钉在原石板上，超出人体极限步幅时平滑拖步跟进
	var target_back_x := _plant_rest_x1 + back_stride
	if active and _back_world_locked:
		var anchored_back := _world_to_rig_x(p, _back_anchor_world_x)
		var clamped_back := clampf(anchored_back, _plant_rest_x1 - 215.0 * depth, _plant_rest_x1 + 28.0)
		if absf(anchored_back - clamped_back) > 0.5:
			_back_anchor_world_x = _rig_to_world_x(p, clamped_back)
		target_back_x = lerpf(target_back_x, clamped_back, 0.82 * (1.0 - recover))

	# 前踏步靴：迈步腾空期沿平滑摆线跨出并略勾脚尖准备落跟；触地瞬间锁定世界坐标吃住反冲后坐力！
	var target_front_x := _plant_rest_x2 + front_stride
	var stepping_air := (advance < 0.88 and carry < 0.55) or recover > 0.08
	if stepping_air:
		_front_world_locked = false
	elif active:
		if not _front_world_locked:
			_front_anchor_world_x = _rig_to_world_x(p, _plant_cur_front_x)
			_front_world_locked = true
		var anchored_front := _world_to_rig_x(p, _front_anchor_world_x)
		var clamped_front := clampf(anchored_front, _plant_rest_x2 + 45.0, _plant_rest_x2 + 295.0 * depth)
		if absf(anchored_front - clamped_front) > 0.5:
			_front_anchor_world_x = _rig_to_world_x(p, clamped_front)
		target_front_x = clamped_front

	var target_hip := Vector2(_plant_hip_rest.x + hip_fwd, _plant_hip_rest.y + hip_drop)
	var target_hip_rot := lerp_angle(anim_hip_rot, 0.045 * step_in, 0.62)
	var target_heel := 0.26 * step_in
	var target_toe_pitch := -0.15 * sin(PI * advance) * (1.0 - carry)

	var smooth_k := 1.0 - exp(-46.0 * dt)
	_plant_cur_hip = _plant_cur_hip.lerp(target_hip, smooth_k)
	_plant_cur_hip_rot = lerp_angle(_plant_cur_hip_rot, target_hip_rot, smooth_k)
	_plant_cur_back_x = lerpf(_plant_cur_back_x, target_back_x, smooth_k)
	_plant_cur_front_x = lerpf(_plant_cur_front_x, target_front_x, smooth_k)
	_plant_cur_heel = lerpf(_plant_cur_heel, target_heel, smooth_k)
	_plant_cur_toe_pitch = lerpf(_plant_cur_toe_pitch, target_toe_pitch, smooth_k)

	var t1 := Vector2(_plant_cur_back_x, _plant_ground1 - 64.0 * _plant_cur_heel)
	var lift := 34.0 * sin(PI * advance) * (1.0 - carry) + 18.0 * sin(PI * recover)
	var t2 := Vector2(_plant_cur_front_x, _plant_ground2 - lift)

	var reach1: float = p.bone_shin1.position.length() + p.bone_foot1.position.length() - 5.0
	var reach2: float = p.bone_shin2.position.length() + p.bone_foot2.position.length() - 5.0
	var final_hip := _plant_cur_hip
	for _iter in range(3):
		var hx := Transform2D(_plant_cur_hip_rot, final_hip)
		var o1: Vector2 = hx * p.bone_thigh1.position
		var o2: Vector2 = hx * p.bone_thigh2.position
		var deficit := maxf(o1.distance_to(t1) - reach1, o2.distance_to(t2) - reach2)
		if deficit <= 0.0:
			break
		final_hip.y += deficit + 0.5

	var blended_hip_pos := anim_hip_pos.lerp(final_hip, _plant_w)
	var blended_hip_rot := lerp_angle(anim_hip_rot, _plant_cur_hip_rot, _plant_w)
	p.bone_hip.position = blended_hip_pos
	p.bone_hip.rotation = blended_hip_rot
	var inv := Transform2D(blended_hip_rot, blended_hip_pos).affine_inverse()
	var legs := [
		[p.bone_thigh1, p.bone_shin1, p.bone_foot1, inv * t1, _plant_cur_heel],
		[p.bone_thigh2, p.bone_shin2, p.bone_foot2, inv * t2, _plant_cur_toe_pitch],
	]
	for leg in legs:
		var thigh: Bone2D = leg[0]
		var shin: Bone2D = leg[1]
		var foot: Bone2D = leg[2]
		var sol := SwordMotion.solve_joint(thigh, shin, foot.position, leg[3], -1.0)
		var th: float = sol.x
		var sh: float = sol.y
		var ft := -(blended_hip_rot + th + sh) + float(leg[4])
		thigh.rotation = lerp_angle(thigh.rotation, th, _plant_w)
		shin.rotation = lerp_angle(shin.rotation, sh, _plant_w)
		foot.rotation = lerp_angle(foot.rotation, clampf(ft, -0.62, 0.68), _plant_w)
