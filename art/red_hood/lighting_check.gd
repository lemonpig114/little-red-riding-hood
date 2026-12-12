extends SceneTree

func _initialize():
	run.call_deferred()

func shot(title: String, zoom: float, rect: Rect2i, camera: Camera2D):
	camera.zoom=Vector2.ONE*zoom
	camera.reset_smoothing()
	camera.force_update_scroll()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image().get_region(rect)
	var stem="res://../art/red_hood/"
	var path=ProjectSettings.globalize_path(stem+title)
	if "--original" in OS.get_cmdline_user_args():
		img.save_png(path+"_original.png")
	else:
		img.save_png(path+"_current.png")
		var old=Image.load_from_file(path+"_original.png")
		var pair=Image.create_empty(rect.size.x*2,rect.size.y,false,img.get_format())
		var r=Rect2i(Vector2i.ZERO,rect.size)
		pair.blit_rect(old,r,Vector2i.ZERO)
		pair.blit_rect(img,r,Vector2i(rect.size.x,0))
		pair.save_png(path+"_pair.png")

func run():
	var level=load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	current_scene=level
	var a=level.get_node("Player")
	var camera=a.get_node("Camera2D")
	for ui in level.find_children("*","CanvasLayer",true,false):
		ui.hide()
	for i in 39:
		await physics_frame
	level.process_mode=Node.PROCESS_MODE_DISABLED
	await shot("play",0.88,Rect2i(750,357,420,370),camera)
	await shot("full",2.5,Rect2i(711,131,498,830),camera)
	await shot("portrait",5.4,Rect2i(688,0,544,574),camera)
	a._apply_blink_frame(3)
	await shot("blink",5.4,Rect2i(688,0,544,574),camera)
	a._apply_blink_frame(0)
	level.process_mode=Node.PROCESS_MODE_INHERIT
	Input.action_press("attack")
	for i in 3:
		await physics_frame
	Input.action_release("attack")
	for i in 11:
		await physics_frame
	level.process_mode=Node.PROCESS_MODE_DISABLED
	await shot("swing",1.3,Rect2i(711,260,752,536),camera)
	level.queue_free()
	await process_frame
	await process_frame
	quit()
