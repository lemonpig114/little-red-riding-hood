extends SceneTree
# Automated verification & visual capture for universal Ledge Grab & Overhead Branch Hang ability.
# Headless: --headless --path godot_project --fixed-fps 60 --script res://valley/ledge_check.gd -- test
# Fast close-up capture: --path godot_project --windowed --resolution 1280x720 --fixed-fps 60 --script res://valley/ledge_check.gd -- test closeup
# Full visual capture:   --path godot_project --windowed --resolution 1280x720 --fixed-fps 60 --script res://valley/ledge_check.gd -- test capture

const DT := 1.0 / 60.0
var s
var failed := false
var capture_mode := false
var closeup_only := false
var capture_root := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "test" not in args:
		quit(1)
		return
	capture_mode = (("capture" in args) or ("closeup" in args)) and DisplayServer.get_name() != "headless"
	closeup_only = ("closeup" in args) and ("capture" not in args)
	run.call_deferred()


func fail(msg: String) -> void:
	push_error("LEDGE_CHECK FAIL: " + msg)
	print("FAIL: ", msg)
	failed = true


func _place_on_step(x: float, facing: int = 1) -> void:
	s.state.cut = true
	s.load_room(0)
	s.shade = 0.0
	s.inv = 0.0
	s.show_time = 0.0
	s.notice = ""
	var h = s.hero
	h.position = Vector2(x, -48.0)
	h.velocity = Vector2.ZERO
	h._set_facing(facing)
	for _i in 12:
		await physics_frame
		s.step(DT, 0.0, false, false, false, false, false, false)
	s.ledge.reset_metrics()


func _place_at(pos: Vector2, room_id: int = 0, facing: int = 1) -> void:
	s.state.cut = true
	s.load_room(room_id)
	s.shade = 0.0
	s.inv = 0.0
	s.show_time = 0.0
	s.notice = ""
	var h = s.hero
	h.position = pos
	h.velocity = Vector2.ZERO
	h._set_facing(facing)
	for _i in 14:
		await physics_frame
		s.step(DT, 0.0, false, false, false, false, false, false)
	s.ledge.reset_metrics()


func _save_shot(subdir: String, idx: int, zoom: float = 0.69, cam_center: Vector2 = Vector2.ZERO) -> void:
	if not capture_mode:
		return
	var dir := capture_root.path_join(subdir)
	DirAccess.make_dir_recursive_absolute(dir)
	var saved_zoom: Vector2 = s.camera.zoom
	var saved_pos: Vector2 = s.camera.position
	if zoom != 0.69:
		s.camera.zoom = Vector2.ONE * zoom
		s.camera.position = cam_center
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join("%03d.png" % idx))
	s.camera.zoom = saved_zoom
	s.camera.position = saved_pos


func run() -> void:
	s = preload("valley.tscn").instantiate()
	root.add_child(s)
	capture_root = ProjectSettings.globalize_path("res://").path_join("../exports/valley/ledge")
	if capture_mode:
		DirAccess.make_dir_recursive_absolute(capture_root)

	print("=== 1. Bridge barely-short jump -> slower mantle -> run into room 1 ===")
	await test_barely_short_climb()

	print("=== 2. Oak branch overhead hang (jump UP from step, high raised arms, branch bends) ===")
	await test_branch_overhead_hang()

	if closeup_only:
		print("CLOSEUP CAPTURE DONE")
		quit(int(failed))
		return

	print("=== 1a. Bridge early full jump (no jump release) -> mantle ===")
	await test_early_full_jump()

	print("=== 1b. Bridge climb -> release D -> stand cleanly ===")
	await test_climb_to_stand()

	print("=== 2b. Oak branch tip hang approaching LEFT from bridge + cancel drop ===")
	await test_branch_tip_and_cancel()

	print("=== 3. Universal ability in Room 5 (no portal preset, floating log) ===")
	await test_room5_universal_ability()

	print("=== 4. Normal bridge jump -> direct landing (0 grabs) ===")
	await test_normal_jump()

	print("=== 5. Cancel bridge grab (Left, S, pause timeout) -> drop -> retry ===")
	await test_cancel_and_retry()

	print("=== 6. Invalid approaches (0 false grabs) ===")
	await test_invalid_approaches()

	print("=== 7. State recovery (pause/resume, hurt, dash cooldown, reset) ===")
	await test_state_recovery()

	print("=== 8. Original routes regression (upper/lower roundtrip & wood) ===")
	await test_original_routes()

	print("LEDGE_CHECK DONE: ", "PASS" if not failed else "FAILED")
	quit(int(failed))


func test_barely_short_climb() -> void:
	await _place_on_step(3510.0, 1)
	var h = s.hero
	var l = s.ledge
	var original_hero = h
	var grabbed := false
	var grab_frame := -1
	var climb_end_frame := -1
	var prev_state := "NONE"
	var saw_phases := {}
	var post_climb_jumped := false
	var min_foot_clear := 9999.0
	var stone_clip := false
	var wall_violation := false
	var last_safe_corrupted := false
	var saved_safe: Vector2 = s.last_safe
	var full_idx := 0
	var close_idx := 0

	var run_frames := 16
	var jump_hold := 7

	for i in 260:
		await physics_frame
		var do_jump := (i == run_frames)
		var do_rel := (i == run_frames + jump_hold)
		var was_active: bool = l.is_active()
		var before_safe: Vector2 = s.last_safe
		s.step(DT, 1.0, do_jump, do_rel, false, false, false, i >= run_frames and i < run_frames + jump_hold, false)

		if l.is_active():
			if not grabbed:
				grabbed = true
				grab_frame = i
				saved_safe = before_safe
				print("  Grabbed f=", i, " style=", l.style_name(), " pos=", h.position)
			saw_phases[l.state_name()] = true
			if s.last_safe != saved_safe:
				last_safe_corrupted = true
			if h.position.y > -207.0 and h.position.x > 3858.0:
				wall_violation = true
			if l.state_name() in ["CATCH", "SINK", "HOLD"]:
				var sole1: float = l.last_foot1_world.y + 24.0
				var sole2: float = l.last_foot2_world.y + 21.0
				min_foot_clear = minf(min_foot_clear, -45.0 - maxf(sole1, sole2))
			if l.last_foot1_world.x > 3882.0 and l.last_foot1_world.y > -226.0:
				stone_clip = true
			if l.last_foot2_world.x > 3882.0 and l.last_foot2_world.y > -224.0:
				stone_clip = true
			if prev_state != l.state_name():
				print("  Phase -> ", l.state_name(), " f=", i, " pos=", h.position, " hip=", l.last_hip_world)
		elif was_active and not l.is_active():
			climb_end_frame = i
			print("  Finished f=", i, " dur=", "%.3fs" % ((climb_end_frame - grab_frame) * DT), " pos=", h.position, " vel=", h.velocity, " floor=", h.is_on_floor(), " room=", s.room)
		elif climb_end_frame >= 0 and i <= climb_end_frame + 18:
			if not h.is_on_floor() or h.velocity.y < -50.0:
				post_climb_jumped = true
		prev_state = l.state_name()

		if capture_mode and i >= 12 and i <= 175:
			if not closeup_only:
				await _save_shot("climb_full", full_idx, 0.69)
				full_idx += 1
			if i >= 42 and i <= (climb_end_frame + 12 if climb_end_frame >= 0 else 135):
				await _save_shot("climb_closeup", close_idx, 1.42, Vector2(3865.0, -210.0))
				close_idx += 1
		if climb_end_frame >= 0 and i >= climb_end_frame + 42:
			break

	var dur := (climb_end_frame - grab_frame) * DT if (grab_frame >= 0 and climb_end_frame >= 0) else -1.0
	print("  Metrics: grabs=", l.grab_count, " mantle=", l.mantle_grab_count, " dur=", "%.3fs" % dur,
		" slide=(", "%.2f" % l.max_near_hand_slide, ",", "%.2f" % l.max_far_hand_slide, ") clear=", "%.1f" % min_foot_clear)
	if not grabbed or l.grab_count != 1 or l.mantle_grab_count != 1 or l.finish_count != 1:
		fail("Bridge mantle counts mismatch")
	if dur < 1.00 or dur > 1.35:
		fail("Bridge climb duration %.3fs out of effortful 1.00..1.35s target" % dur)
	if not saw_phases.has("CATCH") or not saw_phases.has("SINK") or not saw_phases.has("PULL") or not saw_phases.has("PRESS"):
		fail("Missing climb phases: " + str(saw_phases.keys()))
	if l.max_near_hand_slide > 2.5 or l.max_far_hand_slide > 2.5:
		fail("Bridge hand slide too large")
	if wall_violation or last_safe_corrupted or stone_clip or min_foot_clear < 5.0 or post_climb_jumped:
		fail("Bridge physical/safety check failed")
	if s.room != 1 or h != original_hero or h.position.x < 4050.0 or absf(h.position.y - (-208.0)) > 4.0:
		fail("Hero did not continue cleanly into room 1")


func test_branch_overhead_hang() -> void:
	# Stand on highest rock step right beneath the overhanging oak branch (x=3475, y=-45).
	# Jump straight UP holding Space/W -> catches oak branch overhead with both arms raised high,
	# hangs full length in open air while branch bends, pulls up and stands on top of the branch!
	await _place_on_step(3475.0, 1)
	var h = s.hero
	var l = s.ledge
	var grabbed := false
	var grab_frame := -1
	var end_frame := -1
	var peak_branch_bend := 0.0
	var max_hang_body_len := 0.0
	var min_step_clear := 9999.0
	var prev_state := "NONE"
	var full_idx := 0
	var close_idx := 0

	var ended_on_branch := false
	for i in 240:
		await physics_frame
		var was_active: bool = l.is_active()
		var do_jump := (i == 8)
		var hold_jump := (i >= 8 and i <= 165)
		var axis := 0.0
		if end_frame >= 0 and i >= end_frame and i <= end_frame + 12:
			axis = 1.0 # Brief stride along the branch without running off its right tip!
		s.step(DT, axis, do_jump, false, false, false, false, hold_jump, false)
		peak_branch_bend = maxf(peak_branch_bend, s.portal.bend)

		if l.is_active():
			if not grabbed:
				grabbed = true
				grab_frame = i
				print("  Branch grabbed f=", i, " style=", l.style_name(), " pos=", h.position)
			if l.state_name() in ["SINK", "HOLD"]:
				var wrist_y: float = minf(l.last_near_wrist_world.y, l.last_far_wrist_world.y)
				var foot_y: float = maxf(l.last_foot1_world.y, l.last_foot2_world.y)
				max_hang_body_len = maxf(max_hang_body_len, foot_y - wrist_y)
				min_step_clear = minf(min_step_clear, -45.0 - (foot_y + 24.0))
			if prev_state != l.state_name():
				print("  Branch Phase -> ", l.state_name(), " f=", i, " pos=", h.position, " hip=", l.last_hip_world, " w1=", l.last_near_wrist_world, " bend=", "%.2f" % s.portal.bend)
		elif was_active and not l.is_active():
			end_frame = i
			ended_on_branch = (s.portal.support(h) == s.portal.branch)
			print("  Branch climb finished f=", i, " dur=", "%.3fs" % ((end_frame - grab_frame) * DT), " pos=", h.position, " support=", ended_on_branch)
		prev_state = l.state_name()

		if capture_mode and i >= 6 and i <= (end_frame + 24 if end_frame >= 0 else 190):
			if not closeup_only:
				await _save_shot("branch_full", full_idx, 0.69)
				full_idx += 1
			if i >= 28 and i <= (end_frame + 16 if end_frame >= 0 else 160):
				await _save_shot("branch_closeup", close_idx, 1.25, Vector2(3485.0, -440.0))
				close_idx += 1
		if end_frame >= 0 and i >= end_frame + 22:
			break

	var dur := (end_frame - grab_frame) * DT if (grab_frame >= 0 and end_frame >= 0) else -1.0
	print("  Branch metrics: grabs=", l.grab_count, " hang=", l.hang_grab_count, " dur=", "%.3fs" % dur,
		" body_span=", "%.1f" % max_hang_body_len, " peak_bend=", "%.2f" % peak_branch_bend,
		" slide=(", "%.2f" % l.max_near_hand_slide, ",", "%.2f" % l.max_far_hand_slide, ") step_clear=", "%.1f" % min_step_clear)
	if not grabbed or l.hang_grab_count != 1 or l.finish_count != 1:
		fail("Oak branch overhead hang failed to grab/finish")
	if dur < 1.30 or dur > 1.70:
		fail("Branch hang climb duration %.3fs out of effortful 1.30..1.70s target" % dur)
	if max_hang_body_len < 195.0:
		fail("Hang pose was not extended vertically overhead (span=%.1f)" % max_hang_body_len)
	if peak_branch_bend < 2.0:
		fail("Oak branch did not flex under hanging weight (peak=%.2f)" % peak_branch_bend)
	if l.max_near_hand_slide > 2.5 or l.max_far_hand_slide > 2.5:
		fail("Branch hand slide too large")
	if not ended_on_branch or s.portal.support(h) != s.portal.branch:
		fail("Hero did not end standing on oak branch! pos=" + str(h.position))


func test_early_full_jump() -> void:
	await _place_on_step(3422.0, 1)
	var h = s.hero
	var l = s.ledge
	for i in 220:
		await physics_frame
		s.step(DT, 1.0, i == 0, false, false, false, false, true, false)
		if l.finish_count >= 1 and h.position.x > 4050.0:
			break
	print("  Early full jump: grabs=", l.grab_count, " finishes=", l.finish_count, " pos=", h.position, " room=", s.room)
	if l.grab_count != 1 or l.finish_count != 1 or s.room != 1 or not h.is_on_floor():
		fail("Early full jump failed")


func test_climb_to_stand() -> void:
	await _place_on_step(3510.0, 1)
	var h = s.hero
	var l = s.ledge
	var in_press := false
	for i in 220:
		await physics_frame
		if l.state_name() == "PRESS":
			in_press = true
		var axis := 0.0 if in_press else 1.0
		s.step(DT, axis, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if l.finish_count >= 1 and i > 140:
			break
	print("  Climb-to-stand: pos=", h.position, " vel=", h.velocity, " floor=", h.is_on_floor())
	if l.finish_count != 1 or not h.is_on_floor() or h.position.x < 3910.0 or absf(h.position.y - (-208.0)) > 3.0 or absf(h.velocity.x) > 5.0:
		fail("Climb-to-stand failed")


func test_branch_tip_and_cancel() -> void:
	# 2b-1: Jump LEFT from Old Post Bridge toward oak branch tip -> catches facing LEFT (-1) in HANG style!
	await _place_at(Vector2(3890.0, -212.0), 1, -1)
	var h = s.hero
	var l = s.ledge
	var ended_on_branch := false
	var fin_frame := -1
	for i in 240:
		await physics_frame
		var was_active: bool = l.is_active()
		var axis := -1.0 if (fin_frame < 0 or i < fin_frame + 12) else 0.0
		s.step(DT, axis, i == 4, false, false, false, false, i >= 4 and i < 150, false)
		if was_active and not l.is_active() and l.finish_count >= 1:
			fin_frame = i
			ended_on_branch = (s.portal.support(h) == s.portal.branch)
		if fin_frame >= 0 and i >= fin_frame + 26:
			break
	print("  Branch tip from bridge (dir=-1): grabs=", l.grab_count, " hang=", l.hang_grab_count, " finishes=", l.finish_count, " ended_on=", ended_on_branch, " settled_on=", s.portal.support(h) == s.portal.branch, " pos=", h.position)
	if l.hang_grab_count != 1 or l.finish_count != 1 or not ended_on_branch or s.portal.support(h) != s.portal.branch:
		fail("Branch tip hang from bridge (facing left) failed")

	# 2b-2: Grab branch from step then press S -> immediately drops cleanly without re-grabbing, branch rebounds to 0!
	await _place_on_step(3475.0, 1)
	h = s.hero
	l = s.ledge
	var gf := -1
	var landed := false
	for i in 140:
		await physics_frame
		var press_s := (gf >= 0 and i >= gf + 3 and i <= gf + 10)
		s.step(DT, 0.0, i == 8, false, false, false, false, i >= 8 and i < 55 and not press_s, press_s)
		if l.grab_count == 1 and gf < 0:
			gf = i
		if gf >= 0 and not l.is_active() and h.is_on_floor() and absf(h.position.y - (-45.0)) < 6.0:
			landed = true
	print("  Branch cancel(S): grabs=", l.grab_count, " cancels=", l.cancel_count, " landed=", landed, " residual_bend=", "%.3f" % s.portal.bend)
	if l.grab_count != 1 or l.cancel_count != 1 or not landed or absf(s.portal.bend) > 0.15:
		fail("Branch cancel(S) or rebound failed")

	# 2b-3: Branch mid-hang climb (hang calmly ~2.5s in HOLD, then tap Jump/W to pull up!)
	await _place_on_step(3475.0, 1)
	h = s.hero
	l = s.ledge
	var hold_f := 0
	var pulled_from_hold := false
	for i in 340:
		await physics_frame
		var tap_pull := (hold_f == 150)
		var hold_jump: bool = (i >= 8 and l.grab_count == 0)
		s.step(DT, 0.0, i == 8 or tap_pull, false, false, false, false, hold_jump, false)
		if l.state_name() == "HOLD":
			hold_f += 1
		if tap_pull and l.state_name() == "PULL":
			pulled_from_hold = true
		if l.finish_count >= 1 and s.portal.support(h) == s.portal.branch:
			break
	print("  Branch mid-hang climb (2.5s HOLD -> tap Jump): hold_dur=", "%.2fs" % (hold_f * DT), " pulled=", pulled_from_hold, " finishes=", l.finish_count)
	if hold_f < 145 or not pulled_from_hold or l.finish_count != 1 or s.portal.support(h) != s.portal.branch:
		fail("Branch mid-hang climb from 2.5s HOLD failed")

	# 2b-4: Full 5.0s branch hang fatigue -> trembling arms -> automatic slip drop & branch rebound!
	await _place_on_step(3475.0, 1)
	h = s.hero
	l = s.ledge
	var bhold_f := 0
	var bdrop := false
	var bdrop_f := -1
	var long_idx := 0
	for i in 440:
		await physics_frame
		var hold_jump: bool = (i >= 8 and l.grab_count == 0)
		s.step(DT, 0.0, i == 8, false, false, false, false, hold_jump, false)
		if l.state_name() == "HOLD":
			bhold_f += 1
		if l.grab_count == 1 and not l.is_active() and h.is_on_floor() and absf(h.position.y - (-45.0)) < 6.0:
			if not bdrop:
				bdrop = true
				bdrop_f = i
		if capture_mode and not closeup_only and i >= 28 and (i % 2 == 0) and (bdrop_f < 0 or i <= bdrop_f + 24):
			await _save_shot("branch_long_hang", long_idx, 1.25, Vector2(3485.0, -440.0))
			long_idx += 1
		if bdrop and i >= bdrop_f + 30:
			break
	var bhold_dur := bhold_f * DT
	print("  Branch 5s hang timeout: hold_dur=", "%.2fs" % bhold_dur, " cancels=", l.cancel_count, " dropped=", bdrop, " residual_bend=", "%.3f" % s.portal.bend)
	if l.grab_count != 1 or bhold_dur < 4.85 or bhold_dur > 5.20 or l.cancel_count != 1 or not bdrop or absf(s.portal.bend) > 0.15:
		fail("Branch 5.0s hang timeout failed (hold_dur=%.2fs)" % bhold_dur)


func test_room5_universal_ability() -> void:
	# Room 5 (横溪倒木) has NO portal script — verify universal physics ability works on floating logs!
	# 3a: Side edge grab onto high overhanging log (x=2700, y=104, drop=366 -> automatically picks HANG style!).
	await _place_at(Vector2(2460.0, 466.0), 5, 1)
	var h = s.hero
	var l = s.ledge
	for i in 250:
		await physics_frame
		s.step(DT, 1.0, i == 8, i == 15, false, false, false, i >= 8 and i < 15, false)
		if l.finish_count >= 1 and h.is_on_floor():
			break
	print("  Room 5 side high log (no portal): grabs=", l.grab_count, " mantle/hang=", l.mantle_grab_count, "/", l.hang_grab_count, " finishes=", l.finish_count, " pos=", h.position)
	if l.hang_grab_count != 1 or l.finish_count != 1 or absf(h.position.y - 104.0) > 6.0:
		fail("Universal side-edge ability failed in Room 5! grabs=%d fin=%d pos=%s" % [l.grab_count, l.finish_count, str(h.position)])

	# 3b: Overhead underside hang in Room 5 jumping straight UP under upper log (x=2700..3370, y=104) from lower log (y=470) -> deep drop 366!
	await _place_at(Vector2(2760.0, 466.0), 5, 1)
	h = s.hero
	l = s.ledge
	for i in 250:
		await physics_frame
		s.step(DT, 0.0, i == 8, false, false, false, false, i >= 8 and i <= 190, false)
		if l.finish_count >= 1 and h.is_on_floor():
			break
	print("  Room 5 overhead log (no portal): grabs=", l.grab_count, " hang=", l.hang_grab_count, " finishes=", l.finish_count, " pos=", h.position)
	if l.hang_grab_count != 1 or l.finish_count != 1 or absf(h.position.y - 104.0) > 6.0:
		fail("Universal overhead ability failed in Room 5! grabs=%d hang=%d fin=%d pos=%s" % [l.grab_count, l.hang_grab_count, l.finish_count, str(h.position)])


func test_normal_jump() -> void:
	await _place_on_step(3620.0, 1)
	var h = s.hero
	var l = s.ledge
	var landed := false
	var shot_idx := 0
	for i in 120:
		await physics_frame
		s.step(DT, 1.0, i == 14, false, false, false, false, i >= 14, false)
		if h.is_on_floor() and absf(h.position.y - (-208.0)) < 4.0 and h.position.x > 3900.0:
			landed = true
		if capture_mode and i >= 10 and i <= 88:
			await _save_shot("normal_jump", shot_idx, 0.69)
			shot_idx += 1
		if h.position.x > 4250.0:
			break
	print("  Normal jump: landed=", landed, " grabs=", l.grab_count)
	if not landed or l.grab_count != 0:
		fail("Normal bridge jump failed or grabbed")


func test_cancel_and_retry() -> void:
	await _place_on_step(3510.0, 1)
	var h = s.hero
	var l = s.ledge
	var g1 := -1
	var dropped := false
	var shot_idx := 0
	for i in 160:
		await physics_frame
		var axis := 1.0
		if g1 >= 0 and not dropped:
			axis = -1.0 if i <= g1 + 6 else 1.0
		s.step(DT, axis, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if l.grab_count == 1 and g1 < 0:
			g1 = i
		if g1 >= 0 and not l.is_active() and h.is_on_floor() and absf(h.position.y - (-45.0)) < 6.0:
			dropped = true
		if capture_mode and i >= 14 and i <= 110:
			await _save_shot("cancel_left", shot_idx, 0.69)
			shot_idx += 1
		if dropped and i > g1 + 35:
			break
	if l.grab_count != 1 or l.cancel_count != 1 or not dropped:
		fail("Bridge cancel(Left) failed")

	# Walk back & retry -> succeeds
	var steps := 0
	while h.position.x > 3520.0 and steps < 90:
		await physics_frame
		s.step(DT, -1.0, false, false, false, false, false, false)
		steps += 1
	for _k in 8:
		await physics_frame
		s.step(DT, 0.0, false, false, false, false, false, false)
	for i in 220:
		await physics_frame
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if l.finish_count >= 1 and h.position.x > 3980.0:
			break
	if l.grab_count != 2 or l.finish_count != 1:
		fail("Retry after cancel failed")

	# Cancel with S
	await _place_on_step(3510.0, 1)
	l = s.ledge
	h = s.hero
	var sg := -1
	var sdrop := false
	for i in 130:
		await physics_frame
		var ps := (sg >= 0 and i >= sg + 2 and i <= sg + 6)
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, ps)
		if l.grab_count == 1 and sg < 0:
			sg = i
		if sg >= 0 and not l.is_active() and h.is_on_floor() and absf(h.position.y - (-45.0)) < 6.0:
			sdrop = true
			break
	if l.grab_count != 1 or l.cancel_count != 1 or not sdrop:
		fail("Cancel(S) failed")

	# 5.0s bridge hang timeout
	await _place_on_step(3510.0, 1)
	l = s.ledge
	h = s.hero
	var hg := -1
	var hold_f := 0
	var hdrop := false
	for i in 440:
		await physics_frame
		var axis := 0.0 if hg >= 0 else 1.0
		s.step(DT, axis, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if l.grab_count == 1 and hg < 0:
			hg = i
		if l.state_name() == "HOLD":
			hold_f += 1
		if hg >= 0 and not l.is_active() and h.is_on_floor() and absf(h.position.y - (-45.0)) < 6.0:
			hdrop = true
			break
	var hold_dur := hold_f * DT
	print("  Cancel(Left/S/5s timeout) & retry passed: hold_dur=", "%.2fs" % hold_dur)
	if l.grab_count != 1 or hold_dur < 4.85 or hold_dur > 5.20 or l.cancel_count != 1 or l.finish_count != 0 or not hdrop:
		fail("5.0s bridge hang timeout failed (hold_dur=%.2fs)" % hold_dur)


func test_invalid_approaches() -> void:
	# Wall push without jump
	await _place_on_step(3740.0, 1)
	for _i in 45:
		await physics_frame
		s.step(DT, 1.0, false, false, false, false, false, false)
	if s.ledge.grab_count != 0:
		fail("Wall push triggered grab")

	# Rising against wall
	await _place_on_step(3830.0, 1)
	for i in 22:
		await physics_frame
		s.step(DT, 1.0, i == 0, false, false, false, false, true, false)
		if s.hero.velocity.y < 0.0 and s.ledge.grab_count > 0:
			fail("Triggered while rising")

	# Facing away
	await _place_on_step(3840.0, -1)
	for i in 55:
		await physics_frame
		s.step(DT, -1.0 if i < 20 else 0.0, i == 2, i == 8, false, false, false, i >= 2 and i < 8, false)
	if s.ledge.grab_count != 0:
		fail("Facing away triggered grab")

	# Midair dash
	await _place_on_step(3510.0, 1)
	for i in 65:
		await physics_frame
		s.step(DT, 1.0, i == 16, i == 23, i == 30, false, false, i >= 16 and i < 23, false)
	if s.ledge.grab_count != 0:
		fail("Midair dash triggered grab")

	# Attacking
	await _place_on_step(3510.0, 1)
	for i in 75:
		await physics_frame
		s.step(DT, 1.0, i == 16, i == 23, false, i == 33, false, i >= 16 and i < 23, false)
	if s.ledge.grab_count != 0:
		fail("Attacking triggered grab")

	# Holding S
	await _place_on_step(3510.0, 1)
	for i in 75:
		await physics_frame
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, i >= 26)
	if s.ledge.grab_count != 0:
		fail("Holding S triggered grab")

	# Jump left back from bridge (even reversing right midair -> _takeoff_collider blocks re-grabbing bridge!)
	await _place_at(Vector2(3960.0, -212.0), 1, -1)
	for i in 80:
		await physics_frame
		var axis := -1.0 if i < 24 else 1.0
		s.step(DT, axis, i == 4, i == 10, false, false, false, i >= 4 and i < 10, false)
	if s.ledge.grab_count != 0:
		fail("Jump back from bridge triggered grab")

	# Walking off highest step left (no jump -> _jumped is false, smoothly falls!)
	await _place_on_step(3470.0, -1)
	for _i in 45:
		await physics_frame
		s.step(DT, -1.0, false, false, false, false, false, false)
	if s.ledge.grab_count != 0:
		fail("Walking off ledge without jumping triggered grab")

	print("  All invalid approaches passed (0 false grabs)")


func test_state_recovery() -> void:
	# Map pause mid-grab
	await _place_on_step(3510.0, 1)
	var h = s.hero
	var l = s.ledge
	var paused := false
	var drift := 0.0
	for i in 180:
		await physics_frame
		if not paused and l.state_name() == "PULL":
			s.map = true
			var fp: Vector2 = h.position
			for _p in 15:
				await physics_frame
				s.step(DT, 1.0, false, false, false, false, false, false)
				drift = maxf(drift, h.position.distance_to(fp))
			s.map = false
			paused = true
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if l.finish_count >= 1 and h.position.x > 3980.0:
			break
	if not paused or drift > 0.01 or l.finish_count != 1 or not h.is_on_floor():
		fail("Pause/resume failed")

	# Hurt mid-grab
	await _place_on_step(3510.0, 1)
	h = s.hero
	l = s.ledge
	var hp0: int = s.hp
	var hurt_ok := false
	for i in 130:
		await physics_frame
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if not hurt_ok and l.is_active():
			s.inv = 0.0
			s.hurt()
			hurt_ok = true
		if hurt_ok and not l.is_active() and h.is_on_floor() and i > 90:
			break
	if not hurt_ok or s.hp != hp0 - 1 or l.is_active() or not h.is_on_floor() or (h.collision_mask & 3) != 3:
		fail("Hurt mid-grab recovery failed")

	# Dash cooldown not reset
	await _place_on_step(3510.0, 1)
	h = s.hero
	l = s.ledge
	h._dash_cooldown_timer = 0.28
	var cd_reset := false
	for i in 130:
		await physics_frame
		var cdb: float = h._dash_cooldown_timer
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if l.is_active() and cdb > 0.08 and h._dash_cooldown_timer <= 0.001:
			cd_reset = true
		if l.finish_count >= 1:
			break
	if cd_reset:
		fail("Dash cooldown reset by ledge grab")

	# Reset mid-grab
	await _place_on_step(3510.0, 1)
	l = s.ledge
	var reset_ok := false
	for i in 80:
		await physics_frame
		s.step(DT, 1.0, i == 16, i == 23, false, false, false, i >= 16 and i < 23, false)
		if not reset_ok and l.is_active():
			s.load_room(0)
			reset_ok = true
			break
	if not reset_ok or s.ledge.is_active():
		fail("Room reset mid-grab failed")
	for _i in 20:
		await physics_frame
		s.step(DT, 1.0, false, false, false, false, false, false)
	if not s.hero.is_on_floor():
		fail("Not grounded after reset")
	print("  State recovery passed")


func test_original_routes() -> void:
	for route in [[1750, 2110, 3500], [2820, 3330, 3760]]:
		s.state.cut = false
		s.load_room(0)
		var original = s.hero
		var peak := 0.0
		var jump := 0
		var back := false
		var cross := false
		for _i in 1500:
			await physics_frame
			var x: float = s.hero.position.x
			peak = maxf(peak, s.portal.bend)
			var attack: bool = not s.state.cut and x > 1340.0
			var leap: bool = not back and jump < 3 and x >= route[jump] and s.hero.is_on_floor()
			if leap:
				jump += 1
			s.step(DT, -1.0 if back else (0.0 if attack else 1.0), leap, false, false, attack, false, false)
			if s.room == 1:
				cross = true
			if x > 6100.0:
				back = true
			if back and x < 3760.0:
				break
		print("  Route ", route, " crossed=", cross, " returned=", back and s.room == 0, " grabs=", s.ledge.grab_count, " peak=", peak)
		if not cross or not back or s.room != 0 or original != s.hero or s.ledge.grab_count != 0:
			fail("Original route %s regressed (grabs=%d)" % [str(route), s.ledge.grab_count])
