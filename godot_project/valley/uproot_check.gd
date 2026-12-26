extends SceneTree
# Root Crown: first tree, two load-bearing oak limbs, long cliff vine,
# the two trees west of the meadow, high meadow, glade and exits.

var v
var h
var failed := false
const DT := 1.0 / 60.0


func _initialize():
	if "test" not in OS.get_cmdline_user_args():
		quit(1)
		return
	go.call_deferred()


func check(ok: bool, msg: String):
	if not ok:
		push_error("FAIL %s at %s (room=%d)" % [msg, h.position if is_instance_valid(h) else Vector2.ZERO, v.room if is_instance_valid(v) else -1])
		failed = true
	else:
		print("PASS ", msg, " ", h.position)


func step(axis := 0.0, jump := false, held := false, down := false, dash := false, c_up := false, c_down := false):
	await physics_frame
	v.step(DT, axis, jump, false, dash, false, false, held, down, c_up, c_down)


func place(p: Vector2):
	if v.ledge:
		v.ledge.reset()
	if v.vine_climb:
		v.vine_climb.reset()
	h.position = p - Vector2(0, 3)
	h.velocity = Vector2.ZERO
	for i in 8:
		await step()


func walk_to(target_x: float, max_frames: int = 320):
	var dir := 1.0 if target_x > h.position.x else -1.0
	for i in max_frames:
		if (dir > 0.0 and h.position.x >= target_x) or (dir < 0.0 and h.position.x <= target_x):
			break
		await step(dir)


func hop_to(target: Vector2, dir: float, y_tol: float = 65.0, x_tol: float = 210.0, label: String = ""):
	var jumped := false
	for frame in 190:
		var run := dir if absf(target.x - h.position.x) > 24.0 else 0.0
		if v.ledge and v.ledge.is_active():
			run = dir
		await step(run, not jumped, frame < 56)
		jumped = true
		if frame > 10 and h.is_on_floor() and (not v.ledge or not v.ledge.is_active()):
			break
	var tag := label if label != "" else ("hop_to " + str(target))
	check(h.is_on_floor() and absf(h.position.y - target.y) < y_tol and absf(h.position.x - target.x) < x_tol, tag)


func go():
	v = preload("valley.tscn").instantiate()
	root.add_child(v)
	v.state.cut = true
	v.load_room(2, 1)
	h = v.hero

	# 0. Regression guard: verify Old Post Bridge (x=5480) distant painted forest backdrop covers full screen!
	v.portal.vista.follow(Vector2(5480.0, -518.0), 1.0, true)
	var fw: float = v.portal.vista.Woods.get_width() * 2.64
	var f0_l: float = v.portal.vista.forest.position.x
	var f0_r: float = f0_l + fw
	var f1_r: float = v.portal.vista.forest_east.position.x
	var f1_l: float = f1_r - fw
	var cov_l: float = minf(f0_l, f1_l)
	var cov_r: float = maxf(f0_r, f1_r)
	check(cov_l <= 4200.0 and cov_r >= 6800.0, "Old Post Bridge distant woodland backdrop fully covers bridge viewport")

	# 1. Seamless walk across Whiteflower Pass -> Root Crown border (x=16200)
	await place(v.point(16020.0))
	await walk_to(16450.0, 120)
	check(v.room == 3 and h == v.hero and v.shade == 0.0 and h.position.x > 16400.0, "seamless border 2->3")
	check(v.vine_climb != null and v.vine_climb.TEMP_CLIMB_UNLOCKED_BY_DEFAULT and v.vine_climb.is_unlocked(),
		"climb temp unlocked by default")
	check(v.mobs.size() == 1 and v.mobs[0].encounter == 3, "single Stitch Rabbit in Room 3")
	check(v.portal.vista.play_depth < 0.05, "camera play_depth stays 0.0 on lower forest road")

	# 2. Verify ONLY high-altitude mountain cliff vines exist (ZERO low vines on side trees!)
	var vines: Array = v.portal.roots.vines
	check(vines.size() == 2, "only 2 high mountain cliff vines present")
	var ivy = vines[0]
	check(ivy.id == "Vine_MountainWestCliff" and ivy.bot_y <= -1400.0 and ivy.bot_y - ivy.top_y > 1150.0,
		"long ivy reaches the outer bough without providing a ground shortcut")
	check(vines[1].bot_y < -2600.0 and v.portal.roots.find_vine_near(Vector2(22150., -940.), 84.).is_empty(),
		"second cleft stays on the ridge, no side-tree vines")

	# 3. West mossy granite boulder stand + S+Space drop-through
	await place(Vector2(17495.0, -600.0))
	check(h.is_on_floor() and absf(h.position.y + 596.0) < 12.0, "stand on West Mossy Boulder 1")
	await step(0.0, true, false, true)
	for i in 35:
		await step()
	check(h.is_on_floor() and absf(h.position.y - v.floor_at(h.position.x)) < 12.0, "drop through West Boulder onto road")

	# A late jump near the trunk should still catch the underside of the high bough.
	await place(Vector2(20170., -1455.))
	await walk_to(20272., 65)
	check(h.is_on_floor() and absf(h.position.y + 1440.) < 45., "late takeoff on the lower bough")
	var overhead_before: int = v.ledge.hang_grab_count
	await hop_to(Vector2(20660., -1896.), 1., 78., 160., "late takeoff -> overhead branch")
	check(v.ledge.hang_grab_count > overhead_before and h.is_on_floor(), "late jump grabs underside of high bough")

	# 4. Climb the two valley oaks without using ivy.
	await place(v.point(18020.0))
	await hop_to(Vector2(18260.0, -672.0), 1.0, 30.0, 150.0, "Road -> Boulder_Tree1")
	await hop_to(Vector2(18480.0, -944.0), 1.0, 75.0, 190.0, "Boulder_Tree1 -> FirstOak_WestLimb")
	await walk_to(18630., 78)
	var first_catches: int = v.ledge.finish_count
	await hop_to(Vector2(19020., -1300.), 1., 75., 195., "FirstOak_WestLimb -> FirstOak_EastLimb")
	check(v.ledge.finish_count > first_catches, "catch and pull up on the first oak")
	await walk_to(19262., 92)
	await hop_to(Vector2(19750., -1432.), 1., 62., 125., "FirstOak_EastLimb -> Giant_LowWest")
	await walk_to(20030., 120)
	check(h.is_on_floor() and absf(h.position.y + 1420.)<32., "walk into the gap below the upper limb")
	var catches: int = v.ledge.finish_count
	await hop_to(Vector2(20570., -1870.), 1., 70., 148., "Giant_LowWest -> Giant_MidEast")
	check(v.ledge.finish_count > catches, "catch and pull up to high branch using normal input")
	await walk_to(21225., 190)
	check(h.is_on_floor() and h.position.x >= 21225. and absf(h.position.y+1886.) < 22.,
		"continuous east limb to the ivy")
	check(absf(v.portal.vista.play_depth - 10.12)<1.3,
		"camera follows the east limb without zooming through the crown")

	# 5. Jump to the foot of the long ivy, climb and cross the rim.
	var jumped_vine := false
	var max_grip_motion := 0.0
	var max_lift_motion := 0.0
	for frame in 320:
		if v.vine_climb.top_out_count >= 1 and not v.vine_climb.is_active():
			break
		if v.vine_climb.is_active():
			var prev_foot: Vector2 = h.position
			var prev_view: Vector2 = v.camera.position
			await step(0.0, false, false, false, false, true, false)
			max_grip_motion = maxf(max_grip_motion, h.position.distance_to(prev_foot))
			max_lift_motion = maxf(max_lift_motion, absf(v.camera.position.y - prev_view.y))
		else:
			var do_jump := not jumped_vine
			jumped_vine = true
			await step(1.0, do_jump, frame < 18, false, false, true, false)
	for i in 16:
		await step()
	check(v.vine_climb.grab_count >= 1 and v.vine_climb.top_out_count >= 1, "climbed High Mountain Cliff Vine 1")
	check(max_grip_motion < 14.0 and max_lift_motion < 10.0,
		"continuous vine hold and step-over at 60 Hz, foot %.2f, camera Y %.2f" % [max_grip_motion, max_lift_motion])
	check(h.is_on_floor() and absf(h.position.x - 21932.) < 22. and absf(h.position.y + 2838.) < 12.,
		"topped out onto REAL continuous Mountain Summit West Ridge")
	check(absf(v.portal.vista.play_depth - 32.0) < 0.8,
		"camera play_depth locks cleanly to 32.0m on deep Mountainside Viewpoint")

	# 6. Verify solid Mountain Summit does NOT allow S+Space drop-through (Space jumps up & lands back on summit!)
	var summit_y: float = h.position.y
	await step(0.0, true, false, true)
	for i in 75:
		await step()
		if i > 10 and h.is_on_floor():
			break
	check(h.is_on_floor() and absf(h.position.y - summit_y) < 30.0, "solid Mountain Summit blocks S+Space drop-through")

	# 7. Walk west from the middle of the slope. No jump for over 23 metres.
	var west_start: float = h.position.x
	var grounded := true
	for i in 337:
		if h.position.x <= 19615.:
			break
		await step(-1.)
		grounded = grounded and h.is_on_floor()
	check(grounded and west_start-h.position.x > 2280., "long continuous western shoulder at the ivy exit")
	await hop_to(Vector2(19140., -2792.), -1., 71., 118., "meadow -> upper east")
	await walk_to(18626., 150)
	await hop_to(Vector2(18150., -2982.), -1., 71., 110., "upper east -> upper west")
	await walk_to(17630., 145)
	check(h.is_on_floor() and h.position.x <= 17665. and h.position.y < -3000.,
		"western canopy still accessible")
	check(absf(v.portal.vista.play_depth - 32.) < .8, "camera remains at ridge depth across the canopy")
	await walk_to(18160., 140)
	await hop_to(Vector2(18632., -2837.), 1., 76., 120., "upper west -> upper east")
	await walk_to(19148., 150)
	await hop_to(Vector2(19642., -2676.), 1., 68., 118., "upper east -> meadow")
	await walk_to(21930., 335)
	check(h.is_on_floor() and absf(h.position.y-summit_y)<24., "return to the same point above the ivy")

	# 8. Walk all the way to the second vine and climb it.
	await walk_to(23300., 335)
	check(h.is_on_floor() and h.position.x >= 23290., "west shoulder joins the meadow")
	await walk_to(25680.0, 535)
	check(h.is_on_floor() and h.position.x >= 25600.0 and absf(h.position.y + 2632.0) < 25.0,
		"walked smoothly along MountainSummit_West to Upper Peak Cliff base")
	var tops_before: int = v.vine_climb.top_out_count
	max_grip_motion = 0.0
	for frame in 260:
		if v.vine_climb.top_out_count > tops_before and not v.vine_climb.is_active():
			break
		var ax := 1.0 if (not v.vine_climb.is_active() and h.position.x < 25730.0) else 0.0
		var prev_foot: Vector2 = h.position
		await step(ax, false, false, false, false, true, false)
		max_grip_motion = maxf(max_grip_motion, h.position.distance_to(prev_foot))
	check(max_grip_motion < 14.0, "continuous second vine step-over at 60 Hz, foot %.2f" % max_grip_motion)
	for i in 12:
		await step()
	check(v.vine_climb.top_out_count > tops_before and h.is_on_floor() and h.position.y < -3100.0,
		"climbed High Mountain Peak Vine 2 onto Highest Mountain Peak")
	await walk_to(27050.0, 320)
	check(h.is_on_floor() and h.position.x >= 27000.0 and h.position.y < -3185.0,
		"stood atop Highest Continuous Mountain Summit Peak (~32.0m) by ancient summit oak")
	check(absf(v.portal.vista.play_depth - 32.0) < 0.8,
		"camera play_depth holds 32.0m on Upper Mountainside Overlook")

	# 9. Clean pure climbable RightOakA & RightOakB (NO vines!)
	await place(Vector2(21920.0, -652.0))
	v.follow(1.0)
	check(v.portal.vista.play_depth < 0.05, "camera play_depth returns to 0.0 back on lower forest floor")
	await hop_to(Vector2(21930.0, -875.0), 1.0, 75.0, 210.0, "Boulder_Mid2 -> RightOakA_WestLow")
	await place(Vector2(25340.0, -608.0))
	await hop_to(Vector2(25380.0, -825.0), 1.0, 75.0, 210.0, "Boulder_E2 -> RightOakB_WestLow")

	# 10. Stitch Rabbit combat glade & independent clear
	var enemy = v.mobs[0]
	check(enemy.position.x >= 22750.0 and enemy.position.x <= 24650.0 and absf(enemy.home.y + 360.0) < 4.0,
		"Stitch Rabbit centered in spacious 19m combat glade")
	enemy.take_hit(100, 1, 0, false, null, null)
	check(3 in v.state.cleared and 1 not in v.state.cleared, "Room 3 clear independent of bridge")

	# 11. Second Hollow Ancient Tree is exterior-only landmark (no enter prompt!), east road continues to Room 4!
	await place(v.point(27800.0))
	check(v.prompt == "", "Second Hollow Tree has no premature interior entry prompt")
	await walk_to(29960.0, 320)
	check(v.prompt.contains("空心橡树"), "east road reaches Room 4 exit cleanly")
	v.action(true)
	for i in 35:
		await step()
	h = v.hero
	check(v.room == 4, "transition east to Room 4")

	# Return seamlessly westward 3 -> 2
	v.load_room(3, 2)
	h = v.hero
	await place(v.point(16350.0))
	for i in 80:
		await step(-1.0)
		if v.room == 2:
			break
	check(v.room == 2 and h == v.hero and v.shade == 0.0, "seamless walk west 3->2")

	v.queue_free()
	for i in 5:
		await process_frame
	quit(int(failed))
