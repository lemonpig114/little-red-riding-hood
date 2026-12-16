extends RefCounted
# Universal Metroidvania Ledge Grab & Overhead Branch Hang ability.
# Uses live Godot physics raycasts & shape queries — no hardcoded room/ledge presets.
# Automatically selects between:
#   - "mantle": short knee-tuck vault when ground is close underneath (e.g. stone bridge step)
#   - "hang":   high-raised-arms full vertical hang when deep open space lies below (e.g. overhanging oak branch, cliffs, high logs)

const SwordMotion := preload("res://scripts/sword_motion.gd")

enum State { NONE, CATCH, SINK, HOLD, PULL, PRESS }
enum Style { MANTLE, HANG }

# Slower, weighty, effortful phase durations
# Mantle continuous total: 0.13 + 0.20 + 0.44 + 0.38 = 1.15s
const MANTLE_CATCH := 0.13
const MANTLE_SINK := 0.20
const MANTLE_HOLD_MAX := 5.0
const MANTLE_PULL := 0.44
const MANTLE_PRESS := 0.38

# Deep-air / branch high-arm hang continuous total: 0.14 + 0.26 + 0.62 + 0.43 = 1.45s
const HANG_CATCH := 0.14
const HANG_SINK := 0.26
const HANG_HOLD_MAX := 5.0
const HANG_PULL := 0.62
const HANG_PRESS := 0.43

# Minimum vertical open drop below the grabbed surface required for full vertical long hang
const DEEP_HANG_DROP := 245.0
const MIN_MANTLE_DROP := 115.0

# Side-edge detection window (relative to corner)
const EDGE_MIN_DX := 18.0
const EDGE_MAX_DX := 82.0
const MANTLE_MIN_DY := 68.0
const MANTLE_MAX_DY := 142.0
const HANG_EDGE_MIN_DY := 125.0
const HANG_EDGE_MAX_DY := 288.0

# Overhead underside grab window (jumping up underneath thin branches/logs with deep drop below)
const OVERHEAD_MIN_DY := 200.0
const OVERHEAD_MAX_DY := 295.0

# Wrist contact offsets (facing +dir)
const WRIST_PRESS_NEAR_OFF := Vector2(-5.5, -10.0)
const WRIST_PRESS_FAR_OFF := Vector2(-8.0, -8.5)
const WRIST_HANG_NEAR_OFF := Vector2(-1.5, 12.5)
const WRIST_HANG_FAR_OFF := Vector2(-1.0, 12.5)

const MASK_WALKABLE := 1 | 2 | 4 | 8
const MASK_ONEWAY_OVERHEAD := 2 | 8

var game
var state: int = State.NONE
var style: int = Style.MANTLE
var active_ledge: Dictionary = {}

# Tracking across frames (non-active)
var _prev_pos := Vector2.ZERO
var _prev_on_floor := false
var _takeoff_collider: Object = null
var _takeoff_y := 0.0
var _jumped := false
var _air_blocked := false
var _hurt_cooldown := 0.0

# Active climb state
var _phase_time := 0.0
var _total_time := 0.0
var _hold_time := 0.0
var _fatigue_at_pull := 0.0
var _hang_x := 0.0
var _sink_y := 0.0
var _pull_start_pos := Vector2.ZERO
var _press_start_pos := Vector2.ZERO
var _active_collider: Object = null
var _collider_init_pos := Vector2.ZERO
var _floor_below_y := 9999.0

# Entry pose snapshot for seamless frame-0 blend (zero pop)
var _entry_pos := Vector2.ZERO
var _entry_vy := 0.0
var _entry_hip_w := Vector2.ZERO
var _entry_torso_rot := 0.0
var _entry_head_rot := 0.0
var _entry_wrist1_w := Vector2.ZERO
var _entry_wrist2_w := Vector2.ZERO
var _entry_ankle1_w := Vector2.ZERO
var _entry_ankle2_w := Vector2.ZERO
var _entry_foot1_rot := 0.0
var _entry_foot2_rot := 0.0
var _sink_hip_dy := 8.0
var _prev_hip_w := Vector2.ZERO
var _last_axis := 1.0

# Diagnostic metrics for automated verification
var grab_count := 0
var finish_count := 0
var cancel_count := 0
var hang_grab_count := 0
var mantle_grab_count := 0
var max_near_hand_slide := 0.0
var max_far_hand_slide := 0.0
var last_near_hand_world := Vector2.ZERO
var last_far_hand_world := Vector2.ZERO
var last_near_wrist_world := Vector2.ZERO
var last_far_wrist_world := Vector2.ZERO
var last_foot1_world := Vector2.ZERO
var last_foot2_world := Vector2.ZERO
var last_hip_world := Vector2.ZERO
var _pinned_near_ref := Vector2.ZERO
var _pinned_far_ref := Vector2.ZERO
var _pinned_anchor_ref := Vector2.ZERO
var _has_pin_ref := false


func bind(g) -> void:
	game = g
	reset()


func reset() -> void:
	if game and game.portal and game.portal.has_method("set_branch_hang"):
		game.portal.set_branch_hang(-1.0)
	if state != State.NONE and game and is_instance_valid(game.hero):
		game.hero.reset_ledge_visuals()
	state = State.NONE
	style = Style.MANTLE
	active_ledge = {}
	_active_collider = null
	_phase_time = 0.0
	_total_time = 0.0
	_hold_time = 0.0
	_fatigue_at_pull = 0.0
	_takeoff_collider = null
	_jumped = false
	_air_blocked = false
	_hurt_cooldown = 0.0
	_has_pin_ref = false
	if game and is_instance_valid(game.hero):
		_prev_pos = game.hero.position
		_prev_on_floor = game.hero.is_on_floor()


func reset_metrics() -> void:
	grab_count = 0
	finish_count = 0
	cancel_count = 0
	hang_grab_count = 0
	mantle_grab_count = 0
	max_near_hand_slide = 0.0
	max_far_hand_slide = 0.0


func is_active() -> bool:
	return state != State.NONE


func state_name() -> String:
	match state:
		State.NONE: return "NONE"
		State.CATCH: return "CATCH"
		State.SINK: return "SINK"
		State.HOLD: return "HOLD"
		State.PULL: return "PULL"
		State.PRESS: return "PRESS"
	return "UNKNOWN"


func style_name() -> String:
	return "HANG" if style == Style.HANG else "MANTLE"


func cancel_on_hurt() -> void:
	_hurt_cooldown = 0.35
	_air_blocked = true
	if state != State.NONE:
		_release(true, 0.0, true)


func pre_step() -> void:
	if not game or not is_instance_valid(game.hero):
		return
	var h = game.hero
	_prev_pos = h.position
	_prev_on_floor = h.is_on_floor()
	if _prev_on_floor:
		_air_blocked = false
		_jumped = false
		_takeoff_collider = _floor_collider(h)
		_takeoff_y = h.position.y


func post_step(dt: float, axis: float, jump_held: bool, down: bool) -> void:
	if not game or not is_instance_valid(game.hero):
		return
	if _hurt_cooldown > 0.0:
		_hurt_cooldown = maxf(0.0, _hurt_cooldown - dt)
	var h = game.hero
	var on_floor: bool = h.is_on_floor()

	if on_floor:
		_air_blocked = false
		_jumped = false
		_takeoff_collider = _floor_collider(h)
		_takeoff_y = h.position.y
		return

	# Detect genuine upward jump takeoff (walking off a ledge or S+Space drop-through does not arm grabbing).
	if _prev_on_floor and not on_floor:
		if h.velocity.y < -150.0 and game.drop_left <= 0.0 and not h._is_dashing:
			_jumped = true
		else:
			_jumped = false

	# Midair dash disqualifies ledge grab for the rest of this airtime (no dash interruption / cheese).
	if h._is_dashing:
		_air_blocked = true
		return

	if not _jumped or _air_blocked or _hurt_cooldown > 0.0:
		return
	if down or game.drop_left > 0.0 or game.falling or game.map:
		return
	if h._is_attacking or h._is_dashing:
		return

	# 1. Try side ledge/lip grab when actively pushing horizontally and falling (vy > 0).
	if h.velocity.y > 0.0 and absf(axis) > 0.2:
		var dir: int = 1 if axis > 0.0 else -1
		if h._facing == dir:
			var edge := _detect_side_edge(h, dir)
			if not edge.is_empty():
				_start_grab(edge, h, axis)
				return

	# 2. Try overhead underside grab (thin overhanging branches / high logs with deep open space below)
	#    when near jump apex or falling while holding Jump/Up (W or Space).
	if jump_held and h.velocity.y >= -120.0:
		var overhead := _detect_overhead_hang(h)
		if not overhead.is_empty():
			_start_grab(overhead, h, axis)
			return


# ==================== Pure Physics Ability Probes (Map-Agnostic) ====================

func _floor_collider(h) -> Object:
	for i in h.get_slide_collision_count():
		var hit: KinematicCollision2D = h.get_slide_collision(i)
		if hit.get_normal().y < -0.7:
			return hit.get_collider()
	return null


func _ray(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2, mask: int, exclude: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(from, to, mask, exclude)
	q.hit_from_inside = false
	return space.intersect_ray(q)


func _detect_side_edge(h, dir: int) -> Dictionary:
	var space: PhysicsDirectSpaceState2D = h.get_world_2d().direct_space_state
	if space == null:
		return {}
	var exclude := [h.get_rid()]
	var pos: Vector2 = h.position
	var sweep_min_y := minf(_prev_pos.y, pos.y)
	var sweep_max_y := maxf(_prev_pos.y, pos.y)

	# Probe ahead of the hero for a walkable top surface (solid cliff, one-way platform, bridge lip, rock step, branch tip, stone).
	var found_hit := {}
	var found_x := 0.0
	for probe_d: float in [42.0, 62.0, 82.0]:
		var px: float = pos.x + float(dir) * probe_d
		var hit := _ray(space, Vector2(px, sweep_min_y - 295.0), Vector2(px, sweep_max_y - 40.0), MASK_WALKABLE, exclude)
		if hit.is_empty():
			continue
		var n: Vector2 = hit["normal"]
		if n.y > -0.75:
			continue
		var col: Object = hit["collider"]
		# Never re-grab the exact platform we just jumped off (prevents jumping back off a bridge/branch from re-catching).
		if col == _takeoff_collider:
			continue
		found_hit = hit
		found_x = px
		break

	if found_hit.is_empty():
		return {}

	var col: Object = found_hit["collider"]
	var approx_y: float = (found_hit["position"] as Vector2).y

	# Confirm there is NO continuation of this same surface right above/under the hero's center (must be approaching a real edge!).
	var self_hit := _ray(space, Vector2(pos.x, approx_y - 36.0), Vector2(pos.x, approx_y + 24.0), MASK_WALKABLE, exclude)
	if not self_hit.is_empty() and self_hit["collider"] == col:
		return {}

	# Binary search between hero side (miss) and probe (hit) to locate the exact geometric corner X to within ~2px.
	var lo_x := pos.x + float(dir) * 8.0
	var hi_x := found_x
	var corner_y := approx_y
	for _step in range(5):
		var mid_x := (lo_x + hi_x) * 0.5
		var bhit := _ray(space, Vector2(mid_x, approx_y - 48.0), Vector2(mid_x, approx_y + 28.0), MASK_WALKABLE, exclude)
		if not bhit.is_empty() and bhit["collider"] == col and (bhit["normal"] as Vector2).y <= -0.75:
			hi_x = mid_x
			corner_y = (bhit["position"] as Vector2).y
		else:
			lo_x = mid_x
	var corner := Vector2(hi_x, corner_y)

	# Verify horizontal distance from hero center to corner (using swept segment along X/Y).
	var dx_now := (corner.x - pos.x) * float(dir)
	var dx_prev := (corner.x - _prev_pos.x) * float(dir)
	if maxf(dx_now, dx_prev) < EDGE_MIN_DX or minf(dx_now, dx_prev) > EDGE_MAX_DX:
		return {}
	if dx_now < EDGE_MIN_DX - 2.0:
		return {}

	# Check whether a solid vertical wall sits beneath the lip (e.g., stone bridge wall at x=3890 vs thin floating branch/log).
	var wall_hit := _ray(space, Vector2(pos.x, corner.y + 22.0), Vector2(corner.x + float(dir) * 34.0, corner.y + 22.0), 1, exclude)
	var has_wall := not wall_hit.is_empty()
	var wall_x := (wall_hit["position"] as Vector2).x if has_wall else (corner.x + float(dir) * 6.0)
	var hang_x := wall_x - float(dir) * (38.0 if has_wall else 16.0)

	# Measure real open drop below the ledge (excluding the grabbed collider itself so platform thickness never fools the ray!)
	var floor_below_y := _measure_floor_below(space, Vector2(hang_x, corner.y + 28.0), [h.get_rid(), col.get_rid()])
	var drop_depth := floor_below_y - corner.y
	if drop_depth < MIN_MANTLE_DROP:
		return {}

	var is_deep := drop_depth >= DEEP_HANG_DROP
	var min_dy := HANG_EDGE_MIN_DY if is_deep else MANTLE_MIN_DY
	var max_dy := HANG_EDGE_MAX_DY if is_deep else minf(MANTLE_MAX_DY, drop_depth - 28.0)
	if max_dy <= min_dy + 8.0:
		return {}

	# Swept vertical check so fast falls never tunnel past the grab band.
	var dy_prev := _prev_pos.y - corner.y
	var dy_now := pos.y - corner.y
	if maxf(dy_prev, dy_now) < min_dy or minf(dy_prev, dy_now) > max_dy:
		return {}
	if dy_now < 25.0 or pos.y > floor_below_y - 24.0:
		return {}

	# Ensure enough flat walkable deck behind the corner to stand cleanly.
	var stand_x := corner.x + float(dir) * 35.0
	var deck_hit := _ray(space, Vector2(stand_x, corner.y - 45.0), Vector2(stand_x, corner.y + 38.0), MASK_WALKABLE, exclude)
	if deck_hit.is_empty() or (deck_hit["normal"] as Vector2).y > -0.75:
		return {}
	var stand_y := (deck_hit["position"] as Vector2).y
	if absf(stand_y - corner.y) > 28.0:
		return {}

	if not _has_climb_clearance(h, space, hang_x, stand_x, stand_y):
		return {}

	var is_branch: bool = (game.portal != null and col == game.portal.branch)
	return {
		"style": Style.HANG if is_deep else Style.MANTLE,
		"corner": corner,
		"dir": dir,
		"has_wall": has_wall,
		"wall_x": wall_x,
		"hang_x": hang_x,
		"stand_x": stand_x,
		"stand_y": stand_y,
		"floor_below_y": floor_below_y,
		"collider": col,
		"is_branch": is_branch,
		"is_overhead": false,
		"hand_near_off_x": 7.0,
		"hand_far_off_x": 22.0,
	}


func _detect_overhead_hang(h) -> Dictionary:
	var space: PhysicsDirectSpaceState2D = h.get_world_2d().direct_space_state
	if space == null:
		return {}
	var exclude := [h.get_rid()]
	var pos: Vector2 = h.position
	var dir: int = h._facing

	# Cast downward straight above the hero for a thin overhanging one-way branch or log (layers 2 | 8).
	var probe_x := pos.x + float(dir) * 8.0
	var top_y := minf(_prev_pos.y, pos.y) - OVERHEAD_MAX_DY - 10.0
	var bot_y := maxf(_prev_pos.y, pos.y) - OVERHEAD_MIN_DY + 10.0
	var hit := _ray(space, Vector2(probe_x, top_y), Vector2(probe_x, bot_y), MASK_ONEWAY_OVERHEAD, exclude)
	if hit.is_empty():
		return {}
	var n: Vector2 = hit["normal"]
	if n.y > -0.72:
		return {}
	var col: Object = hit["collider"]
	# Never immediately re-grab the platform/branch we jumped or dropped from.
	if col == _takeoff_collider:
		return {}

	var surface_pt: Vector2 = hit["position"]
	var dy_now := pos.y - surface_pt.y
	var dy_prev := _prev_pos.y - surface_pt.y
	if maxf(dy_now, dy_prev) < OVERHEAD_MIN_DY or minf(dy_now, dy_prev) > OVERHEAD_MAX_DY:
		return {}

	# Require genuinely deep open air beneath the branch/log (excluding grabbed collider itself!)
	var floor_below_y := _measure_floor_below(space, Vector2(surface_pt.x, surface_pt.y + 28.0), [h.get_rid(), col.get_rid()])
	var drop_depth := floor_below_y - surface_pt.y
	if drop_depth < DEEP_HANG_DROP:
		return {}

	# Ensure the climb-up landing spot on top of the branch/log is walkable and free of solid obstructions.
	var stand_x := surface_pt.x + float(dir) * 14.0
	var deck_hit := _ray(space, Vector2(stand_x, surface_pt.y - 42.0), Vector2(stand_x, surface_pt.y + 38.0), MASK_WALKABLE, exclude)
	if deck_hit.is_empty() or (deck_hit["normal"] as Vector2).y > -0.72:
		stand_x = surface_pt.x
		deck_hit = hit
	var stand_y := (deck_hit["position"] as Vector2).y

	var hang_x := surface_pt.x - float(dir) * 6.0
	if not _has_climb_clearance(h, space, hang_x, stand_x, stand_y):
		return {}

	var is_branch: bool = (game.portal != null and col == game.portal.branch)
	return {
		"style": Style.HANG,
		"corner": surface_pt,
		"dir": dir,
		"has_wall": false,
		"wall_x": surface_pt.x,
		"hang_x": hang_x,
		"stand_x": stand_x,
		"stand_y": stand_y,
		"floor_below_y": floor_below_y,
		"collider": col,
		"is_branch": is_branch,
		"is_overhead": true,
		"hand_near_off_x": -16.0,
		"hand_far_off_x": 18.0,
	}


func _measure_floor_below(space: PhysicsDirectSpaceState2D, origin: Vector2, exclude: Array) -> float:
	var hit := _ray(space, origin, origin + Vector2(0.0, 520.0), MASK_WALKABLE, exclude)
	if hit.is_empty():
		return origin.y + 520.0
	return (hit["position"] as Vector2).y


func _has_climb_clearance(h, space: PhysicsDirectSpaceState2D, hang_x: float, stand_x: float, stand_y: float) -> bool:
	var col := h.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null or col.shape == null:
		return false
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = col.shape
	q.collision_mask = 1 # Solid world walls/ceilings only
	q.exclude = [h.get_rid()]
	# Standing space on top of ledge/branch
	q.transform = Transform2D(0.0, Vector2(stand_x, stand_y - 2.0) + col.position)
	if not space.intersect_shape(q, 1).is_empty():
		return false
	# Lift-up shaft clearance right beside/under ledge
	q.transform = Transform2D(0.0, Vector2(hang_x, stand_y - 2.0) + col.position)
	if not space.intersect_shape(q, 1).is_empty():
		return false
	return true


# ==================== Live Surface Anchor Tracking (Bending Branch & Moving Stones) ====================

func _live_corner() -> Vector2:
	var base: Vector2 = active_ledge["corner"]
	if bool(active_ledge.get("is_branch", false)) and game.portal:
		return Vector2(base.x, game.portal.height_at(game.portal.Profile.LIMB, base.x, game.portal.bend))
	if _active_collider is Node2D and is_instance_valid(_active_collider):
		var delta: Vector2 = (_active_collider as Node2D).global_position - _collider_init_pos
		return base + delta
	return base


func _live_surface_y_at(x: float, fallback_y: float) -> float:
	if bool(active_ledge.get("is_branch", false)) and game.portal:
		return game.portal.height_at(game.portal.Profile.LIMB, x, game.portal.bend)
	return fallback_y


# ==================== State Machine Execution ====================

func _start_grab(ledge: Dictionary, h, axis: float) -> void:
	active_ledge = ledge
	style = int(ledge["style"])
	state = State.CATCH
	_phase_time = 0.0
	_total_time = 0.0
	_hold_time = 0.0
	_fatigue_at_pull = 0.0
	_has_pin_ref = false
	_last_axis = axis
	_active_collider = ledge["collider"]
	_collider_init_pos = (_active_collider as Node2D).global_position if (_active_collider is Node2D and is_instance_valid(_active_collider)) else Vector2.ZERO
	_floor_below_y = float(ledge["floor_below_y"])

	grab_count += 1
	if style == Style.HANG:
		hang_grab_count += 1
	else:
		mantle_grab_count += 1

	var corner := _live_corner()
	_entry_pos = h.position
	_entry_vy = h.velocity.y
	_hang_x = float(ledge["hang_x"])

	if style == Style.HANG:
		# Deep vertical hang: capsule hangs cleanly below the branch/edge with generous open space below.
		var ideal_hang_y := corner.y + 242.0
		_sink_y = clampf(ideal_hang_y, corner.y + 185.0, _floor_below_y - 28.0)
	else:
		# Short mantle: settle gently along falling momentum, strictly above the ground/step below.
		_sink_y = clampf(_entry_pos.y + clampf(_entry_vy * 0.028, 4.0, 16.0), corner.y + 58.0, _floor_below_y - 34.0)

	# Snapshot live bone world positions so frame 0 has zero snap/pop.
	_entry_hip_w = h.bone_hip.global_position
	_entry_torso_rot = h.bone_hip.rotation + h.bone_torso.rotation
	_entry_head_rot = h.bone_head.rotation
	_entry_wrist1_w = h.bone_hand1.global_position
	_entry_wrist2_w = h.bone_hand2.global_position
	_entry_ankle1_w = h.bone_foot1.global_position
	_entry_ankle2_w = h.bone_foot2.global_position
	_entry_foot1_rot = h.bone_hip.rotation + h.bone_thigh1.rotation + h.bone_shin1.rotation + h.bone_foot1.rotation
	_entry_foot2_rot = h.bone_hip.rotation + h.bone_thigh2.rotation + h.bone_shin2.rotation + h.bone_foot2.rotation
	_prev_hip_w = _entry_hip_w

	var entry_hip_dy := _entry_hip_w.y - corner.y
	_sink_hip_dy = clampf(entry_hip_dy + 48.0, -2.0, 22.0)

	# Engage dynamic oak branch bend when catching the branch!
	if bool(ledge.get("is_branch", false)) and game.portal and game.portal.has_method("set_branch_hang"):
		game.portal.set_branch_hang(corner.x)

	# Clear residual input buffers without touching dash cooldown or air-dash availability.
	h._jump_buffer_timer = 0.0
	h._coyote_timer = 0.0
	h._attack_buffer_timer = 0.0
	h._dash_buffer_timer = 0.0
	h._is_landing = false
	h.velocity = Vector2.ZERO
	h.stride_weight = 0.0
	h.rush_weight = 0.0

	h.apply_ledge_impulse(85.0 if style == Style.MANTLE else 60.0, clampf(_entry_vy / 520.0, 0.35, 1.35))
	_apply_pose(0.0, h)


func step(dt: float, axis: float, jump: bool, _release: bool, _dash: bool, _attack: bool, _held: bool, jump_held: bool, down: bool) -> void:
	if state == State.NONE or not game or not is_instance_valid(game.hero):
		return
	var h = game.hero
	var dir: int = int(active_ledge["dir"])
	var corner := _live_corner()
	var stand_x: float = float(active_ledge["stand_x"])
	var stand_y := _live_surface_y_at(stand_x, corner.y)
	_last_axis = axis

	# Keep branch bend load active while holding/pulling on the oak branch.
	if bool(active_ledge.get("is_branch", false)) and game.portal and game.portal.has_method("set_branch_hang"):
		game.portal.set_branch_hang(stand_x if state == State.PRESS else corner.x)

	# Keep input buffers cleared during the entire climb so residual presses never fire on exit.
	h._jump_buffer_timer = 0.0
	h._attack_buffer_timer = 0.0
	h._dash_buffer_timer = 0.0

	# Advance existing dash/attack cooldowns naturally so grabbing neither resets nor freezes them.
	h._dash_cooldown_timer = maxf(h._dash_cooldown_timer - dt, 0.0)
	h._attack_cooldown_timer = maxf(h._attack_cooldown_timer - dt, 0.0)

	# Immediate cancel before commit (CATCH / SINK / HOLD) on S or opposite horizontal input.
	var wants_cancel := down or (axis * float(dir) < -0.2)
	if state in [State.CATCH, State.SINK, State.HOLD] and wants_cancel:
		_release(true, axis, false)
		return

	var dur_catch := HANG_CATCH if style == Style.HANG else MANTLE_CATCH
	var dur_sink := HANG_SINK if style == Style.HANG else MANTLE_SINK
	var hold_max := HANG_HOLD_MAX if style == Style.HANG else MANTLE_HOLD_MAX
	var dur_pull := HANG_PULL if style == Style.HANG else MANTLE_PULL
	var dur_press := HANG_PRESS if style == Style.HANG else MANTLE_PRESS

	# Climb continuation intent:
	#   - Exiting SINK: holding toward ledge (or keeping Jump/Up held for overhead/deep hang) climbs right away;
	#     releasing keys lets the player hang cleanly in HOLD for up to 5.0s!
	#   - While hanging in HOLD: pressing toward ledge OR pressing Jump/Up (Space/W) initiates the effortful climb.
	var wants_climb_sink := (axis * float(dir) > 0.2) or (style == Style.HANG and jump_held)
	var wants_climb_hold := wants_climb_sink or jump

	_phase_time += dt
	_total_time += dt

	match state:
		State.CATCH:
			var u := clampf(_phase_time / dur_catch, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			var target_y := _sink_y - (10.0 if style == Style.HANG else 6.0)
			var target_pos := Vector2(
				lerpf(_entry_pos.x, _hang_x, ease_u),
				lerpf(_entry_pos.y, target_y, ease_u)
			)
			_move_capsule_safe(h, target_pos)
			if _phase_time >= dur_catch:
				state = State.SINK
				_phase_time = 0.0
				h.apply_ledge_impulse(72.0, 0.92)

		State.SINK:
			var u := clampf(_phase_time / dur_sink, 0.0, 1.0)
			var dip := sin(u * PI * 0.5)
			var start_y := _sink_y - (10.0 if style == Style.HANG else 6.0)
			var target_pos := Vector2(_hang_x, lerpf(start_y, _sink_y, dip))
			_move_capsule_safe(h, target_pos)
			if _phase_time >= dur_sink:
				if wants_climb_sink:
					_enter_pull(h)
				else:
					state = State.HOLD
					_phase_time = 0.0
					_hold_time = 0.0

		State.HOLD:
			_hold_time += dt
			_move_capsule_safe(h, Vector2(_hang_x, _sink_y))
			if wants_climb_hold:
				_enter_pull(h)
			elif _hold_time >= hold_max:
				_release(true, axis, false)
				return

		State.PULL:
			var u := clampf(_phase_time / dur_pull, 0.0, 1.0)
			# First lift capsule straight up tracking the effort curve until real feet clear surface_y (-1.5),
			# THEN advance slightly toward the corner. Never clips through any solid wall.
			var target_pos: Vector2
			if u <= 0.80:
				var lift_u := clampf(_effort_rise(u / 0.80), 0.0, 1.0)
				target_pos = Vector2(_hang_x, lerpf(_pull_start_pos.y, stand_y - 1.5, lift_u))
			else:
				var fwd_u := smoothstep(0.80, 1.0, u)
				var mid_x := lerpf(_hang_x, stand_x, 0.35) if not bool(active_ledge["has_wall"]) else (corner.x - 4.0 * float(dir))
				target_pos = Vector2(lerpf(_hang_x, mid_x, fwd_u), stand_y - 1.5)
			_move_capsule_safe(h, target_pos)
			if _phase_time >= dur_pull:
				state = State.PRESS
				_phase_time = 0.0
				_press_start_pos = h.position
				if style == Style.HANG:
					_has_pin_ref = false # Re-anchor slide check after wrists rolled from underside grip onto top bark
				h.apply_ledge_impulse(105.0, -0.60)

		State.PRESS:
			var u := clampf(_phase_time / dur_press, 0.0, 1.0)
			var fwd_u := smoothstep(0.0, 1.0, pow(u, 1.15))
			var target_pos := Vector2(
				lerpf(_press_start_pos.x, stand_x, fwd_u),
				lerpf(_press_start_pos.y, stand_y - 0.5, fwd_u)
			)
			_move_capsule_safe(h, target_pos)
			if _phase_time >= dur_press:
				_finish_climb(h, axis)
				return

	_apply_pose(dt, h)


func _enter_pull(h) -> void:
	var space: PhysicsDirectSpaceState2D = h.get_world_2d().direct_space_state
	var corner := _live_corner()
	var stand_x: float = float(active_ledge["stand_x"])
	var stand_y := _live_surface_y_at(stand_x, corner.y)
	if space == null or not _has_climb_clearance(h, space, _hang_x, stand_x, stand_y):
		_release(true, _last_axis, false)
		return
	var hold_max := HANG_HOLD_MAX if style == Style.HANG else MANTLE_HOLD_MAX
	_fatigue_at_pull = clampf(_hold_time / hold_max, 0.0, 1.0)
	state = State.PULL
	_phase_time = 0.0
	_pull_start_pos = h.position
	h.apply_ledge_impulse(110.0, -0.62)


func _move_capsule_safe(h, target_pos: Vector2) -> void:
	var delta: Vector2 = target_pos - h.position
	if delta.length_squared() < 0.00001:
		return
	var saved_mask: int = h.collision_mask
	h.collision_mask = 1
	h.move_and_collide(delta)
	h.collision_mask = saved_mask


func _release(block_air: bool, axis: float, from_hurt: bool) -> void:
	if game and game.portal and game.portal.has_method("set_branch_hang"):
		game.portal.set_branch_hang(-1.0)
	var h = game.hero
	var dir: int = int(active_ledge.get("dir", 1))
	state = State.NONE
	active_ledge = {}
	_active_collider = null
	_has_pin_ref = false
	if block_air:
		_air_blocked = true
	_jumped = false
	if not from_hurt:
		cancel_count += 1
	h.reset_ledge_visuals()
	h.collision_mask = 3
	if axis * float(dir) < -0.2:
		h._set_facing(-dir)
		h.velocity = Vector2(float(-dir) * 155.0, 75.0)
	elif from_hurt:
		h.velocity = Vector2(float(-dir) * 140.0, 90.0)
	else:
		h.velocity = Vector2(0.0, 95.0)
	if h.anim_player and h.anim_player.has_animation("fall"):
		h.anim_player.play("fall", 0.05)
		h.anim_player.advance(0.0)
	h.remember()


func _finish_climb(h, axis: float) -> void:
	if game and game.portal and game.portal.has_method("set_branch_hang"):
		game.portal.set_branch_hang(-1.0)
	var dir: int = int(active_ledge["dir"])
	var corner := _live_corner()
	var stand_x: float = float(active_ledge["stand_x"])
	var stand_y := _live_surface_y_at(stand_x, corner.y)
	var is_branch: bool = bool(active_ledge.get("is_branch", false))

	state = State.NONE
	active_ledge = {}
	_active_collider = null
	_has_pin_ref = false
	_jumped = false
	_air_blocked = false
	finish_count += 1

	# Final collision-safe seat onto the deck or branch (including layer 8 for oak branch).
	# Start 6px above stand_y before sweeping down so one-way sloped branch/log colliders ALWAYS catch cleanly from above.
	h.collision_mask = (3 | 8) if is_branch else 3
	var dx: float = stand_x - h.position.x
	if absf(dx) > 0.01:
		h.move_and_collide(Vector2(dx, 0.0))
	var lift_dy: float = (stand_y - 6.0) - h.position.y
	if lift_dy < 0.0:
		h.move_and_collide(Vector2(0.0, lift_dy))
	h.move_and_collide(Vector2(0.0, 12.0))
	var continue_run := axis * float(dir) > 0.15
	h.velocity = Vector2(0.0, 60.0)
	h.move_and_slide()
	h.velocity = Vector2(float(dir) * h.move_speed * 0.88 if continue_run else 0.0, 0.0)

	h.reset_ledge_visuals()
	h._coyote_timer = h.coyote_time
	h._was_on_floor = h.is_on_floor()

	if continue_run:
		h.stride_weight = 0.86
		if h.anim_player and h.anim_player.has_animation("run"):
			h.anim_player.speed_scale = 0.92
			h.anim_player.play("run", 0.0)
			h.anim_player.seek(0.18, true)
			h.anim_player.advance(0.0)
	else:
		h.stride_weight = 0.0
		if h.anim_player and h.anim_player.has_animation("idle"):
			h.anim_player.speed_scale = 1.0
			h.anim_player.play("idle", 0.0)
			h.anim_player.advance(0.0)
	h.apply_ledge_impulse(135.0 if continue_run else 60.0, -0.30)
	h.remember()


# ==================== Biomechanical 2D Skeletal Pose Solver ====================

func _apply_pose(dt: float, h) -> void:
	h.restore()
	var dir: int = int(active_ledge["dir"])
	var corner := _live_corner()
	var near_x := corner.x + float(active_ledge["hand_near_off_x"]) * float(dir)
	var far_x := corner.x + float(active_ledge["hand_far_off_x"]) * float(dir)
	var hand_near := Vector2(near_x, _live_surface_y_at(near_x, corner.y))
	var hand_far := Vector2(far_x, _live_surface_y_at(far_x, corner.y))

	# Clean un-turned rig transform facing climb direction.
	h._turn_front_timer = 0.0
	h._turn_anim_timer = 0.0
	h._dynamic_lean = 0.0
	if h.turn_front_sprite:
		h.turn_front_sprite.visible = false
	if h.skeleton_2d:
		h.skeleton_2d.visible = true
	h.rig_root.rotation = 0.0
	h.rig_root.scale = Vector2(h._rig_base_scale.x * float(dir), h._rig_base_scale.y)

	if style == Style.HANG:
		_apply_hang_pose(dt, h, dir, corner, hand_near, hand_far)
	else:
		_apply_mantle_pose(dt, h, dir, corner, hand_near, hand_far)


func _effort_rise(u: float) -> float:
	# Non-linear effortful climb curve: brief pre-load dip -> initial heave -> heavy mid-climb sticking point -> crest over.
	if u < 0.16:
		return -0.055 * sin((u / 0.16) * PI)
	if u < 0.64:
		var s := (u - 0.16) / 0.48
		return 0.56 * (s + 0.095 * sin(s * TAU))
	return lerpf(0.56, 1.0, smoothstep(0.64, 1.0, u))


func _strain_tremor(u: float, start_u: float, end_u: float, amp_x: float, amp_y: float) -> Vector2:
	if u <= start_u or u >= end_u:
		return Vector2.ZERO
	var env := sin(((u - start_u) / (end_u - start_u)) * PI)
	var fatigue_boost := 1.0 + _fatigue_at_pull * 0.35
	return Vector2(
		sin(_total_time * 38.0) * amp_x * env * fatigue_boost,
		cos(_total_time * 29.0) * amp_y * env * fatigue_boost
	)


func _apply_mantle_pose(dt: float, h, dir: int, corner: Vector2, hand_near: Vector2, hand_far: Vector2) -> void:
	var wrist_near_pin := hand_near + Vector2(WRIST_PRESS_NEAR_OFF.x * float(dir), WRIST_PRESS_NEAR_OFF.y)
	var wrist_far_pin := hand_far + Vector2(WRIST_PRESS_FAR_OFF.x * float(dir), WRIST_PRESS_FAR_OFF.y)

	var stand_x: float = float(active_ledge["stand_x"])
	var stand_y := _live_surface_y_at(stand_x, corner.y)
	var hold_run := _last_axis * float(dir) > 0.15

	var k_catch_hip := _w(corner, dir, -38.0, _sink_hip_dy - 22.0)
	var k_sink_hip := _w(corner, dir, -41.0, _sink_hip_dy + 4.0)
	var k_pull_hip := _w(corner, dir, -22.0, -24.0)
	var k_press_mid_hip := _w(corner, dir, 0.0, -48.0)
	var k_exit_hip := Vector2(stand_x + 10.8 * float(dir), stand_y - (136.0 if hold_run else 141.0))

	var step_guard_y: float = _floor_below_y - 30.0
	var sink_f2_y := minf(corner.y + _sink_hip_dy + 90.0, step_guard_y)
	var sink_f1_y := minf(corner.y + _sink_hip_dy + 86.0, step_guard_y)
	var k_sink_f2 := Vector2(corner.x - 24.0 * float(dir), sink_f2_y)
	var k_sink_f1 := Vector2(corner.x - 66.0 * float(dir), sink_f1_y)
	var k_pull_f2 := _w(corner, dir, 32.0, -22.5)
	var k_pull_f1 := _w(corner, dir, -62.0, 50.0)
	var k_press_f2 := _w(corner, dir, 30.0, -22.0)
	var k_exit_f2 := Vector2(stand_x + (14.0 if hold_run else 8.0) * float(dir), stand_y - 22.0)
	var k_exit_f1 := Vector2(stand_x + (-14.0 if hold_run else -10.0) * float(dir), stand_y - 25.0)

	var hip_w := k_sink_hip
	var hip_rot := 0.04
	var torso_rot := 0.42
	var head_rot := -0.14
	var wrist1_w := wrist_near_pin
	var wrist2_w := wrist_far_pin
	var hand1_rot := -0.78
	var hand2_rot := -0.58
	var ankle1_w := k_sink_f1
	var ankle2_w := k_sink_f2
	var foot1_rot := 0.55
	var foot2_rot := 0.42
	var near_pinned := true
	var far_pinned := true
	var near_fist := true
	var far_fist := false

	match state:
		State.CATCH:
			var u := clampf(_phase_time / MANTLE_CATCH, 0.0, 1.0)
			var body_u := smoothstep(0.0, 1.0, u)
			var w1_u := smoothstep(0.0, 0.52, u)
			var w2_u := smoothstep(0.08, 0.90, u)
			hip_w = _entry_hip_w.lerp(k_catch_hip, body_u)
			hip_rot = lerpf(0.0, 0.05, body_u)
			torso_rot = lerpf(_entry_torso_rot, 0.44, body_u)
			head_rot = lerpf(_entry_head_rot, -0.10, body_u)
			wrist1_w = _entry_wrist1_w.lerp(wrist_near_pin, w1_u)
			wrist2_w = _entry_wrist2_w.lerp(wrist_far_pin, w2_u)
			hand1_rot = lerpf(-0.42, -0.78, w1_u)
			hand2_rot = lerpf(-0.30, -0.58, w2_u)
			ankle1_w = _entry_ankle1_w.lerp(k_sink_f1 + Vector2(0.0, -8.0), body_u)
			ankle2_w = _entry_ankle2_w.lerp(k_sink_f2 + Vector2(0.0, -8.0), body_u)
			foot1_rot = lerpf(_entry_foot1_rot, 0.48, body_u)
			foot2_rot = lerpf(_entry_foot2_rot, 0.36, body_u)
			near_pinned = w1_u >= 0.99
			far_pinned = w2_u >= 0.99
			near_fist = w1_u > 0.30

		State.SINK:
			var u := clampf(_phase_time / MANTLE_SINK, 0.0, 1.0)
			var dip := sin(u * PI * 0.5)
			# Heavy downward weight drop onto small arms with slight settle rebound
			var bounce := sin(u * PI) * 6.5
			hip_w = k_catch_hip.lerp(k_sink_hip, dip) + Vector2(0.0, bounce)
			hip_rot = lerpf(0.05, 0.01, dip)
			torso_rot = lerpf(0.44, 0.34, dip)
			head_rot = lerpf(-0.10, -0.22, dip) + sin(u * PI) * 0.08
			ankle1_w = (k_sink_f1 + Vector2(0.0, -8.0)).lerp(k_sink_f1, dip)
			ankle2_w = (k_sink_f2 + Vector2(0.0, -8.0)).lerp(k_sink_f2, dip)
			foot1_rot = lerpf(0.48, 0.64, dip)
			foot2_rot = lerpf(0.36, 0.50, dip)

		State.HOLD:
			# Up to 5.0s hang with progressive breathing, gradual sag, foot treading & late grip tremor!
			var fatigue := clampf(_hold_time / MANTLE_HOLD_MAX, 0.0, 1.0)
			var strain := smoothstep(0.55, 1.0, fatigue)
			var breath_freq := lerpf(2.5, 5.2, fatigue)
			var breath := sin(_hold_time * breath_freq) * lerpf(2.0, 3.6, fatigue)
			var sag := smoothstep(0.25, 1.0, fatigue) * 6.5
			var trem := Vector2(sin(_hold_time * 36.0) * 2.0 * strain, cos(_hold_time * 28.0) * 1.0 * strain)
			var kick_env := smoothstep(0.45, 0.95, fatigue)
			var kick := sin(_hold_time * 5.6) * 6.5 * kick_env
			hip_w = k_sink_hip + Vector2(trem.x, breath + sag + trem.y)
			hip_rot = 0.01 + sin(_hold_time * 31.0) * 0.016 * strain
			torso_rot = 0.34 + breath * 0.008 - sag * 0.010 + sin(_hold_time * 31.0) * 0.022 * strain
			head_rot = lerpf(-0.22, -0.05, smoothstep(0.65, 1.0, fatigue))
			ankle1_w = Vector2(k_sink_f1.x - kick * float(dir), minf(k_sink_f1.y + (breath + sag) * 0.55 + kick * 0.4, step_guard_y))
			ankle2_w = Vector2(k_sink_f2.x + kick * 0.8 * float(dir), minf(k_sink_f2.y + (breath + sag) * 0.55 - kick * 0.4, step_guard_y))
			foot1_rot = 0.64 + kick * 0.02
			foot2_rot = 0.50 - kick * 0.02

		State.PULL:
			var u := clampf(_phase_time / MANTLE_PULL, 0.0, 1.0)
			# Effortful heave: brief pre-load dip -> heavy mid-climb sticking point -> cresting over rim
			var rise_u := _effort_rise(u)
			var fwd_u := smoothstep(0.34, 1.0, u)
			var trem := _strain_tremor(u, 0.20, 0.72, 1.7, 0.95)
			var strain_env := sin(clampf((u - 0.20) / 0.52, 0.0, 1.0) * PI)
			hip_w = Vector2(
				lerpf(k_sink_hip.x, k_pull_hip.x, fwd_u),
				lerpf(k_sink_hip.y, k_pull_hip.y, rise_u)
			) + trem
			hip_rot = lerpf(0.01, 0.14, smoothstep(0.14, 1.0, u))
			torso_rot = lerpf(0.34, 0.90, smoothstep(0.12, 0.95, u)) + sin(_total_time * 33.0) * 0.022 * strain_env
			head_rot = lerpf(-0.22, -0.62, smoothstep(0.14, 0.95, u)) + strain_env * 0.06
			hand1_rot = lerpf(-0.78, -1.06, smoothstep(0.38, 1.0, u))
			hand2_rot = lerpf(-0.58, -0.76, smoothstep(0.38, 1.0, u))

			# Front knee drives up laboriously while back boot counter-kicks to lever body weight over
			var kip_u := sin(clampf((u - 0.06) / 0.48, 0.0, 1.0) * PI)
			if u < 0.56:
				var lift_u := smoothstep(0.10, 0.56, u)
				ankle2_w = k_sink_f2.lerp(_w(corner, dir, -10.0, -36.0), lift_u)
				foot2_rot = lerpf(0.50, 0.26, lift_u)
			else:
				var plant_u := smoothstep(0.56, 1.0, u)
				ankle2_w = _w(corner, dir, -10.0, -36.0).lerp(k_pull_f2, plant_u)
				ankle2_w.y -= sin(plant_u * PI) * 18.0
				foot2_rot = lerpf(0.26, 0.0, plant_u)
			var back_kick := Vector2(-12.0 * float(dir) * kip_u, 8.0 * kip_u)
			ankle1_w = k_sink_f1.lerp(k_pull_f1, smoothstep(0.16, 1.0, u)) + back_kick
			ankle1_w.y = minf(ankle1_w.y, step_guard_y)
			foot1_rot = lerpf(0.64, 0.58, u) + kip_u * 0.14

		State.PRESS:
			var u := clampf(_phase_time / MANTLE_PRESS, 0.0, 1.0)
			# Deliberate weight transfer over planted front boot -> heavy leg-drive push upright
			var push_trem := _strain_tremor(u, 0.04, 0.42, 1.1, 0.65)
			if u <= 0.36:
				var p_u := smoothstep(0.0, 0.36, u)
				hip_w = k_pull_hip.lerp(k_press_mid_hip, p_u) + push_trem
				hip_rot = lerpf(0.14, 0.11, p_u)
				torso_rot = lerpf(0.90, 0.92, p_u)
				head_rot = lerpf(-0.62, -0.62, p_u)
			else:
				var r_u := (u - 0.36) / 0.64
				var rise_e := smoothstep(0.0, 1.0, pow(r_u, 1.12))
				var fwd_e := smoothstep(0.0, 1.0, r_u)
				hip_w = Vector2(
					lerpf(k_press_mid_hip.x, k_exit_hip.x, fwd_e),
					lerpf(k_press_mid_hip.y, k_exit_hip.y, rise_e)
				) + push_trem
				hip_rot = lerpf(0.11, 0.03 if hold_run else 0.0, fwd_e)
				torso_rot = lerpf(0.92, 0.14 if hold_run else 0.02, smoothstep(0.0, 0.96, r_u))
				head_rot = lerpf(-0.62, -0.10 if hold_run else 0.0, smoothstep(0.0, 0.96, r_u))

			var f2_u := smoothstep(0.0, 0.36, u)
			var f2_end_u := smoothstep(0.72, 1.0, u)
			ankle2_w = k_pull_f2.lerp(k_press_f2, f2_u).lerp(k_exit_f2, f2_end_u)
			foot2_rot = 0.0
			if u < 0.44:
				var lift_u := smoothstep(0.0, 0.44, u)
				ankle1_w = k_pull_f1.lerp(_w(corner, dir, -14.0, -34.0), lift_u)
				foot1_rot = lerpf(0.58, 0.46, lift_u)
			else:
				var step_u := smoothstep(0.44, 1.0, u)
				ankle1_w = _w(corner, dir, -14.0, -34.0).lerp(k_exit_f1, step_u)
				ankle1_w.y -= sin(step_u * PI) * 28.0
				foot1_rot = lerpf(0.46, 0.16 if hold_run else 0.0, step_u)

			var near_rel := smoothstep(0.36, 0.92, u)
			var far_rel := smoothstep(0.44, 0.98, u)
			var exit_w1 := hip_w + Vector2((16.0 if hold_run else -6.0) * float(dir), 8.0)
			var exit_w2 := hip_w + Vector2((-10.0 if hold_run else 16.0) * float(dir), 12.0)
			wrist1_w = wrist_near_pin.lerp(exit_w1, near_rel)
			wrist2_w = wrist_far_pin.lerp(exit_w2, far_rel)
			if near_rel > 0.0 and near_rel < 1.0:
				wrist1_w.y -= sin(near_rel * PI) * 14.0
			if far_rel > 0.0 and far_rel < 1.0:
				wrist2_w.y -= sin(far_rel * PI) * 12.0
			hand1_rot = lerpf(-1.06, -0.15 if hold_run else 0.05, near_rel)
			hand2_rot = lerpf(-0.76, -0.10 if hold_run else 0.0, far_rel)
			near_pinned = u <= 0.36
			far_pinned = u <= 0.44
			near_fist = u <= 0.30

	ankle1_w = _guard_stone_clearance(ankle1_w, corner, dir, 24.0)
	ankle2_w = _guard_stone_clearance(ankle2_w, corner, dir, 21.0)
	_solve_and_commit_rig(dt, h, corner, hip_w, hip_rot, torso_rot, head_rot,
		wrist1_w, wrist2_w, hand1_rot, hand2_rot, ankle1_w, ankle2_w, foot1_rot, foot2_rot,
		near_pinned, far_pinned, near_fist, far_fist, true)


func _apply_hang_pose(dt: float, h, dir: int, corner: Vector2, hand_near: Vector2, hand_far: Vector2) -> void:
	# High-raised-arms full vertical hang (高举双臂的深坑长悬挂) -> Effortful Chin-up & Kip -> Chest & knee over -> Stand up!
	var wrist_hang1 := hand_near + Vector2(WRIST_HANG_NEAR_OFF.x * float(dir), WRIST_HANG_NEAR_OFF.y)
	var wrist_hang2 := hand_far + Vector2(WRIST_HANG_FAR_OFF.x * float(dir), WRIST_HANG_FAR_OFF.y)
	var wrist_press1 := hand_near + Vector2(WRIST_PRESS_NEAR_OFF.x * float(dir), WRIST_PRESS_NEAR_OFF.y)
	var wrist_press2 := hand_far + Vector2(WRIST_PRESS_FAR_OFF.x * float(dir), WRIST_PRESS_FAR_OFF.y)

	var stand_x: float = float(active_ledge["stand_x"])
	var stand_y := _live_surface_y_at(stand_x, corner.y)
	var hold_run := _last_axis * float(dir) > 0.15
	var has_wall: bool = bool(active_ledge["has_wall"])

	# Hang hip sits deeply underneath both raised arms (arms frame her face cleanly in a high overhead V!)
	var hang_dx := -22.0 if has_wall else -8.0
	var k_catch_hip := _w(corner, dir, hang_dx, 122.0)
	var k_hang_hip := _w(corner, dir, hang_dx - 2.0, 140.0)
	var k_chinup_hip := _w(corner, dir, hang_dx - 6.0, 32.0)
	var k_pull_top_hip := _w(corner, dir, -20.0 if has_wall else -14.0, -24.0)
	var k_press_mid_hip := _w(corner, dir, 0.0, -48.0)
	var k_exit_hip := Vector2(stand_x + 10.8 * float(dir), stand_y - (136.0 if hold_run else 141.0))

	# Full vertical dangling legs (adaptively keeping >= 30px above any surface below)
	var max_ankle_y := _floor_below_y - 30.0
	var hang_a1_y := minf(corner.y + 246.0, max_ankle_y)
	var hang_a2_y := minf(corner.y + 252.0, max_ankle_y)
	var k_hang_f1 := Vector2(corner.x + (hang_dx - 14.0) * float(dir), hang_a1_y)
	var k_hang_f2 := Vector2(corner.x + (hang_dx + 12.0) * float(dir), hang_a2_y)

	var k_chinup_f1 := _w(corner, dir, hang_dx - 30.0, 120.0)
	var k_chinup_f2 := _w(corner, dir, hang_dx + 6.0, 74.0)
	var k_pull_f2 := Vector2(stand_x + 12.0 * float(dir), stand_y - 22.5)
	var k_pull_f1 := _w(corner, dir, -56.0 if has_wall else -44.0, 48.0)
	var k_press_f2 := Vector2(stand_x + 10.0 * float(dir), stand_y - 22.0)
	var k_exit_f2 := Vector2(stand_x + (14.0 if hold_run else 8.0) * float(dir), stand_y - 22.0)
	var k_exit_f1 := Vector2(stand_x + (-14.0 if hold_run else -10.0) * float(dir), stand_y - 25.0)

	var hip_w := k_hang_hip
	var hip_rot := 0.0
	var torso_rot := -0.06
	var head_rot := -0.22 # gazing UP at the branch between her two raised arms
	var wrist1_w := wrist_hang1
	var wrist2_w := wrist_hang2
	# Overhead clenched fists wrapped over the branch
	var hand1_rot := -3.35
	var hand2_rot := -2.85
	var ankle1_w := k_hang_f1
	var ankle2_w := k_hang_f2
	var foot1_rot := 0.38
	var foot2_rot := 0.28
	var near_pinned := true
	var far_pinned := true
	var near_fist := true
	var far_fist := true
	var arm1_bend := 1.0

	match state:
		State.CATCH:
			var u := clampf(_phase_time / HANG_CATCH, 0.0, 1.0)
			var body_u := smoothstep(0.0, 1.0, u)
			var w1_u := smoothstep(0.0, 0.56, u)
			var w2_u := smoothstep(0.10, 0.92, u)
			hip_w = _entry_hip_w.lerp(k_catch_hip, body_u)
			hip_rot = lerpf(0.0, -0.04, body_u)
			torso_rot = lerpf(_entry_torso_rot, -0.05, body_u)
			head_rot = lerpf(_entry_head_rot, -0.22, body_u)
			wrist1_w = _entry_wrist1_w.lerp(wrist_hang1, w1_u)
			wrist2_w = _entry_wrist2_w.lerp(wrist_hang2, w2_u)
			hand1_rot = lerp_angle(-0.6, -3.35, w1_u)
			hand2_rot = lerp_angle(-0.4, -2.85, w2_u)
			ankle1_w = _entry_ankle1_w.lerp(k_hang_f1 + Vector2(0.0, -14.0), body_u)
			ankle2_w = _entry_ankle2_w.lerp(k_hang_f2 + Vector2(0.0, -14.0), body_u)
			foot1_rot = lerpf(_entry_foot1_rot, 0.34, body_u)
			foot2_rot = lerpf(_entry_foot2_rot, 0.26, body_u)
			near_pinned = w1_u >= 0.99
			far_pinned = w2_u >= 0.99
			near_fist = w1_u > 0.35
			far_fist = w2_u > 0.40
			arm1_bend = -1.0 # Elbow opens cleanly behind/outside the hood so the forearm never covers her face!

		State.SINK:
			var u := clampf(_phase_time / HANG_SINK, 0.0, 1.0)
			var settle := smoothstep(0.0, 0.72, u)
			# Heavy dead-hang drop + forward-then-back pendulum momentum swing beneath the branch/cliff!
			var swing := sin(u * PI) * (4.5 if has_wall else 14.0)
			var leg_lag := sin(clampf(u - 0.14, 0.0, 1.0) * PI) * (6.5 if has_wall else 19.0)
			hip_w = k_catch_hip.lerp(k_hang_hip, settle) + Vector2(swing * float(dir), sin(u * PI) * 6.0)
			hip_rot = -swing * 0.009
			torso_rot = -0.06 - swing * 0.006
			head_rot = -0.24 + sin(u * PI) * 0.07
			ankle1_w = (k_hang_f1 + Vector2(0.0, -14.0)).lerp(k_hang_f1, settle) + Vector2(-leg_lag * float(dir), 0.0)
			ankle2_w = (k_hang_f2 + Vector2(0.0, -14.0)).lerp(k_hang_f2, settle) + Vector2(-leg_lag * 0.75 * float(dir), 0.0)
			foot1_rot = 0.42
			foot2_rot = 0.32
			arm1_bend = -1.0

		State.HOLD:
			# Up to 5.0s deep vertical hang: calm sway -> growing breathing & sag -> fatigued kicks & trembling arms before losing grip!
			var fatigue := clampf(_hold_time / HANG_HOLD_MAX, 0.0, 1.0)
			var strain := smoothstep(0.55, 1.0, fatigue)
			var sway_freq := lerpf(2.8, 4.3, fatigue)
			var sway_amp := 3.0 if has_wall else lerpf(9.5, 5.5, fatigue)
			var sway := sin(_hold_time * sway_freq) * sway_amp
			var leg_sway := sin(_hold_time * sway_freq - 0.6) * (4.0 if has_wall else lerpf(13.0, 8.0, fatigue))
			var breath := sin(_hold_time * lerpf(2.2, 5.0, fatigue)) * lerpf(2.0, 4.0, fatigue)
			var sag := smoothstep(0.25, 1.0, fatigue) * 8.0
			var trem := Vector2(sin(_hold_time * 36.0) * 2.4 * strain, cos(_hold_time * 28.0) * 1.1 * strain)
			var kick_env := smoothstep(0.45, 0.95, fatigue)
			var kick := sin(_hold_time * 5.8) * 9.5 * kick_env

			hip_w = k_hang_hip + Vector2(sway * float(dir) + trem.x, absf(sway) * 0.18 + breath + sag + trem.y)
			hip_rot = -sway * 0.006 + sin(_hold_time * 31.0) * 0.018 * strain
			torso_rot = -0.06 - sway * 0.005 + sin(_hold_time * 31.0) * 0.024 * strain
			head_rot = lerpf(-0.24, -0.04, smoothstep(0.65, 1.0, fatigue))
			ankle1_w = Vector2(
				k_hang_f1.x + (leg_sway - kick) * float(dir),
				minf(k_hang_f1.y + (breath + sag) * 0.6 + kick * 0.45, max_ankle_y)
			)
			ankle2_w = Vector2(
				k_hang_f2.x + (leg_sway * 0.85 + kick * 0.9) * float(dir),
				minf(k_hang_f2.y + (breath + sag) * 0.6 - kick * 0.45, max_ankle_y)
			)
			foot1_rot = 0.42 + kick * 0.022
			foot2_rot = 0.32 - kick * 0.022
			arm1_bend = -1.0

		State.PULL:
			var u := clampf(_phase_time / HANG_PULL, 0.0, 1.0)
			var wrist_pivot := smoothstep(0.46, 0.88, u)
			wrist1_w = wrist_hang1.lerp(wrist_press1, wrist_pivot)
			wrist2_w = wrist_hang2.lerp(wrist_press2, wrist_pivot)
			hand1_rot = lerpf(-3.35, -1.06, wrist_pivot)
			hand2_rot = lerpf(-2.85, -0.76, wrist_pivot)
			far_fist = wrist_pivot < 0.65
			arm1_bend = -1.0 if u < 0.18 else 1.0

			var trem := _strain_tremor(u, 0.16, 0.78, 2.0, 1.05)
			var strain_env := sin(clampf((u - 0.16) / 0.62, 0.0, 1.0) * PI)

			if u < 0.56:
				# Stage 1: Strenuous chin-up with pre-load dip, mid-pull sticking point & bicycle leg kick!
				var c_u := u / 0.56
				var rise := _effort_rise(c_u)
				var kick_env := sin(clampf((c_u - 0.10) / 0.78, 0.0, 1.0) * PI)
				hip_w = k_hang_hip.lerp(k_chinup_hip, rise) + Vector2(-5.5 * float(dir) * kick_env, 0.0) + trem
				hip_rot = lerpf(0.0, 0.08, smoothstep(0.12, 1.0, c_u))
				torso_rot = lerpf(-0.06, 0.44, smoothstep(0.14, 1.0, c_u)) + sin(_total_time * 33.0) * 0.026 * strain_env
				head_rot = lerpf(-0.24, -0.40, smoothstep(0.16, 1.0, c_u)) + strain_env * 0.07
				# Right knee drives up while left boot kicks back-and-down to muscle chin over the branch!
				ankle1_w = k_hang_f1.lerp(k_chinup_f1, smoothstep(0.14, 1.0, c_u)) + Vector2(-16.0 * float(dir) * kick_env, 14.0 * kick_env)
				ankle1_w.y = minf(ankle1_w.y, max_ankle_y)
				ankle2_w = k_hang_f2.lerp(k_chinup_f2, smoothstep(0.08, 0.96, c_u)) + Vector2(6.0 * float(dir) * kick_env, -12.0 * kick_env)
				foot1_rot = lerpf(0.42, 0.62, c_u) + kick_env * 0.16
				foot2_rot = lerpf(0.32, 0.46, c_u)
			else:
				# Stage 2: Heavy chest-over & front-boot scramble onto top of branch
				var m_raw := (u - 0.56) / 0.44
				var m_u := clampf(m_raw - 0.045 * sin(m_raw * TAU), 0.0, 1.0)
				hip_w = k_chinup_hip.lerp(k_pull_top_hip, m_u) + trem
				hip_rot = lerpf(0.08, 0.14, m_u)
				torso_rot = lerpf(0.44, 0.90, m_u) + sin(_total_time * 33.0) * 0.020 * strain_env
				head_rot = lerpf(-0.40, -0.62, m_u)
				var clear_f2 := _w(corner, dir, -10.0, -38.0)
				if m_u < 0.48:
					var l_u := smoothstep(0.0, 0.48, m_u)
					ankle2_w = k_chinup_f2.lerp(clear_f2, l_u)
					foot2_rot = lerpf(0.46, 0.22, l_u)
				else:
					var p_u := smoothstep(0.48, 1.0, m_u)
					ankle2_w = clear_f2.lerp(k_pull_f2, p_u)
					ankle2_w.y -= sin(p_u * PI) * 18.0
					foot2_rot = lerpf(0.22, 0.0, p_u)
				ankle1_w = k_chinup_f1.lerp(k_pull_f1, m_u)
				foot1_rot = lerpf(0.62, 0.56, m_u)
			near_pinned = u < 0.44
			far_pinned = u < 0.44

		State.PRESS:
			var u := clampf(_phase_time / HANG_PRESS, 0.0, 1.0)
			var push_trem := _strain_tremor(u, 0.04, 0.42, 1.2, 0.70)
			if u <= 0.36:
				var p_u := smoothstep(0.0, 0.36, u)
				hip_w = k_pull_top_hip.lerp(k_press_mid_hip, p_u) + push_trem
				hip_rot = lerpf(0.14, 0.11, p_u)
				torso_rot = lerpf(0.90, 0.92, p_u)
				head_rot = lerpf(-0.62, -0.62, p_u)
			else:
				var r_u := (u - 0.36) / 0.64
				var rise_e := smoothstep(0.0, 1.0, pow(r_u, 1.12))
				var fwd_e := smoothstep(0.0, 1.0, r_u)
				hip_w = Vector2(
					lerpf(k_press_mid_hip.x, k_exit_hip.x, fwd_e),
					lerpf(k_press_mid_hip.y, k_exit_hip.y, rise_e)
				) + push_trem
				hip_rot = lerpf(0.11, 0.03 if hold_run else 0.0, fwd_e)
				torso_rot = lerpf(0.92, 0.14 if hold_run else 0.02, smoothstep(0.0, 0.96, r_u))
				head_rot = lerpf(-0.62, -0.10 if hold_run else 0.0, smoothstep(0.0, 0.96, r_u))

			var f2_u := smoothstep(0.0, 0.36, u)
			var f2_end_u := smoothstep(0.72, 1.0, u)
			ankle2_w = k_pull_f2.lerp(k_press_f2, f2_u).lerp(k_exit_f2, f2_end_u)
			foot2_rot = 0.0
			if u < 0.44:
				var lift_u := smoothstep(0.0, 0.44, u)
				ankle1_w = k_pull_f1.lerp(_w(corner, dir, -14.0, -34.0), lift_u)
				foot1_rot = lerpf(0.56, 0.44, lift_u)
			else:
				var step_u := smoothstep(0.44, 1.0, u)
				ankle1_w = _w(corner, dir, -14.0, -34.0).lerp(k_exit_f1, step_u)
				ankle1_w.y -= sin(step_u * PI) * 28.0
				foot1_rot = lerpf(0.44, 0.16 if hold_run else 0.0, step_u)

			var near_rel := smoothstep(0.36, 0.92, u)
			var far_rel := smoothstep(0.44, 0.98, u)
			var exit_w1 := hip_w + Vector2((16.0 if hold_run else -6.0) * float(dir), 8.0)
			var exit_w2 := hip_w + Vector2((-10.0 if hold_run else 16.0) * float(dir), 12.0)
			wrist1_w = wrist_press1.lerp(exit_w1, near_rel)
			wrist2_w = wrist_press2.lerp(exit_w2, far_rel)
			if near_rel > 0.0 and near_rel < 1.0:
				wrist1_w.y -= sin(near_rel * PI) * 14.0
			if far_rel > 0.0 and far_rel < 1.0:
				wrist2_w.y -= sin(far_rel * PI) * 12.0
			hand1_rot = lerpf(-1.06, -0.15 if hold_run else 0.05, near_rel)
			hand2_rot = lerpf(-0.76, -0.10 if hold_run else 0.0, far_rel)
			near_pinned = u <= 0.36
			far_pinned = u <= 0.44
			near_fist = u <= 0.30
			far_fist = false

	if has_wall:
		ankle1_w = _guard_stone_clearance(ankle1_w, corner, dir, 24.0)
		ankle2_w = _guard_stone_clearance(ankle2_w, corner, dir, 21.0)
	_solve_and_commit_rig(dt, h, corner, hip_w, hip_rot, torso_rot, head_rot,
		wrist1_w, wrist2_w, hand1_rot, hand2_rot, ankle1_w, ankle2_w, foot1_rot, foot2_rot,
		near_pinned, far_pinned, near_fist, far_fist, true, arm1_bend)


func _solve_and_commit_rig(dt: float, h, corner: Vector2,
		hip_w: Vector2, hip_rot: float, torso_rot: float, head_rot: float,
		wrist1_w: Vector2, wrist2_w: Vector2, hand1_rot: float, hand2_rot: float,
		ankle1_w: Vector2, ankle2_w: Vector2, foot1_rot: float, foot2_rot: float,
		near_pinned: bool, far_pinned: bool, near_fist: bool, far_fist: bool, raise_near: bool, arm1_bend: float = 1.0) -> void:
	var hip_s: Vector2 = h.skeleton_2d.to_local(hip_w)
	var w1_s: Vector2 = h.skeleton_2d.to_local(wrist1_w)
	var w2_s: Vector2 = h.skeleton_2d.to_local(wrist2_w)
	var a1_s: Vector2 = h.skeleton_2d.to_local(ankle1_w)
	var a2_s: Vector2 = h.skeleton_2d.to_local(ankle2_w)

	if near_pinned or far_pinned:
		hip_s = _constrain_hip_to_arm_reach(h, hip_s, hip_rot, torso_rot, w1_s, near_pinned, w2_s, far_pinned)
		hip_w = h.skeleton_2d.to_global(hip_s)

	h.bone_hip.position = hip_s
	h.bone_hip.rotation = hip_rot
	h.bone_torso.rotation = torso_rot - hip_rot
	h.bone_head.rotation = head_rot

	var hip_xf := Transform2D(hip_rot, hip_s)
	var torso_xf := hip_xf * Transform2D(h.bone_torso.rotation, h.bone_torso.position)
	var torso_inv := torso_xf.affine_inverse()
	var hip_inv := hip_xf.affine_inverse()

	# Near arm uses arm1_bend (-1 opens elbow behind/beside hood in overhead hang; +1 bends down/back in chin-up & dip press)
	var sol1 := SwordMotion.solve_joint(h.bone_arm1_upper, h.bone_arm1_lower, h.bone_hand1.position, torso_inv * w1_s, arm1_bend)
	h.bone_arm1_upper.rotation = sol1.x
	h.bone_arm1_lower.rotation = sol1.y
	h.bone_hand1.rotation = wrapf(hand1_rot - (torso_rot + sol1.x + sol1.y), -PI, PI)

	var sol2 := SwordMotion.solve_joint(h.bone_arm2_upper, h.bone_arm2_lower, h.bone_hand2.position, torso_inv * w2_s, 1.0)
	h.bone_arm2_upper.rotation = sol2.x
	h.bone_arm2_lower.rotation = sol2.y
	h.bone_hand2.rotation = wrapf(hand2_rot - (torso_rot + sol2.x + sol2.y), -PI, PI)

	# Legs bend forward at the knee (bend = -1.0)
	var leg1 := SwordMotion.solve_joint(h.bone_thigh1, h.bone_shin1, h.bone_foot1.position, hip_inv * a1_s, -1.0)
	h.bone_thigh1.rotation = leg1.x
	h.bone_shin1.rotation = leg1.y
	h.bone_foot1.rotation = wrapf(foot1_rot - (hip_rot + leg1.x + leg1.y), -PI, PI)

	var leg2 := SwordMotion.solve_joint(h.bone_thigh2, h.bone_shin2, h.bone_foot2.position, hip_inv * a2_s, -1.0)
	h.bone_thigh2.rotation = leg2.x
	h.bone_shin2.rotation = leg2.y
	h.bone_foot2.rotation = wrapf(foot2_rot - (hip_rot + leg2.x + leg2.y), -PI, PI)

	if h.bone_skirt_root:
		h.bone_skirt_root.rotation = clampf(-torso_rot * 0.14 - 0.02, -0.16, 0.04)

	var visual_vel := Vector2.ZERO
	if dt > 0.0001:
		var raw_v := (hip_w - _prev_hip_w) / dt
		visual_vel = Vector2(raw_v.x * 0.52, raw_v.y * 0.68).limit_length(480.0)
	_prev_hip_w = hip_w
	if dt > 0.0:
		h.step_ledge_secondary(dt, visual_vel, near_fist, far_fist, raise_near)
	else:
		h.set_ledge_hand_visuals(near_fist, far_fist, raise_near)

	# Record exact diagnostics (relative to live anchor so flexing branches still measure true hand-to-bark slip!)
	last_hip_world = h.bone_hip.global_position
	last_near_wrist_world = h.bone_hand1.global_position
	last_far_wrist_world = h.bone_hand2.global_position
	last_near_hand_world = h.dagger_mount.global_position if h.dagger_mount else last_near_wrist_world
	last_far_hand_world = h.dagger_mount_2.global_position if h.dagger_mount_2 else last_far_wrist_world
	last_foot1_world = h.bone_foot1.global_position
	last_foot2_world = h.bone_foot2.global_position

	if near_pinned and far_pinned:
		if not _has_pin_ref:
			_pinned_near_ref = last_near_wrist_world - corner
			_pinned_far_ref = last_far_wrist_world - corner
			_pinned_anchor_ref = corner
			_has_pin_ref = true
		else:
			max_near_hand_slide = maxf(max_near_hand_slide, (last_near_wrist_world - corner).distance_to(_pinned_near_ref))
			max_far_hand_slide = maxf(max_far_hand_slide, (last_far_wrist_world - corner).distance_to(_pinned_far_ref))


func _constrain_hip_to_arm_reach(h, hip_s: Vector2, hip_rot: float, torso_rot: float,
		w1_s: Vector2, pin1: bool, w2_s: Vector2, pin2: bool) -> Vector2:
	var max_r1: float = h.bone_arm1_lower.position.length() + h.bone_hand1.position.length() - 4.0
	var max_r2: float = h.bone_arm2_lower.position.length() + h.bone_hand2.position.length() - 4.0
	var cur := hip_s
	var torso_pos: Vector2 = h.bone_torso.position
	var arm1_pos: Vector2 = h.bone_arm1_upper.position
	var arm2_pos: Vector2 = h.bone_arm2_upper.position
	for _iter in range(4):
		var torso_xf := Transform2D(hip_rot, cur) * Transform2D(torso_rot - hip_rot, torso_pos)
		var shift := Vector2.ZERO
		if pin1:
			var sh1: Vector2 = torso_xf * arm1_pos
			var d1: Vector2 = w1_s - sh1
			var len1: float = d1.length()
			if len1 > max_r1 and len1 > 0.001:
				shift += d1 * ((len1 - max_r1) / len1)
		if pin2:
			var sh2: Vector2 = torso_xf * arm2_pos
			var d2: Vector2 = w2_s - sh2
			var len2: float = d2.length()
			if len2 > max_r2 and len2 > 0.001:
				shift += d2 * ((len2 - max_r2) / len2) * 0.6
		if shift.length_squared() < 0.04:
			break
		cur += shift
	return cur


func _guard_stone_clearance(ankle_w: Vector2, corner: Vector2, dir: int, sole_off: float) -> Vector2:
	var dx := (ankle_w.x - corner.x) * float(dir)
	var max_y := corner.y - sole_off
	if dx > -8.0 and ankle_w.y > max_y:
		if dx < 10.0:
			ankle_w.x = corner.x - 8.0 * float(dir)
		else:
			ankle_w.y = max_y
	return ankle_w


func _w(corner: Vector2, dir: int, dx: float, dy: float) -> Vector2:
	return Vector2(corner.x + dx * float(dir), corner.y + dy)
