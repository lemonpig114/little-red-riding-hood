extends RefCounted

# 共享命中时刻。向右为角色局部正向，四个分量依次为大臂方向、肘部屈曲、
# 剑柄相对竖直方向的转角、躯干前倾。弧度均在镜像前的骨架空间定义。
const CONTACT := {"slash_1": 0.056, "slash_2": 0.058, "dash_thrust": 0.036, "charged_finisher": 0.105}
const HIGH := Vector4(-1.06, -0.88, -1.05, -0.21)
const LOW := Vector4(1.21, -0.55, 2.63, 0.49)
const GUARD := Vector4(1.23, -1.06, 1.95, 0.12)


static func sample(kind: String, time: float) -> Vector4:
	var contact: float = CONTACT[kind]
	var windup := HIGH
	var strike := Vector4(0.14, -0.38, 1.85, 0.40)
	var follow := LOW
	match kind:
		"slash_2":
			windup = LOW
			strike = Vector4(0.57, -0.39, 1.37, 0.42)
			follow = Vector4(-1.03, -0.68, -0.76, -0.14)
		"charged_finisher":
			strike = Vector4(0.26, -0.32, 1.98, 0.47)
			follow = Vector4(1.15, -0.50, 2.72, 0.56)
		"dash_thrust":
			windup = Vector4(1.42, -1.48, 1.42, 0.34)
			strike = Vector4(0.19, -0.25, PI * 0.5, 0.49)
			follow = Vector4(0.40, -0.32, 1.62, 0.38)

	# 刃口通过命中点时保留角速度。命中两侧的缓动只在起手和末端减速。
	var elapsed := time - contact
	if elapsed < 0.0:
		var t := clampf(1.0 + elapsed / minf(contact - 0.005, 0.09), 0.0, 1.0)
		return windup.lerp(strike, t * t)
	var release := 0.115 if kind == "charged_finisher" else 0.097
	var t := clampf(elapsed / release, 0.0, 1.0)
	var through := strike.lerp(follow, t * (2.0 - t))
	return through.lerp(GUARD, smoothstep(release + 0.025, release + 0.19, elapsed))


# 同一套两骨求解支持前膝和后肘。目标在父骨局部空间，末端可包含掌心偏移。
static func solve_joint(upper: Bone2D, lower: Bone2D, end: Vector2, target: Vector2, bend: float) -> Vector2:
	var span := target - upper.position
	var first := lower.position.length()
	var second := end.length()
	var reach := clampf(span.length(), absf(first - second) + 2.0, first + second - 2.0)
	var cosine := (first * first + reach * reach - second * second) / (2.0 * first * reach)
	var angle := span.angle() + bend * acos(clampf(cosine, -1.0, 1.0))
	var elbow := Vector2.from_angle(angle) * first
	var forearm := span.normalized() * reach - elbow
	var upper_rotation := angle - lower.position.angle()
	var lower_rotation := forearm.angle() - end.angle() - upper_rotation
	return Vector2(wrapf(upper_rotation, -PI, PI), wrapf(lower_rotation, -PI, PI))
