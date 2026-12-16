extends SceneTree
func _initialize():
	if "test" not in OS.get_cmdline_user_args():quit(1);return
	run.call_deferred()

func run():
	var s=preload("valley.tscn").instantiate()
	root.add_child(s)
	s.state.cut=true
	s.load_room(1)
	s.shade=0.
	s.inv=0.
	s.show_time=0.
	var h=s.hero
	s.camera.zoom=Vector2.ONE*1.55
	var path=ProjectSettings.globalize_path("res://").path_join("../exports/valley/stride/")
	DirAccess.make_dir_recursive_absolute(path)
	var dashes=0
	for i in 180:
		await physics_frame
		var axis=1 if i<82 else (0 if i<98 or i>=160 else -1)
		s.step(1./60,axis,false,false,i in [52,120],false,false,false)
		if i in [52,120] and h._is_dashing:dashes+=1
		if not h.bone_foot1.global_position.is_finite() or not h.bone_foot2.global_position.is_finite():
			push_error("Invalid foot transform")
			quit(1)
			return
		s.camera.position=h.position+Vector2(0,-142)
		if i in [0,20,24,28,32,36,40,44,48,52,54,56,58,60,62,64,66,68,74,90,112,125]:
			print(i," ",h.anim_player.current_animation," ",h.anim_player.current_animation_position," ",h.position," ",h.bone_foot1.global_position-h.position," ",h.bone_foot2.global_position-h.position)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().get_region(Rect2i(320,120,640,520)).save_png(path+"%03d.png"%i)
	quit(int(dashes!=2 or h._is_dashing or not h.is_on_floor() or h.rush_weight>0.))
