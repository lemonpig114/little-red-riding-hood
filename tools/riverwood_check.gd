extends SceneTree
# From godot_project: --script ../tools/riverwood_check.gd --fixed-fps 60 -- survey
func _initialize():
	if "survey" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../exports/valley"))
	go.call_deferred()
func go():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:await process_frame
	var s=current_scene
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,0,-1,Vector2(1770,0),1)
	s.curtain.hide()
	var v=s.spur.valley
	for px in [1770,2360,2850,3200,3460,4330,4640,5550,6430]:
		v.hero.position=v.point(px) if px<3000 else Vector2(px,-45 if px<3800 else -208)
		if px==3200:v.hero.position=Vector2(px,-532)
		v.hero.velocity=Vector2.ZERO
		v.camera.position=v.hero.position+Vector2(168,-296)
		for j in 10:await physics_frame
		var g=v.portal.vista.grove
		var pt=v.hero.position
		var projection=g.lens.unproject_position(Vector3(pt.x*.01,-pt.y*.01,0.))
		var error=(g.position+(projection-Vector2(g.view.size)*.5)*g.scale).distance_to(pt)
		print("registration ",px," ",error)
		if error>=.1:
			quit(3)
			return
		if px==2360:
			for k in 30:await process_frame
			var start=Time.get_ticks_usec()
			for k in 45:await process_frame
			print("COST ",(Time.get_ticks_usec()-start)/45000.,"ms ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path("res://../exports/valley/river%s.jpg"%px),.94)
	quit()
