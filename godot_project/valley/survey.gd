extends SceneTree
var s=preload("valley.tscn").instantiate()

func _initialize():
	if "survey" not in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func run():
	root.add_child(s)
	for shot in [[5,1780,0],[5,2860,780],[41,2100,375],[26,2340,230],[34,1480,0],[0,700,0],[12,2150,-365]]:
		var i=shot[0]
		s.state.dry=i==34
		s.load_room(i)
		s.hero.position=Vector2(shot[1],shot[2])
		s.follow(1.)
		for j in 13:
			await physics_frame
			s.step(.016,0.,false,false,false,false,false,false)
		s.shade=0.
		s.inv=0.
		s.hero.modulate=Color.WHITE
		s.show_time=0.
		s.ui.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var file="res://../exports/valley/%s_%s.png"%[i,shot[1]]
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../exports/valley/%s_%s.png"%[i,shot[1]]))
		print(file)
	quit()
