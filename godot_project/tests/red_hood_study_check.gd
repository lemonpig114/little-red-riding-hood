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
	print("STUDY_OK")
	quit()
