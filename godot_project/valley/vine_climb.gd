extends RefCounted
# Living-Vine Climbing controller for Root Crown (and future vine-clad cliffs/trees).
#
# ==============================================================================
# 【临时试玩开关 — 请注意！】
# 绿色攀爬藤蔓能力当前默认解锁（TEMP_CLIMB_UNLOCKED_BY_DEFAULT = true），方便直接试玩验收！
# 后续正式接入“获得攀爬能力”剧情或道具时，请将下一行改为 false，
# 系统会自动改为依据存档状态 `game.state.get("climb", false)` 控制是否允许攀爬藤蔓。
# ==============================================================================
const TEMP_CLIMB_UNLOCKED_BY_DEFAULT := true

const GRAB_RADIUS_X := 84.0
const CLIMB_UP_SPEED := 315.0
const CLIMB_DOWN_SPEED := 365.0
const SIDE_OFFSET_MAX := 26.0
const JUMP_OFF_VX := 510.0
const JUMP_OFF_VY := -1090.0
const RELEASE_COOLDOWN := 0.22
const STEP_OVER_TIME := 0.32

var game
var active_vine: Dictionary = {}
var _active := false
var _cooldown := 0.0
var _climb_phase := 0.0
var _side_offset := 0.0
var _rustle_timer := 0.0
var _prev_space := false
var _hint_shown := false
var _step_elapsed := -1.0
var _step_from := Vector2.ZERO

# Metrics for automated verification
var grab_count := 0
var top_out_count := 0


func bind(g) -> void:
	game = g
	reset()


func reset() -> void:
	if _active and game and is_instance_valid(game.hero):
		game.hero.reset_ledge_visuals()
	_active = false
	active_vine = {}
	_cooldown = 0.0
	_climb_phase = 0.0
	_side_offset = 0.0
	_rustle_timer = 0.0
	_prev_space = false
	_step_elapsed = -1.0


func is_active() -> bool:
	return _active


func is_unlocked() -> bool:
	if TEMP_CLIMB_UNLOCKED_BY_DEFAULT:
		return true
	if game == null:
		return false
	return bool(game.state.get("climb", false))


func cancel_on_hurt() -> void:
	if _active:
		_release(Vector2(float(-game.hero._facing) * 160.0, 90.0), 0.42)


func try_grab(dt: float, up_held: bool, glide_held: bool, down_held: bool) -> bool:
	if _active or game == null or not is_instance_valid(game.hero):
		return false
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - dt)
		return false
	if game.portal == null or game.portal.roots == null:
		return false
	var h = game.hero
	if h._is_dashing or h._is_attacking or down_held or game.falling or game.map:
		return false

	# Check whether player is overlapping any living climbing vine column
	var vine: Dictionary = game.portal.roots.find_vine_near(h.position, GRAB_RADIUS_X)
	if vine.is_empty():
		_hint_shown = false
		return false

	# Only grab when actively pressing Up/W (grounded or airborne), or holding Jump in midair near vine
	var wants_grab: bool = up_held or (glide_held and not h.is_on_floor() and float(h.velocity.y) >= -220.0)
	if not wants_grab:
		return false

	if not is_unlocked():
		if not _hint_shown:
			_hint_shown = true
			game.say("藤蔓很结实，现在还爬不上去……", 2.0)
		return false

	_start_climb(vine, h)
	return true


func _start_climb(vine: Dictionary, h) -> void:
	active_vine = vine
	_step_elapsed = -1.0
	_active = true
	grab_count += 1
	_climb_phase = 0.0
	_rustle_timer = 0.0
	_prev_space = Input.is_key_pressed(KEY_SPACE)
	var vx: float = game.portal.roots.sample_vine_x(vine, h.position.y)
	_side_offset = clampf(h.position.x - vx, -SIDE_OFFSET_MAX, SIDE_OFFSET_MAX)
	if absf(h.position.x - vx) > 6.0:
		h._set_facing(1 if vx > h.position.x else -1)
	h.velocity = Vector2.ZERO
	h._jump_buffer_timer = 0.0
	h._coyote_timer = 0.0
	h._is_landing = false
	h.stride_weight = 0.0
	h.rush_weight = 0.0
	if game.ledge:
		game.ledge.reset()
	h.apply_ledge_impulse(55.0, -0.35)
	_play_rustle(h.position)
	_apply_pose(0.0, h, 0.0)


func step(dt: float, axis: float, jump: bool, dash: bool, up_held: bool, down_held: bool) -> void:
	if not _active or game == null or not is_instance_valid(game.hero):
		return
	var h = game.hero
	var roots = game.portal.roots

	h._jump_buffer_timer = 0.0
	h._attack_buffer_timer = 0.0
	h._dash_buffer_timer = 0.0
	h._dash_cooldown_timer = maxf(h._dash_cooldown_timer - dt, 0.0)
	h._attack_cooldown_timer = maxf(h._attack_cooldown_timer - dt, 0.0)

	# 1. Dash off the vine cleanly
	if dash and h._dash_cooldown_timer <= 0.0:
		var dir: int = int(signf(axis)) if absf(axis) > 0.15 else h._facing
		h._set_facing(dir)
		_release(Vector2(float(dir) * 520.0, -180.0), RELEASE_COOLDOWN)
		return

	# 2. Jump off the vine: Space edge (separate from W climb!) or S+Space drop, or jump when not holding Up
	var space_now := Input.is_key_pressed(KEY_SPACE)
	var space_edge := space_now and not _prev_space
	_prev_space = space_now
	var wants_jump_off := space_edge or (jump and not up_held)
	if wants_jump_off:
		if down_held:
			_release(Vector2(axis * 140.0, 120.0), RELEASE_COOLDOWN)
		else:
			var jdir: float = axis if absf(axis) > 0.15 else 0.0
			if absf(jdir) > 0.15:
				h._set_facing(1 if jdir > 0.0 else -1)
			_release(Vector2(jdir * JUMP_OFF_VX, JUMP_OFF_VY), RELEASE_COOLDOWN)
		return

	# 3. Vertical & gentle lateral movement along the organic vine curve
	var v_dir := 0.0
	if up_held and not down_held:
		v_dir = -1.0
	elif down_held and not up_held:
		v_dir = 1.0

	if absf(axis) > 0.15:
		h._set_facing(1 if axis > 0.0 else -1)
		_side_offset = clampf(_side_offset + axis * 95.0 * dt, -SIDE_OFFSET_MAX, SIDE_OFFSET_MAX)
	else:
		_side_offset = move_toward(_side_offset, 0.0, 55.0 * dt)

	var dy := (CLIMB_UP_SPEED * v_dir if v_dir < 0.0 else CLIMB_DOWN_SPEED * v_dir) * dt
	var top_y: float = float(active_vine["top_y"])
	var bot_y: float = float(active_vine["bot_y"])
	var next_y: float = float(h.position.y) + dy
	var target_x: float = roots.sample_vine_x(active_vine, clampf(next_y, top_y, bot_y)) + _side_offset

	# Pull over the rim while the lower foot still has purchase on the vine.
	if _step_elapsed >= 0.0 or (v_dir < 0.0 and next_y <= top_y + 62.0):
		_step_over(dt, h)
		return

	# Check descending off bottom of vine or touching solid ground below
	var floor_y: float = float(game.floor_at(target_x))
	if v_dir > 0.0 and (next_y >= bot_y + 38.0 or next_y >= floor_y - 4.0):
		_release(Vector2(axis * 120.0, 80.0), RELEASE_COOLDOWN)
		return

	var prev_pos: Vector2 = h.position
	var saved_mask: int = h.collision_mask
	h.collision_mask = 1
	var dx := clampf(target_x - h.position.x, -540.0 * dt, 540.0 * dt)
	h.move_and_collide(Vector2(dx, clampf(next_y, top_y, bot_y + 36.0) - h.position.y))
	h.collision_mask = saved_mask
	h.velocity = Vector2.ZERO

	var moved_y: float = absf(float(h.position.y) - prev_pos.y)
	if moved_y > 0.25:
		_climb_phase = fposmod(_climb_phase + moved_y / 118.0, 1.0)
		_rustle_timer += dt
		if _rustle_timer >= 0.34:
			_rustle_timer = 0.0
			_play_rustle(h.position)

	_apply_pose(dt, h, v_dir)


func _step_over(dt: float, h) -> void:
	var exit_pt: Vector2 = active_vine.get("exit_top", Vector2(h.position.x, float(active_vine["top_y"]) - 6.0))
	if _step_elapsed < 0.0:
		_step_from = h.position
		_step_elapsed = 0.0
		h._set_facing(1 if exit_pt.x >= _step_from.x else -1)
	_step_elapsed += dt
	var t := minf(1.0, _step_elapsed / STEP_OVER_TIME)
	# Lift the knee first, roll weight over the planted foot, then settle.
	var lift := sin(PI * t)
	h.position.x = lerpf(_step_from.x, exit_pt.x, smoothstep(0.06, 1.04, t))
	h.position.y = lerpf(_step_from.y, exit_pt.y - 3.0, 1.0 - (1.0 - t) * (1.0 - t)) - 18.0 * lift
	_apply_pose(dt, h, -1.0, t)
	if t < 1.0:
		return
	_step_elapsed = -1.0
	_active = false
	active_vine = {}
	_cooldown = RELEASE_COOLDOWN
	top_out_count += 1
	h.reset_ledge_visuals()
	h.collision_mask = 3
	# Seat cleanly right above top bough/ridge so one-way platform catches feet solidly
	h.position = Vector2(exit_pt.x, exit_pt.y - 3.0)
	h.velocity = Vector2(float(h._facing) * 140.0, 90.0)
	h.move_and_slide()
	h.velocity.y = 0.0
	h._coyote_timer = h.coyote_time
	h._was_on_floor = h.is_on_floor()
	h.apply_ledge_impulse(85.0, -0.35)
	_play_rustle(h.position)
	h.remember()


func _release(launch_vel: Vector2, cd: float) -> void:
	var h = game.hero
	_active = false
	active_vine = {}
	_cooldown = cd
	h.reset_ledge_visuals()
	h.collision_mask = 3
	h.velocity = launch_vel
	h._coyote_timer = 0.0
	if h.anim_player:
		var anim := "jump" if launch_vel.y < -150.0 else "fall"
		if h.anim_player.has_animation(anim):
			h.anim_player.play(anim, 0.05)
			h.anim_player.advance(0.0)
	h.remember()


func _play_rustle(pos: Vector2) -> void:
	if game and game.interact != null:
		if game.interact.has_method("_play_bank"):
			game.interact._play_bank("brush_flora", -10.5, 0.12, 1.02)
		if game.interact.has_method("_spawn_leaves"):
			game.interact._spawn_leaves(pos + Vector2(randf_range(-24.0, 24.0), randf_range(-115.0, -55.0)), 3, Color("86e86c"))


func _apply_pose(dt: float, h, v_dir: float, over: float = 0.0) -> void:
	h.restore()
	h._turn_front_timer = 0.0
	h._turn_anim_timer = 0.0
	h._dynamic_lean = 0.0
	if h.turn_front_sprite:
		h.turn_front_sprite.visible = false
	if h.skeleton_2d:
		h.skeleton_2d.visible = true
	if h.rig_root:
		h.rig_root.rotation = 0.0
		h.rig_root.scale = Vector2(h._rig_base_scale.x * float(h._facing), h._rig_base_scale.y)

	# Alternating organic hand-over-hand vine climb cycle
	var cyc := sin(_climb_phase * TAU)
	var lift := cos(_climb_phase * TAU)
	var bob := 14.0 * absf(cyc)

	h.bone_hip.position.y = -522.0 + bob
	h.bone_hip.rotation = 0.04 * cyc
	h.bone_torso.rotation = 0.14 + 0.05 * lift
	h.bone_head.rotation = -0.26 if v_dir <= 0.0 else 0.18

	# Arms reaching high up & gripping the living vine alternately
	h.bone_arm1_upper.rotation = -2.18 + 0.34 * cyc
	h.bone_arm1_lower.rotation = -0.58 - 0.24 * cyc
	h.bone_arm2_upper.rotation = -2.12 - 0.34 * cyc
	h.bone_arm2_lower.rotation = -0.62 + 0.24 * cyc

	# Knees tucked & stepping alternately against the bark/vine
	h.bone_thigh1.rotation = -0.52 - 0.34 * cyc
	h.bone_shin1.rotation = 0.96 + 0.28 * cyc
	h.bone_foot1.rotation = -0.35
	h.bone_thigh2.rotation = -0.52 + 0.34 * cyc
	h.bone_shin2.rotation = 0.96 - 0.28 * cyc
	h.bone_foot2.rotation = -0.35

	if over > 0.0:
		var reach := sin(PI * over)
		var plant := smoothstep(0.24, 1.0, over)
		h.bone_hip.position.y += 48.0 * reach
		h.bone_torso.rotation = lerpf(h.bone_torso.rotation, 0.04, plant) + 0.38 * reach
		h.bone_head.rotation = lerpf(h.bone_head.rotation, 0.0, plant)
		h.bone_thigh1.rotation = lerpf(h.bone_thigh1.rotation, -0.14, plant) - 0.88 * reach
		h.bone_shin1.rotation = lerpf(h.bone_shin1.rotation, 0.11, plant) + 0.59 * reach
		h.bone_thigh2.rotation = lerpf(h.bone_thigh2.rotation, 0.13, plant) + 0.3 * reach
		h.bone_shin2.rotation = lerpf(h.bone_shin2.rotation, 0.09, plant)
		h.bone_foot1.rotation *= 1.0 - plant
		h.bone_foot2.rotation *= 1.0 - plant
		h.bone_arm1_upper.rotation = lerpf(h.bone_arm1_upper.rotation, -0.17, smoothstep(0.0, 0.84, over))
		h.bone_arm2_upper.rotation = lerpf(h.bone_arm2_upper.rotation, 0.18, smoothstep(0.13, 0.95, over))
		h.bone_arm1_lower.rotation *= 1.0 - plant
		h.bone_arm2_lower.rotation *= 1.0 - plant
	var vis_vel := Vector2(over * 150.0, v_dir * 260.0 * (1.0 - over))
	h.step_ledge_secondary(dt, vis_vel, true, true, true)
	h.remember()
