extends SceneTree
# --fixed-fps 60 --write-movie ../exports/dawn/detail.avi --script res://opening/detail_capture.gd
func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var out=ProjectSettings.globalize_path("res://../exports/dawn/")
	DirAccess.make_dir_recursive_absolute(out)
	for i in 900:
		await physics_frame
		var t=i/60.
		s.step(1./60.,1. if t<5.23 else 0.,false)
		if t>=2.6:
			var k=smoothstep(2.6,7.9,t)
			var j=smoothstep(7.9,10.7,t)
			var anchor=Vector2(204,-242).lerp(Vector2(488,-284),k).lerp(Vector2(1000,-484),j)
			var blend=smoothstep(2.6,4.7,t)
			s.cam.position=s.cam.position.lerp(anchor,blend)
			s.cam.zoom=s.cam.zoom.lerp(Vector2.ONE*lerpf(2.14,2.26,j),blend)
			s.sky.position=s.cam.position
			s.sky.update_view(s.cam.position.x,s.cam.position.y,0.)
			s.room.follow(s.cam.position.x)
			s.captions.modulate.a*=1.-smoothstep(2.7,3.34,t)
			s.hint.hide()
		if i in [104,413,680,732]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+"detail%d.png"%i)
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	for i in 6:await process_frame
	quit()
