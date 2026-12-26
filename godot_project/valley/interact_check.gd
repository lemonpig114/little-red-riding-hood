extends SceneTree
## Headless end-to-end verification of Whiteflower Valley Scene Interaction System:
##   1. Audio bank loading + Blender JSON & 3D prop registration (Oak_Prop00..05, Stone_Prop00..03)
##   2. Surface material classification & stepping/landing across grass, earth, stone, wood
##   3. Open-ground swings emit airwave gusts without false wall clangs
##   4. Enemy hit priority over nearby scene props on Old Post Bridge
##   5. 2D wildflower & 3D Whiteflower Pass flora cutting (stubs + particles + UV2 cut_mask)
##   6. Stone clang (sparks + stone scar + restrained micro-recoil)
##   7. Wood chop (splinters + wood scar + 3D post wobble, zero clang bounce-back)
##   8. Iron bridge lantern strike (iron clang + pendulum swing + glow flare)
##   9. Charged finisher ground slam (ground scar + radial shockwave)
##  10. Bench rest regrows cut flora cleanly

const ValleyScene := preload("res://valley/valley.tscn")
const DT := 1.0 / 60.0

var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		push_error("INTERACT_CHECK FAIL: " + msg)
	else:
		print("  [PASS] ", msg)


func step_n(v, n: int, axis := 0.0, jump := false, release := false, dash := false, attack := false, held := false) -> void:
	for i in n:
		await physics_frame
		v.step(DT, axis, jump and i == 0, release and i == 0, dash and i == 0, attack and i == 0, held, false, false)


func place_grounded(v, x: float, y_override: float = NAN) -> void:
	var h = v.hero
	h.velocity = Vector2.ZERO
	h._hit_recoil_timer = 0.0
	h._hit_recoil_vel_x = 0.0
	h._hitstop_timer = 0.0
	h._is_attacking = false
	h._attack_cooldown_timer = 0.0
	h._combo_step = 0
	var y: float = float(v.floor_at(x)) if is_nan(y_override) else y_override
	h.position = Vector2(x, y - 2.0)
	await step_n(v, 6)


func swing_once(v, facing: int) -> void:
	var h = v.hero
	h._set_facing(facing)
	h._attack_cooldown_timer = 0.0
	h._hit_recoil_timer = 0.0
	h._hit_recoil_vel_x = 0.0
	h._hitstop_timer = 0.0
	await step_n(v, 1, 0.0, false, false, false, true, false)
	await step_n(v, 14, 0.0, false, false, false, false, false)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Whiteflower Valley Scene Interaction Check ===")
	var v = ValleyScene.instantiate()
	v.trial = true
	root.add_child(v)
	await process_frame
	v.state.cut = true
	v.load_room(0)
	await process_frame

	var inter = v.interact
	check(inter != null, "valley.interact initialized on portal rooms")
	if inter == null:
		quit(1)
		return

	# 1. Verify SFX banks, JSON tufts, and 3D base-pivoted props
	for bank_key in ["step_grass", "step_earth", "step_stone", "step_wood",
			"land_grass", "land_earth", "land_stone", "land_wood",
			"hit_stone", "hit_wood", "hit_iron", "cut_flora", "brush_flora"]:
		check(inter._sfx_banks.has(bank_key) and not inter._sfx_banks[bank_key].is_empty(),
			"SFX bank loaded: " + bank_key)
	check(inter.tufts3d.size() >= 150, "3D cuttable tufts loaded from JSON (%d)" % inter.tufts3d.size())
	var grove = v.portal.vista.grove
	check(grove != null and grove.interact_props.size() == 10,
		"All 10 sculpted 3D props registered in riverwood (%d)" % (grove.interact_props.size() if grove else 0))

	# 2. Verify all 4 ground materials & footsteps/landings
	# Grass (Room 0 meadow)
	await place_grounded(v, 950.0)
	check(inter.surface_at(v.hero) == "grass", "Room 0 meadow detected as grass")
	await step_n(v, 22, 1.0)
	check(int(inter.stats.steps.grass) >= 1, "Grass footsteps fired (%d)" % int(inter.stats.steps.grass))
	# Earth (Room 0 descent slope & wet trough x=2720..2940)
	await place_grounded(v, 2550.0)
	check(inter.surface_at(v.hero) == "earth", "Room 0 descent detected as earth")
	await step_n(v, 28, 1.0)
	check(int(inter.stats.steps.earth) >= 1, "Earth footsteps fired (%d)" % int(inter.stats.steps.earth))
	# Wood (Room 0 oak branch!)
	var limb_y: float = v.portal.height_at(v.portal.Profile.LIMB, 3150.0, 0.0)
	await place_grounded(v, 3150.0, limb_y - 2.0)
	check(inter.surface_at(v.hero) == "wood", "Great Oak branch detected as wood")
	await step_n(v, 24, 1.0)
	check(int(inter.stats.steps.wood) >= 1, "Wood footsteps fired (%d)" % int(inter.stats.steps.wood))
	# Stone (Old Post Bridge deck + landing)
	await place_grounded(v, 4550.0, v.Portal.DECK_Y)
	check(inter.surface_at(v.hero) == "stone", "Old Post Bridge deck detected as stone")
	v.hero.position.y -= 130.0
	v.hero.velocity.y = 420.0
	await step_n(v, 22)
	check(int(inter.stats.lands.stone) >= 1, "Stone landing fired (%d)" % int(inter.stats.lands.stone))
	# Wood East Ledge (natural sloped oak limb) vs Stone Shoulder Boulder
	await place_grounded(v, 7600.0, -332.0)
	check(inter.surface_at(v.hero) == "stone", "Shoulder granite boulder detected as stone")
	await place_grounded(v, 14493.0, -1129.0)
	check(inter.surface_at(v.hero) == "wood", "East sloped oak limb detected as wood")

	# 3. Open-ground swings emit airwaves WITHOUT false wall clangs!
	await place_grounded(v, 4550.0, v.Portal.DECK_Y)
	var before_hits_s: int = int(inter.stats.hits.stone)
	var before_hits_w: int = int(inter.stats.hits.wood)
	var before_gusts: int = int(inter.stats.gusts)
	await swing_once(v, 1)
	check(int(inter.stats.gusts) > before_gusts, "Open-deck swing emitted airwave gust")
	check(int(inter.stats.hits.stone) == before_hits_s and int(inter.stats.hits.wood) == before_hits_w,
		"Open-deck swing did NOT falsely clang background or bridge floor")

	# 4. 2D Wildflower cutting (Room 0 patch around x=1018)
	await place_grounded(v, 940.0)
	var cuts2d_before: int = int(inter.stats.cuts_2d)
	await swing_once(v, 1)
	check(int(inter.stats.cuts_2d) > cuts2d_before, "2D wildflowers cut cleanly by sword (%d cut)" % (int(inter.stats.cuts_2d) - cuts2d_before))
	check(inter.particles.size() > 0, "Cut flora spawned fluttering petal/blade particles")

	# 5. Stone clang (StepWall_0 at x=3040, y=370..145, standing just past HoistPost_E) + restrained recoil + scar
	await place_grounded(v, 2995.0)
	var st_before: int = int(inter.stats.hits.stone)
	var sc_before: int = inter.scars.size()
	v.hero._set_facing(1)
	v.hero._attack_cooldown_timer = 0.0
	v.hero._hit_recoil_timer = 0.0
	await step_n(v, 1, 0.0, false, false, false, true, false)
	var saw_recoil := false
	for _k in 14:
		await physics_frame
		v.step(DT, 0.0, false, false, false, false, false, false, false)
		if v.hero._hit_recoil_timer > 0.0:
			saw_recoil = true
	check(int(inter.stats.hits.stone) > st_before, "Stone wall strike registered (%s)" % inter.stats.last_hit_target)
	check(inter.scars.size() > sc_before, "Stone strike left persistent slash scar")
	check(saw_recoil, "Stone strike triggered restrained clang micro-recoil")

	# 6. Iron Bridge Lantern (x=5910, y=-542..-346) -> iron ring + swings AWAY from blow!
	await place_grounded(v, 5815.0, v.Portal.DECK_Y)
	# Facing RIGHT (+1) hitting lamp -> Godot 2D hanging lamp must swing RIGHT (+X), which is NEGATIVE angle!
	v.hero.position = Vector2(5820.0, -300.0)
	v.hero.velocity = Vector2(0.0, -40.0)
	var ir_before: int = int(inter.stats.hits.iron)
	await swing_once(v, 1)
	check(int(inter.stats.hits.iron) > ir_before, "Bridge hanging iron lantern struck from left")
	check(inter.lamp_ang < -0.02,
		"Striking lamp rightward swung lantern AWAY to the right (neg angle: ang=%.3f vel=%.3f)" % [inter.lamp_ang, inter.lamp_vel])
	# Reset and strike from RIGHT facing LEFT (-1) -> must swing AWAY to the left (POSITIVE angle)!
	inter.lamp_ang = 0.0
	inter.lamp_vel = 0.0
	v.hero.position = Vector2(6000.0, -300.0)
	v.hero.velocity = Vector2(0.0, -40.0)
	await swing_once(v, -1)
	check(inter.lamp_ang > 0.02,
		"Striking lamp leftward swung lantern AWAY to the left (pos angle: ang=%.3f vel=%.3f)" % [inter.lamp_ang, inter.lamp_vel])

	# 7. Enemy priority on Old Post Bridge (ensure monster hit suppresses scene solid clang!)
	v.load_room(1)
	await physics_frame
	inter = v.interact
	var rabbit_mob = null
	for m in v.mobs:
		if m.rabbit != null and m.is_alive():
			rabbit_mob = m
			break
	check(rabbit_mob != null, "Old Post Bridge Stitch Rabbit present for priority test")
	if rabbit_mob != null:
		# Place rabbit right next to East Bridge Pier (x=6170) and slash into it
		rabbit_mob.position = Vector2(6165.0, v.Portal.DECK_Y)
		await place_grounded(v, 6060.0, v.Portal.DECK_Y)
		var r_hp0: int = rabbit_mob.hp
		var s_hits0: int = int(inter.stats.hits.stone)
		await swing_once(v, 1)
		check(rabbit_mob.hp < r_hp0, "Swing near bridge pier hit Stitch Rabbit (%d -> %d)" % [r_hp0, rabbit_mob.hp])
		check(int(inter.stats.hits.stone) == s_hits0, "Enemy hit suppressed scene stone clang")

	# 8. Room 2 Whiteflower Pass: 3D Oak_Prop00 wood chop + wobble + scar (no recoil!),
	#    Stone_Prop00 stone clang, and 3D cuttable whiteflowers/ferns!
	v.load_room(2)
	await physics_frame
	inter = v.interact
	grove = v.portal.vista.grove

	# 8a. Oak_Prop00 at x=6550: 1-2 combo leaves two 3D mesh-clipped scars with distinct angles & positions!
	await place_grounded(v, 6460.0)
	var w_before: int = int(inter.stats.hits.wood)
	var w_scars0: int = inter.scars.size()
	v.hero._set_facing(1)
	v.hero._attack_cooldown_timer = 0.0
	v.hero._hit_recoil_timer = 0.0
	await step_n(v, 1, 0.0, false, false, false, true, false)
	var wood_recoil := false
	var prop_rocked := false
	for _k in 14:
		await physics_frame
		v.step(DT, 0.0, false, false, false, false, false, false, false)
		if v.hero._hit_recoil_timer > 0.0:
			wood_recoil = true
		if grove.interact_props.has("Oak_Prop00") and absf(float(grove.interact_props["Oak_Prop00"]["ang"])) > 0.008:
			prop_rocked = true
	check(int(inter.stats.hits.wood) > w_before, "Oak_Prop00 wood chop registered")
	check(inter.scars.size() > w_scars0, "Oak_Prop00 left wood slash scar")
	check(grove.interact_props["Oak_Prop00"]["scars"].size() >= 1, "3D scar projected directly into Oak_Prop00 local mesh")
	check(prop_rocked, "3D Oak_Prop00 physically rocked on base pivot")
	check(not wood_recoil, "Wood chop did NOT trigger stone bounce-back recoil")
	# Second slash (slash_2 upward reverse cleave) -> opposite diagonal sign & varied position
	var scar1: Dictionary = inter.scars.back()
	await swing_once(v, 1)
	var scar2: Dictionary = inter.scars.back()
	check(grove.interact_props["Oak_Prop00"]["scars"].size() >= 2, "Second slash added distinct 3D local scar on Oak_Prop00")
	check(signf(float(scar1["angle"])) != signf(float(scar2["angle"])),
		"1-2 combo carved crossing slash directions (ang1=%.2f ang2=%.2f)" % [float(scar1["angle"]), float(scar2["angle"])])
	check(Vector2(scar1["pos"]).distance_to(Vector2(scar2["pos"])) > 4.0,
		"Consecutive scars randomized position instead of stacking identically")

	# 8b. Stone_Prop00 at x=7215 (mossy granite cairn)
	await place_grounded(v, 7125.0)
	var sp_before: int = int(inter.stats.hits.stone)
	await swing_once(v, 1)
	check(int(inter.stats.hits.stone) > sp_before, "Stone_Prop00 mossy granite cairn triggered stone clang")

	# 8c. Cuttable 3D whiteflowers & ferns in Whiteflower Pass!
	var sample_tuft: Dictionary = inter.tufts3d[0]
	for t in inter.tufts3d:
		if String(t["kind"]) == "anemone" and float(t["x"]) >= 8400.0:
			sample_tuft = t
			break
	await place_grounded(v, float(sample_tuft["x"]) - 90.0)
	var cuts3d_before: int = int(inter.stats.cuts_3d)
	await swing_once(v, 1)
	check(int(inter.stats.cuts_3d) > cuts3d_before,
		"3D Whiteflower Pass flora sheared (%d tufts cut)" % (int(inter.stats.cuts_3d) - cuts3d_before))
	var cut_slot: int = int(sample_tuft["slot"])
	var cut_px: float = grove.cut_image.get_pixel(cut_slot, 0).r
	check(cut_px > 0.5, "3D cut_mask texel updated for slot %d (r=%.2f)" % [cut_slot, cut_px])

	# 9. Charged Finisher Ground Slam -> ground scar + radial shockwave
	await place_grounded(v, 9100.0)
	var slam_before: int = int(inter.stats.slam_scars)
	inter.on_heavy_slam(v.hero.position, 1)
	check(int(inter.stats.slam_scars) > slam_before, "Charged finisher ground slam created floor scar & radial gust")

	# 10. Bench rest regrowth restores cut flora cleanly
	inter.reset_for_rest()
	check(grove.cut_image.get_pixel(cut_slot, 0).r < 0.1, "Rest regrew 3D cut_mask cleanly")
	check(not bool(sample_tuft["cut"]), "Rest cleared 3D tuft cut state cleanly")

	# 11. Particle & 2D scar lighting sync with valley canopy, day_loss (sunset/twilight), and bridge lantern
	check(inter._lit_mat != null and inter._lit_mat.get_shader_parameter("canopy") != null,
		"Particle lighting shader bound with valley canopy texture")
	check(is_instance_valid(inter._emissive_layer), "Separate unshaded emissive spark layer active")
	v.hp = 1
	v._update_daylight(1.0, true)
	v.follow(1.0)
	await step_n(v, 2)
	check(is_equal_approx(float(inter._lit_mat.get_shader_parameter("day_loss")), v.daylight_loss) and v.daylight_loss >= 0.74,
		"Particle shader synced with twilight day_loss (%.2f)" % float(inter._lit_mat.get_shader_parameter("day_loss")))
	var wk: Vector3 = inter._lit_mat.get_shader_parameter("wick")
	check(wk.z > 0.35, "Particle shader synced with glowing bridge lantern wick (power=%.2f)" % wk.z)
	if not inter._scar_nodes_2d.is_empty():
		var sm0: ShaderMaterial = inter._scar_nodes_2d[0].material
		check(is_equal_approx(float(sm0.get_shader_parameter("day_loss")), v.daylight_loss),
			"2D scar shader synced with twilight day_loss")

	# Clean teardown
	v.queue_free()
	await process_frame
	print("=== Result: ", ("ALL PASSED" if failures.is_empty() else ("%d FAILED" % failures.size())), " ===")
	quit(0 if failures.is_empty() else 1)
