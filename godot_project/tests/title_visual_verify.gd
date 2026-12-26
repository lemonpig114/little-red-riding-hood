extends SceneTree
## Visual & lighting verification script for TitleScreen (runs on real Vulkan GPU).
## Captures:
##  1. empty_table_1080.png & empty_table_720.png (no saves)
##  2. with_basket_1080.png (slot with met_real_grandmother unlocked)
##  3. dark_check_empty.png & dark_check_basket.png (light OFF + UI hidden -> verify zero residual glow!)
##  4. blowout_strip/*.png (keyframes across 0.0s .. 1.80s showing flame bend, rebound, shadow stretch, shrink, ember, pitch black!)
##  5. load_screen.png & settings_screen.png

const OUT_DIR := "C:/Users/11257/Documents/godotgame/小红帽/exports/title/verify/"
const ISO_SAVES := "C:/Users/11257/Documents/godotgame/小红帽/exports/title/verify/iso_saves/"


func _init() -> void:
	call_deferred("_run")


func _ensure_clean_dir(p: String) -> void:
	DirAccess.make_dir_recursive_absolute(p)
	var d := DirAccess.open(p)
	if d:
		d.list_dir_begin()
		var f := d.get_next()
		while not f.is_empty():
			if not d.current_is_dir():
				d.remove(f)
			f = d.get_next()
		d.list_dir_end()


func _save_shot(name: String) -> Image:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR + name)
	return img


func _max_lum_stats(img: Image) -> Dictionary:
	var max_v := 0.0
	var mean_r := 0.0
	var mean_g := 0.0
	var mean_b := 0.0
	var count := 0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var c := img.get_pixel(x, y)
			var m := maxf(c.r, maxf(c.g, c.b))
			if m > max_v:
				max_v = m
			mean_r += c.r
			mean_g += c.g
			mean_b += c.b
			count += 1
	return {
		"max_255": roundi(max_v * 255.0),
		"mean_rgb_255": [roundi(mean_r / count * 255.0), roundi(mean_g / count * 255.0), roundi(mean_b / count * 255.0)],
	}


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_ensure_clean_dir(ISO_SAVES)
	var sm := SaveStore.get_inst()
	sm.set_storage_root(ISO_SAVES)

	var scene: TitleScreen = preload("res://title/title_screen.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene

	# 0. Verify startup opens in complete pitch darkness before lighter strike!
	var boot_dark := await _save_shot("00_boot_dark.png")
	print("BOOT_DARK_STATS: ", JSON.stringify(_max_lum_stats(boot_dark)))

	# Skip ignition to steady idle for exact reference 1080p stills
	scene.skip_ignition_for_test()
	for _i in 10:
		await process_frame

	# 1. Empty table (no saves)
	var empty_candle_pos := scene.stage.candle_sprite.global_position
	var empty_table_pos := scene.stage.table_sprite.global_position
	await _save_shot("01_empty_table.png")

	# 2. Dark check (empty table, light OFF + UI hidden)
	scene.stage.set_light_enabled(false)
	scene.set_ui_visible_for_test(false)
	var dark_empty := await _save_shot("02_dark_check_empty.png")
	var dark_empty_stats := _max_lum_stats(dark_empty)
	print("DARK_EMPTY_STATS: ", JSON.stringify(dark_empty_stats))

	# Restore light & UI, create Slot 1 (no grandma) and Slot 2 (met real grandma)
	scene.stage.set_light_enabled(true)
	scene.set_ui_visible_for_test(true)
	sm.start_new_journey(1)
	sm.active_data["resume"]["location_name"] = "岔路花坡"
	sm.active_data["resume"]["time_of_day"] = "morning"
	sm.active_data["meta"]["playtime_seconds"] = 215.0
	sm.save_active("verify_slot1")

	sm.start_new_journey(2)
	sm.active_data["resume"]["location_name"] = "白花幽林 · 旧邮桥"
	sm.active_data["resume"]["time_of_day"] = "dusk"
	sm.active_data["meta"]["playtime_seconds"] = 942.0
	sm.rest_at_candle(0, "白花幽林 · 荆棘缺口", Vector2(723, 0), 1)
	sm.unlock_met_real_grandmother(2)
	sm.clear_session()

	# Refresh main menu -> should show "继续旅程" + basket (from Slot 2) WITHOUT moving candle/table!
	scene._refresh_main_menu(true)
	for _i in 8:
		await process_frame
	var basket_candle_pos := scene.stage.candle_sprite.global_position
	var basket_table_pos := scene.stage.table_sprite.global_position
	print("CANDLE_DRIFT_PX: ", empty_candle_pos.distance_to(basket_candle_pos))
	print("TABLE_DRIFT_PX: ", empty_table_pos.distance_to(basket_table_pos))
	await _save_shot("03_with_basket.png")

	# 3. Dark check (with basket visible, light OFF + UI hidden)
	scene.stage.set_light_enabled(false)
	scene.set_ui_visible_for_test(false)
	var dark_basket := await _save_shot("04_dark_check_basket.png")
	var dark_basket_stats := _max_lum_stats(dark_basket)
	print("DARK_BASKET_STATS: ", JSON.stringify(dark_basket_stats))

	# Restore light & UI -> inspect Load Slots screen & Settings screen
	scene.stage.set_light_enabled(true)
	scene.set_ui_visible_for_test(true)
	scene._open_slot_drawer(scene.UIMode.LOAD_SLOTS)
	for _i in 6:
		await process_frame
	await _save_shot("05_load_slots.png")

	scene._close_subpanel()
	scene._open_settings()
	for _i in 6:
		await process_frame
	await _save_shot("06_settings.png")

	# 4. Blow-out keyframe strip (with basket visible so we verify flame, table pool, basket & shadow response!)
	scene._close_subpanel()
	scene.stage.set_basket_visible(true, true)
	scene.stage.sim.set_process(false)
	scene.stage.set_process(false)
	scene.set_process(false)
	scene.stage.sim.trigger_blowout()
	var beats := [0.0, 0.30, 0.58, 0.76, 1.05, 1.24, 1.36, 1.44, 1.78]
	var prev_t := 0.0
	for bi in beats.size():
		var bt: float = beats[bi]
		var rem := bt - prev_t
		while rem > 0.0001:
			var step_dt := minf(rem, 1.0 / 60.0)
			scene.stage.sim.advance(step_dt)
			rem -= step_dt
		prev_t = bt
		scene.stage._push_uniforms()
		var fade := scene.stage.sim.ui_fade
		scene._main_group.modulate.a = fade
		scene._hint_label.modulate.a = fade
		scene._selected_glow_mat.set_shader_parameter("strength", fade)
		scene._selected_glow_mat.set_shader_parameter("contract", scene.stage.sim.selection_contract)
		var img := await _save_shot("07_blow_%02d_t%.2f.png" % [bi, bt])
		if bt >= 1.70:
			print("BLOWOUT_DARK_HOLD_STATS: ", JSON.stringify(_max_lum_stats(img)))
		print("BEAT t=%.2f wind=%.2f tip=(%.1f,%.1f) lpos=(%.1f,%.1f) lh=%.1f lint=%.3f lrad=%.2f ember=%.2f smoke=%.2f" % [
			bt, scene.stage.sim.wind_force,
			scene.stage.sim.tip_offset.x, scene.stage.sim.tip_offset.y,
			scene.stage.sim.light_pos.x, scene.stage.sim.light_pos.y,
			scene.stage.sim.light_height_3d,
			scene.stage.sim.light_intensity, scene.stage.sim.light_radius_scale,
			scene.stage.sim.ember_glow, scene.stage.sim.smoke_amount,
		])

	print("VISUAL_VERIFY_DONE")
	quit(0)
