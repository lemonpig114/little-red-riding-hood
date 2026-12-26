extends SceneTree
## Compare the actual Dawn + valley composite, including the road handover.
## --script ../tools/valley_render_check.gd -- survey tag --save-root=user://render_check/
## Add --fixed-fps 60 before --script and --capture after the tag for PNGs.
## --compare also draws the hidden road as a control at each identical camera.
## --reverse runs the live comparison in the opposite order.
## --isolate holds the two forest textures for the paired draws only. This
## separates the road composite from GPU variation on overlapping foliage.

var out: String
var capture: bool
var compare: bool
var isolate: bool
var differences := 0
var comparisons := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] != "survey" or not args[1].is_valid_identifier() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	capture = "--capture" in args
	compare = "--compare" in args
	isolate = "--isolate" in args
	var reverse := "--reverse" in args
	out = ProjectSettings.globalize_path("res://../exports/valley/render_check/" + args[1] + "/")
	DirAccess.make_dir_recursive_absolute(out)
	seed(104)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120
	var s = preload("res://opening/dawn.tscn").instantiate()
	s.auto_test = true
	root.add_child(s)
	current_scene = s
	await physics_frame
	s.morning.active = true
	s.morning.drawn = true
	s.spur.cut = true
	s.spur.restore_grove(s, 0, -1, Vector2(2360, 0), 1)
	s.curtain.hide()
	var v = s.spur.valley
	v.show_time = 0.
	v.basket_info = 0.
	print("Window ", root.size, "  valley ", s.spur.view.size, "  cap ", Engine.max_fps,
		"  VSync ", DisplayServer.window_get_vsync_mode(), "  isolate ", isolate)
	var points := [2360, 4640, 5750, 9250, 17100]
	if capture:
		points = [-1260, -970, -650, -600, 0, 2360, 4640, 5750, 9250, 17100, 20500, -980, -1280]
	for x in points:
		v.room = 3 if x >= v.portal.PASS_WIDTH else (2 if x >= v.portal.PASS_START else (1 if x >= v.portal.EDGE else 0))
		v.hero.position = Vector2(x, v.portal.DECK_Y) if v.room == 1 else v.point(x)
		v.camera.position = v.hero.position + Vector2(168, -296)
		for hp in ([4, 2, 1] if capture and x > 0 else [4]):
			v.hp = hp
			v._update_daylight(1., true)
			v.ui.queue_redraw()
			v.follow(1.)
			v.camera.reset_smoothing()
			s.spur.update_connection_view(s, 0.)
			s.hood_light.refresh(s)
			v.reset_physics_interpolation()
			assert(not s.visible and not s.spur.view.transparent_bg and v.hero.is_visible_in_tree())
			if x >= 0:
				for vp in [s.midground.far_vp, s.midground.near_vp, s.crossing.river.survey]:
					assert(vp.render_target_update_mode == SubViewport.UPDATE_DISABLED)
			elif x < -700:
				assert(s.midground.near_vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
			var label := "%s_%s" % [x, hp]
			if capture or not compare or reverse:
				await sample(s, label)
			if compare and not capture:
				s.show()
				s.crossing.light(s)
				await sample(s, label + " control")
				s.hide()
				s.spur.update_connection_view(s, 0.)
				if not reverse: await sample(s, label)
	if capture:
		s.spur.close_grove(s)
		s.spur.outer_camera(s, 1. / 60.)
		assert(s.visible and s.hero.is_visible_in_tree())
		await sample(s, "return")
	unload_current_scene()
	for i in 6: await process_frame
	print("RENDER CHECK COMPLETE  compared: ", comparisons, "  different: ", differences)
	quit(1 if differences else 0)

func sample(s, label: String) -> void:
	for i in (6 if capture else 32):
		await process_frame
	if capture:
		if compare and s.spur.valley:
			# No simulation, animation or shader clock step between the two draws.
			comparisons += 1
			var held := {}
			if isolate:
				var grove = s.spur.valley.portal.vista.grove
				for vp in [grove.view, grove.fg_view]:
					held[vp] = vp.render_target_update_mode
					vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			s.show()
			s.crossing.light(s)
			RenderingServer.force_draw(false, 0.)
			var control := root.get_texture().get_image()
			s.hide()
			s.spur.update_connection_view(s, 0.)
			RenderingServer.force_draw(false, 0.)
			var optimized := root.get_texture().get_image()
			if control.get_data() != optimized.get_data():
				differences += 1
				control.save_png(out + label + "_control.png")
				optimized.save_png(out + label + "_optimized.png")
				RenderingServer.force_draw(false, 0.)
				root.get_texture().get_image().save_png(out + label + "_repeat.png")
				print("Different pixels: ", label)
			for vp in held:
				vp.render_target_update_mode = held[vp]
		await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png(out + label + ".png")
		assert(err == OK)
		return
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var first := Engine.get_frames_drawn()
	while Time.get_ticks_usec() - start < 2000000:
		await RenderingServer.frame_post_draw
	var elapsed := Time.get_ticks_usec() - start
	var count := Engine.get_frames_drawn() - first
	var fps := count * 1e6 / elapsed
	print("%s  %.1f fps  %.2f ms  %d calls  %d primitives  road views %d/%d/%d" % [
		label, fps, elapsed * .001 / count,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		s.midground.far_vp.render_target_update_mode, s.midground.near_vp.render_target_update_mode,
		s.crossing.river.survey.render_target_update_mode])
