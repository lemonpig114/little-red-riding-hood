extends SceneTree
# --path godot_project --fixed-fps 60 --script ../tools/natural_oak_walk.gd -- new_directory
# One continuous run. Only the initial approach to the stone uses placement.
const DT := 1.0 / 60.0
const PERIOD := 12
var s
var v
var h
var out: String
var tick := 0
var shots := 0
var last_stage := ""
var failed := false


func _initialize():
	run.call_deferred()


func step(stage: String, axis := 0.0, jump := false, held := false, up := false):
	await physics_frame
	var was_grounded: bool = h.is_on_floor()
	var was_climbing: bool = v.vine_climb.is_active()
	v.step(DT, axis, jump, false, false, false, false, held, false, up, false)
	s.spur.update_connection_view(s, DT)
	var climbing: bool = v.vine_climb.is_active()
	if v.ledge.is_active():
		stage="hang" if v.ledge.style_name()=="HANG" else "haul"
	if climbing:
		stage = "climb"
	elif was_climbing and v.vine_climb.top_out_count > 0:
		stage = "rim"
	var landed: bool = h.is_on_floor() and not was_grounded
	var transition := last_stage != stage
	if transition:
		print("STAGE ", tick, " ", stage, " pos=", h.position)
		last_stage = stage
	if v.hp != 3:
		push_error("Unexpected HP at frame %d" % tick)
		failed = true
	var arrived: bool = stage == "meadow" and h.position.x >= 22500.0
	if tick % PERIOD == 0 or transition or jump or landed or arrived:
		await RenderingServer.frame_post_draw
		var file := "walk_%04d_%s.jpg" % [tick, stage]
		var result := root.get_texture().get_image().save_jpg(out.path_join(file), 0.94)
		if result != OK:
			push_error("Could not save %s, error %d" % [file, result])
			failed = true
		else:
			shots += 1
			print("SHOT ", file, " pos=", h.position, " camera=", v.camera.position,
				" depth=", snappedf(v.portal.vista.play_depth, 0.01), " hp=", v.hp,
				" jump=", jump, " land=", landed, " grab=", climbing and not was_climbing)
	tick += 1


func walk_to(stage: String, x: float):
	for i in 245:
		if failed or h.position.x >= x:
			return
		await step(stage, 1.0)
	if h.position.x < x:
		push_error("Stopped short on %s at %s" % [stage, h.position])
		failed = true


func hop_to(stage: String, x: float, y: float):
	for i in 190:
		if failed:
			return
		var axis := 1.0 if absf(h.position.x - x) > 24.0 or v.ledge.is_active() else 0.0
		await step(stage, axis, i == 0, i < 56)
		if i > 10 and h.is_on_floor() and not v.ledge.is_active():
			break
	if not h.is_on_floor() or absf(h.position.x - x) > 220.0 or absf(h.position.y - y) > 90.0:
		push_error("Missed %s at %s" % [stage, h.position])
		failed = true


func traverse():
	for i in 8:
		await step("road")
	await hop_to("stone", 18260.0, -672.0)
	await hop_to("first_west", 18480.0, -944.0)
	await walk_to("first_west", 18630.0)
	await hop_to("first_east", 19020.0, -1300.0)
	await walk_to("first_east", 19262.0)
	await hop_to("oak_west", 19750.0, -1432.0)
	await walk_to("oak_west", 20030.0)
	var catches:int=v.ledge.finish_count
	await hop_to("oak_east", 20570.0, -1870.0)
	print("TREE_GRABS ", v.ledge.finish_count-catches)
	if v.ledge.finish_count<=catches:
		failed=true
	await walk_to("oak_east", 21225.0)
	if failed:
		return
	for i in 400:
		if v.vine_climb.top_out_count > 0 or failed:
			break
		if v.vine_climb.is_active():
			await step("climb", 0.0, false, false, true)
		else:
			await step("vine", 1.0, i == 0, i < 18, true)
	if v.vine_climb.top_out_count != 1:
		push_error("Missed vine or rim at %s" % h.position)
		failed = true
		return
	for i in 16:
		await step("rim")
	if not h.is_on_floor() or h.position.y > -2810.0:
		push_error("Unstable rim landing at %s" % h.position)
		failed = true
		return
	await walk_to("meadow", 22500.0)


func run():
	root.get_node("GameSettings").performance_display.hide()
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		quit(2)
		return
	out = ProjectSettings.globalize_path("res://../exports/valley/root_crown/").path_join(args[0])
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		quit(2)
		return
	s = preload("res://opening/dawn.tscn").instantiate()
	s.auto_test = true
	root.add_child(s)
	current_scene = s
	await physics_frame
	s.travel.place(s, 15010.0, true)
	s.spur.test_blade = true
	s.spur.cut = true
	s.spur.new_grove(s)
	v = s.spur.valley
	h = v.hero
	s.curtain.hide()
	for i in 8:
		await physics_frame
	v.room = 3
	v.portal_exits()
	v.show_time = 0.0
	v.basket_info = 0.0
	v.ledge.reset()
	v.vine_climb.reset()
	h.position = v.point(18020.0) - Vector2(0, 3)
	h.velocity = Vector2.ZERO
	h._set_facing(1)
	v.hp = 3
	# Let the opening apply its actual room-3 stride, jump and character scale.
	s.spur.grove_step(s, DT, 0., false)
	s.hint.hide()
	print("GAIT ", h.move_speed, " ", h.jump_velocity, " ", h.scale)
	v._update_daylight(1.0, true)
	v.ui.queue_redraw()
	v.camera.position = h.position + Vector2(140, -310)
	v.follow(1.0)
	v.camera.reset_smoothing()
	s.hood_light.refresh(s)
	await traverse()
	var passed: bool = not failed and v.room == 3 and h.is_on_floor() and h.position.x >= 22500.0 and h.position.y < -2800.0
	print("OAK_WALK ", passed, " pos=", h.position, " ticks=", tick, " shots=", shots,
		" grabs=", v.vine_climb.grab_count, " tops=", v.vine_climb.top_out_count)
	unload_current_scene()
	for i in 5:
		await process_frame
	quit(0 if passed else 1)
