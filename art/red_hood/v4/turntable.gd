extends SceneTree

# Render both lenses from V4 geometry, keeping the same pose and shader clock.
func _initialize() -> void:
	_record.call_deferred()


func _record() -> void:
	var output := OS.get_cmdline_user_args()[0]
	var study = load("res://scenes/red_hood_study.tscn").instantiate()
	root.add_child(study)
	current_scene = study
	study.running = false
	study.fists = false
	study._layers()
	var full: SubViewport = study.get_node("Tailoring")
	var close: SubViewport = study.get_node("Studio")
	var actor: Node3D = study.get_node("Tailoring/Model")
	var portrait: Node3D = actor.duplicate()
	close.add_child(portrait)
	var sheet := CanvasLayer.new()
	sheet.layer = 20
	root.add_child(sheet)
	var paper := ColorRect.new()
	paper.color = Color("eee8de")
	paper.size = Vector2(1920,1080)
	sheet.add_child(paper)
	for i in 2:
		var sprite := Sprite2D.new()
		sprite.texture = [close,full][i].get_texture()
		sprite.material = study.get_node("View").material
		sprite.position = [Vector2(479,540), Vector2(1475,540)][i]
		sprite.scale = Vector2.ONE * [.672,.57][i]
		sheet.add_child(sprite)
	var divider := ColorRect.new()
	divider.color = Color("c3b5a7")
	divider.size = Vector2(2,1080)
	divider.position.x = 961
	sheet.add_child(divider)
	for i in range(-5,240):
		var t := maxf(i,0)/30.
		var angle := 39. - 38.*sin(TAU*t/8.)
		actor.rotation_degrees.y = angle
		portrait.rotation_degrees.y = angle
		var cam: Camera3D = close.get_node("Camera3D")
		var center := Vector3(-.007*sin(deg_to_rad(angle)),1.015,0)
		cam.size = .622
		cam.position = center+Vector3(0,.28,4)
		cam.look_at(center)
		study.phase = t*2.15
		study.running = true
		study._process(0.)
		study.running = false
		close.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if i >= 0:
			var frame := root.get_texture().get_image()
			var result := frame.save_jpg(output.path_join("%04d.jpg"%i),.97)
			if result != OK:
				push_error("Frame write failed")
				quit(1)
				return
	print("V4_TURNTABLE_OK")
	quit()
