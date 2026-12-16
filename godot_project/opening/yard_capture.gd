extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var out=ProjectSettings.globalize_path("res://../exports/dawn/")
	var quick="quick" in OS.get_cmdline_user_args()
	for i in (6 if quick else 720):
		await physics_frame
		if quick:s.time=[5.2,6.3,6.5,7.5,8.5,9.5][i]
		s.step(1./60.,1. if s.time>3. and s.time<7.28 else 0.,false)
		var b=smoothstep(2.4,5.75,s.time) if not quick else (0. if i<2 else 1.)
		s.cam.position=Vector2(442,-236).lerp(Vector2(1298,-154),b)
		s.cam.zoom=Vector2.ONE*lerpf(3.,1.94,b)
		s.cam.force_update_scroll()
		s.sky.position=s.cam.position
		s.sky.update_view(s.cam.position.x,s.cam.position.y,0.)
		s.room.follow(s.cam.position.x)
		s.captions.hide()
		s.hint.hide()
		if quick or i in [83,128,393,462,589]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+"yard%d.png"%i)
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	for i in 6:await process_frame
	quit()
