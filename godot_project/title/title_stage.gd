extends Node2D
class_name TitleStage
## Visual stage for the 1920x1080 dynamic candlelight composition.
## Strictly separates: void bg, delit wooden table + cast shadows, ceramic saucer,
## unlit ivory candle + wax SSS + wick ember, optional wicker basket, and physical curved-spine flame.
## Every single visual parameter is driven exclusively by CandleSim (zero independent jitter).

const STAGE_SIZE := Vector2(1920.0, 1080.0)
const META_PATH := "res://title/art/layout_meta.json"

var sim: CandleSim
var bg_rect: Sprite2D
var table_sprite: Sprite2D
var saucer_sprite: Sprite2D
var candle_sprite: Sprite2D
var basket_sprite: Sprite2D
var flame_sprite: Sprite2D

var bg_mat: ShaderMaterial
var table_mat: ShaderMaterial
var saucer_mat: ShaderMaterial
var candle_mat: ShaderMaterial
var basket_mat: ShaderMaterial
var flame_mat: ShaderMaterial

var paper_tex: Texture2D
var basket_target_alpha: float = 0.0
var basket_current_alpha: float = 0.0

var _stage_root: Node2D


func _ready() -> void:
	sim = CandleSim.new()
	sim.name = "CandleSim"
	add_child(sim)

	_stage_root = Node2D.new()
	_stage_root.name = "Stage1080p"
	add_child(_stage_root)

	paper_tex = load("res://title/art/paper_grain.png")
	var meta := _load_layout_meta()
	_build_layers(meta)
	_fit_to_viewport()
	_push_uniforms()


func _load_layout_meta() -> Dictionary:
	var fallback := {
		"candle_saucer": {
			"scale_to_stage": 0.2857,
			"candle_crop": [435, 213, 151, 606],
			"saucer_crop": [208, 708, 611, 180],
			"wick_in_candle_px": [80.54, 16.0],
			"saucer_offset_from_wick_raw": [-307.54, 479.0],
			"saucer_bottom_from_wick_raw": 642.0,
			"saucer_center_x_in_saucer_px": 305.0,
			"saucer_bottom_y_in_saucer_px": 163.0,
		},
		"basket": {
			"basket_size": [640, 595],
			"stage_width": 412.0,
			"stage_center_x": 946.0,
			"stage_bottom_y": 776.0,
		},
	}
	if not FileAccess.file_exists(META_PATH):
		return fallback
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	return parsed if parsed is Dictionary else fallback


func _make_solid_texture(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


func _build_layers(meta: Dictionary) -> void:
	var cs: Dictionary = meta["candle_saucer"]
	var bm: Dictionary = meta["basket"]
	var scale_cs := float(cs["scale_to_stage"])

	# Exact reference anchor: candle center X ~ 67.4% (1294), wick tip Y ~ 55.7% (602)
	# Flame tip (~510) to saucer bottom (~778) = 268 px = 24.8% of 1080p height!
	var wick_pos := sim.wick_tip_pos
	var wick_in_candle := Vector2(float(cs["wick_in_candle_px"][0]), float(cs["wick_in_candle_px"][1]))
	var saucer_off_raw := Vector2(float(cs["saucer_offset_from_wick_raw"][0]), float(cs["saucer_offset_from_wick_raw"][1]))

	var candle_tex: Texture2D = load("res://title/art/candle_albedo.png")
	var candle_maps: Texture2D = load("res://title/art/candle_maps.png")
	var saucer_tex: Texture2D = load("res://title/art/saucer_albedo.png")
	var saucer_maps: Texture2D = load("res://title/art/saucer_maps.png")
	var table_tex: Texture2D = load("res://title/art/table_albedo.png")
	var table_grain: Texture2D = load("res://title/art/table_grain.png")
	var basket_tex: Texture2D = load("res://title/art/basket_albedo.png")
	var basket_maps: Texture2D = load("res://title/art/basket_maps.png")

	var white_px := _make_solid_texture(4, 4)

	# 1. Deep dark navy-indigo watercolor void background
	bg_rect = Sprite2D.new()
	bg_rect.name = "BgVoid"
	bg_rect.centered = false
	bg_rect.texture = white_px
	bg_rect.scale = STAGE_SIZE / Vector2(4.0, 4.0)
	bg_rect.z_index = 0
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = preload("res://title/shaders/title_bg.gdshader")
	bg_mat.set_shader_parameter("paper_tex", paper_tex)
	bg_mat.set_shader_parameter("stage_size", STAGE_SIZE)
	bg_rect.material = bg_mat
	_stage_root.add_child(bg_rect)

	# 2. Wooden table surface (y = 620..1080, radial dynamic lighting + cast shadows)
	var table_origin := Vector2(0.0, 620.0)
	var table_size := Vector2(1920.0, 460.0)
	table_sprite = Sprite2D.new()
	table_sprite.name = "WoodTable"
	table_sprite.centered = false
	table_sprite.texture = table_tex
	table_sprite.position = table_origin
	table_sprite.scale = table_size / table_tex.get_size()
	table_sprite.z_index = 10
	table_mat = ShaderMaterial.new()
	table_mat.shader = preload("res://title/shaders/title_table.gdshader")
	table_mat.set_shader_parameter("grain_tex", table_grain)
	table_mat.set_shader_parameter("paper_tex", paper_tex)
	table_mat.set_shader_parameter("table_origin", table_origin)
	table_mat.set_shader_parameter("table_size", table_size)
	table_mat.set_shader_parameter("base_light_radius", sim.base_light_radius)
	table_sprite.material = table_mat
	_stage_root.add_child(table_sprite)

	# 3. Ceramic saucer (behind candle shaft; fixed position regardless of basket toggle!)
	var saucer_origin := wick_pos + saucer_off_raw * scale_cs
	var saucer_stage_size := saucer_tex.get_size() * scale_cs
	sim.saucer_base_pos = saucer_origin + Vector2(
		float(cs["saucer_center_x_in_saucer_px"]) * scale_cs,
		float(cs["saucer_bottom_y_in_saucer_px"]) * scale_cs
	)
	table_mat.set_shader_parameter("saucer_base_pos", sim.saucer_base_pos)

	saucer_sprite = Sprite2D.new()
	saucer_sprite.name = "CeramicSaucer"
	saucer_sprite.centered = false
	saucer_sprite.texture = saucer_tex
	saucer_sprite.position = saucer_origin
	saucer_sprite.scale = Vector2.ONE * scale_cs
	saucer_sprite.z_index = 20
	saucer_mat = ShaderMaterial.new()
	saucer_mat.shader = preload("res://title/shaders/title_saucer.gdshader")
	saucer_mat.set_shader_parameter("maps_tex", saucer_maps)
	saucer_mat.set_shader_parameter("paper_tex", paper_tex)
	saucer_mat.set_shader_parameter("sprite_origin", saucer_origin)
	saucer_mat.set_shader_parameter("sprite_size", saucer_stage_size)
	saucer_sprite.material = saucer_mat
	_stage_root.add_child(saucer_sprite)

	# 4. Wicker basket (only shown when slot has met_real_grandmother; candle & table NEVER move!)
	var b_stage_w := float(bm.get("stage_width", 412.0))
	var b_scale := b_stage_w / float(basket_tex.get_width())
	var b_stage_size := basket_tex.get_size() * b_scale
	var b_center_x := 972.0
	var b_bottom_y := float(bm.get("stage_bottom_y", 776.0))
	var b_origin := Vector2(b_center_x - b_stage_size.x * 0.5, b_bottom_y - b_stage_size.y)
	sim.basket_base_pos = Vector2(b_center_x, b_bottom_y)
	table_mat.set_shader_parameter("basket_base_pos", sim.basket_base_pos)

	basket_sprite = Sprite2D.new()
	basket_sprite.name = "WickerBasket"
	basket_sprite.centered = false
	basket_sprite.texture = basket_tex
	basket_sprite.position = b_origin
	basket_sprite.scale = Vector2.ONE * b_scale
	basket_sprite.z_index = 22
	basket_sprite.visible = false
	basket_mat = ShaderMaterial.new()
	basket_mat.shader = preload("res://title/shaders/title_basket.gdshader")
	basket_mat.set_shader_parameter("maps_tex", basket_maps)
	basket_mat.set_shader_parameter("paper_tex", paper_tex)
	basket_mat.set_shader_parameter("sprite_origin", b_origin)
	basket_mat.set_shader_parameter("sprite_size", b_stage_size)
	basket_mat.set_shader_parameter("base_light_radius", sim.base_light_radius)
	basket_sprite.material = basket_mat
	_stage_root.add_child(basket_sprite)

	# 5. Unlit ivory candle + drips + dark charred wick
	var candle_origin := wick_pos - wick_in_candle * scale_cs
	var candle_stage_size := candle_tex.get_size() * scale_cs
	candle_sprite = Sprite2D.new()
	candle_sprite.name = "IvoryCandle"
	candle_sprite.centered = false
	candle_sprite.texture = candle_tex
	candle_sprite.position = candle_origin
	candle_sprite.scale = Vector2.ONE * scale_cs
	candle_sprite.z_index = 30
	candle_mat = ShaderMaterial.new()
	candle_mat.shader = preload("res://title/shaders/title_candle.gdshader")
	candle_mat.set_shader_parameter("maps_tex", candle_maps)
	candle_mat.set_shader_parameter("paper_tex", paper_tex)
	candle_mat.set_shader_parameter("sprite_origin", candle_origin)
	candle_mat.set_shader_parameter("sprite_size", candle_stage_size)
	candle_sprite.material = candle_mat
	_stage_root.add_child(candle_sprite)

	# 6. Physical curved-spine watercolor flame + halo + warm dust motes + ember-lit smoke
	var quad_size := Vector2(560.0, 560.0)
	var wick_uv := Vector2(0.46, 0.62)
	flame_sprite = Sprite2D.new()
	flame_sprite.name = "CandleFlame"
	flame_sprite.centered = false
	flame_sprite.texture = white_px
	flame_sprite.scale = quad_size / Vector2(4.0, 4.0)
	flame_sprite.position = wick_pos - quad_size * wick_uv
	flame_sprite.z_index = 40
	flame_mat = ShaderMaterial.new()
	flame_mat.shader = preload("res://title/shaders/title_flame.gdshader")
	flame_mat.set_shader_parameter("paper_tex", paper_tex)
	flame_mat.set_shader_parameter("quad_size", quad_size)
	flame_mat.set_shader_parameter("wick_uv", wick_uv)
	flame_mat.set_shader_parameter("wick_stage_pos", wick_pos)
	flame_sprite.material = flame_mat
	_stage_root.add_child(flame_sprite)


func set_basket_visible(show_basket: bool, immediate: bool = false) -> void:
	basket_target_alpha = 1.0 if show_basket else 0.0
	if immediate:
		basket_current_alpha = basket_target_alpha
		_apply_basket_alpha()


func set_light_enabled(enabled: bool) -> void:
	sim.set_light_enabled(enabled)
	_push_uniforms()


func _apply_basket_alpha() -> void:
	var vis := basket_current_alpha > 0.005
	basket_sprite.visible = vis
	basket_sprite.modulate.a = basket_current_alpha
	table_mat.set_shader_parameter("basket_visible", basket_current_alpha)


func _fit_to_viewport() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	# Never stretch on ultrawide or different aspect ratios: preserve 16:9 stage centered inside seamless dark void
	var k := minf(vp.x / STAGE_SIZE.x, vp.y / STAGE_SIZE.y)
	_stage_root.scale = Vector2.ONE * k
	_stage_root.position = (vp - STAGE_SIZE * k) * 0.5


func _process(dt: float) -> void:
	_fit_to_viewport()
	sim.advance(dt)
	if not is_equal_approx(basket_current_alpha, basket_target_alpha):
		basket_current_alpha = move_toward(basket_current_alpha, basket_target_alpha, dt * 4.2)
		_apply_basket_alpha()
	_push_uniforms()


func _push_uniforms() -> void:
	# Single synchronized broadcast from CandleSim -> ALL shaders on the exact same frame!
	var lpos := sim.light_pos
	var lint := sim.light_intensity
	var lrad := sim.light_radius_scale
	var emb := sim.ember_glow

	bg_mat.set_shader_parameter("light_pos", lpos)
	bg_mat.set_shader_parameter("light_intensity", lint)
	bg_mat.set_shader_parameter("light_radius_scale", lrad)
	bg_mat.set_shader_parameter("ember_glow", emb)

	table_mat.set_shader_parameter("light_pos", lpos)
	table_mat.set_shader_parameter("light_height_3d", sim.light_height_3d)
	table_mat.set_shader_parameter("light_intensity", lint)
	table_mat.set_shader_parameter("light_radius_scale", lrad)
	table_mat.set_shader_parameter("ember_glow", emb)
	table_mat.set_shader_parameter("basket_visible", basket_current_alpha)

	saucer_mat.set_shader_parameter("light_pos", lpos)
	saucer_mat.set_shader_parameter("light_intensity", lint)
	saucer_mat.set_shader_parameter("light_radius_scale", lrad)
	saucer_mat.set_shader_parameter("ember_glow", emb)

	candle_mat.set_shader_parameter("light_pos", lpos)
	candle_mat.set_shader_parameter("light_intensity", lint)
	candle_mat.set_shader_parameter("light_radius_scale", lrad)
	candle_mat.set_shader_parameter("ember_glow", emb)

	basket_mat.set_shader_parameter("light_pos", lpos)
	basket_mat.set_shader_parameter("light_intensity", lint)
	basket_mat.set_shader_parameter("light_radius_scale", lrad)
	basket_mat.set_shader_parameter("ember_glow", emb)

	flame_mat.set_shader_parameter("clock", sim.clock)
	flame_mat.set_shader_parameter("wind_force", sim.wind_force)
	flame_mat.set_shader_parameter("mid_offset", sim.mid_offset)
	flame_mat.set_shader_parameter("tip_offset", sim.tip_offset)
	flame_mat.set_shader_parameter("flame_height", sim.flame_height)
	flame_mat.set_shader_parameter("flame_width", sim.flame_width)
	flame_mat.set_shader_parameter("flame_detach", sim.flame_detach)
	flame_mat.set_shader_parameter("flame_strength", sim.flame_strength)
	flame_mat.set_shader_parameter("light_pos", lpos)
	flame_mat.set_shader_parameter("light_intensity", lint)
	flame_mat.set_shader_parameter("light_radius_scale", lrad)
	flame_mat.set_shader_parameter("ember_glow", emb)
	flame_mat.set_shader_parameter("smoke_amount", sim.smoke_amount)
	flame_mat.set_shader_parameter("smoke_drift", sim.smoke_drift)
	flame_mat.set_shader_parameter("spark_flash", sim.spark_flash)
	flame_mat.set_shader_parameter("spark_age", sim.spark_age)
	flame_mat.set_shader_parameter("blow_turbulence", sim.blow_turbulence)
	flame_mat.set_shader_parameter("blow_sweep", sim.blow_sweep)
