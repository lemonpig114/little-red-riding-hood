extends RefCounted

## 生物力学双手挥剑动力链解算器（Proximal-to-Distal Kinetic Chain + 残心过冲缓冲 + 连击无缝接续）
## 向右为角色局部正向，Vector4 四个分量依次为：
##   x = 大臂方向, y = 肘部屈曲, z = 剑柄相对竖直方向的转角, w = 躯干前倾（均在镜像前骨架空间定义）

const CONTACT := {
	"slash_1": 0.056,
	"slash_2": 0.058,
	"dash_thrust": 0.036,
	"charged_finisher": 0.105,
}
const EXTRA_WINDUP := 0.033

const HIGH := Vector4(-1.08, -0.90, -1.08, -0.22)
const LOW := Vector4(1.22, -0.54, 2.64, 0.49)
const GUARD := Vector4(1.20, -1.04, 1.94, 0.11)


static func _get_keyframes(kind: String) -> Dictionary:
	var windup := HIGH
	var strike := Vector4(0.14, -0.37, 1.85, 0.41)
	var follow := LOW
	var release := 0.102
	match kind:
		"slash_2":
			windup = LOW
			strike = Vector4(0.56, -0.38, 1.37, 0.42)
			follow = Vector4(-1.04, -0.67, -0.78, -0.15)
			release = 0.104
		"charged_finisher":
			windup = Vector4(-1.16, -0.86, -1.18, -0.26)
			strike = Vector4(0.26, -0.31, 1.98, 0.48)
			follow = Vector4(1.16, -0.49, 2.74, 0.57)
			release = 0.120
		"dash_thrust":
			windup = Vector4(1.42, -1.48, 1.42, 0.34)
			strike = Vector4(0.19, -0.24, PI * 0.5, 0.50)
			follow = Vector4(0.41, -0.31, 1.63, 0.38)
			release = 0.094
	return {
		"windup": windup,
		"strike": strike,
		"follow": follow,
		"release": release,
	}


## 单关节通道在给定有效时间下的连续 C1 轨迹（含起手蓄势微收、命中峰值角速度、斩透惯性微过冲与残心回稳）
static func _eval_channel(
	t_eff: float,
	contact: float,
	release: float,
	w0: float,
	st: float,
	fl: float,
	gd: float,
	entry_v: float,
	use_entry: bool,
	overshoot_gain: float,
	settle_delay: float
) -> float:
	var total_windup := maxf(contact + EXTRA_WINDUP, 0.045)
	var elapsed := t_eff - contact
	if elapsed < 0.0:
		var u := clampf(1.0 + elapsed / total_windup, 0.0, 1.0)
		var start_v := entry_v if use_entry else w0
		# 前 30% 先向蓄力顶点微收蓄劲（Anticipation Coil），随后平方加速爆发甩向命中点
		var coil_target := w0 + (w0 - st) * 0.045
		if use_entry:
			var coil_blend := smoothstep(0.0, 0.42, u)
			var base_w := lerpf(start_v, coil_target, coil_blend)
			var accel := u * u * (2.25 - 1.25 * u)
			return lerpf(base_w, st, accel * accel)
		else:
			var pre_coil := sin(clampf(u / 0.34, 0.0, 1.0) * PI) * (w0 - st) * 0.038
			var drive := pow(u, 2.15)
			return lerpf(w0 + pre_coil, st, drive)

	# 命中后斩透主段：保持命中瞬间的高角速度顺势切入 follow，并在末端产生克制的真实惯性过冲
	if elapsed < release:
		var u := clampf(elapsed / release, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 2.25)
		var over_arch := sin(u * PI) * (fl - st) * overshoot_gain * u
		return lerpf(st, fl, ease_out) + over_arch

	# 斩透末段至残心架势：先消化微小余势过冲，再分关节错时柔和回收到戒备姿态（Zanshin）
	var post := elapsed - release
	var over_decay := exp(-post * 24.0) * (fl - st) * (overshoot_gain * 0.38)
	var settle_t := smoothstep(settle_delay, settle_delay + 0.195, post)
	return lerpf(fl + over_decay, gd, settle_t)


static func sample(kind: String, time: float) -> Vector4:
	return sample_chain(kind, time, Vector4.ZERO, false)["pose"]


## 完整动力链采样：腰胯躯干先动 -> 肩大臂发力 -> 前臂展开 -> 手腕与剑尖最后鞭梢加速穿过命中点
static func sample_chain(kind: String, time: float, entry_pose: Vector4 = Vector4.ZERO, use_entry: bool = false) -> Dictionary:
	var contact: float = CONTACT.get(kind, 0.056)
	var kf := _get_keyframes(kind)
	var windup: Vector4 = kf["windup"]
	var strike: Vector4 = kf["strike"]
	var follow: Vector4 = kf["follow"]
	var release: float = kf["release"]

	# 近端到远端错时传导（Proximal-to-Distal Whip）：
	# 躯干领先 +15ms -> 肩部 +5ms -> 肘部 0ms -> 剑刃在蓄力期微滞后蓄腕、命中瞬间高速追平鞭击！
	var contact_focus := exp(-pow((time - contact) / 0.026, 2.0))
	var wrist_lag := -0.009 * (1.0 - contact_focus)

	var torso_w := _eval_channel(
		time + 0.015, contact, release,
		windup.w, strike.w, follow.w, GUARD.w,
		entry_pose.w, use_entry, 0.045, 0.008
	)
	var shoulder_x := _eval_channel(
		time + 0.005, contact, release,
		windup.x, strike.x, follow.x, GUARD.x,
		entry_pose.x, use_entry, 0.060, 0.016
	)
	var elbow_y := _eval_channel(
		time, contact, release,
		windup.y, strike.y, follow.y, GUARD.y,
		entry_pose.y, use_entry, 0.050, 0.022
	)
	var blade_z := _eval_channel(
		time + wrist_lag, contact, release,
		windup.z, strike.z, follow.z, GUARD.z,
		entry_pose.z, use_entry, 0.075, 0.032
	)

	var pose := Vector4(shoulder_x, elbow_y, blade_z, torso_w)

	# 头部稳定凝视：颈部滞后于躯干 18ms，保持视线平视锁敌，并在斩击发力点带极克制的收颌发力感
	var lagged_torso := _eval_channel(
		time - 0.016, contact, release,
		windup.w, strike.w, follow.w, GUARD.w,
		entry_pose.w, use_entry, 0.030, 0.018
	)
	var effort_tuck := 0.032 * contact_focus
	var head_rot := -lagged_torso * 0.84 + effort_tuck

	# 胸腔（Torso 局部原点）随呼吸/蓄力提胸后收、随斩击沉肩压肋（rig 像素空间，乘 0.24 后约 1~1.8px 立体纵深）
	var torso_shift := Vector2(
		clampf(torso_w * 14.0, -5.0, 8.5),
		clampf(absf(torso_w) * 11.0 - maxf(-torso_w, 0.0) * 16.0, -5.5, 6.5)
	)

	return {
		"pose": pose,
		"head_rot": head_rot,
		"torso_shift": torso_shift,
	}


## 同一套两骨余弦定理解算器支持前膝与后肘（目标位于父骨局部空间，末端可包含掌心/踝心偏移）
static func solve_joint(upper: Bone2D, lower: Bone2D, end: Vector2, target: Vector2, bend: float) -> Vector2:
	var span := target - upper.position
	var first := lower.position.length()
	var second := end.length()
	var span_len := maxf(span.length(), 0.001)
	var reach := clampf(span_len, absf(first - second) + 2.0, first + second - 1.5)
	var cosine := (first * first + reach * reach - second * second) / (2.0 * first * reach)
	var angle := span.angle() + bend * acos(clampf(cosine, -1.0, 1.0))
	var elbow := Vector2.from_angle(angle) * first
	var forearm := (span / span_len) * reach - elbow
	var upper_rotation := angle - lower.position.angle()
	var lower_rotation := forearm.angle() - end.angle() - upper_rotation
	return Vector2(wrapf(upper_rotation, -PI, PI), wrapf(lower_rotation, -PI, PI))
