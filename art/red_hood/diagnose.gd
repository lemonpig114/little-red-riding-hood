extends SceneTree

func _initialize():
	test.call_deferred()

func snap(target: Image, index: int, feet: Vector2, w: int,h: int):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame = root.get_texture().get_image()
	var rect := Rect2i(roundi(feet.x)-w/2,roundi(feet.y)-h+18,w,h)
	target.blit_rect(frame,rect,Vector2i(index*w,0))

func test():
	var level = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	current_scene=level
	var a=level.get_node("Player")
	var cam=a.get_node("Camera2D")
	var modulate=level.get_node("CanvasModulate")
	var env=level.get_node("WorldEnvironment").environment
	var study=load("res://scenes/player.tscn").instantiate()
	study.set_script(null)
	level.add_child(study)
	study.hide()
	for i in 39:
		await physics_frame
	var clip=study.get_node("AnimationPlayer")
	clip.play("idle")
	clip.advance(a.anim_player.current_animation_position)
	for patch in study.find_children("*","Polygon2D",true,false):
		if patch.material is ShaderMaterial and patch.material.shader == load("res://shaders/wind_sway.gdshader"):
			patch.material.set_shader_parameter("wind_phase",1.4)
	print("rig ",a.rig_root.scale, " zoom ", cam.zoom," animation ",a.anim_player.current_animation," view ", root.size)
	var orig=modulate.color
	study.position=a.position
	level.process_mode=Node.PROCESS_MODE_DISABLED
	for node in level.get_children():
		if node is CanvasItem and not node in [a,study,modulate]:
			node.hide()
	for ui in level.find_children("*","CanvasLayer",true,false):
		ui.hide()
	var flat=ColorRect.new()
	flat.position=Vector2(-2000,-1500)
	flat.size=Vector2(4000,3000)
	flat.color=Color("151823")
	var plain=CanvasItemMaterial.new()
	plain.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	flat.material=plain
	flat.z_index=-60
	level.add_child(flat)
	for big in [false,true]:
		cam.zoom=Vector2.ONE*(1.72 if big else .88)
		cam.reset_smoothing()
		cam.force_update_scroll()
		var pt:Vector2=a.get_global_transform_with_canvas().origin
		print("feet ",pt)
		var w=336 if big else 184
		var h=566 if big else 302
		var sheet=Image.create_empty(w*5,h,false,root.get_texture().get_image().get_format())
		a.show()
		study.hide()
		env.glow_enabled=true
		env.adjustment_enabled=true
		modulate.color=orig
		await snap(sheet,0,pt,w,h)
		env.glow_enabled=false
		await snap(sheet,1,pt,w,h)
		env.adjustment_enabled=false
		await snap(sheet,2,pt,w,h)
		modulate.color=Color.WHITE
		await snap(sheet,3,pt,w,h)
		a.hide()
		study.show()
		await snap(sheet,4,pt,w,h)
		sheet.save_png(ProjectSettings.globalize_path("res://../art/red_hood/diagnosis_%s.png"%str(w)))
	level.queue_free()
	await process_frame
	await process_frame
	quit()


