extends SceneTree

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var study = load("res://scenes/red_hood_study.tscn").instantiate()
	root.add_child(study)
	current_scene = study
	await process_frame
	assert(study.animation.current_animation == "idle")
	assert(study.get_node("Studio/Model").find_children("*","MeshInstance3D",true,false).size() == 1)
	var model: Node3D = study.get_node("Tailoring/Model")
	assert(model.find_children("*","MeshInstance3D",true,false).size() == 12)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		assert(part.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
		assert(part.material_override.get_shader_parameter("fabric") == study.FABRIC.get(String(part.name), 0))
	for key in [KEY_V, KEY_C, KEY_L, KEY_C, KEY_C, KEY_L, KEY_V]:
		var toggle := InputEventKey.new()
		toggle.keycode = key
		toggle.pressed = true
		study._unhandled_input(toggle)
		await process_frame
		assert(study.actor.visible != study.compare_v1)
		assert(study.get_node("Original").visible == study.compare_v1)
		assert(model.get_node("Cloak").visible == (study.cape_mode == 0))
		assert(model.get_node("Capelet").visible == (study.cape_mode < 2))
		assert(model.get_node("Overskirt").visible == study.outer_skirt)
		assert(model.get_node("Petticoat").visible and model.get_node("Apron").visible)
	assert(study.cape_mode == 0 and study.outer_skirt and not study.compare_v1)
	for key in [KEY_1, KEY_3, KEY_2, KEY_SPACE, KEY_B, KEY_P]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		study._unhandled_input(event)
		await process_frame
		match key:
			KEY_1: assert(is_zero_approx(study.angle))
			KEY_3: assert(is_equal_approx(study.angle, 78.0))
			KEY_2: assert(is_equal_approx(study.angle, 40.0))
			KEY_SPACE: assert(not study.close_up)
			KEY_B: assert(study.dark)
			KEY_P: assert(not study.running)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(-150, 0)
	study._unhandled_input(drag)
	assert(study.angle < 0)
	assert(is_equal_approx(model.rotation_degrees.y, study.angle))
	print("STUDY_OK")
	quit()
