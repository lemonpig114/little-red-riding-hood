extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var out=ProjectSettings.globalize_path("res://../exports/dawn/pasture/")
	DirAccess.make_dir_recursive_absolute(out)
	s.captions.hide()
	s.hint.hide()
	s.curtain.hide()
	var counts=[]
	counts.resize(s.sky.poses.size())
	counts.fill(0)
	for i in 73:
		await physics_frame
		s.step(1./12.,0.,false)
		s.cam.position=Vector2(1190,-325) if i==0 else Vector2(5190,-310)
		s.cam.zoom=Vector2.ONE*(1.04 if i==0 else 3.35)
		s.sky.position=s.cam.position
		s.sky.update_view(s.cam.position.x,s.cam.position.y,0.)
		s.room.follow(s.cam.position.x)
		for j in counts.size():
			counts[j]+=int(s.sky.poses[j].visible)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"view%02d.png"%i)
	print("Pose counts: ",counts)
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	for i in 6:await process_frame
	quit(1 if counts.min()==0 or counts.max()==73 else 0)
