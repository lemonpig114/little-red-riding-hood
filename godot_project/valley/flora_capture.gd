extends SceneTree

func _initialize():
	if not "test" in OS.get_cmdline_user_args():
		quit(1)
		return
	run.call_deferred()

func run():
	var s=preload("valley.tscn").instantiate()
	root.add_child(s)
	s.state.cut=true
	s.load_room(0)
	s.hero.position=Vector2(772,-8)
	s.ui.hide()
	if "v2" in OS.get_cmdline_user_args():
		var folder=ProjectSettings.globalize_path("res://../exports/valley/flora_v2_frames/")
		DirAccess.make_dir_recursive_absolute(folder)
		var shots=[Vector3(3540,23,1.37),Vector3(3120,-850,1.10),Vector3(4590,-145,1.16),Vector3(5780,-300,1.30)]
		for i in 720:
			await physics_frame
			var shot=shots[i/180]
			s.step(1./60,0,false,false,false,false,false,false)
			s.camera.position=Vector2(shot.x,shot.y)
			s.camera.zoom=Vector2.ONE*shot.z
			s.portal.follow(s.camera.position,0.)
			if i%2==0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(folder+"%03d.jpg" % (i/2),.97)
		quit()
		return
	s.camera.zoom=Vector2.ONE*1.58
	for i in 360:
		await physics_frame
		var axis=0
		if i>=95 and i<165 and s.hero.position.x<1440:axis=1
		if i>=222 and i<300 and s.hero.position.x>770:axis=-1
		s.step(1./60,axis,false,false,false,false,false,false)
		s.camera.position=Vector2(1100,-117)
		s.portal.follow(s.camera.position,0.)
		if i%2==0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path("res://../exports/valley/flora_frames/%03d.jpg" % (i/2)),.97)
	quit()
