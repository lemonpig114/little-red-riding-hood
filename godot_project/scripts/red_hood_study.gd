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
enum Reference { RIG, V3, V2, V1 }
var face := ShaderMaterial.new()
var eyes_closed := false
var reference := Reference.RIG
var fists := true
var detail := 0
var outer_skirt := true
var cape_mode := 0
var fabrics: Array[ShaderMaterial] = []
var posed_fabrics: Array[ShaderMaterial] = []
const CAPES := ["双层披风", "短肩披", "无披风"]
const FABRIC := {
	"Cloak": 1, "Capelet": 1, "Hood": 1, "Petticoat": 2, "Apron": 2, "Overskirt": 2,
	"Boots_and_stockings": 3, "Sleeves_and_hands": 4, "Bodice": 4, "Fastenings": 4,
	"Curls": 5, "OpenHands": 6, "Fists": 6
}

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	face.shader = preload("res://shaders/red_hood_face.gdshader")
	face.set_shader_parameter("portrait", preload("res://assets/character/red_riding_hood/头.png"))
	face.set_shader_parameter("half_lid", preload("res://assets/character/red_riding_hood/眨眼1.png"))
	face.set_shader_parameter("shut_lid", preload("res://assets/character/red_riding_hood/闭眼脸1.png"))
	for part: MeshInstance3D in $Studio/Model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = ink_material
		part.lod_bias = 128.0
	for id in 7:
		var material := ink_material.duplicate() as ShaderMaterial
		material.set_shader_parameter("fabric", id)
		fabrics.append(material)
		var posed := material.duplicate() as ShaderMaterial
		posed.set_shader_parameter("posed", true)
		posed_fabrics.append(posed)
	for part: MeshInstance3D in $Studio/V2.find_children("*", "MeshInstance3D", true, false):
		part.material_override = fabrics[0 if part.name == &"Curls" else FABRIC.get(String(part.name), 0)]
		part.lod_bias = 128.0
	for model in [$Studio/V3, $Tailoring/Model]:
		var palette := fabrics if model == $Studio/V3 else posed_fabrics
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.material_override = palette[FABRIC.get(String(part.name), 0)]
			part.lod_bias = 128.0
	$Tailoring/Model/Face.material_override = face
	$View.texture = $Tailoring.get_texture()
	$Original.texture = $Studio.get_texture()
	get_viewport().size_changed.connect(_place)
	_layers()
	_place()
	_turn(angle)
	if "--capture-study" in OS.get_cmdline_user_args():
		_capture()


func _process(delta: float) -> void:
	if running:
		phase += delta * 2.15
		ink_material.set_shader_parameter("phase", phase)
		face.set_shader_parameter("phase", phase)
		var elapsed := fmod(phase / 2.15, 4.65)
		var lid := smoothstep(2.72, 2.81, elapsed) * (1.0 - smoothstep(2.86, 2.99, elapsed))
		face.set_shader_parameter("blink", 1.0 if eyes_closed else lid)
		for material in fabrics:
			material.set_shader_parameter("phase", phase)
		for material in posed_fabrics:
			material.set_shader_parameter("phase", phase)
		for fabric in wind:
			fabric.set_shader_parameter("wind_phase", phase)
		_refresh()


func _refresh() -> void:
	if reference != Reference.RIG:
		$Studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	$Tailoring.render_target_update_mode = SubViewport.UPDATE_ONCE


func _layers() -> void:
	actor.visible = reference == Reference.RIG
	$Original.visible = not actor.visible
	$Studio/Model.visible = reference == Reference.V1
	$Studio/V2.visible = reference == Reference.V2
	$Studio/V3.visible = reference == Reference.V3
	for model in [$Tailoring/Model, $Studio/V3]:
		model.get_node("Fists").visible = fists
		model.get_node("OpenHands").visible = not fists
	for model in [$Tailoring/Model, $Studio/V2, $Studio/V3]:
		model.get_node("Cloak").visible = cape_mode == 0
		model.get_node("Capelet").visible = cape_mode < 2
		model.get_node("Overskirt").visible = outer_skirt
	_refresh()
	queue_redraw()


func _turn(degrees: float) -> void:
	angle = clampf(degrees, -90, 90)
	$Studio/Model.rotation_degrees.y = angle
	$Studio/V2.rotation_degrees.y = angle
	$Studio/V3.rotation_degrees.y = angle
	$Tailoring/Model.rotation_degrees.y = angle
	_frame_cameras()
	_refresh()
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
	if detail != 0:
		$View.scale = Vector2.ONE * .42
		$View.position.y = 0
	$Original.scale = $View.scale
	$Original.position = Vector2(-407, $View.position.y)
	_frame_cameras()
	_refresh()
	queue_redraw()


func _frame_cameras() -> void:
	for camera: Camera3D in [$Studio/Camera3D, $Tailoring/Camera3D]:
		camera.size = [1.44, .449, .745, .742][detail]
		var center := Vector3([0., .033, -.077, .07][detail]*sin(deg_to_rad(angle)), [.6225, 1.064, 1.03, .637][detail], 0)
		camera.position = center + Vector3(0, .28, 4)
		camera.look_at(center)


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
			KEY_V:
				if not event.echo:
					reference = ((reference + 1) % Reference.size()) as Reference
					if reference == Reference.RIG:
						detail = 0
						_place()
					_layers()
			KEY_E:
				if not event.echo:
					eyes_closed = not eyes_closed
					face.set_shader_parameter("blink", 1.0 if eyes_closed else 0.0)
					_refresh()
			KEY_H:
				if not event.echo:
					fists = not fists
					_layers()
			KEY_Z:
				if not event.echo:
					detail = (detail + 1) % 4
					if reference == Reference.RIG:
						reference = Reference.V3
					close_up = true
					_layers()
					_place()
			KEY_C:
				if not event.echo:
					cape_mode = (cape_mode + 1) % CAPES.size()
					_layers()
			KEY_L:
				if not event.echo:
					outer_skirt = not outer_skirt
					_layers()
			KEY_P:
				if not event.echo:
					running = not running
					animation.speed_scale = 1.0 if running else 0.0
					queue_redraw()
			KEY_B:
				dark = not dark
				queue_redraw()
			KEY_SPACE:
				detail = 0
				close_up = not close_up
				_place()
			KEY_ESCAPE: get_tree().quit()


func _text_at(x: float, y: float, text: String, px: int, tint: Color) -> void:
	var width := 1640 if y > 450 else 800
	draw_string(label_font, Vector2(x - width / 2.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)


func _draw() -> void:
	var paper := Color("151823") if dark else Color("eee8de")
	var ink := Color("e7ded3") if dark else Color("362723")
	var red := Color("dfa891") if dark else Color("923d36")
	var faint := Color(ink, 0.21)
	draw_rect(Rect2(-3000,-2000,6000,4000),paper)
	draw_line(Vector2(0,-412), Vector2(0,420), faint, 1.2,true)
	draw_line(Vector2(-850,-437),Vector2(850,-437),faint,1.4,true)
	draw_line(Vector2(-850,450),Vector2(850,450),faint,1.4,true)
	var left: String = ["2D    /    原画骨骼", "V3    /    旧版", "V2    /    服装版", "V1    /    三渲二原版"][reference]
	var right := "V4    /    %s  ·  %s  ·  %s     %d°" % [CAPES[cape_mode], "外裙" if outer_skirt else "衬裙", "握拳" if fists else "松手", roundi(angle)]
	for x in [-407,407]:
		_text_at(x,-468,left if x < 0 else right,29,red)
		if detail != 0:
			continue
		var k := 1.0 if close_up else 0.375
		draw_set_transform(Vector2(x,410 if close_up else 160),0,Vector2(k,k*.064))
		for j in 16:
			draw_circle(Vector2.ZERO,160-j*8,Color(0.08,0.045,0.035,.017),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	_text_at(0,503,"V  对照   ·   Z  特写   ·   E  闭眼   ·   H  手势   ·   C  披风   ·   L  外裙   ·   拖动旋转   ·   1 / 2 / 3  视角   ·   空格  尺寸   ·   B  明暗   ·   P  " + ("暂停" if running else "继续"),21,ink)


func _capture() -> void:
	for i in 10:
		await get_tree().process_frame
	running = false
	animation.pause()
	for name in ["comparison","game_scale","before_after","side","layers","hair","hands","face","profile","front","blink"]:
		reference = Reference.RIG if name in ["comparison","game_scale"] else Reference.V3
		detail = 1 if name in ["face","profile","front","blink"] else (2 if name == "hair" else (3 if name == "hands" else 0))
		face.set_shader_parameter("blink", 1.0 if name == "blink" else 0.0)
		fists = name in ["comparison","game_scale","fists"]
		cape_mode = 2 if name == "layers" else (1 if name == "short" else 0)
		outer_skirt = name != "layers"
		_layers()
		dark = name == "game_scale"
		close_up = not dark
		_place()
		_turn(0 if name == "front" else (78 if name in ["side","profile"] else 40))
		for pass_index in 4:
			_refresh()
			await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		frame.save_png(ProjectSettings.globalize_path("res://../art/red_hood/v4/study_" + name + ".png"))
	get_tree().quit()
