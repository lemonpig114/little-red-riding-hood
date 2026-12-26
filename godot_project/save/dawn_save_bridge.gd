extends RefCounted
class_name DawnSaveBridge
## Bridges opening/dawn.gd (Act 1 road, bedside, second morning, spur stairs, embedded valley)
## with SaveManager so all implemented mainline states persist and restore cleanly.
## Keeps a continuously refreshed last_safe_snapshot so quitting during any cutscene,
## transition, jump, or unsafe moment always saves the nearest safe recoverable node.

var last_safe_snapshot: Dictionary = {}
var _prev_stranger_done: bool = false
var _prev_fork_departed: bool = false
var _prev_flowers_picked: int = 0
var _prev_morning_running: bool = false
var _prev_morning_drawn: bool = false
var _prev_spur_mode: int = 0
var _prev_wake_settled: bool = false
var _last_autosave_msec: int = 0


static func road_location_name(x: float) -> String:
	if x < 800.0: return "家门口"
	if x < 2600.0: return "村口晾衣架"
	if x < 6700.0: return "风车牧场"
	if x < 8000.0: return "森林入口"
	if x < 11000.0: return "白桦林道"
	if x < 12800.0: return "林间空地"
	if x < 14000.0: return "远眺外婆家"
	if x < 14600.0: return "断栏岔路"
	if x < 18400.0: return "岔路花坡"
	if x < 20100.0: return "河岸白桦林"
	if x < 23100.0: return "上游石桥"
	if x < 24800.0: return "东岸林道"
	if x < 26500.0: return "外婆家院前"
	return "外婆家门口"


static func infer_time_of_day(s) -> String:
	var sm := SaveStore.get_inst()
	if s.spur.mode == s.spur.GROVE:
		var saved_tod := str(sm.active_data.get("world", {}).get("time_of_day", "dusk"))
		if saved_tod in ["dusk", "night"]:
			return saved_tod
		if s.spur.valley != null and s.spur.valley.state.cut:
			return "dusk"
		return "morning" if s.morning.active else ("dusk" if s.furthest >= 18000.0 else "morning")
	if s.morning.active:
		return "morning"
	if s.furthest >= 24200.0:
		return "night"
	if s.furthest >= 18000.0:
		return "dusk"
	return "morning"


static func is_safe_state(s) -> bool:
	if s.bedroom.active or s.reveal > 0.01:
		return false
	if s.spur.mode == s.spur.ENTER or s.spur.mode == s.spur.EXIT:
		return false
	if s.spur.mode == s.spur.GROVE:
		var v = s.spur.valley
		if not is_instance_valid(v):
			return false
		if v.falling or v.rewind.active:
			return false
		if not is_instance_valid(v.hero) or not v.hero.is_on_floor():
			return false
		if v.ledge != null and v.ledge.is_active():
			return false
		if s.morning.active and s.morning.at_thorn and not s.morning.drawn:
			return false
		# Boss fight room 34 while boss is alive -> not mid-combat safe; fallback to door entry
		if v.room == 34 and not v.wind and v.mobs.size() > 0:
			return false
		return true
	if s.spur.mode == s.spur.STAIRS_WALK:
		return is_instance_valid(s.hero) and s.hero.is_on_floor()
	# ROAD
	if s.time < 2.35:
		return false
	if not is_instance_valid(s.hero) or not s.hero.is_on_floor():
		return false
	if s.fork.hill.gather >= 0:
		return false
	if s.morning.active and s.morning.locked():
		return false
	return true


func sync_trackers(s) -> void:
	_prev_stranger_done = s.stranger.done
	_prev_fork_departed = s.fork.departed
	_prev_flowers_picked = s.fork.hill.picked
	_prev_morning_running = s.morning.active and s.morning.running
	_prev_morning_drawn = s.morning.active and s.morning.drawn
	_prev_spur_mode = s.spur.mode
	_prev_wake_settled = s.morning.active and s.morning.wake >= 3.55
	if is_safe_state(s):
		last_safe_snapshot = build_snapshot(s)


func tick_autosave(s) -> void:
	var sm := SaveStore.get_inst()
	if not sm.is_formal_session() or sm.is_restoring:
		return
	if is_safe_state(s):
		last_safe_snapshot = build_snapshot(s)

	var trigger := ""
	if s.stranger.done and not _prev_stranger_done:
		_prev_stranger_done = true
		trigger = "stranger_done"
	if s.fork.departed and not _prev_fork_departed:
		_prev_fork_departed = true
		trigger = "fork_departed"
	if s.fork.hill.picked != _prev_flowers_picked and s.fork.hill.gather < 0:
		_prev_flowers_picked = s.fork.hill.picked
		trigger = "flower_picked"
	if s.morning.active and s.morning.wake >= 3.55 and not _prev_wake_settled:
		_prev_wake_settled = true
		trigger = "second_morning_awake"
	if s.morning.active and s.morning.running and not _prev_morning_running:
		_prev_morning_running = true
		trigger = "second_morning_chase"
	if s.morning.active and s.morning.drawn and not _prev_morning_drawn:
		_prev_morning_drawn = true
		trigger = "silver_sword_drawn"
	if s.spur.mode != _prev_spur_mode:
		var old_mode := _prev_spur_mode
		_prev_spur_mode = s.spur.mode
		if s.spur.mode in [s.spur.ROAD, s.spur.STAIRS_WALK, s.spur.GROVE] and old_mode in [s.spur.ENTER, s.spur.EXIT, s.spur.STAIRS_WALK, s.spur.GROVE]:
			trigger = "area_transition"

	if not trigger.is_empty():
		var now := Time.get_ticks_msec()
		if now - _last_autosave_msec >= 350 or trigger in ["area_transition", "silver_sword_drawn", "second_morning_awake"]:
			_last_autosave_msec = now
			save_current(s, trigger)


func build_snapshot(s) -> Dictionary:
	var tod := infer_time_of_day(s)
	var area_mode := "road"
	var loc_name := road_location_name(s.hero.position.x)
	var pos := [s.hero.position.x, s.hero.position.y]
	var face := int(s.hero._facing)
	var v_room := 0
	var v_via := -1
	var v_pos := [0.0, 0.0]
	var v_face := 1
	var seated := false

	if s.spur.mode == s.spur.STAIRS_WALK:
		area_mode = "stairs"
		loc_name = "旧石阶"
	elif s.spur.mode == s.spur.GROVE and is_instance_valid(s.spur.valley):
		var v = s.spur.valley
		area_mode = "grove"
		v_room = int(v.room)
		v_via = int(v.state.via)
		v_pos = [v.hero.position.x, v.hero.position.y]
		v_face = int(v.hero._facing)
		seated = v_room == 0 and v.bench != null and v.bench.seated()
		loc_name = "白花幽林 · " + str(v.A.ROOMS[v_room][2])
		# If inside room 34 while boss alive, anchor safe resume cleanly at room entry
		if v_room == 34 and not v.wind and v.mobs.size() > 0:
			v_pos = [v.entry.x, v.entry.y]

	var flowers_arr: Array = []
	for i in 4:
		flowers_arr.append(bool(s.fork.hill.taken[i]) if i < s.fork.hill.taken.size() else false)

	var valley_dict := _extract_valley_dict(s)

	return {
		"world_time_of_day": tod,
		"resume": {
			"scene": "res://opening/dawn.tscn",
			"area_mode": area_mode,
			"location_name": loc_name,
			"time_of_day": tod,
			"position": pos,
			"facing": -1 if face < 0 else 1,
			"valley_room": v_room,
			"valley_via": v_via,
			"valley_position": v_pos,
			"valley_facing": -1 if v_face < 0 else 1,
			"seated_at_bench": seated,
		},
		"opening": {
			"furthest": s.furthest,
			"time": s.time,
			"cue": s.cue,
			"cue_age": s.cue_age,
			"returned": s.returned,
			"stranger": {
				"done": s.stranger.done,
				"sniffed": s.stranger.sniffed,
				"sniff": s.stranger.sniff,
				"progress": s.stranger.progress,
				"meeting": s.stranger.meeting,
			},
			"fork": {
				"line": s.fork.line,
				"age": s.fork.age,
				"flight": s.fork.flight,
				"passed": s.fork.passed,
				"departed": s.fork.departed,
				"pickup_pending": s.fork.pickup_pending,
				"voice": s.fork.voice,
			},
			"flowers_taken": flowers_arr,
			"gate": {
				"bird_flown": s.gate.flight >= 0.0,
				"visited": s.gate.visit > 0.0,
				"narration_done": s.gate.narration >= 0.0,
			},
			"second_morning": {
				"active": s.morning.active,
				"wake": s.morning.wake,
				"encounter": s.morning.encounter,
				"chase": s.morning.chase,
				"spotted": s.morning.spotted,
				"jumping": s.morning.jumping,
				"leaving_trees": s.morning.leaving_trees,
				"trail": s.morning.trail,
				"missed": s.morning.missed,
				"at_thorn": s.morning.at_thorn,
				"drawn": s.morning.drawn,
				"running": s.morning.running,
			},
			"spur": {
				"visits": s.spur.visits,
				"cut": s.spur.cut or bool(valley_dict.get("cut", false)),
			},
		},
		"valley": valley_dict,
	}


func _extract_valley_dict(s) -> Dictionary:
	if s.spur.mode == s.spur.GROVE and is_instance_valid(s.spur.valley):
		var v = s.spur.valley
		return {
			"at": int(v.room),
			"via": int(v.state.via),
			"rest": int(v.state.rest),
			"seen": v.state.seen.duplicate(),
			"taken": v.state.taken.duplicate(),
			"cleared": v.state.cleared.duplicate(),
			"open": v.state.open.duplicate(),
			"cut": bool(v.state.cut),
			"dry": bool(v.state.dry),
			"wind": bool(v.state.wind),
			"pin": str(v.pin),
			"hp": int(v.hp),
			"charge": int(v.winding.charge),
			"guard": bool(v.guard),
		}
	if not s.spur.journey.is_empty() and s.spur.journey.has("state"):
		var st: Dictionary = s.spur.journey.state
		return {
			"at": int(st.get("at", 0)),
			"via": int(st.get("via", -1)),
			"rest": int(st.get("rest", 0)),
			"seen": (st.get("seen", []) as Array).duplicate(),
			"taken": (st.get("taken", []) as Array).duplicate(),
			"cleared": (st.get("cleared", []) as Array).duplicate(),
			"open": (st.get("open", []) as Array).duplicate(),
			"cut": bool(st.get("cut", false)) or s.spur.cut,
			"dry": bool(st.get("dry", false)),
			"wind": bool(st.get("wind", false)),
			"pin": str(st.get("pin", "")),
			"hp": int(s.spur.journey.get("hp", 4)),
			"charge": int(s.spur.journey.get("charge", 0)),
			"guard": bool(s.spur.journey.get("guard", false)),
		}
	var sm := SaveStore.get_inst()
	if sm.active_data.has("valley"):
		return (sm.active_data["valley"] as Dictionary).duplicate(true)
	return SaveStore.create_default_data(maxi(1, sm.active_slot))["valley"]


# The bench sends one rest event at contact. Stage the position, posture and
# progress here so rest_at_candle writes these together with the respawn point.
func prepare_seated_save(s) -> void:
	last_safe_snapshot = build_snapshot(s)
	_apply_snapshot_to_active_data(last_safe_snapshot)


func save_current(s, reason: String = "auto") -> Dictionary:
	var sm := SaveStore.get_inst()
	if not sm.is_formal_session() or sm.is_restoring:
		return {"ok": false, "skipped": true}
	if s.spur.mode == s.spur.GROVE and is_instance_valid(s.spur.valley) and s.spur.valley.rewind.active:
		return {"ok": false, "skipped": true}

	var snap: Dictionary
	if is_safe_state(s):
		snap = build_snapshot(s)
		last_safe_snapshot = snap.duplicate(true)
	elif reason == "valley_room" and s.spur.mode == s.spur.GROVE and is_instance_valid(s.spur.valley) and not s.spur.valley.falling:
		# Fresh room transition entry is placed 3px above floor before first physics tick;
		# anchor safely at the room's authored entry point so room transitions always persist!
		var v = s.spur.valley
		snap = build_snapshot(s)
		snap["resume"]["valley_position"] = [v.entry.x, v.entry.y - 3.0]
		last_safe_snapshot = snap.duplicate(true)
	elif s.bedroom.active:
		# Unsafe bedside cutscene -> save safely outside Grandma's porch door so player never gets stuck or skips four-questions
		snap = build_snapshot(s)
		snap["resume"]["area_mode"] = "road"
		snap["resume"]["location_name"] = "外婆家门口"
		snap["resume"]["time_of_day"] = "night"
		snap["resume"]["position"] = [s.END - 24.0, s.floor_at(s.END - 24.0) - 1.0]
		snap["resume"]["facing"] = 1
		snap["world_time_of_day"] = "night"
		snap["opening"]["furthest"] = maxf(float(snap["opening"]["furthest"]), s.END)
	elif not last_safe_snapshot.is_empty():
		# Use last safe positional anchor, while merging latest permanent valley/flower progress!
		snap = last_safe_snapshot.duplicate(true)
		var live_v := _extract_valley_dict(s)
		snap["valley"] = live_v
		snap["opening"]["spur"]["cut"] = bool(snap["opening"]["spur"]["cut"]) or bool(live_v.get("cut", false))
	else:
		# Very beginning (before 2.35s exit animation finishes) -> clean initial doorstep anchor
		snap = build_snapshot(s)
		if s.spur.mode == s.spur.ROAD and s.time < 2.35 and s.furthest < 200.0 and not s.returned:
			snap["resume"]["position"] = [0.0, -1.0]
			snap["resume"]["location_name"] = "家门口"
			snap["resume"]["time_of_day"] = "morning"
			snap["opening"]["time"] = 0.0
			snap["opening"]["furthest"] = 0.0
			snap["opening"]["cue"] = -1

	_apply_snapshot_to_active_data(snap)
	return SaveStore.get_inst().save_active(reason)


func _apply_snapshot_to_active_data(snap: Dictionary) -> void:
	var d := SaveStore.get_inst().active_data
	var tod := str(snap.get("world_time_of_day", "morning"))
	d["world"]["time_of_day"] = tod
	if tod not in d["world"]["unlocked_times"]:
		d["world"]["unlocked_times"].append(tod)
	d["resume"] = (snap["resume"] as Dictionary).duplicate(true)
	d["opening"] = (snap["opening"] as Dictionary).duplicate(true)
	d["valley"] = (snap["valley"] as Dictionary).duplicate(true)

	# Sync high-level progress summary (items, abilities, shortcuts, defeated bosses)
	var prog: Dictionary = d["progress"]
	var items: Array = ["cake", "wine"]
	var flowers: Array = d["opening"].get("flowers_taken", [])
	if flowers.any(func(v): return bool(v)):
		items.append("wildflowers")
	var v: Dictionary = d["valley"]
	for room_id in v.get("taken", []):
		var tag := "valley_prize_%d" % int(room_id)
		if tag not in items:
			items.append(tag)
	prog["items"] = items

	var abilities: Array = []
	if bool(d["opening"]["second_morning"].get("drawn", false)) or bool(v.get("cut", false)):
		abilities.append("silver_sword")
	if bool(v.get("wind", false)):
		abilities.append("wind_glide")
	prog["abilities"] = abilities

	var shortcuts: Array = []
	for gate_id in v.get("open", []):
		shortcuts.append("valley_gate_%d" % int(gate_id))
	if bool(v.get("dry", false)):
		shortcuts.append("valley_sluice_dry")
	prog["shortcuts"] = shortcuts

	var bosses: Array = prog.get("defeated_bosses", [])
	if (34 in v.get("cleared", []) or bool(v.get("wind", false))) and "blooming_deer" not in bosses:
		bosses.append("blooming_deer")
	prog["defeated_bosses"] = bosses

	d["meta"]["chapter"] = "act2_valley" if (d["resume"]["area_mode"] == "grove" or bool(v.get("cut", false))) else "act1_dawn"


## Synchronously restore ALL saved state into dawn before the first visible frame renders.
func restore_into_dawn(s, data: Dictionary) -> void:
	var sm := SaveStore.get_inst()
	sm.is_restoring = true
	var op: Dictionary = data.get("opening", {})
	var res: Dictionary = data.get("resume", {})
	var val: Dictionary = data.get("valley", {})
	var area_mode := str(res.get("area_mode", "road"))
	var furthest := float(op.get("furthest", 0.0))
	var saved_time := float(op.get("time", 0.0))
	var returned := bool(op.get("returned", false))

	# Brand-new untouched journey -> let opening doorstep sequence play naturally from frame 0!
	if area_mode == "road" and furthest <= 1.0 and saved_time <= 0.1 and not returned:
		s.furthest = 0.0
		s.time = 0.0
		s.cue = -1
		s.cue_age = 0.0
		s.returned = false
		s.crossing.clock_x = -1.0
		s.crossing.light(s)
		sync_trackers(s)
		sm.is_restoring = false
		sm.set_playtime_running(true)
		return

	# Ensure stranger grove scenery (and wolf frames if still present) are synchronously ready
	s.furthest = maxf(furthest, float(res.get("position", [0.0, 0.0])[0]))
	var need_wolf: bool = (not bool(op.get("fork", {}).get("departed", false))) and (s.furthest >= 6500.0 or bool(op.get("second_morning", {}).get("active", false)))
	if s.furthest >= 240.0 or area_mode != "road":
		var guard_iter := 0
		while (s.stranger.track_ready < s.stranger.scenery.size() or (need_wolf and not s.stranger.queue.is_empty())) and guard_iter < 600:
			s.stranger.stream(s, true)
			guard_iter += 1

	# Restore flowers cleanly into basket
	s.fork.hill.restore_blooms()
	var flowers_taken: Array = op.get("flowers_taken", [false, false, false, false])
	for i in mini(4, flowers_taken.size()):
		if bool(flowers_taken[i]):
			var flower = s.fork.hill.heads[i]
			s.fork.hill.taken[i] = true
			s.fork.hill.picked += 1
			flower.reparent(s.basket, false)
			flower.z_index = 1
			var stalk_line = s.fork.hill.sprigs[i].get_child(0)
			if stalk_line.get_point_count() > 2:
				stalk_line.remove_point(2)
			flower.position = Vector2(-318.0 + i * 207.0, -259.0 - 64.0 * (i % 2))
			flower.scale = Vector2.ONE * 6.3
			flower.rotation = i * 0.37

	# Restore opening road & narrative directors
	s.returned = returned
	s.furthest = furthest
	s.time = maxf(2.5, saved_time)
	s.cue = int(op.get("cue", -1))
	s.cue_age = maxf(8.0, float(op.get("cue_age", 8.0)))

	var st_d: Dictionary = op.get("stranger", {})
	var fk_d: Dictionary = op.get("fork", {})
	var gt_d: Dictionary = op.get("gate", {})
	var sm_d: Dictionary = op.get("second_morning", {})
	var sp_d: Dictionary = op.get("spur", {})

	s.fork.line = int(fk_d.get("line", -1))
	s.fork.age = maxf(8.0, float(fk_d.get("age", 8.0)))
	s.fork.flight = float(fk_d.get("flight", -1.0))
	s.fork.passed = bool(fk_d.get("passed", false))
	s.fork.departed = bool(fk_d.get("departed", false))
	s.fork.pickup_pending = false
	s.fork.voice = -1.0
	s.fork.want_pick = false

	s.stranger.done = bool(st_d.get("done", false))
	s.stranger.sniffed = bool(st_d.get("sniffed", false))
	s.stranger.sniff = float(st_d.get("sniff", 2.0 if s.stranger.done else 0.0))
	s.stranger.meeting = bool(st_d.get("meeting", false))
	s.stranger.reset_walk(float(st_d.get("progress", s.furthest)))
	s.stranger.previous_x = s.fork.wolf_x(s.stranger.progress) if s.stranger.done else s.stranger.WAIT_X
	if s.fork.departed:
		s.stranger.wolf.hide()
		s.stranger.shadow.hide()

	s.gate.flight = 5.0 if bool(gt_d.get("bird_flown", false)) else -1.0
	s.gate.visit = 8.0 if bool(gt_d.get("visited", false)) else 0.0
	s.gate.narration = 5.0 if bool(gt_d.get("narration_done", false)) else -1.0

	if bool(sm_d.get("active", false)):
		s.morning = preload("res://opening/second_morning.gd").new()
		s.morning.start(s)
		s.morning.wake = maxf(6.2, float(sm_d.get("wake", 6.2)))
		s.morning.encounter = float(sm_d.get("encounter", -1.0))
		s.morning.chase = float(sm_d.get("chase", -1.0))
		s.morning.spotted = float(sm_d.get("spotted", -1.0))
		s.morning.jumping = bool(sm_d.get("jumping", false))
		s.morning.leaving_trees = bool(sm_d.get("leaving_trees", false))
		s.morning.trail = float(sm_d.get("trail", -1.0))
		s.morning.missed = float(sm_d.get("missed", -1.0))
		s.morning.at_thorn = bool(sm_d.get("at_thorn", false))
		s.morning.drawn = bool(sm_d.get("drawn", false))
		s.morning.running = bool(sm_d.get("running", false))
		s.morning.ready = s.morning.drawn
		if s.morning.running:
			s.hero.move_speed = s.morning.RUN

	# Restore spur & embedded valley journey state
	s.spur.visits = int(sp_d.get("visits", 0))
	s.spur.cut = bool(sp_d.get("cut", false)) or bool(val.get("cut", false))
	var v_state := {
		"version": 1,
		"at": int(val.get("at", 0)),
		"via": int(val.get("via", -1)),
		"rest": int(val.get("rest", 0)),
		"seen": (val.get("seen", []) as Array).duplicate(),
		"taken": (val.get("taken", []) as Array).duplicate(),
		"cleared": (val.get("cleared", []) as Array).duplicate(),
		"open": (val.get("open", []) as Array).duplicate(),
		"cut": bool(val.get("cut", false)),
		"dry": bool(val.get("dry", false)),
		"wind": bool(val.get("wind", false)),
		"pin": str(val.get("pin", "")),
	}
	s.spur.journey = {
		"state": v_state,
		"hp": maxi(1, int(val.get("hp", 4))),
		"charge": int(val.get("charge", 0)),
		"guard": bool(val.get("guard", false)),
	}

	# Place hero cleanly into restored area mode
	s.hero.rig_root.position = s.rig_home
	s.captions.text = ""
	s.captions.modulate.a = 0.0
	s.hint.text = ""
	s.crossing.clock_x = -1.0

	if area_mode == "grove":
		# Place road hero at stair handoff crest, then open embedded valley directly into saved room & position!
		s.spur.mode = s.spur.STAIRS_WALK
		s.hero.scale = s.spur.carry_scale
		s.hero.collision_mask = s.spur.WALK_LAYER
		s.hero.position = Vector2(s.spur.PASS_X, s.spur.height(s.spur.PASS_X) - 1.0)
		s.hero.velocity = Vector2.ZERO
		s.cam.position = s.hero.position + Vector2(185.0, -234.0)
		s.cam.zoom = Vector2.ONE * 0.82
		s.crossing.light(s)
		s.morning_music.reset_for_travel(s.fork.departed)
		var target_room := int(res.get("valley_room", val.get("at", 0)))
		var target_via := int(res.get("valley_via", val.get("via", -1)))
		var vpos_arr: Array = res.get("valley_position", [0.0, 0.0])
		var target_vpos := Vector2(float(vpos_arr[0]), float(vpos_arr[1]))
		var target_vface := int(res.get("valley_facing", 1))
		s.spur.restore_grove(s, target_room, target_via, target_vpos, target_vface)
		var v = s.spur.valley
		if target_room == 0 and bool(res.get("seated_at_bench", false)) and v.bench and target_vpos.distance_to(v.bench.spot) < 6.0:
			v.bench.receive_basket(s, v.hero)
			v.bench.restore(v)
			v.bench.basket(s, v.hero, 0.0)
			s.shade.global_position = v.hero.global_position
			s.shade.show()
			s.spur.update_connection_view(s, 0.0)
	elif area_mode == "stairs":
		var sx := clampf(float(res.get("position", [s.spur.JOIN_X, 0.0])[0]), s.spur.JOIN_X, s.spur.PASS_X + 260.0)
		s.spur.mode = s.spur.STAIRS_WALK
		s.hero.scale = s.spur.carry_scale
		s.hero.collision_mask = s.spur.WALK_LAYER
		s.hero.position = Vector2(sx, s.spur.height(sx) - 1.0)
		s.hero.velocity = Vector2.ZERO
		s.hero._set_facing(int(res.get("facing", 1)))
		s.cam.position = s.hero.position + Vector2(185.0, -234.0)
		s.cam.zoom = Vector2.ONE * 0.82
		s.morning_music.reset_for_travel(s.fork.departed)
		s.crossing.light(s)
		s.spur.paint_person(s, s.hero, 1.0 / 60.0)
		s.cam.force_update_scroll()
		s.reset_physics_interpolation()
	else:
		var rx := clampf(float(res.get("position", [0.0, 0.0])[0]), -150.0, s.END)
		s.spur.mode = s.spur.ROAD
		s.hero.scale = s.spur.native_scale
		s.hero.collision_mask = 1
		s.hero.position = Vector2(rx, s.floor_at(rx) - 1.0)
		s.hero.velocity = Vector2.ZERO
		s.hero._set_facing(int(res.get("facing", 1)))
		s.carry.started = false
		s.basket.previous_y = 0.0
		s.morning_music.reset_for_travel(s.fork.departed)
		s.travel.snap = true
		s.step(1.0 / 60.0, 0.0, false)
		s.travel.snap = false
		s.cam.force_update_scroll()
		s.reset_physics_interpolation()

	sync_trackers(s)
	sm.is_restoring = false
	sm.set_playtime_running(true)
