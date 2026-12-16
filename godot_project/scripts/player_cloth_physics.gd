extends RefCounted
class_name PlayerClothPhysics

## 小红帽全身二级柔体物理仿真模块（从 player.gd 解耦）：
## - 有机多频夜风阵风包络
## - 四层参差裙摆 2 节等弧长耦合摆链 + 双腿骨骼实时防穿模撑开 + 垂直气流鼓胀
## - 红披风与三束发丝二阶弹簧（融合水平/垂直速度 + 新增躯干/头部角速度惯性甩尾耦合！）
## - 跑步动画相位同步脚步声

var _wind_mats: Array[Dictionary] = []
var _wind_phase: float = 0.0
var _wind_rate: float = 1.65
var _wind_boost: float = 0.0
var _gust_time: float = 0.0
var _wind_gust: float = 0.45

var _drag_pos: Vector2 = Vector2.ZERO
var _drag_vel: Vector2 = Vector2.ZERO
var _cloak_drag_pos: Vector2 = Vector2(14.0, 24.0)
var _cloak_drag_vel: Vector2 = Vector2.ZERO
var _smooth_accel: Vector2 = Vector2.ZERO

# 0=裙子1(外黑罩裙), 1=裙子2(中白褶裙), 2=裙子3(底白蕾丝), 3=裙底(暗色里衬)
var _skirt_ang1: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_vel1: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_ang2: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_vel2: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_flare_state: Vector2 = Vector2.ZERO
var _skirt_leg_back: float = 0.0
var _skirt_leg_front: float = 0.0
var _skirt_rest_ready: bool = false
var _skirt_rest_back_ang: float = -0.22
var _skirt_rest_front_ang: float = 0.12
var _spr_skirt_root: Vector2 = Vector2.ZERO

# 头发 & 前后披风二阶弹簧状态：[angle, angular_velocity]
var _spr_hair_back: Vector2 = Vector2.ZERO
var _spr_hair_side_back: Vector2 = Vector2.ZERO
var _spr_hair_side_front: Vector2 = Vector2.ZERO
var _spr_cloak_front: Vector2 = Vector2(-0.055, 0.0)
var _spr_cloak_back: Vector2 = Vector2(-0.055, 0.0)

# 躯干俯仰角速度与骨盆沉降速度耦合（站桩挥剑/落地屈膝/抬头低头时发丝与披风同样灵动追随！）
var _motion_track_ready: bool = false
var _prev_torso_w_rot: float = 0.0
var _prev_head_w_rot: float = 0.0
var _prev_hip_y: float = -560.0
var _smooth_torso_omega: float = 0.0
var _smooth_head_omega: float = 0.0
var _smooth_hip_vy: float = 0.0

var _last_step_half: int = -1


static func step_spring_1d(state: Vector2, target: float, omega: float, zeta: float, dt: float) -> Vector2:
	var x := state.x
	var v := state.y
	var steps := 2 if dt > 0.018 else 1
	var h := dt / float(steps)
	for _s in range(steps):
		var accel := (target - x) * (omega * omega) - 2.0 * zeta * omega * v
		v += accel * h
		x += v * h
	return Vector2(x, v)


func collect_wind_materials(node: Node, wind_shader: Shader) -> void:
	if node is CanvasItem and node.material is ShaderMaterial and node.material.shader == wind_shader:
		var mat := node.material as ShaderMaterial
		var base_strength = mat.get_shader_parameter("strength")
		if base_strength != null:
			var nname := String(node.name)
			var drag_scale := 1.0
			var boost_scale := 0.55
			var is_cloak := false
			var skirt_layer := -1
			var base_ruffle := 0.0
			var rf = mat.get_shader_parameter("ruffle_strength")
			if rf != null:
				base_ruffle = float(rf)
			if nname.contains("刘海"):
				drag_scale = 0.08
				boost_scale = 0.25
			elif nname.contains("前发2") or nname.contains("后发2"):
				drag_scale = 0.20
				boost_scale = 0.35
			elif nname.contains("裙子1"):
				skirt_layer = 0
				boost_scale = 0.72
			elif nname.contains("裙子2"):
				skirt_layer = 1
				boost_scale = 0.52
			elif nname.contains("裙子3"):
				skirt_layer = 2
				boost_scale = 0.64
			elif nname.contains("裙底"):
				skirt_layer = 3
				boost_scale = 0.48
			elif nname.contains("发"):
				drag_scale = 0.85
				boost_scale = 0.58
			elif nname.contains("披风"):
				drag_scale = 1.0
				boost_scale = 0.68
				is_cloak = true
			_wind_mats.append({
				"mat": mat,
				"base_strength": float(base_strength),
				"base_ruffle": base_ruffle,
				"drag_scale": drag_scale,
				"boost_scale": boost_scale,
				"is_cloak": is_cloak,
				"skirt_layer": skirt_layer,
			})
	for child in node.get_children():
		collect_wind_materials(child, wind_shader)


func apply_skirt_impulse(power_back: float, power_up: float) -> void:
	var m1 := [1.18, 0.82, 0.96, 0.72]
	var m2 := [1.45, 0.96, 1.28, 0.84]
	var pb := clampf(power_back, -2.5, 3.0)
	for idx in range(4):
		_skirt_vel1[idx] -= pb * 0.92 * m1[idx]
		_skirt_vel2[idx] -= pb * 1.35 * m2[idx]
	_skirt_flare_state.y += absf(power_up) * 0.85 + maxf(pb, 0.0) * 0.22


func apply_slash_cloak_impulse(power: float, vertical: float) -> void:
	_drag_vel.x -= power * 125.0
	_drag_vel.y += vertical * 80.0
	_cloak_drag_vel.x -= power * 155.0
	_cloak_drag_vel.y += vertical * 95.0
	apply_skirt_impulse(power * 0.92, vertical * 0.85)
	_spr_cloak_front.y += power * 0.55
	_spr_cloak_back.y += power * 0.65
	_spr_hair_back.y += power * 0.48
	_spr_hair_side_back.y += power * 0.52


func apply_dash_impulse() -> void:
	_drag_vel.x -= 280.0
	_cloak_drag_vel.x -= 760.0
	apply_skirt_impulse(2.85, -0.85)
	_spr_cloak_front.y += 1.65
	_spr_cloak_back.y += 1.85
	_spr_hair_back.y += 1.05
	_spr_hair_side_back.y += 1.15


func apply_vertical_impulse(strength: float, velocity_y: float) -> void:
	_drag_vel.y += strength * 32.0
	_cloak_drag_vel.y += strength * 38.0
	if velocity_y < -80.0:
		_skirt_flare_state.y -= clampf(strength, 0.5, 3.0) * 0.48
		for idx in range(4):
			_skirt_vel2[idx] -= 0.25 * (1.0 + float(idx) * 0.08)
	else:
		_skirt_flare_state.y += clampf(strength, 0.5, 4.0) * 0.72
		for idx in range(4):
			_skirt_vel2[idx] -= clampf(strength, 0.4, 3.5) * 0.16 * (1.2 if idx == 0 else 0.85)
	_spr_hair_back.y -= strength * 0.42
	_spr_hair_side_back.y -= strength * 0.50
	_spr_cloak_front.y -= strength * 0.22
	_spr_cloak_back.y -= strength * 0.26


func on_turn() -> void:
	_drag_pos.x = -_drag_pos.x * 0.45 - 18.0
	_drag_vel.x = -_drag_vel.x * 0.40 - 160.0
	_cloak_drag_pos.x = -_cloak_drag_pos.x * 0.40 - 24.0
	_cloak_drag_vel.x = -_cloak_drag_vel.x * 0.35 - 320.0
	var flip_retain := [0.68, 0.54, 0.46, 0.50]
	for idx in range(4):
		var r: float = flip_retain[idx]
		_skirt_ang1[idx] = clampf(-_skirt_ang1[idx] * r, -0.75, 0.65)
		_skirt_ang2[idx] = clampf(-_skirt_ang2[idx] * (r * 1.08), -0.92, 0.78)
		_skirt_vel1[idx] = -_skirt_vel1[idx] * (r * 0.65) - 1.35 * r
		_skirt_vel2[idx] = -_skirt_vel2[idx] * (r * 0.75) - 2.10 * r
	_skirt_flare_state.y += 1.25
	_spr_hair_back = Vector2(-_spr_hair_back.x * 0.45, _spr_hair_back.y + 0.85)
	_spr_hair_side_back = Vector2(-_spr_hair_side_back.x * 0.45, _spr_hair_side_back.y + 0.95)
	_spr_cloak_front = Vector2(-_spr_cloak_front.x * 0.35, _spr_cloak_front.y + 1.15)
	_spr_cloak_back = Vector2(-_spr_cloak_back.x * 0.40, _spr_cloak_back.y + 1.25)


func update(dt: float, p) -> void:
	_gust_time = fmod(_gust_time + dt, 1000.0)
	var raw_gust := 0.52 + 0.28 * sin(_gust_time * 0.72) + 0.14 * sin(_gust_time * 1.67 + 1.3) + 0.06 * sin(_gust_time * 0.31 + 2.4)
	_wind_gust = lerpf(_wind_gust, clampf(raw_gust, 0.18, 1.0), 1.0 - exp(-2.8 * dt))

	var speed_ratio := clampf(p.velocity.length() / p.move_speed, 0.0, 1.35)
	if p._is_dashing:
		speed_ratio = 1.65
	elif p._is_attacking:
		speed_ratio = maxf(speed_ratio, 0.55)
	_wind_boost = lerpf(_wind_boost, speed_ratio, 1.0 - exp(-5.0 * dt))
	var target_rate := lerpf(1.75 + _wind_gust * 1.05, 6.40, _wind_boost)
	_wind_rate = lerpf(_wind_rate, target_rate, 1.0 - exp(-4.8 * dt))
	_wind_phase = fmod(_wind_phase + dt * _wind_rate, TAU * 100.0)

	var local_vx: float = p.velocity.x * float(p._facing)
	var local_vy: float = p.velocity.y
	var safe_dt := maxf(dt, 0.004)
	var raw_ax: float = ((p.velocity.x - p._prev_velocity.x) / safe_dt) * float(p._facing)
	var raw_ay: float = (p.velocity.y - p._prev_velocity.y) / safe_dt
	var acc_k := 1.0 - exp(-14.0 * dt)
	_smooth_accel.x = lerpf(_smooth_accel.x, clampf(raw_ax, -4200.0, 4200.0), acc_k)
	_smooth_accel.y = lerpf(_smooth_accel.y, clampf(raw_ay, -4200.0, 4200.0), acc_k)

	# 实时采样躯干/头部骨骼角速度与骨盆下沉速度，让站桩俯身劈砍、屈膝缓冲、抬手举剑都具备细腻的二级惯性！
	var cur_torso_w: float = (p.bone_hip.rotation + p.bone_torso.rotation) if (p.bone_hip and p.bone_torso) else 0.0
	var cur_head_w: float = (cur_torso_w + p.bone_head.rotation) if p.bone_head else cur_torso_w
	var cur_hip_y: float = p.bone_hip.position.y if p.bone_hip else -560.0
	if not _motion_track_ready:
		_prev_torso_w_rot = cur_torso_w
		_prev_head_w_rot = cur_head_w
		_prev_hip_y = cur_hip_y
		_motion_track_ready = true
	var raw_t_omega := clampf(wrapf(cur_torso_w - _prev_torso_w_rot, -PI, PI) / safe_dt, -12.0, 12.0)
	var raw_h_omega := clampf(wrapf(cur_head_w - _prev_head_w_rot, -PI, PI) / safe_dt, -12.0, 12.0)
	var raw_hip_vy := clampf((cur_hip_y - _prev_hip_y) / safe_dt, -950.0, 950.0)
	_prev_torso_w_rot = cur_torso_w
	_prev_head_w_rot = cur_head_w
	_prev_hip_y = cur_hip_y
	var rot_k := 1.0 - exp(-18.0 * dt)
	_smooth_torso_omega = lerpf(_smooth_torso_omega, raw_t_omega, rot_k)
	_smooth_head_omega = lerpf(_smooth_head_omega, raw_h_omega, rot_k)
	_smooth_hip_vy = lerpf(_smooth_hip_vy, raw_hip_vy, rot_k)

	var run_norm := clampf(local_vx / p.move_speed, -1.0, 1.2)
	var fall_norm := clampf(local_vy / 750.0, -1.0, 1.2) + clampf(_smooth_hip_vy * 0.24 / 380.0, -0.35, 0.35)
	var run_abs := absf(run_norm)

	# 跑步触地相位同步脚步声（包含主跑步动画及移动挥剑收招期的下半身独立跑步相位）
	var anim_player: AnimationPlayer = p.anim_player
	var run_cycle_pos := -1.0
	var run_cycle_len := 0.48
	if p.is_on_floor() and not p._is_dashing:
		if not p._is_attacking and anim_player and anim_player.current_animation == "run" and absf(p.velocity.x) > 55.0:
			run_cycle_pos = anim_player.current_animation_position
			run_cycle_len = maxf(anim_player.current_animation_length, 0.1)
		elif p._is_attacking and p._loco_split_active and p._loco_anim_name == "run" and absf(p.velocity.x) > 80.0:
			run_cycle_pos = p._loco_time
			run_cycle_len = 0.48
	if run_cycle_pos >= 0.0:
		var half_cycle := run_cycle_len * 0.5
		var support_leg := int(fposmod(run_cycle_pos + 0.015, run_cycle_len) >= half_cycle)
		if support_leg != _last_step_half:
			_last_step_half = support_leg
			p._play_sfx("footstep", -11.5, 0.10)
	else:
		_last_step_half = -1

	var rot_drag_x := -_smooth_torso_omega * 4.2
	var rot_drag_y := -_smooth_hip_vy * 0.018
	var target_drag := Vector2(
		-run_norm * 32.0 - absf(fall_norm) * 8.0 + rot_drag_x,
		-fall_norm * 30.0 - run_abs * 4.0 + rot_drag_y
	)
	var dx_state := step_spring_1d(Vector2(_drag_pos.x, _drag_vel.x), target_drag.x, 7.2, 0.78, dt)
	var dy_state := step_spring_1d(Vector2(_drag_pos.y, _drag_vel.y), target_drag.y, 6.8, 0.76, dt)
	_drag_pos = Vector2(clampf(dx_state.x, -58.0, 44.0), clampf(dy_state.x, -50.0, 42.0))
	_drag_vel = Vector2(dx_state.y, dy_state.y)

	# 红披风风压后掠 + 躯干旋转甩摆物理
	var cloak_speed_norm := clampf(local_vx / p.move_speed, -1.3, 3.4)
	var cloak_breeze_x := -10.0 * _wind_gust * (1.0 - clampf(run_abs, 0.0, 1.0))
	var cloak_target_drag := Vector2(
		14.0 * (1.0 - clampf(run_abs, 0.0, 1.0)) + cloak_breeze_x - cloak_speed_norm * 42.0 - absf(fall_norm) * 12.0 + rot_drag_x * 1.45,
		lerpf(24.0, 2.0, clampf(run_abs, 0.0, 1.0)) - fall_norm * 46.0 - clampf(absf(cloak_speed_norm), 0.0, 2.6) * 10.0 + rot_drag_y * 1.35
	)
	if p._is_dashing:
		cloak_target_drag.x = minf(cloak_target_drag.x, -148.0)
		cloak_target_drag.y = minf(cloak_target_drag.y, -26.0)
	elif p._is_attacking and (p._attack_kind == "dash_thrust" or (p._attack_kind == "charged_finisher" and p._attack_timer >= 0.16)):
		cloak_target_drag.x -= 72.0
		cloak_target_drag.y -= 16.0
	var cdx := step_spring_1d(Vector2(_cloak_drag_pos.x, _cloak_drag_vel.x), cloak_target_drag.x, 6.4, 0.72, dt)
	var cdy := step_spring_1d(Vector2(_cloak_drag_pos.y, _cloak_drag_vel.y), cloak_target_drag.y, 5.8, 0.72, dt)
	_cloak_drag_pos = Vector2(clampf(cdx.x, -178.0, 56.0), clampf(cdy.x, -72.0, 50.0))
	_cloak_drag_vel = Vector2(cdx.y, cdy.y)

	# ==================== 进阶裙摆物理：实时双腿撑开 + 4层2节耦合摆链 ====================
	var raw_front_push := 0.0
	var raw_back_push := 0.0
	if p.bone_thigh1 and p.bone_shin1 and p.bone_foot1 and p.bone_thigh2 and p.bone_shin2 and p.bone_foot2:
		var skirt_origin: Vector2 = p.bone_skirt_root.position if p.bone_skirt_root else Vector2(0.0, -110.0)
		if not _skirt_rest_ready:
			var rk1: Vector2 = p.bone_thigh1.rest.origin + p.bone_shin1.rest.origin
			var rk2: Vector2 = p.bone_thigh2.rest.origin + p.bone_shin2.rest.origin
			var ra1: Vector2 = rk1 + p.bone_foot1.rest.origin
			var ra2: Vector2 = rk2 + p.bone_foot2.rest.origin
			var rp1 := rk1.lerp(ra1, 0.25) - skirt_origin
			var rp2 := rk2.lerp(ra2, 0.25) - skirt_origin
			var r_ang1 := atan2(rp1.x, maxf(rp1.y, 40.0))
			var r_ang2 := atan2(rp2.x, maxf(rp2.y, 40.0))
			_skirt_rest_back_ang = minf(r_ang1, r_ang2)
			_skirt_rest_front_ang = maxf(r_ang1, r_ang2)
			_skirt_rest_ready = true

		var k1: Vector2 = p.bone_thigh1.position + p.bone_shin1.position.rotated(p.bone_thigh1.rotation)
		var k2: Vector2 = p.bone_thigh2.position + p.bone_shin2.position.rotated(p.bone_thigh2.rotation)
		var a1: Vector2 = k1 + p.bone_foot1.position.rotated(p.bone_thigh1.rotation + p.bone_shin1.rotation)
		var a2: Vector2 = k2 + p.bone_foot2.position.rotated(p.bone_thigh2.rotation + p.bone_shin2.rotation)
		var p1 := k1.lerp(a1, 0.28) - skirt_origin
		var p2 := k2.lerp(a2, 0.28) - skirt_origin
		var ang1 := atan2(p1.x, maxf(p1.y, 40.0))
		var ang2 := atan2(p2.x, maxf(p2.y, 40.0))
		raw_front_push = clampf((maxf(ang1, ang2) - _skirt_rest_front_ang) * 1.05, 0.0, 0.64)
		raw_back_push = clampf((_skirt_rest_back_ang - minf(ang1, ang2)) * 0.95, 0.0, 0.54)

	var leg_k := 1.0 - exp(-24.0 * dt)
	_skirt_leg_front = lerpf(_skirt_leg_front, raw_front_push, leg_k)
	_skirt_leg_back = lerpf(_skirt_leg_back, raw_back_push, leg_k)

	var target_flare := clampf(_smooth_hip_vy * 0.00022, -0.06, 0.12)
	if not p.is_on_floor():
		if local_vy > 40.0:
			target_flare = clampf((local_vy - 40.0) / 680.0, 0.0, 1.0) * 0.34
		elif local_vy < -60.0:
			target_flare = clampf((local_vy + 60.0) / 920.0, -0.14, 0.0)
	if p._is_dashing:
		target_flare = maxf(target_flare, 0.14)
	_skirt_flare_state = step_spring_1d(_skirt_flare_state, target_flare, 7.2, 0.62, dt)
	_skirt_flare_state.x = clampf(_skirt_flare_state.x, -0.22, 0.44)

	var aero_ang := -atan(local_vx / 640.0) * 0.44
	var inertia_ang := clampf(-_smooth_accel.x * 0.000105 - _smooth_torso_omega * 0.018, -0.30, 0.30)
	var idle_breeze_ang := (-0.022 - _wind_gust * 0.042) + sin(_gust_time * 1.15) * 0.014 * _wind_gust
	var base_t1 := aero_ang + inertia_ang + idle_breeze_ang
	if p._is_dashing:
		base_t1 = minf(base_t1, -0.76)
	elif p._is_attacking and p._attack_kind == "dash_thrust":
		base_t1 = minf(base_t1, -0.52)

	var sk_aero_m := [1.12, 0.88, 1.04, 0.82]
	var sk_w1 := [8.2, 7.0, 6.2, 7.6]
	var sk_z1 := [0.64, 0.72, 0.66, 0.76]
	var sk_w2 := [5.8, 5.2, 4.4, 5.6]
	var sk_z2 := [0.48, 0.56, 0.46, 0.62]
	var sk_hem_trail := [1.18, 1.06, 1.24, 1.02]
	var sk_leg_m := [0.90, 0.96, 0.98, 1.04]

	for idx in range(4):
		var m: float = sk_aero_m[idx]
		var target1 := clampf(base_t1 * m, -0.95, 0.58)
		var st1 := step_spring_1d(Vector2(_skirt_ang1[idx], _skirt_vel1[idx]), target1, sk_w1[idx], sk_z1[idx], dt)
		var prev_v1 := _skirt_vel1[idx]
		_skirt_ang1[idx] = clampf(st1.x, -1.02, 0.68)
		_skirt_vel1[idx] = clampf(st1.y, -9.0, 9.0)

		var alpha1 := (_skirt_vel1[idx] - prev_v1) / maxf(dt, 0.008)
		var whip_bias := clampf(-alpha1 * 0.0075, -0.22, 0.22)
		var target2 := clampf(_skirt_ang1[idx] * sk_hem_trail[idx] + aero_ang * 0.16 * m + idle_breeze_ang * 0.6 + whip_bias, -1.12, 0.78)
		var st2 := step_spring_1d(Vector2(_skirt_ang2[idx], _skirt_vel2[idx]), target2, sk_w2[idx], sk_z2[idx], dt)
		_skirt_ang2[idx] = clampf(st2.x, -1.16, 0.82)
		_skirt_vel2[idx] = clampf(st2.y, -11.0, 11.0)

	if p.bone_skirt_root and p.bone_hip:
		var skirt_root_target := clampf(-p.bone_hip.rotation * 0.35 + _skirt_ang1[1] * 0.10, -0.18, 0.18)
		_spr_skirt_root = step_spring_1d(_spr_skirt_root, skirt_root_target, 9.5, 0.78, dt)
		p.bone_skirt_root.rotation = clampf(p.bone_skirt_root.rotation * 0.35 + _spr_skirt_root.x, -0.22, 0.22)

	var head_whip := clampf(_smooth_head_omega * 0.022 + _smooth_torso_omega * 0.016, -0.12, 0.16)
	var torso_whip := clampf(_smooth_torso_omega * 0.024, -0.10, 0.16)
	var gentle_breeze := (sin(_wind_phase * 0.55) * 0.018 + sin(_wind_phase * 0.95 + 1.1) * 0.008) * (0.45 + 0.75 * _wind_gust)
	var hair_target := clampf(run_norm * 0.16 + fall_norm * 0.14 + head_whip + gentle_breeze, -0.16, 0.30)
	var hair_back_target := clampf(run_norm * 0.20 + fall_norm * 0.18 + head_whip * 1.18 + gentle_breeze * 1.2, -0.16, 0.35)
	var hair_front_target := clampf(run_norm * 0.05 + fall_norm * 0.06 + head_whip * 0.42 + gentle_breeze * 0.4, -0.08, 0.11)
	var cloak_target := clampf(-0.055 + cloak_speed_norm * 0.11 + fall_norm * 0.13 + torso_whip + gentle_breeze * 0.85, -0.15, 0.31)
	if p._is_dashing:
		cloak_target = 0.30

	_spr_hair_side_back = step_spring_1d(_spr_hair_side_back, hair_target, 7.8, 0.73, dt)
	_spr_hair_back = step_spring_1d(_spr_hair_back, hair_back_target, 6.4, 0.75, dt)
	_spr_hair_side_front = step_spring_1d(_spr_hair_side_front, hair_front_target, 9.2, 0.84, dt)
	_spr_cloak_front = step_spring_1d(_spr_cloak_front, cloak_target, 6.4, 0.73, dt)
	_spr_cloak_back = step_spring_1d(_spr_cloak_back, cloak_target + 0.014, 5.6, 0.71, dt)

	if p.bone_hair_side_back:
		p.bone_hair_side_back.rotation = clampf(_spr_hair_side_back.x, -0.18, 0.32)
	if p.bone_hair_back:
		p.bone_hair_back.rotation = clampf(_spr_hair_back.x, -0.20, 0.38)
	if p.bone_hair_side_front:
		p.bone_hair_side_front.rotation = clampf(_spr_hair_side_front.x, -0.09, 0.12)
	if p.bone_cloak_front:
		p.bone_cloak_front.rotation = clampf(_spr_cloak_front.x, -0.16, 0.34)
	if p.bone_cloak_back:
		p.bone_cloak_back.rotation = clampf(_spr_cloak_back.x, -0.16, 0.36)

	var flutter_base := clampf(0.32 + _wind_gust * 0.52 + _wind_boost * 0.78 + absf(fall_norm) * 0.45, 0.28, 1.95)
	for item in _wind_mats:
		var mat: ShaderMaterial = item["mat"]
		var ds: float = item["drag_scale"]
		var bs: float = item["boost_scale"]
		var sk_idx: int = item["skirt_layer"]
		var drag_vec: Vector2 = _drag_pos * ds
		if item["is_cloak"]:
			drag_vec = _cloak_drag_pos
		if sk_idx >= 0:
			var lm: float = sk_leg_m[sk_idx]
			var layer_flutter := flutter_base * (1.08 if sk_idx == 0 else (0.78 if sk_idx == 3 else 0.96))
			mat.set_shader_parameter("skirt_mode", 1.0)
			mat.set_shader_parameter("skirt_length", 410.0)
			mat.set_shader_parameter("skirt_swing", Vector2(_skirt_ang1[sk_idx], _skirt_ang2[sk_idx]))
			mat.set_shader_parameter("skirt_leg_spread", Vector2(_skirt_leg_back * lm, _skirt_leg_front * lm))
			mat.set_shader_parameter("skirt_flare", _skirt_flare_state.x * (1.12 if sk_idx == 0 else 0.92))
			mat.set_shader_parameter("skirt_flutter", layer_flutter)
			mat.set_shader_parameter("ruffle_strength", float(item["base_ruffle"]))
			mat.set_shader_parameter("strength", float(item["base_strength"]))
		else:
			mat.set_shader_parameter("strength", item["base_strength"] * (0.65 + 0.35 * _wind_gust + _wind_boost * bs))
			mat.set_shader_parameter("drag_offset", drag_vec)
		mat.set_shader_parameter("wind_phase", _wind_phase)
