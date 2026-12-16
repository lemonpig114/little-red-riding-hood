extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var out=ProjectSettings.globalize_path("res://../exports/dawn/")
	for i in 960:
		await physics_frame
		var t=i/60.
		s.step(1./60.,1. if t>7.6 and t<10.8 else 0.,false)
		var a=smoothstep(3.2,5.,t)
		var b=smoothstep(8.4,10.7,t)
		s.cam.position=Vector2(95,-435).lerp(Vector2(476,-225),a).lerp(Vector2(1190,-325),b)
		s.cam.zoom=Vector2.ONE*lerpf(lerpf(1.03,3.05,a),1.04,b)
		s.sky.position=s.cam.position
		s.sky.update_view(s.cam.position.x,s.cam.position.y,0.)
		s.room.follow(s.cam.position.x)
		s.captions.hide()
		s.hint.hide()
		if i in [124,320,395,690,802]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+"wind%d.png"%i)
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	for i in 6:await process_frame
	quit()
