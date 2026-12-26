extends SceneTree
# Record the actual transition, including camera inertia and the last stride off the vine.
const DT := 1.0 / 60.0

func _initialize():
	run.call_deferred()


func run():
	root.get_node("GameSettings").performance_display.hide()
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		quit(2)
		return
	var out := ProjectSettings.globalize_path("res://../exports/valley/root_crown/") + args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var s = preload("res://opening/dawn.tscn").instantiate()
	s.auto_test = true
	root.add_child(s)
	current_scene = s
	await physics_frame
	s.travel.place(s, 15010.0, true)
	s.spur.test_blade = true
	s.spur.cut = true
	s.spur.new_grove(s)
	var v = s.spur.valley
	var h = v.hero
	v.show_time = 0.0
	v.basket_info = 0.0
	s.curtain.hide()
	for i in 8:
		await physics_frame
	v.room = 3
	v.portal_exits()
	v.ledge.reset()
	v.vine_climb.reset()
	h.position = Vector2(21024, -1882)
	h.velocity = Vector2.ZERO
	h._set_facing(1)
	s.spur.grove_step(s, DT, 0., false)
	s.hint.hide()
	v.camera.position = h.position + Vector2(140, -310)
	v.follow(1.0)
	v.camera.reset_smoothing()
	var launch := -1
	var landed := -1
	for i in 625:
		await physics_frame
		if h.position.x >= 21225.0 and launch < 0:
			launch = i
		var climbing: bool = v.vine_climb.is_active()
		var run_right := i >= 14 and not climbing and (landed < 0 or i > landed + 16)
		v.step(DT, float(run_right), i == launch, false, false, false, false,
			launch >= 0 and i < launch + 18, false, launch >= 0 and landed < 0, false)
		s.spur.update_connection_view(s, DT)
		if v.vine_climb.top_out_count > 0 and landed < 0:
			landed = i
		print(i, " pos=", h.position, " depth=", snappedf(v.portal.vista.play_depth, 0.01),
			" camera=", v.camera.position, " climb=", v.vine_climb.is_active(), " landed=", landed)
		var at_lip: bool = h.position.y < -2700. and (landed < 0 or i < landed + 15)
		if i % 8 == 0 or i == launch or i == landed or (at_lip and i % 2 == 0):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out + "/turn_%03d.jpg" % i, 0.93)
		if h.position.x >= 22500.0:
			break
	var passed: bool = landed > 0 and h.is_on_floor() and h.position.y < -2800.0 and h.position.x >= 22500.0
	print("ASCENT ", passed, " jump=", launch, " landed=", landed)
	# The return turn shows the other face of the bough after the climb.
	for i in 245:
		await physics_frame
		v.step(DT, -1.0, false, false, false, false, false, false, false, false, false)
		s.spur.update_connection_view(s, DT)
		if h.position.x <= 20900.0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out + "/return.jpg", 0.93)
			print("RETURN ", h.position, " grounded=", h.is_on_floor())
			break
	unload_current_scene()
	for i in 5:
		await process_frame
	quit(0 if passed else 1)
