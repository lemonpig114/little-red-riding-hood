extends Node2D
class_name SlashVFX

## 哥特细长剑通透白刃水墨剑光 × 长余韵空气折射屏幕扭曲（支持虹彩折射与绯紫残月切换）

const SLASH_SHADER := preload("res://shaders/dagger_slash.gdshader")
const VIOLET_SHADER := preload("res://shaders/violet_slash.gdshader")
const SLASH_DISTORT_SHADER := preload("res://shaders/slash_distort.gdshader")

static var active_style_mode: int = 2
static var _white_tex: ImageTexture = null

var violet_slash: bool = false
var _duration: float = 0.28
var _elapsed: float = 0.0
var _mat_entries: Array[Dictionary] = []
var _charge_ring: Dictionary = {}
var _windup: float = 1.0
var _thrust_length: float = 0.0
var _hk_streaks: Array[Dictionary] = []


static func _get_white_texture() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color(1.0, 1.0, 1.0, 1.0))
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex


## 1. 满蓄坍缩聚能纯白闪光环（或弹刀火花聚能闪光）
func setup_charge_flash(facing: int, duration: float = 0.145, _is_white: bool = true) -> void:
	_duration = maxf(duration, 0.08)
	scale.x = float(facing)
	z_index = 49
	_charge_ring = {
		"r_start": 68.0,
		"r_end": 6.0,
	}


## 2. 减淡通透白刃水墨剑光 + 持续渐淡空气折射扭曲（白刃清透、与敌人爆血形成鲜明反差）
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
	_add_screen_distort_arc(
		rx * 1.09, ry * 1.12, thickness * 1.78,
		start_rad, end_rad, 0.063 if is_heavy else 0.046, 0.56
	)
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


## 3. 冲刺派生超长水平疾风斩
func setup_hk_dash_slash(facing: int, reach: float, duration: float) -> void:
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

	var any_shader_alive := false
	for entry in _mat_entries:
		var delay: float = float(entry["delay"])
		var spd: float = float(entry["speed"])
		var local_t := maxf(_elapsed - delay, 0.0)
		var p := clampf((local_t / _duration) * spd, 0.0, 1.0)
		if p < 1.0:
			any_shader_alive = true
		(entry["mat"] as ShaderMaterial).set_shader_parameter("progress", p)

	queue_redraw()
	if not any_shader_alive and _elapsed >= _duration * 1.05:
		queue_free()


func _draw() -> void:
	var base_p := clampf(_elapsed / _duration, 0.0, 1.0)

	if _thrust_length > 0.0:
		_draw_thrust(base_p)

	if not _charge_ring.is_empty():
		var r := lerpf(float(_charge_ring["r_start"]), float(_charge_ring["r_end"]), pow(base_p, 0.65))
		var cf := sin(clampf(base_p, 0.0, 1.0) * PI)
		var pts := PackedVector2Array()
		for k in range(33):
			var a := float(k) / 32.0 * TAU
			pts.append(Vector2(cos(a) * r, sin(a) * r))
		draw_polyline(pts, Color(0.78, 0.82, 0.88, cf * 0.68), 2.5 * cf, true)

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
