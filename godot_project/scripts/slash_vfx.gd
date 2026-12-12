extends Node2D
class_name SlashVFX

## 《终焉的莉莉》暗黑童话深邃「黑红」战斗特效 × 4 阶错层参差消散时序
## 消散时序分层：
##   第1阶(最快 1.45x~1.60x): 外刃极锐亮锋 / 穿刺星芒 / 高速针芒火花 —— 干脆利落瞬间收锋
##   第2阶(中速 1.00x~1.10x): 浓稠血红主弯月弧 / 主穿刺矛尖 —— 主体轨迹清晰有力
##   第3阶(滞后 0.65x~0.72x): 漆黑血雾水墨底弧 / 暗墨烟团 —— 刀光散尽后仍留一缕黑红断墨残痕
##   第4阶(最晚 0.50s~0.88s): 深绯红残瓣与缓飘暗红余烬星点 —— 在空气中悠悠飘散的凄美余韵

const SLASH_SHADER := preload("res://shaders/dagger_slash.gdshader")
const THRUST_SHADER := preload("res://shaders/dagger_thrust.gdshader")
const VIOLET_SHADER := preload("res://shaders/violet_slash.gdshader")
var violet_slash := false
const SLASH_DISTORT_SHADER := preload("res://shaders/slash_distort.gdshader")

static var active_style_mode: int = 0
static var _light_tex: GradientTexture2D = null
static var _white_tex: ImageTexture = null

var _duration: float = 0.28
var _elapsed: float = 0.0
var _mat_entries: Array[Dictionary] = []
var _light: PointLight2D = null
var _light_base_energy: float = 0.68

var _arc_rim_traces: Array[Dictionary] = []
var _shock_rings: Array[Dictionary] = []
var _thrust_ribbons: Array[Dictionary] = []
var _star_flares: Array[Dictionary] = []
var _charge_ring: Dictionary = {}
var _charge_hk_white: bool = false
var _particles: Array[Dictionary] = []
var _windup := 1.0
var _thrust_length := 0.0
var _hk_clean_mode: bool = false
var _hk_streaks: Array[Dictionary] = []


static func _get_white_texture() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color(1.0, 1.0, 1.0, 1.0))
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex


static func _get_light_texture() -> GradientTexture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
		g.colors = PackedColorArray([
			Color(0.95, 0.20, 0.26, 0.82),
			Color(0.62, 0.04, 0.08, 0.36),
			Color(0.0, 0.0, 0.0, 0.0),
		])
		_light_tex = GradientTexture2D.new()
		_light_tex.gradient = g
		_light_tex.fill = GradientTexture2D.FILL_RADIAL
		_light_tex.fill_from = Vector2(0.5, 0.5)
		_light_tex.fill_to = Vector2(0.5, 0.0)
		_light_tex.width = 128
		_light_tex.height = 128
	return _light_tex


## 1. 深邃黑红弯月挥砍弧光（1段轻快单细弧；2段宽大错时双层反撩）
func setup_arc_slash(
	facing: int,
	rx: float = 152.0,
	ry: float = 92.0,
	thickness: float = 52.0,
	start_deg: float = -114.0,
	end_deg: float = 54.0,
	tilt_deg: float = 0.0,
	duration: float = 0.26,
	intensity: float = 1.05,
	with_secondary_arc: bool = false,
	particle_count: int = 16
) -> void:
	_duration = maxf(duration, 0.14)
	scale.x = float(facing)
	rotation = deg_to_rad(tilt_deg) * float(facing)
	z_index = 46

	var start_rad := deg_to_rad(start_deg)
	var end_rad := deg_to_rad(end_deg)

	# 第3阶(微滞后 0.84x)：克制漆黑水墨底弧（收窄外扩与残留时间，挥空干脆利落绝不花哨！）
	_add_arc_layer(rx * 1.035, ry * 1.035, thickness * 1.24, start_rad, end_rad, 0, intensity * 0.98, 0.84, 0.012, 34)
	# 第2阶(中速 1.12x)：深邃黑红主弯月弧
	_add_arc_layer(rx, ry, thickness, start_rad, end_rad, 1, intensity, 1.12, 0.0, 38)

	# 伴生错时副细弧（2段/空斩使用：延后 24ms 追随并更快收锋，拉开参差节奏！）
	if with_secondary_arc:
		var span := end_rad - start_rad
		_add_arc_layer(
			rx * 0.84,
			ry * 0.84,
			thickness * 0.44,
			start_rad + span * 0.08,
			end_rad + span * 0.06,
			1,
			intensity * 0.94,
			1.24,
			0.024,
			32
		)

	# 第1阶(最快 1.52x)：极细两端收尖亮红锋线（最先闪耀、最先干脆收束！）
	_arc_rim_traces.append({
		"rx": rx * 1.012,
		"ry": ry * 1.012,
		"start_rad": start_rad,
		"end_rad": end_rad,
		"width": clampf(thickness * 0.055, 2.0, 3.8),
		"offset": Vector2.ZERO,
		"rot": 0.0,
		"speed": 1.52,
		"delay": 0.0,
	})

	var mid_rad := (start_rad + end_rad) * 0.5
	var mid_pt := Vector2(cos(mid_rad) * rx * 0.88, sin(mid_rad) * ry * 0.88)
	_attach_light(mid_pt, 0.36, 1.65)
	if particle_count > 0:
		_spawn_arc_particles(rx, ry, start_rad, end_rad, particle_count, 0.82)


## 2. 深邃黑红匕首高速刺击 / 穿刺气浪特效（4 阶错时破空消散）
func setup_dagger_thrust(
	facing: int,
	length: float = 272.0,
	cone_width: float = 84.0,
	tilt_deg: float = 0.0,
	duration: float = 0.34,
	intensity: float = 1.15,
	is_heavy: bool = false,
	particle_count: int = 22
) -> void:
	_duration = maxf(duration, 0.16)
	scale.x = float(facing)
	rotation = deg_to_rad(tilt_deg) * float(facing)
	z_index = 47

	# 第3阶(慢消散 0.66x)：外层厚重漆黑血雾破空气浪锥（滞后断墨飘散！）
	_add_thrust_layer(length * 1.06, cone_width * 1.58, 0, intensity * 1.05, 0.66, 0.022, 28)
	# 第2阶(中速 1.05x)：主黑红螺旋穿刺矛尖
	_add_thrust_layer(length, cone_width * 1.14, 1, intensity, 1.05, 0.0, 32)
	# 第1阶(快收束 1.42x)：重刺击内芯极速穿刺锋芒
	if is_heavy:
		_add_thrust_layer(length * 1.14, cone_width * 0.54, 1, intensity * 1.06, 1.42, 0.0, 28)

	# 双层立体破空环：明确错时绽放、错时消散（第1环快散，第2环滞后慢散！）
	_shock_rings.append({
		"pos": Vector2(length * 0.08, 0.0),
		"rx_start": 5.0,
		"rx_end": 22.0 if not is_heavy else 30.0,
		"ry_start": 16.0,
		"ry_end": cone_width * (0.76 if not is_heavy else 0.92),
		"delay": 0.0,
		"speed": 1.32,
		"thick": 5.4 if not is_heavy else 6.8,
	})
	_shock_rings.append({
		"pos": Vector2(length * 0.38, 0.0),
		"rx_start": 4.0,
		"rx_end": 16.0 if not is_heavy else 24.0,
		"ry_start": 12.0,
		"ry_end": cone_width * (0.54 if not is_heavy else 0.68),
		"delay": 0.065,
		"speed": 0.88,
		"thick": 3.8 if not is_heavy else 4.8,
	})

	# 内部错落收尖撕裂气丝（各自不同消散速度）
	_thrust_ribbons.append({
		"x_start": 0.04, "x_end": 0.72, "length": length,
		"belly_y": -cone_width * 0.28, "start_y": -cone_width * 0.08,
		"width": 2.2, "phase": 0.2, "speed": 1.48, "delay": 0.0,
	})
	_thrust_ribbons.append({
		"x_start": 0.16, "x_end": 0.90, "length": length,
		"belly_y": cone_width * 0.24, "start_y": cone_width * 0.06,
		"width": 2.0, "phase": 2.1, "speed": 1.18, "delay": 0.025,
	})
	_thrust_ribbons.append({
		"x_start": 0.28, "x_end": 0.98, "length": length,
		"belly_y": -cone_width * 0.14, "start_y": cone_width * 0.05,
		"width": 1.6, "phase": 4.0, "speed": 0.95, "delay": 0.045,
	})

	# 第1阶(最快 1.55x)：刺尖爆发十字星芒
	_star_flares.append({
		"pos": Vector2(length * 0.88, 0.0),
		"r_main": 46.0 if not is_heavy else 64.0,
		"r_cross": 22.0 if not is_heavy else 32.0,
		"delay": 0.02,
		"speed": 1.55,
	})

	_attach_light(Vector2(length * 0.52, 0.0), 0.76 if is_heavy else 0.62, 2.3)
	_spawn_thrust_particles(length, cone_width, particle_count, is_heavy)


## 3. 第4段高举蓄力时的聚能坍缩闪光（支持原版黑红与空洞骑士纯白！）
func setup_charge_flash(facing: int, duration: float = 0.165, is_hk_white: bool = false) -> void:
	_duration = maxf(duration, 0.08)
	_charge_hk_white = is_hk_white
	_hk_clean_mode = is_hk_white
	scale.x = float(facing)
	z_index = 49
	_charge_ring = {
		"r_start": 68.0 if is_hk_white else 76.0,
		"r_end": 6.0,
	}
	if not is_hk_white:
		_star_flares.append({
			"pos": Vector2.ZERO,
			"r_main": 56.0,
			"r_cross": 42.0,
			"delay": 0.0,
			"speed": 1.15,
		})
		_attach_light(Vector2.ZERO, 0.72, 1.8)


## 4. 第4段提纯版巨型黑红处决终结斩（干净磅礴不杂乱！告别重叠副弧、X线与几何尖刺）
## 核心构图：一道覆天盖地的巨型满月黑红主大弧（3阶错时消散）+ 单点亮红星芒 + 4阶长余韵黑墨血瓣余烬风暴！
## （贴地黑红震荡气浪与碎石由 GroundDustVFX.setup_finisher_slam 独立在地面层绽放，空间错开极其通透！）
func setup_finisher_execution(
	facing: int,
	_ground_y_local: float = 122.0,
	duration: float = 0.54,
	intensity: float = 1.24
) -> void:
	_duration = maxf(duration, 0.28)
	scale.x = float(facing)
	z_index = 48

	var rx := 254.0
	var ry := 202.0
	var thickness := 114.0
	var s1 := deg_to_rad(-146.0)
	var e1 := deg_to_rad(68.0)

	# 第3阶(大幅滞后 0.62x)：极宽厚重漆黑夜墨血雾底弧（主满月散去后，黑红水墨残弧仍在空中悠悠断墨！）
	_add_arc_layer(rx * 1.11, ry * 1.11, thickness * 1.56, s1, e1, 0, intensity * 1.08, 0.62, 0.028, 52)
	# 第2阶(中速 1.02x)：覆天盖地巨型浓稠血红满月主弧（唯一主角弧，干净霸气到极致！）
	_add_arc_layer(rx, ry, thickness, s1, e1, 1, intensity, 1.02, 0.0, 56)
	# 内缘极克制的暗墨余浪薄弧（略滞后 0.80x 增强厚重刀风层次，绝不交叉打架！）
	_add_arc_layer(rx * 0.88, ry * 0.88, thickness * 0.42, s1 + 0.14, e1 + 0.06, 0, intensity * 0.90, 0.78, 0.045, 42)

	# 第1阶(最快 1.58x)：最外沿两端极尖亮红锋线（最先一闪即收，极致锋锐！）
	_arc_rim_traces.append({
		"rx": rx * 1.015,
		"ry": ry * 1.015,
		"start_rad": s1,
		"end_rad": e1,
		"width": 5.2,
		"offset": Vector2.ZERO,
		"rot": 0.0,
		"speed": 1.58,
		"delay": 0.0,
	})

	# 锋芒中心单点干脆星芒（第1阶快散，不遮挡大弧！）
	var focus_pt := Vector2(rx * 0.84, 16.0)
	_star_flares.append({
		"pos": focus_pt,
		"r_main": 88.0,
		"r_cross": 46.0,
		"delay": 0.02,
		"speed": 1.65,
	})

	_attach_light(focus_pt, 0.78, 2.8)
	# 蓄力满月处决：保留 22 颗凝练墨滴与血瓣，大招磅礴但绝不糊屏幕！
	_spawn_arc_particles(rx, ry, s1, e1, 22, 1.15)


## 5. 减淡通透白刃水墨剑光 + 持续渐淡空气折射扭曲（白刃清透、与敌人爆血形成极致反差！）
func setup_hk_arc_slash(
	facing: int,
	rx: float = 232.0,
	ry: float = 122.0,
	thickness: float = 76.0,
	start_deg: float = -120.0,
	end_deg: float = 58.0,
	tilt_deg: float = 0.0,
	duration: float = 0.155,
	is_heavy: bool = false
) -> void:
	_hk_clean_mode = true
	_duration = maxf(duration, 0.12)
	scale.x = float(facing)
	rotation = deg_to_rad(tilt_deg) * float(facing)
	z_index = 46

	var start_rad := deg_to_rad(start_deg)
	var end_rad := deg_to_rad(end_deg)

	if violet_slash:
		_add_violet_arc(rx, ry, thickness * 1.22, start_rad, end_rad)
		return

	# 折射持续到水墨笔锋散去之后。
	_add_screen_distort_arc(rx * 1.09, ry * 1.12, thickness * 1.78,
		start_rad, end_rad, 0.063 if is_heavy else 0.046, 0.56)
	_add_ink_arc(rx, ry, thickness, start_rad, end_rad, is_heavy)

	# 外刃 1 条极细清冷亮白锋线（一闪即收）
	_hk_streaks.append({
		"rx": rx * 1.015,
		"ry": ry * 1.015,
		"start_rad": start_rad,
		"end_rad": end_rad,
		"width": 2.8 if is_heavy else 1.9,
		"speed": 1.48,
	})


func setup_hk_dash_slash(facing: int, reach: float, duration: float) -> void:
	_hk_clean_mode = true
	_duration = duration
	_thrust_length = reach
	scale.x = float(facing)
	z_index = 47
	if violet_slash:
		_add_violet_arc(reach, 104.0, 64.0, -0.72, 0.72)
	else:
		_add_screen_distort_arc(reach * 1.08, 132.0, 138.0, -0.64, 0.64, 0.046, 0.58)
		_add_ink_arc(reach, 104.0, 74.0, -0.60, 0.60, false)


func _add_ink_arc(rx: float, ry: float, width: float, start: float, end: float, heavy: bool) -> void:
	for layer in range(2):
		var factor := 1.03 if layer == 0 else 1.0
		var mat := _add_arc_layer(rx * factor, ry * factor, width, start, end, layer, 0.89, 1.10, 0.0, 56)
		mat.set_shader_parameter("white_blade_mix", 1.0)
		mat.set_shader_parameter("opacity_scale", (0.31 if layer == 0 else 0.61) * (1.12 if heavy else 1.0))
		mat.set_shader_parameter("center_hollow", 0.76)


func _add_violet_arc(rx: float, ry: float, width: float, start: float, end: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = VIOLET_SHADER
	var arc := _build_arc_mesh(rx, ry, width, start, end, 64)
	arc.material = mat
	add_child(arc)
	_mat_entries.append({"mat": mat, "speed": 1.0, "delay": 0.0})


func _draw_thrust(progress: float) -> void:
	var fade := pow(1.0 - progress, 1.6) * _windup
	if fade < 0.02:
		return
	var head := _thrust_length * lerpf(0.10 + 0.83 * _windup, 1.06, smoothstep(0.0, 0.56, progress))
	var tail := _thrust_length * lerpf(0.09, 0.92, progress)
	var ridge := lerpf(tail, head, 0.66)
	var tint := Color(1.0, 0.44, 0.80) if violet_slash else Color(0.83, 0.89, 1.0)
	# The thrust grows along the blade axis. Two fine silver trails peel away.
	for i in range(3):
		var radius := (12.0 if i == 0 else (5.0 if i == 1 else 1.8)) * fade
		var alpha := (0.14 if i == 0 else (0.36 if i == 1 else 0.94)) * fade
		draw_colored_polygon(PackedVector2Array([
			Vector2(tail, 0.0), Vector2(ridge, -radius),
			Vector2(head, 0.0), Vector2(ridge, radius),
		]), Color(tint, alpha))
	for side: float in [-1.0, 1.0]:
		var lift := side * (19.0 + 31.0 * progress)
		var edge := PackedVector2Array()
		for j in range(15):
			var t := j / 14.0
			var y := lift * (1.0 - t * t) * (0.48 + t)
			edge.append(Vector2(lerpf(tail, head, t), y))
		draw_polyline(edge, Color(tint, 0.52 * fade), 1.35, true)


func _add_screen_distort_arc(
	rx: float, ry: float, thickness: float,
	start_rad: float, end_rad: float,
	strength: float, speed: float
) -> void:
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bbc)

	var dmat := ShaderMaterial.new()
	dmat.shader = SLASH_DISTORT_SHADER
	dmat.set_shader_parameter("progress", 0.0)
	dmat.set_shader_parameter("sweep_dir", 1.0)
	dmat.set_shader_parameter("distort_strength", strength)
	var dpoly := _build_arc_mesh(rx, ry, thickness, start_rad, end_rad, 36)
	dpoly.material = dmat
	add_child(dpoly)
	_mat_entries.append({"mat": dmat, "speed": speed, "delay": 0.0})


func _attach_light(pos: Vector2, energy: float, tex_scale: float) -> void:
	_light = PointLight2D.new()
	_light.texture = _get_light_texture()
	_light.color = Color(0.95, 0.10, 0.16, 1.0)
	_light_base_energy = energy
	_light.energy = _light_base_energy
	_light.texture_scale = tex_scale
	_light.position = pos
	add_child(_light)


func _add_arc_layer(
	rx: float, ry: float, thickness: float,
	start_rad: float, end_rad: float,
	layer_mode: int, intensity: float,
	speed: float, delay: float, segments: int
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SLASH_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("layer_mode", layer_mode)
	mat.set_shader_parameter("style_mode", active_style_mode)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("sweep_dir", 1.0)
	var poly := _build_arc_mesh(rx, ry, thickness, start_rad, end_rad, segments)
	poly.material = mat
	add_child(poly)
	_mat_entries.append({"mat": mat, "speed": speed, "delay": delay})
	return mat


func _add_thrust_layer(
	length: float, cone_width: float,
	layer_mode: int, intensity: float,
	speed: float, delay: float, segments: int
) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = THRUST_SHADER
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("layer_mode", layer_mode)
	mat.set_shader_parameter("style_mode", active_style_mode)
	mat.set_shader_parameter("intensity", intensity)
	var poly := _build_thrust_cone_mesh(length, cone_width, segments)
	poly.material = mat
	add_child(poly)
	_mat_entries.append({"mat": mat, "speed": speed, "delay": delay})


func _build_arc_mesh(rx: float, ry: float, thickness: float, start_rad: float, end_rad: float, segments: int) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tris: Array = []

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var ang := lerpf(start_rad, end_rad, t)
		var ca := cos(ang)
		var sa := sin(ang)
		var outer := Vector2(ca * rx, sa * ry)
		var inward := Vector2(-ca / maxf(rx, 1.0), -sa / maxf(ry, 1.0)).normalized()

		var w_prof := pow(maxf(0.0, sin(t * PI)), 0.58)
		var front_bias := lerpf(0.60, 1.14, smoothstep(0.0, 0.70, t))
		var local_thick := maxf(thickness * w_prof * front_bias, 2.0)
		var inner := outer + inward * local_thick

		pts.append(inner)
		uvs.append(Vector2(t, 0.0))
		pts.append(outer)
		uvs.append(Vector2(t, 1.0))

	for i in range(segments):
		var b := i * 2
		tris.append(PackedInt32Array([b, b + 1, b + 3]))
		tris.append(PackedInt32Array([b, b + 3, b + 2]))

	poly.texture = _get_white_texture()
	poly.polygon = pts
	poly.uv = uvs
	poly.polygons = tris
	return poly


func _build_thrust_cone_mesh(length: float, max_width: float, segments: int) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tris: Array = []

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var x := lerpf(-16.0, length, t)
		var back_curve := lerpf(0.42, 1.0, smoothstep(0.0, 0.24, t))
		var front_curve := pow(maxf(1.0 - t, 0.0001), 0.70)
		var half_w := maxf(max_width * 0.5 * back_curve * front_curve, 1.2)

		pts.append(Vector2(x, -half_w))
		uvs.append(Vector2(t, 0.0))
		pts.append(Vector2(x, half_w))
		uvs.append(Vector2(t, 1.0))

	for i in range(segments):
		var b := i * 2
		tris.append(PackedInt32Array([b, b + 1, b + 3]))
		tris.append(PackedInt32Array([b, b + 3, b + 2]))

	poly.texture = _get_white_texture()
	poly.polygon = pts
	poly.uv = uvs
	poly.polygons = tris
	return poly


## 4 档参差寿命粒子：0=极速针芒火花(最短), 1=膨胀黑墨烟团(中速), 2=旋落深红花瓣(中长), 3=闪烁慢飘暗红余烬(最长!)
func _spawn_arc_particles(rx: float, ry: float, start_rad: float, end_rad: float, count: int, life_scale: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var sweep_sign := 1.0 if end_rad >= start_rad else -1.0
	for i in range(count):
		var t := rng.randf_range(0.14, 0.96)
		var ang := lerpf(start_rad, end_rad, t)
		var ca := cos(ang)
		var sa := sin(ang)
		var pos := Vector2(ca * rx, sa * ry) * rng.randf_range(0.72, 1.06)
		var tangent := Vector2(-sa * rx, ca * ry).normalized() * sweep_sign
		var outward := Vector2(ca, sa).normalized()
		var dir := (tangent * 0.74 + outward * 0.36 + Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22))).normalized()
		var kind := i % 4
		var spd := 0.0
		var life := 0.24
		var p_len := 12.0
		var p_w := 4.0
		var spawn_delay := 0.0
		if kind == 0:
			# 第1阶：高速亮红火花（最快消散）
			spd = rng.randf_range(260.0, 520.0)
			life = rng.randf_range(0.14, 0.24)
			p_len = rng.randf_range(18.0, 42.0)
			p_w = rng.randf_range(1.4, 2.5)
		elif kind == 1:
			# 第3阶：漆黑水墨烟团（微滞后生成、缓缓膨胀上浮）
			spawn_delay = rng.randf_range(0.01, 0.06)
			spd = rng.randf_range(45.0, 140.0)
			life = rng.randf_range(0.32, 0.56) * life_scale
			p_len = rng.randf_range(14.0, 28.0) # 最终膨胀半径
			p_w = rng.randf_range(5.0, 10.0)    # 初始半径
		elif kind == 2:
			# 第4阶A：深绯红花瓣（旋落消散）
			spawn_delay = rng.randf_range(0.02, 0.08)
			spd = rng.randf_range(85.0, 230.0)
			life = rng.randf_range(0.40, 0.68) * life_scale
			p_len = rng.randf_range(6.0, 11.5)
			p_w = rng.randf_range(4.0, 7.2)
		else:
			# 第4阶B：最晚熄灭的暗红星点余烬（在斩痕空间悠悠漂浮闪烁！）
			spawn_delay = rng.randf_range(0.03, 0.10)
			spd = rng.randf_range(35.0, 115.0)
			life = rng.randf_range(0.52, 0.86) * life_scale
			p_len = rng.randf_range(2.2, 4.4)
			p_w = rng.randf_range(0.0, TAU) # 闪烁相位

		_particles.append({
			"kind": kind,
			"pos": pos,
			"vel": dir * spd,
			"age": -spawn_delay,
			"life": life,
			"len": p_len,
			"width": p_w,
			"rot": rng.randf_range(0.0, TAU),
			"rot_vel": rng.randf_range(-10.0, 10.0),
			"color": _particle_color(kind),
		})


func _spawn_thrust_particles(length: float, cone_width: float, count: int, is_heavy: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var life_scale := 1.18 if is_heavy else 1.0
	for i in range(count):
		var t := rng.randf_range(0.10, 0.96)
		var spread_y := cone_width * 0.44 * (1.0 - t * 0.62)
		var pos := Vector2(t * length, rng.randf_range(-spread_y, spread_y))
		var kind := i % 4
		var ang := rng.randf_range(-0.28, 0.28)
		var spd := 0.0
		var life := 0.24
		var p_len := 12.0
		var p_w := 4.0
		var spawn_delay := 0.0
		if kind == 0:
			spd = rng.randf_range(360.0, 740.0 if is_heavy else 540.0)
			life = rng.randf_range(0.14, 0.23)
			p_len = rng.randf_range(24.0, 52.0)
			p_w = rng.randf_range(1.4, 2.5)
		elif kind == 1:
			spawn_delay = rng.randf_range(0.01, 0.05)
			spd = rng.randf_range(70.0, 180.0)
			life = rng.randf_range(0.32, 0.54) * life_scale
			p_len = rng.randf_range(14.0, 26.0)
			p_w = rng.randf_range(5.0, 9.5)
		elif kind == 2:
			spawn_delay = rng.randf_range(0.02, 0.07)
			spd = rng.randf_range(130.0, 310.0)
			life = rng.randf_range(0.38, 0.64) * life_scale
			p_len = rng.randf_range(5.5, 10.5)
			p_w = rng.randf_range(3.8, 6.8)
		else:
			spawn_delay = rng.randf_range(0.03, 0.09)
			spd = rng.randf_range(50.0, 150.0)
			life = rng.randf_range(0.50, 0.80) * life_scale
			p_len = rng.randf_range(2.2, 4.2)
			p_w = rng.randf_range(0.0, TAU)

		_particles.append({
			"kind": kind,
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"age": -spawn_delay,
			"life": life,
			"len": p_len,
			"width": p_w,
			"rot": rng.randf_range(0.0, TAU),
			"rot_vel": rng.randf_range(-11.0, 11.0),
			"color": _particle_color(kind),
		})


func _particle_color(kind: int) -> Color:
	if kind == 0:
		return Color(1.62, 0.36, 0.40, 0.96) # 亮红锋芒火花
	if kind == 1:
		return Color(0.02, 0.004, 0.008, 0.72) # 膨胀漆黑墨烟
	if kind == 2:
		return Color(1.08, 0.04, 0.08, 0.95) # 深绯红花瓣
	return Color(1.52, 0.16, 0.22, 0.94)     # 慢熄暗红星点余烬


func set_windup(t: float) -> void:
	_windup = t
	var sweep := t * (0.14 + 0.86 * t)
	if _thrust_length > 0.0:
		# 前缘波纹贴着突刺尖端前移，避免隔空出现。
		for child in get_children():
			if child is Polygon2D:
				child.scale = Vector2(0.10 + 0.90 * t, 0.35 + 0.65 * t)
	for entry in _mat_entries:
		(entry.mat as ShaderMaterial).set_shader_parameter("sweep", sweep)
	queue_redraw()


func _process(delta: float) -> void:
	if _windup < 1.0:
		return
	_elapsed += delta
	var base_p := clampf(_elapsed / _duration, 0.0, 1.0)

	var any_shader_alive := false
	for entry in _mat_entries:
		var delay: float = float(entry["delay"])
		var spd: float = float(entry["speed"])
		var local_t := maxf(_elapsed - delay, 0.0)
		var p := clampf((local_t / _duration) * spd, 0.0, 1.0)
		if p < 1.0:
			any_shader_alive = true
		(entry["mat"] as ShaderMaterial).set_shader_parameter("progress", p)

	if _light:
		_light.energy = _light_base_energy * pow(1.0 - base_p, 1.55)

	var alive_p := 0
	for pt in _particles:
		pt["age"] += delta
		if pt["age"] < pt["life"]:
			alive_p += 1
			if pt["age"] < 0.0:
				continue
			pt["pos"] += pt["vel"] * delta
			var kind: int = pt["kind"]
			if kind == 0:
				pt["vel"] *= exp(-6.8 * delta)
			elif kind == 1:
				pt["vel"] *= exp(-4.8 * delta)
				pt["vel"].y -= 42.0 * delta
			elif kind == 2:
				pt["vel"] *= exp(-4.2 * delta)
				pt["vel"].y += 125.0 * delta
				pt["rot"] += pt["rot_vel"] * delta
			else:
				# 余烬轻盈漂浮 + 微弱上升气流摆动
				pt["vel"] *= exp(-3.0 * delta)
				pt["vel"].y -= 26.0 * delta
				pt["pos"].x += sin(_elapsed * 7.0 + float(pt["width"])) * 18.0 * delta

	queue_redraw()
	var end_mult := 1.05 if _hk_clean_mode else 1.4
	if not any_shader_alive and alive_p == 0 and _elapsed >= _duration * end_mult:
		queue_free()


func _draw() -> void:
	var base_p := clampf(_elapsed / _duration, 0.0, 1.0)

	if _thrust_length > 0.0:
		_draw_thrust(base_p)

	# 0. 蓄力坍缩聚能环（支持空洞骑士极简纯白 / 原版黑红）
	if not _charge_ring.is_empty():
		var r := lerpf(float(_charge_ring["r_start"]), float(_charge_ring["r_end"]), pow(base_p, 0.65))
		var cf := sin(clampf(base_p, 0.0, 1.0) * PI)
		var pts := PackedVector2Array()
		for k in range(33):
			var a := float(k) / 32.0 * TAU
			pts.append(Vector2(cos(a) * r, sin(a) * r))
		if _charge_hk_white:
			draw_polyline(pts, Color(0.78, 0.82, 0.88, cf * 0.68), 2.5 * cf, true)
		else:
			draw_polyline(pts, Color(0.02, 0.003, 0.008, cf * 0.90), 9.0 * cf, true)
			draw_polyline(pts, Color(1.25, 0.06, 0.10, cf * 0.95), 4.0 * cf, true)
			draw_polyline(pts, Color(1.75, 0.42, 0.45, cf), 1.4 * cf, true)

	# 1. 第1阶(最快收束)：挥砍外弧两端收尖极细亮红锋线
	for tr in _arc_rim_traces:
		var dl: float = float(tr.get("delay", 0.0))
		var spd: float = float(tr.get("speed", 1.5))
		var p := clampf((maxf(_elapsed - dl, 0.0) / _duration) * spd, 0.0, 1.0)
		var fade := pow(1.0 - p, 1.35)
		var head_t := clampf(p * 5.6, 0.0, 1.0)
		var tail_t := pow(clampf((p - 0.12) / 0.88, 0.0, 1.0), 1.18)
		if head_t - tail_t <= 0.05 or fade <= 0.02:
			continue
		var rx: float = float(tr["rx"])
		var ry: float = float(tr["ry"])
		var s_rad: float = float(tr["start_rad"])
		var e_rad: float = float(tr["end_rad"])
		var off: Vector2 = tr["offset"]
		var rot: float = float(tr["rot"])
		var max_w: float = float(tr["width"]) * fade
		var steps := 24
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		for k in range(steps + 1):
			var frac := float(k) / float(steps)
			var u := lerpf(tail_t, head_t, frac)
			var ang := lerpf(s_rad, e_rad, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var pt := Vector2(ca * rx, sa * ry)
			var inward := Vector2(-ca / maxf(rx, 1.0), -sa / maxf(ry, 1.0)).normalized()
			var taper := pow(sin(frac * PI), 1.25)
			var w := max_w * taper
			outer_pts.append(pt.rotated(rot) + off)
			inner_pts.append((pt + inward * w).rotated(rot) + off)
		inner_pts.reverse()
		draw_colored_polygon(outer_pts + inner_pts, Color(1.70, 0.36, 0.40, fade * 0.88))

	# 1b. 空洞骑士极简纯白锐锋线（无红光无模糊，一闪即收）
	for st in _hk_streaks:
		var spd: float = float(st.get("speed", 1.35))
		var p := clampf((_elapsed / _duration) * spd, 0.0, 1.0)
		var fade := pow(1.0 - p, 1.45)
		var head_t := clampf(0.79 * pow(_windup, 1.70) + p * 0.61, 0.0, 1.0)
		var tail_t := pow(clampf((p - 0.10) / 0.90, 0.0, 1.0), 1.12)
		if head_t - tail_t <= 0.04 or fade <= 0.02:
			continue
		var rx: float = float(st["rx"])
		var ry: float = float(st["ry"])
		var s_rad: float = float(st["start_rad"])
		var e_rad: float = float(st["end_rad"])
		var max_w: float = float(st["width"]) * fade
		var steps := 20
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		for k in range(steps + 1):
			var frac := float(k) / float(steps)
			var u := lerpf(tail_t, head_t, frac)
			var ang := lerpf(s_rad, e_rad, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var pt := Vector2(ca * rx, sa * ry)
			var inward := Vector2(-ca / maxf(rx, 1.0), -sa / maxf(ry, 1.0)).normalized()
			var taper := pow(maxf(0.0, sin(frac * PI)), 1.1)
			outer_pts.append(pt)
			inner_pts.append(pt + inward * (max_w * taper))
		inner_pts.reverse()
		draw_colored_polygon(outer_pts + inner_pts, Color(0.84, 0.87, 0.92, fade * 0.56))

	# 2. 刺击双层错时破空冲击环（各自独立延迟与消散速度！）
	for ring in _shock_rings:
		var dl: float = float(ring.get("delay", 0.0))
		var spd: float = float(ring.get("speed", 1.1))
		var rp := clampf((maxf(_elapsed - dl, 0.0) / _duration) * spd, 0.0, 1.0)
		if rp <= 0.0 or rp >= 1.0:
			continue
		var r_fade := pow(1.0 - rp, 1.38)
		var expand := pow(rp, 0.45)
		var rx := lerpf(float(ring["rx_start"]), float(ring["rx_end"]), expand)
		var ry := lerpf(float(ring["ry_start"]), float(ring["ry_end"]), expand)
		var center: Vector2 = ring["pos"] + Vector2(-lerpf(0.0, 18.0, rp), 0.0)
		var rpts := PackedVector2Array()
		for k in range(33):
			var a := float(k) / 32.0 * TAU
			rpts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		var th: float = float(ring["thick"]) * r_fade
		draw_polyline(rpts, Color(0.015, 0.002, 0.006, r_fade * 0.92), th * 2.1, true)
		draw_polyline(rpts, Color(1.15, 0.04, 0.08, r_fade * 0.92), th * 0.95, true)
		draw_polyline(rpts, Color(1.65, 0.38, 0.42, r_fade * 0.82), th * 0.28, true)

	# 3. 刺击内部错落撕裂气丝（每条独立收束速度）
	for rib in _thrust_ribbons:
		var dl: float = float(rib.get("delay", 0.0))
		var spd: float = float(rib.get("speed", 1.2))
		var p := clampf((maxf(_elapsed - dl, 0.0) / _duration) * spd, 0.0, 1.0)
		var fade := pow(1.0 - p, 1.30)
		var head_t := clampf(p * 6.2, 0.0, 1.0)
		var tail_t := pow(clampf((p - 0.16) / 0.84, 0.0, 1.0), 1.2)
		var seg_start := maxf(tail_t, float(rib["x_start"]))
		var seg_end := minf(head_t, float(rib["x_end"]))
		if seg_end - seg_start <= 0.06 or fade <= 0.02:
			continue
		var L: float = float(rib["length"])
		var belly_y: float = float(rib["belly_y"])
		var start_y: float = float(rib["start_y"])
		var phase: float = float(rib["phase"])
		var max_w: float = float(rib["width"]) * fade
		var top_pts := PackedVector2Array()
		var bot_pts := PackedVector2Array()
		for k in range(17):
			var frac := float(k) / 16.0
			var u := lerpf(seg_start, seg_end, frac)
			var x := lerpf(-6.0, L, u)
			var arch := sin(u * PI) * belly_y * (1.0 - u * 0.55) + start_y * (1.0 - u)
			var ripple := sin(u * 12.0 - p * 16.0 + phase) * 3.0 * (1.0 - u)
			var w := max_w * sin(frac * PI)
			top_pts.append(Vector2(x, arch + ripple - w))
			bot_pts.append(Vector2(x, arch + ripple + w))
		bot_pts.reverse()
		draw_colored_polygon(top_pts + bot_pts, Color(1.55, 0.24, 0.28, fade * 0.74))

	# 4. 第1阶(快收束)：单点黑红十字星芒
	for fl in _star_flares:
		var dl: float = float(fl.get("delay", 0.0))
		var spd: float = float(fl.get("speed", 1.5))
		var fp := clampf((maxf(_elapsed - dl, 0.0) / _duration) * spd, 0.0, 1.0)
		if fp <= 0.0 or fp >= 1.0:
			continue
		var grow := pow(clampf(fp * 3.8, 0.0, 1.0), 0.45)
		var f_fade := pow(1.0 - fp, 1.45)
		var c: Vector2 = fl["pos"]
		var r1: float = float(fl["r_main"]) * grow
		var r2: float = float(fl["r_cross"]) * grow
		var w1 := 5.0 * f_fade
		var w2 := 3.2 * f_fade
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-r1 * 0.55, 0.0), c + Vector2(0.0, -w1),
			c + Vector2(r1, 0.0), c + Vector2(0.0, w1),
		]), Color(1.15, 0.04, 0.08, f_fade * 0.88))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -r2), c + Vector2(w2, 0.0),
			c + Vector2(0.0, r2), c + Vector2(-w2, 0.0),
		]), Color(1.15, 0.04, 0.08, f_fade * 0.82))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-r1 * 0.32, 0.0), c + Vector2(0.0, -w1 * 0.34),
			c + Vector2(r1 * 0.72, 0.0), c + Vector2(0.0, w1 * 0.34),
		]), Color(1.75, 0.42, 0.46, f_fade * 0.94))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -r2 * 0.65), c + Vector2(w2 * 0.34, 0.0),
			c + Vector2(0.0, r2 * 0.65), c + Vector2(-w2 * 0.34, 0.0),
		]), Color(1.75, 0.42, 0.46, f_fade * 0.94))

	# 5. 第4阶错时飘散粒子群（火花 -> 膨胀墨烟 -> 旋落花瓣 -> 最晚闪烁余烬）
	for pt in _particles:
		var age: float = float(pt["age"])
		var life: float = float(pt["life"])
		if age < 0.0 or age >= life:
			continue
		var p := age / life
		var t := 1.0 - p
		var col: Color = pt["color"]
		var pos: Vector2 = pt["pos"]
		var kind: int = pt["kind"]
		if kind == 0:
			col.a *= t
			var v: Vector2 = pt["vel"]
			var dir := v.normalized() if v.length_squared() > 1.0 else Vector2.RIGHT
			var l: float = float(pt["len"]) * t
			draw_line(pos - dir * l * 0.35, pos + dir * l, col, float(pt["width"]) * t, true)
		elif kind == 1:
			# 漆黑水墨烟团：三层同心柔边膨胀淡出，无硬边圆轮廓
			var mf := sin(clampf(p, 0.0, 1.0) * PI) * pow(t, 0.65)
			var rad := lerpf(float(pt["width"]), float(pt["len"]), pow(p, 0.55))
			draw_circle(pos, rad * 1.15, Color(col.r, col.g, col.b, col.a * mf * 0.28))
			draw_circle(pos, rad * 0.76, Color(col.r, col.g, col.b, col.a * mf * 0.46))
			draw_circle(pos, rad * 0.42, Color(col.r, col.g, col.b, col.a * mf * 0.56))
		elif kind == 2:
			col.a *= pow(t, 0.85)
			var r: float = float(pt["len"]) * (0.60 + 0.40 * t)
			var w: float = float(pt["width"]) * 0.5
			var rot: float = pt["rot"]
			var fwd := Vector2(cos(rot), sin(rot))
			var side := Vector2(-fwd.y, fwd.x)
			draw_colored_polygon(PackedVector2Array([
				pos + fwd * r,
				pos + side * w,
				pos - fwd * r * 0.72,
				pos - side * w,
			]), col)
		else:
			# 暗红星点余烬：轻微呼吸闪烁，悠悠熄灭
			var flicker := 0.65 + 0.35 * sin(_elapsed * 22.0 + float(pt["width"]))
			col.a *= pow(t, 0.75) * flicker
			draw_circle(pos, float(pt["len"]) * (0.45 + 0.55 * t), col)
