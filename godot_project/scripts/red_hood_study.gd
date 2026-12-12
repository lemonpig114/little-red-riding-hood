extends Node2D

@export var rig: PackedScene
const STUDY := preload("res://shaders/red_hood_study.gdshader")
const PAINT := preload("res://assets/character/red_riding_hood/正面.png")
var angle := 40.0
var running := true
var phase := 0.0
var ink_material := ShaderMaterial.new()
var wind: Array[ShaderMaterial] = []
var dark := false
var close_up := true
var actor: Node2D
var label_font := SystemFont.new()
var animation: AnimationPlayer

func _ready() -> void:
	label_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei"])
	# Load the same skeleton, meshes, wind materials and idle clip without combat/HUD logic.
	actor = rig.instantiate()
	actor.set_script(null)
	add_child(actor)
	animation = actor.get_node("AnimationPlayer")
	animation.play("idle")
	animation.advance(0)
	for patch: Polygon2D in actor.find_children("*", "Polygon2D", true, false):
		if patch.material is ShaderMaterial and patch.material.shader == preload("res://shaders/wind_sway.gdshader"):
			wind.append(patch.material)
	ink_material.shader = STUDY
	ink_material.set_shader_parameter("painting", PAINT)
	for part: MeshInstance3D in $Studio/Model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = ink_material
		part.lod_bias = 128.0
	$View.texture = $Studio.get_texture()
	get_viewport().size_changed.connect(_place)
	_place()
	_turn(angle)
	if "--capture-study" in OS.get_cmdline_user_args():
		_capture()


func _process(delta: float) -> void:
	if running:
		phase += delta * 2.15
		ink_material.set_shader_parameter("phase", phase)
		for fabric in wind:
			fabric.set_shader_parameter("wind_phase", phase)
		$Studio.render_target_update_mode = SubViewport.UPDATE_ONCE


func _turn(degrees: float) -> void:
	angle = clampf(degrees, -90, 90)
	$Studio/Model.rotation_degrees.y = angle
	$Studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _place() -> void:
	position = get_viewport_rect().size * 0.5
	var factor := 0.64 if close_up else 0.24
	var floor_y := 410.0 if close_up else 160.0
	actor.scale = Vector2.ONE * factor / 0.24
	actor.position = Vector2(-407, floor_y)
	# The rig's visible silhouette occupies ~1205 of the 1254 source pixels.
	var model_factor := factor * 1205.0 / 1245.0
	$View.scale = Vector2.ONE * model_factor * 1440.0 / 1920.0
	$View.position = Vector2(407, floor_y - 622.5 * model_factor)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn(angle + event.relative.x * 0.28)
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: _turn(angle - 4)
			KEY_RIGHT: _turn(angle + 4)
			KEY_1: _turn(0)
			KEY_2: _turn(40)
			KEY_3: _turn(78)
			KEY_P:
				if not event.echo:
					running = not running
					animation.speed_scale = 1.0 if running else 0.0
					queue_redraw()
			KEY_B:
				dark = not dark
				queue_redraw()
			KEY_SPACE:
				close_up = not close_up
				_place()
			KEY_ESCAPE: get_tree().quit()


func _text_at(x: float, y: float, text: String, px: int, tint: Color) -> void:
	draw_string(label_font, Vector2(x - 400, y), text, HORIZONTAL_ALIGNMENT_CENTER, 800, px, tint)


func _draw() -> void:
	var paper := Color("151823") if dark else Color("eee8de")
	var ink := Color("e7ded3") if dark else Color("362723")
	var red := Color("dfa891") if dark else Color("923d36")
	var faint := Color(ink, 0.21)
	draw_rect(Rect2(-3000,-2000,6000,4000),paper)
	draw_line(Vector2(0,-412), Vector2(0,420), faint, 1.2,true)
	draw_line(Vector2(-850,-437),Vector2(850,-437),faint,1.4,true)
	draw_line(Vector2(-850,450),Vector2(850,450),faint,1.4,true)
	for x in [-407,407]:
		_text_at(x,-468,"01    /    2D   原画骨骼" if x < 0 else "02    /    3D   三渲二     %d°" % roundi(angle),29,red)
		var k := 1.0 if close_up else 0.375
		draw_set_transform(Vector2(x,410 if close_up else 160),0,Vector2(k,k*.064))
		for j in 16:
			draw_circle(Vector2.ZERO,160-j*8,Color(0.08,0.045,0.035,.017),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	_text_at(0,503,"拖动旋转   ·   1 / 2 / 3  视角   ·   空格  尺寸   ·   B  明暗   ·   P  " + ("暂停" if running else "继续"),21,ink)


func _capture() -> void:
	for i in 10:
		await get_tree().process_frame
	for name in ["comparison","game_scale","front_compare"]:
		dark = name == "game_scale"
		close_up = not dark
		_place()
		_turn(0 if name == "front_compare" else 40)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		frame.save_png(ProjectSettings.globalize_path("res://../art/red_hood/" + name + ".png"))
	get_tree().quit()
