extends SceneTree
# --path godot_project --script ../tools/root_crown_review.gd --fixed-fps 60 -- new_review hours
# Use a different named directory for each pass. Never overwrite the reference.
var output_dir: String
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		quit(2)
		return
	output_dir = ProjectSettings.globalize_path("res://../exports/valley/root_crown/") + args[0]
	DirAccess.make_dir_recursive_absolute(output_dir)
	run.call_deferred()


func snap(v, s, tag: String, pos: Vector2, facing: int = 1, on_ground: bool = true):
	if v.ledge:
		v.ledge.reset()
	if v.vine_climb:
		v.vine_climb.reset()
	var target_pos: Vector2 = (v.point(pos.x) - Vector2(0, 3)) if on_ground else (pos - Vector2(0, 3))
	v.hero.position = target_pos
	v.hero._set_facing(facing)
	v.hero.velocity = Vector2.ZERO
	v.room = 1 if pos.x < 6260.0 else (2 if pos.x < v.Portal.PASS_WIDTH else 3)
	v.portal_exits()
	v.camera.position = v.hero.position + Vector2(facing * 140.0, -310.0)
	v.follow(1.0)
	v.camera.reset_smoothing()
	for i in 12:
		await physics_frame
		v.step(1.0 / 60.0, 0.0, false, false, false, false, false, false, false)
		s.spur.update_connection_view(s, 1.0 / 60.0)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := output_dir + "/" + tag + ".jpg"
	img.save_jpg(path, 0.90)
	print("SAVED ", path, " hero=", v.hero.position, " depth=", snappedf(v.portal.vista.play_depth, 0.01))


func snap_vine(v, s, tag: String, pos: Vector2, facing: int = 1):
	if v.ledge:
		v.ledge.reset()
	if v.vine_climb:
		v.vine_climb.reset()
	v.hero.position = pos
	v.hero._set_facing(facing)
	v.hero.velocity = Vector2.ZERO
	v.room = 3
	v.portal_exits()
	v.camera.position = pos + Vector2(facing * 120.0, -280.0)
	v.follow(1.0)
	v.camera.reset_smoothing()
	for i in 12:
		await physics_frame
		v.step(1.0 / 60.0, 0.0, false, false, false, false, false, false, false, i < 6, false)
		s.spur.update_connection_view(s, 1.0 / 60.0)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := output_dir + "/" + tag + ".jpg"
	img.save_jpg(path, 0.90)
	print("SAVED ", path, " hero=", v.hero.position, " climbing=", v.vine_climb.is_active(), " depth=", snappedf(v.portal.vista.play_depth, 0.01))


func hours(v,s,tag):
	for hp in [3,2,1,4]:
		v.hp = hp
		v._update_daylight(1., true)
		v.ui.queue_redraw()
		v.follow(1.)
		v.camera.reset_smoothing()
		s.hood_light.refresh(s)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.save_jpg(output_dir + "/" + tag + "_hp%d.jpg" % hp, .94)
		assert(is_equal_approx(v.portal.vista.grove.last_loss, v.daylight_loss))
		print(tag, " hp=", hp, " exposure=", v.daylight_loss)


func run():
	root.get_node("GameSettings").performance_display.hide()
	var survey := "hours" in OS.get_cmdline_user_args()
	var s = preload("res://opening/dawn.tscn").instantiate()
	s.auto_test = true
	root.add_child(s)
	current_scene = s
	await physics_frame
	var r = s.spur
	s.travel.place(s, 15010.0, true)
	r.test_blade = true
	r.cut = true
	r.new_grove(s)
	var v = r.valley
	v.room = 3
	r.grove_step(s, 1./60., 0., false)
	s.hint.hide()
	v.show_time = 0.
	v.basket_info = 0.
	s.curtain.hide()
	for i in 8:
		await physics_frame
	await snap(v, s, "00a_bridge_backdrop_5200", Vector2(5480.0, -208.0), 1, false)
	if survey:
		await snap(v, s, "00b_entry", Vector2(16300.0, 0.0))
		await snap(v, s, "00c_entry", Vector2(17600.0, 0.0))
	await snap(v, s, "00_first_oak_18500", Vector2(18500.0, 0.0), 1, true)
	await snap(v, s, "01_giant_tree_roots_20300", Vector2(20300.0, 0.0), 1, true)
	if survey:
		await hours(v,s,"oak")
		await snap(v, s, "01a_oak_shore", Vector2(20650.0, 0.0))
	await snap(v, s, "01b_spring_21000", Vector2(21000.0, 0.0))
	if survey:
		await hours(v,s,"spring")
	await snap(v, s, "02_right_oakA_road_22100", Vector2(22100.0, 0.0), 1, true)
	await snap(v, s, "02b_root_arch_midroad_22650", Vector2(22650.0, 0.0), 1, true)
	await snap(v, s, "03_combat_glade_mtn_23800", Vector2(23800.0, 0.0), 1, true)
	if survey:
		await snap(v,s,"03a_first_west",Vector2(18580.,-958.),1,false)
		await snap(v,s,"03b_first_east",Vector2(19100.,-1340.),1,false)
		await snap(v,s,"03c_west_tip",Vector2(19735.,-1446.),1,false)
		await snap(v,s,"03d_west",Vector2(20090.,-1448.),1,false)
	await snap(v,s,"04_giant_midfork_20450",Vector2(20458.,-1858.),1,false)
	if survey:
		await hours(v,s,"fork")
		await snap(v,s,"04a_east",Vector2(20820.,-1918.),1,false)
	await snap(v,s,"05_east_tip",Vector2(21247.,-1907.),1,false)
	await snap_vine(v,s,"06_long_ivy",Vector2(21752.,-1966.),1)
	if survey:
		await snap_vine(v,s,"06a_rock",Vector2(21812.,-2330.),1)
		await snap_vine(v,s,"06b_rim",Vector2(21818.,-2675.),1)
		await snap(v,s,"06c_turn",Vector2(21932.,-2845.),1,false)
		await hours(v,s,"meadow")
		await snap(v,s,"06d_lookback",Vector2(21850.,-2838.),-1,false)
		await snap(v,s,"06e_west",Vector2(20860.,-2685.),-1,false)
		await snap(v,s,"06f_west_edge",Vector2(19640.,-2686.),-1,false)
	await snap(v, s, "07_mtn_summit_west_23300", Vector2(23300.0, -2735.0), 1, false)
	await snap(v, s, "07b_saddle_24200", Vector2(24200.0, -2735.0), 1, false)
	if survey:
		await hours(v,s,"saddle")
	await snap(v, s, "08_west_slope", Vector2(20150.0, -2736.0), -1, false)
	if survey:
		await snap(v, s, "08b_west", Vector2(18070.,-3010.), -1, false)
		await snap(v, s, "08c_return", Vector2(18940.,-2828.), 1, false)
	await snap(v, s, "09_mtn_peak_vine2_25450", Vector2(25450.0, -2640.0), 1, false)
	await snap(v, s, "10_mtn_peak_top_26800", Vector2(26800.0, -3205.0), 1, false)
	if survey:
		await hours(v,s,"peak")
		await snap(v, s, "10b_mountain_east", Vector2(27700.,-3180.), 1, false)
	await snap(v, s, "11_hollow_tree_27750", Vector2(27750.0, 0.0), 1, true)
	unload_current_scene()
	for i in 5:
		await process_frame
	print("MOUNTAIN_REVIEW_DONE")
	quit(0)
