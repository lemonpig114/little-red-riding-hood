extends Node
class_name CandleSim
## Unified physical candle-flame, wind, lighting, startup ignition, and blow-out choreography controller.
## Single source of truth: every visual layer (flame, halo, wax SSS, saucer rim,
## table light pool, basket illumination, cast shadows, flint sparks, ember, smoke) reads from this state.

signal ignite_strike
signal ignite_flame_caught
signal ignite_finished
signal blowout_started
signal blowout_extinguished
signal blowout_ready_to_handoff

enum Mode {
	IGNITING,
	IDLE,
	BLOWING_OUT,
	EXTINGUISHED,
}

# --- Tunable Parameters (all in 1920x1080 virtual stage coordinates) ---
@export_group("Geometry")
@export var wick_tip_pos: Vector2 = Vector2(1294.0, 602.0)
@export var saucer_base_pos: Vector2 = Vector2(1294.0, 770.0)
@export var basket_base_pos: Vector2 = Vector2(952.0, 764.0)
@export var base_flame_height: float = 90.0
@export var base_flame_width: float = 13.8
@export var base_light_height_3d: float = 174.0
@export var base_light_radius: float = 650.0

@export_group("Startup Ignition (Seconds)")
@export var ignite_strike_time: float = 0.36  # Pitch-black hold -> lighter flint strike
@export var ignite_catch_time: float = 0.46   # Wick catches fire right on the audio catch beat
@export var ignite_music_time: float = 0.64   # Theme music gently enters right after flame blooms
@export var ignite_title_start: float = 1.00  # "Little Red" title emerges softly first
@export var ignite_ui_start: float = 1.24     # Menu items, white glow & hints follow
@export var ignite_end_time: float = 2.18     # Full steady idle

@export_group("Idle Motion")
@export var idle_wind_strength: float = 1.0
@export var idle_tip_sway_x: float = 7.5
@export var idle_tip_sway_y: float = 3.2
@export var idle_intensity_variation: float = 0.036

@export_group("Blow-Out Timing (Seconds)")
@export var phase1_end: float = 0.40       # UI fade & draft onset
@export var rebound_center: float = 0.76   # Brief flame rebound peak mid-gust
@export var phase2_end: float = 1.10       # Strong left-to-right whip & dip
@export var extinguish_time: float = 1.38  # Exact snap-out moment (canopy wind surging)
@export var ember_end: float = 1.62        # Wick ember cools completely to black
@export var dark_hold_end: float = 1.72    # Hand off to dark-curtain scene init right as canopy leaves crest (~1.70s)

# --- Live Published State (read by all shaders & controllers) ---
var mode: int = Mode.IGNITING
var clock: float = 0.0
var ignite_t: float = 0.0
var blowout_t: float = 0.0
var light_source_enabled: bool = true

var wind_force: float = 0.0          # Signed horizontal draft (+ = left-to-right)
var tip_offset: Vector2 = Vector2.ZERO
var mid_offset: Vector2 = Vector2.ZERO
var flame_height: float = 0.0
var flame_width: float = 0.0
var flame_detach: float = 0.0        # 0 = attached to wick, 1 = broken off
var flame_strength: float = 0.0      # Visible flame emission [0..1]

var light_pos: Vector2 = Vector2(1294.0, 566.0)
var light_height_3d: float = 174.0
var light_intensity: float = 0.0     # Master illumination driver [0..~1.08]
var light_radius_scale: float = 0.2  # Expands on ignite, contracts before extinguish
var ember_glow: float = 0.0          # Brief dark-red wick ember after snap-out
var smoke_amount: float = 0.0        # Smoke density (visibility further gated by residual light)
var smoke_drift: float = 0.0

var spark_flash: float = 0.0         # Brief lighter flint spark burst right at wick tip
var spark_age: float = 0.0
var blow_turbulence: float = 0.0     # 0 in idle/ignite; strong wind whip/flutter during blowout
var blow_sweep: float = 0.0          # Integrated rightward wind sweep for particles during blowout

var title_fade: float = 0.0          # 0..1 title visibility
var ui_fade: float = 0.0             # 0..1 menu & hint visibility
var selection_contract: float = 0.0  # 0..1 glow contraction on confirmed menu item

# Internal stochastic idle state (Ornstein-Uhlenbeck + intermittent stillness pauses)
var _rng := RandomNumberGenerator.new()
var _ou_wind: float = 0.0
var _ou_gust: float = 0.0
var _ou_stretch: float = 0.0
var _calm_timer: float = 2.4
var _calm_duration: float = 1.6
var _calm_level: float = 0.0
var _in_calm: bool = false
var _strike_emitted: bool = false
var _catch_emitted: bool = false
var _ignite_done_emitted: bool = false
var _extinguish_emitted: bool = false
var _handoff_emitted: bool = false


func _ready() -> void:
	_rng.seed = 20261223
	start_ignition()


func start_ignition() -> void:
	mode = Mode.IGNITING
	ignite_t = 0.0
	blowout_t = 0.0
	_strike_emitted = false
	_catch_emitted = false
	_ignite_done_emitted = false
	_extinguish_emitted = false
	_handoff_emitted = false
	wind_force = 0.0
	tip_offset = Vector2.ZERO
	mid_offset = Vector2.ZERO
	flame_height = 0.0
	flame_width = 0.0
	flame_detach = 0.0
	flame_strength = 0.0
	light_intensity = 0.0
	light_radius_scale = 0.18
	light_pos = wick_tip_pos + Vector2(0.0, -18.0)
	light_height_3d = base_light_height_3d
	ember_glow = 0.0
	smoke_amount = 0.0
	smoke_drift = 0.0
	spark_flash = 0.0
	spark_age = 0.0
	blow_turbulence = 0.0
	blow_sweep = 0.0
	title_fade = 0.0
	ui_fade = 0.0
	selection_contract = 0.0
	_ou_wind = 0.0
	_ou_gust = 0.0
	_ou_stretch = 0.0


func reset_to_idle() -> void:
	mode = Mode.IDLE
	ignite_t = ignite_end_time
	blowout_t = 0.0
	_strike_emitted = true
	_catch_emitted = true
	_ignite_done_emitted = true
	_extinguish_emitted = false
	_handoff_emitted = false
	title_fade = 1.0
	ui_fade = 1.0
	selection_contract = 0.0
	flame_detach = 0.0
	ember_glow = 0.0
	smoke_amount = 0.0
	smoke_drift = 0.0
	spark_flash = 0.0
	spark_age = 0.0
	blow_turbulence = 0.0
	blow_sweep = 0.0
	_ou_wind = 0.0
	_ou_gust = 0.0
	_ou_stretch = 0.0
	_step_idle(0.016)


func trigger_blowout() -> bool:
	if mode != Mode.IDLE and mode != Mode.IGNITING:
		return false
	mode = Mode.BLOWING_OUT
	blowout_t = 0.0
	spark_flash = 0.0
	spark_age = 0.0
	blow_turbulence = 0.0
	blow_sweep = 0.0
	_extinguish_emitted = false
	_handoff_emitted = false
	blowout_started.emit()
	return true


func set_light_enabled(enabled: bool) -> void:
	light_source_enabled = enabled
	_apply_light_enable_gate()


func advance(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.05)
	clock += step_dt
	match mode:
		Mode.IGNITING:
			_step_igniting(step_dt)
		Mode.IDLE:
			_step_idle(step_dt)
		Mode.BLOWING_OUT:
			_step_blowout(step_dt)
		Mode.EXTINGUISHED:
			_step_extinguished(step_dt)
	_apply_light_enable_gate()


func _step_igniting(dt: float) -> void:
	ignite_t += dt
	var t := ignite_t

	if t >= ignite_strike_time and not _strike_emitted:
		_strike_emitted = true
		ignite_strike.emit()

	if t >= ignite_music_time and not _catch_emitted:
		_catch_emitted = true
		ignite_flame_caught.emit()

	blow_turbulence = 0.0
	blow_sweep = 0.0
	flame_detach = 0.0
	smoke_amount = 0.0
	smoke_drift = 0.0
	selection_contract = 0.0

	# 1. Flint wheel spark right at ignite_strike_time + 30ms (exact flint scratch peak!)
	if t >= ignite_strike_time + 0.025 and t <= ignite_strike_time + 0.21:
		spark_age = t - (ignite_strike_time + 0.025)
		var s_in := smoothstep(0.0, 0.022, spark_age)
		var s_out := 1.0 - smoothstep(0.045, 0.18, spark_age)
		spark_flash = s_in * pow(s_out, 1.35)
	else:
		spark_flash = 0.0
		spark_age = 0.0

	# 2. Wick catches fire and blooms smoothly from dark -> lively ignition flare -> serene idle
	if t < ignite_catch_time - 0.03:
		flame_strength = 0.0
		flame_height = 0.0
		flame_width = 0.0
		# Tiny localized flint spark illumination on the wax top & rim only
		light_intensity = spark_flash * 0.16
		light_radius_scale = 0.24
		light_pos = wick_tip_pos + Vector2(2.0, -6.0)
		light_height_3d = base_light_height_3d - 20.0
		ember_glow = spark_flash * 0.45
		tip_offset = Vector2.ZERO
		mid_offset = Vector2.ZERO
		wind_force = 0.0
	else:
		var f_t := t - (ignite_catch_time - 0.03)
		var rise := smoothstep(0.0, 0.34, f_t)
		var flare := exp(-pow((f_t - 0.32) / 0.19, 2.0)) * 0.12
		var settle := smoothstep(0.32, 0.95, f_t)

		# Small organic ignition wiggle as the wick catches and stretches upright
		var wiggle := sin(f_t * 16.5) * exp(-f_t * 3.6) * 5.8
		tip_offset = Vector2(wiggle, -flare * 26.0)
		mid_offset = Vector2(wiggle * 0.38, -flare * 9.0)
		wind_force = wiggle * 0.08

		flame_strength = clampf(smoothstep(0.0, 0.22, f_t), 0.0, 1.0)
		flame_height = lerpf(14.0, base_flame_height, rise) * (1.0 + flare * 0.85)
		flame_width = lerpf(4.8, base_flame_width, rise) * (1.0 + flare * 0.55)

		# Light pool blooms smoothly outward from the candle across saucer -> wood -> basket
		var lum_rise := smoothstep(0.0, 0.52, f_t)
		light_intensity = clampf(lum_rise * (1.0 + flare * 0.65) + spark_flash * 0.10, 0.0, 1.08)
		light_radius_scale = lerpf(0.22, 1.0, smoothstep(0.0, 1.02, f_t))
		light_pos = wick_tip_pos + Vector2(mid_offset.x * 0.45, lerpf(-12.0, -34.0, rise))
		light_height_3d = lerpf(base_light_height_3d - 16.0, base_light_height_3d, settle)
		ember_glow = (1.0 - smoothstep(0.0, 0.16, f_t)) * 0.40

	# 3. Title & menu emerge softly AFTER the candle has lit the room
	title_fade = smoothstep(ignite_title_start, ignite_title_start + 0.72, t)
	ui_fade = smoothstep(ignite_ui_start, ignite_end_time - 0.08, t)

	if t >= ignite_end_time and not _ignite_done_emitted:
		_ignite_done_emitted = true
		mode = Mode.IDLE
		title_fade = 1.0
		ui_fade = 1.0
		spark_flash = 0.0
		ignite_finished.emit()


func _step_idle(dt: float) -> void:
	# Intermittent stillness: flame occasionally settles calm and upright for ~1-2.5s
	_calm_timer -= dt
	if _calm_timer <= 0.0:
		_in_calm = not _in_calm
		if _in_calm:
			_calm_duration = _rng.randf_range(1.1, 2.5)
			_calm_timer = _calm_duration
		else:
			_calm_timer = _rng.randf_range(2.2, 4.8)
	var target_calm := 1.0 if _in_calm else 0.0
	_calm_level = lerpf(_calm_level, target_calm, 1.0 - exp(-dt * 2.2))

	# Two coupled Ornstein-Uhlenbeck micro-drafts: slow air drift + delicate upper-tip curl
	var active_amp := lerpf(1.0, 0.16, _calm_level) * idle_wind_strength
	var n1 := _rng.randfn(0.0, 1.0)
	var n2 := _rng.randfn(0.0, 1.0)
	var n3 := _rng.randfn(0.0, 1.0)
	_ou_wind += (-_ou_wind * 1.35 + n1 * 1.40) * dt
	_ou_gust += (-_ou_gust * 3.6 + n2 * 1.70) * dt
	_ou_stretch += (-_ou_stretch * 2.1 + n3 * 1.05) * dt

	# Tiny non-commensurate low-frequency sway (irrational ratios -> never pendulum/periodic)
	var organic_drift := (
		sin(clock * 0.71 + 0.4) * 0.24
		+ sin(clock * 1.63 + 2.1) * 0.16
		+ sin(clock * 2.89 + 4.7) * 0.08
	)
	var raw_wind := (_ou_wind * 0.62 + _ou_gust * 0.38 + organic_drift) * active_amp
	wind_force = clampf(raw_wind, -1.15, 1.25)

	# Tip responds first and most; mid-spine lags with smaller displacement; root stays pinned at (0,0)
	var target_tip_x := wind_force * idle_tip_sway_x
	var tip_dip := absf(wind_force) * 2.4
	var target_tip_y := _ou_stretch * idle_tip_sway_y * active_amp + tip_dip
	tip_offset = tip_offset.lerp(Vector2(target_tip_x, target_tip_y), 1.0 - exp(-dt * 9.0))

	var target_mid := Vector2(tip_offset.x * 0.34, tip_offset.y * 0.24)
	mid_offset = mid_offset.lerp(target_mid, 1.0 - exp(-dt * 5.8))

	flame_height = base_flame_height + clampf(-tip_offset.y * 0.95, -7.0, 6.5)
	flame_width = base_flame_width * (1.0 - clampf(absf(wind_force) * 0.05, 0.0, 0.09))
	flame_detach = 0.0
	flame_strength = 1.0

	# Emitting light center shifts MUCH less than flame tip
	var emit_shift := Vector2(
		mid_offset.x * 0.38 + tip_offset.x * 0.14,
		mid_offset.y * 0.26 + tip_offset.y * 0.10
	)
	light_pos = wick_tip_pos + Vector2(0.0, -34.0) + emit_shift
	light_height_3d = base_light_height_3d - clampf(tip_dip * 1.2, 0.0, 10.0)

	# Restrained idle luminance variation (no strobe, no pulsing)
	var lum_wave := clampf(-_ou_stretch * 0.020 + sin(clock * 1.17) * 0.013 - absf(wind_force) * 0.016, -idle_intensity_variation, idle_intensity_variation)
	light_intensity = lerpf(light_intensity, 1.0 + lum_wave, 1.0 - exp(-dt * 6.5))
	light_radius_scale = lerpf(light_radius_scale, 1.0 + lum_wave * 0.45, 1.0 - exp(-dt * 5.5))
	ember_glow = 0.0
	smoke_amount = 0.0
	smoke_drift = 0.0
	spark_flash = 0.0
	spark_age = 0.0
	blow_turbulence = 0.0
	blow_sweep = 0.0
	title_fade = 1.0
	ui_fade = 1.0
	selection_contract = 0.0


func _step_blowout(dt: float) -> void:
	blowout_t += dt
	var t := blowout_t

	# 1) 0.00 - 0.40s: UI fades smoothly, selected white glow contracts gently, draft begins from left
	selection_contract = smoothstep(0.0, 0.34, t)
	ui_fade = 1.0 - smoothstep(0.06, phase1_end, t)
	title_fade = ui_fade

	# Sculpted draft wind envelope (left -> right):
	# - 0.05..0.38: breeze catches flame tip & stirs it sharply
	# - 0.38..0.70: gust 1 bends & whips flame fiercely rightward
	# - 0.70..0.84: brief organic rebound (~32% easing so flame tries to fight back up while trembling)
	# - 0.84..1.38: second stronger gust slams flame flat, rips & breaks it off
	# - 1.38..1.96: wind tail dissipates in the dark
	var onset := smoothstep(0.05, 0.36, t) * 0.38
	var gust1 := smoothstep(0.30, 0.68, t) * 0.86
	var rebound := exp(-pow((t - rebound_center) / 0.09, 2.0)) * 0.44
	var gust2 := smoothstep(0.79, 1.16, t) * 1.42
	var tail_decay := 1.0 - smoothstep(1.32, 1.96, t)
	var gust_raw := maxf(0.0, (onset + gust1 - rebound + gust2) * tail_decay)

	# Strong multi-harmonic wind eddy turbulence during active blowing (0.18..1.40s)
	var gust_energy := smoothstep(0.14, 0.44, t) * (1.0 - smoothstep(1.32, 1.46, t)) * (0.65 + 0.55 * clampf(gust_raw * 0.65, 0.0, 1.25))
	var eddy_wind := (
		sin(t * 24.6 + 0.4) * 0.24
		+ sin(t * 41.3 + 1.8) * 0.16
		+ sin(t * 63.7 + 2.9) * 0.10
	) * gust_energy

	wind_force = maxf(0.0, gust_raw + eddy_wind)
	blow_turbulence = clampf(gust_energy * 1.25, 0.0, 1.4)
	blow_sweep += wind_force * dt * 1.55

	# Violent, unmistakable wind-blown whipping on flame tip & lagged mid-spine (root stays pinned to wick!)
	var bend := clampf(wind_force, 0.0, 2.75)
	var whip_x := (
		sin(t * 23.4 + 0.3) * 0.46
		+ sin(t * 39.7 + 1.9) * 0.34
		+ sin(t * 61.2 + 0.8) * 0.20
	) * (16.0 + gust_energy * 19.0) * gust_energy
	var whip_y := (
		sin(t * 27.9 + 1.1) * 0.48
		+ sin(t * 46.5 + 2.7) * 0.32
		+ sin(t * 68.4 + 0.4) * 0.20
	) * (12.0 + gust_energy * 15.0) * gust_energy

	var mid_whip_x := (
		sin(t * 21.8 - 0.55) * 0.56
		+ sin(t * 38.2 + 1.15) * 0.44
	) * (6.5 + gust_energy * 8.5) * gust_energy
	var mid_whip_y := (
		sin(t * 25.4 + 0.6) * 0.56
		+ sin(t * 43.1 + 2.1) * 0.44
	) * (4.8 + gust_energy * 6.5) * gust_energy

	var stretch_x := bend * 41.0 + smoothstep(0.84, 1.34, t) * 34.0 + whip_x
	var dip_y := pow(clampf(bend * 0.56, 0.0, 1.32), 1.32) * 46.0 + smoothstep(0.92, 1.36, t) * 18.0 - rebound * 26.0 + whip_y
	tip_offset = Vector2(maxf(stretch_x, -6.0), dip_y)
	mid_offset = Vector2(maxf(bend * 17.5 + smoothstep(0.84, 1.34, t) * 14.0 + mid_whip_x, -4.0), dip_y * 0.35 + mid_whip_y)

	# 3) 1.10 - 1.38s: flame rapidly thins, stretches/flutters wildly, detaches and snaps out
	var thin_p := smoothstep(phase2_end, extinguish_time, t)
	var size_flutter := 1.0 + (sin(t * 33.1) * 0.11 + sin(t * 54.7 + 1.4) * 0.07) * gust_energy
	flame_detach = smoothstep(1.16, extinguish_time - 0.02, t)
	flame_height = base_flame_height * lerpf(1.0, 0.84, smoothstep(0.42, 1.10, t)) * lerpf(1.0, 0.42, thin_p) * size_flutter
	flame_width = base_flame_width * lerpf(1.0, 0.72, smoothstep(0.42, 1.10, t)) * lerpf(1.0, 0.20, thin_p) * (1.0 - absf(whip_x) * 0.004)

	if t < extinguish_time:
		# Strong organic wind-blown luminosity shudder so table light & shadows visibly tremble!
		var light_shudder := (
			sin(t * 28.5 + 0.4) * 0.52
			+ sin(t * 47.3 + 2.2) * 0.33
			+ sin(t * 71.1 + 0.9) * 0.15
		) * 0.24 * gust_energy
		var gust_dim := 1.0 - smoothstep(0.40, 1.10, t) * 0.16 + rebound * 0.11
		var shrink_dim := 1.0 - pow(thin_p, 1.55) * 0.62
		var final_snap := 1.0 - smoothstep(extinguish_time - 0.055, extinguish_time, t)
		var base_lum := gust_dim * shrink_dim * final_snap
		flame_strength = clampf(base_lum * (1.0 + light_shudder * 0.85), 0.0, 1.18)
		light_intensity = clampf(base_lum * (1.0 + light_shudder), 0.0, 1.15)
		# Light radius trembles and contracts FIRST during 1.10..1.38 so far wood & basket sink into darkness first!
		var rad_base := lerpf(1.0, 0.90, smoothstep(0.42, 1.10, t)) * lerpf(1.0, 0.24, pow(thin_p, 1.25))
		light_radius_scale = clampf(rad_base * (1.0 + light_shudder * 0.42), 0.18, 1.12)
	else:
		flame_strength = 0.0
		# Residual immediate thermal drop to 0 over ~40ms after break so room truly goes dark
		light_intensity = maxf(0.0, (1.0 - smoothstep(extinguish_time, extinguish_time + 0.045, t)) * 0.12)
		light_radius_scale = 0.20

	# Light center tracks whipped flame rightward & downward on the exact same beat
	light_pos = wick_tip_pos + Vector2(
		mid_offset.x * 0.64 + tip_offset.x * 0.28,
		-34.0 + mid_offset.y * 0.56 + tip_offset.y * 0.26
	)
	light_height_3d = clampf(base_light_height_3d - dip_y * 1.18, 86.0, 196.0)

	# Brief dark-red ember at wick tip right as flame snaps out (1.35 -> 1.62s)
	if t >= extinguish_time - 0.03 and t <= ember_end:
		var ember_in := smoothstep(extinguish_time - 0.03, extinguish_time + 0.02, t)
		var ember_out := 1.0 - smoothstep(extinguish_time + 0.03, ember_end, t)
		ember_glow = ember_in * pow(ember_out, 1.5) * 0.88
	else:
		ember_glow = 0.0

	# Wispy smoke rises briefly rightward; shader multiplies by residual ember/flame light so it never glows white in pitch black
	if t >= extinguish_time - 0.08:
		var s_age := t - (extinguish_time - 0.08)
		smoke_amount = smoothstep(0.0, 0.14, s_age) * (1.0 - smoothstep(0.18, 0.42, s_age))
		smoke_drift = s_age
	else:
		smoke_amount = 0.0
		smoke_drift = 0.0

	if t >= extinguish_time and not _extinguish_emitted:
		_extinguish_emitted = true
		blowout_extinguished.emit()


	if t >= dark_hold_end and not _handoff_emitted:
		_handoff_emitted = true
		mode = Mode.EXTINGUISHED
		blowout_ready_to_handoff.emit()


func _step_extinguished(_dt: float) -> void:
	wind_force = 0.0
	blow_turbulence = 0.0
	flame_strength = 0.0
	light_intensity = 0.0
	light_radius_scale = 0.15
	ember_glow = 0.0
	smoke_amount = 0.0
	spark_flash = 0.0
	title_fade = 0.0
	ui_fade = 0.0


func _apply_light_enable_gate() -> void:
	if not light_source_enabled:
		flame_strength = 0.0
		light_intensity = 0.0
		ember_glow = 0.0
		smoke_amount = 0.0
		spark_flash = 0.0
