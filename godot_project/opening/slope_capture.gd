extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var prefix=OS.get_cmdline_user_args()[0]
	for i in 653:
		await physics_frame
		s.step(1./60.,1. if i>200 else 0.,false)
		if i in [72,210,289,385,475,575,650]:
			await RenderingServer.frame_post_draw
			print(i," ",s.hero.position)
			root.get_texture().get_image().save_png("res://../exports/dawn/"+prefix+str(i)+".png")
	s.queue_free()
	for i in 6:await process_frame
	quit()
