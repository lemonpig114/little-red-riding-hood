extends Node

# Whiteflower Valley adaptive music controller.
# Plays the quiet exploration loop continuously across rooms, smoothly fades in
# the phase-locked fast-string skirmish stem when engaging normal enemies,
# shifts into the dusk/twilight cello + pocketwatch layer on the final life
# (hp == 1, with extra combat ticks receding when leaving combat), and
# crossfades phase-locked into the intimate felt-piano/harp/music-box pause stem
# whenever the game is paused (ESC) or the valley map (M) is open.

const EXPLORE_WAV := preload("music/explore.wav")
const SKIRMISH_WAV := preload("music/skirmish.wav")
const PAUSE_WAV := preload("music/pause.wav")
const TWILIGHT_WAV := preload("music/twilight.wav")
const TWILIGHT_WATCH_WAV := preload("music/twilight_watch.wav")

const LEVEL_DB := -3.5
const BASE_FADE_IN := 2.4
const BASE_FADE_OUT := 1.4
const SKIRMISH_FADE_IN := 2.3
const SKIRMISH_SURGE_IN := 1.15
const SKIRMISH_FADE_OUT := 3.6
const TWILIGHT_FADE_IN := 1.6
const TWILIGHT_FADE_OUT := 2.0
const DISENGAGE_HOLD := 1.15
const VICTORY_HOLD := 0.85
const PAUSE_FADE_IN := 0.45
const PAUSE_FADE_OUT := 0.55
const DEATH_FADE_BASE := 0.72
const DEATH_FADE_SKIRMISH := 0.10
const DEATH_FADE_PAUSE := 0.12

var explore_player := AudioStreamPlayer.new()
var skirmish_player := AudioStreamPlayer.new()
var pause_player := AudioStreamPlayer.new()
var twilight_player := AudioStreamPlayer.new()
var twilight_watch_player := AudioStreamPlayer.new()

var active := false
var started := false
var engaged := false
var death_fading := false
var base_blend := 0.0
var skirmish_blend := 0.0
var twilight_blend := 0.0
var pause_blend := 0.0
var hold_timer := 0.0
var surge_timer := 0.0
var _had_living_mob := false
var _game = null


func _make_loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var song: AudioStreamWAV = source.duplicate()
	song.loop_begin = 0
	song.loop_end = roundi(song.get_length() * song.mix_rate)
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return song


func _all_players() -> Array[AudioStreamPlayer]:
	return [explore_player, skirmish_player, pause_player, twilight_player, twilight_watch_player]


func _ready() -> void:
	# Keep music alive and smoothly crossfading even while SceneTree.paused is true.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var music_bus := &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	var specs := [
		[explore_player, "ValleyExploreMusic", EXPLORE_WAV],
		[skirmish_player, "ValleySkirmishMusic", SKIRMISH_WAV],
		[pause_player, "ValleyPauseMusic", PAUSE_WAV],
		[twilight_player, "ValleyTwilightMusic", TWILIGHT_WAV],
		[twilight_watch_player, "ValleyTwilightWatchMusic", TWILIGHT_WATCH_WAV],
	]
	for spec in specs:
		var player: AudioStreamPlayer = spec[0]
		player.name = spec[1]
		player.stream = _make_loop(spec[2])
		player.bus = music_bus
		player.volume_db = -80.0
		add_child(player)


func _exit_tree() -> void:
	stop_immediately()


func stop_immediately() -> void:
	for p in _all_players():
		if is_instance_valid(p):
			p.stop()
			p.volume_db = -80.0
	active = false
	started = false
	engaged = false
	death_fading = false
	base_blend = 0.0
	skirmish_blend = 0.0
	twilight_blend = 0.0
	pause_blend = 0.0
	hold_timer = 0.0
	surge_timer = 0.0
	_had_living_mob = false


func is_pause_softened() -> bool:
	var tree := get_tree()
	if tree != null and tree.paused:
		return true
	if _game != null and is_instance_valid(_game) and bool(_game.map):
		return true
	return false


func notify_combat_spike() -> void:
	surge_timer = maxf(surge_timer, 1.4)


func presence() -> float:
	if not started:
		return 0.0
	var live_weight := 0.72 + 0.28 * skirmish_blend
	return clampf(base_blend * lerpf(live_weight, 0.42, pause_blend), 0.0, 1.0)


func _has_living_regular_mob(game) -> bool:
	if game == null:
		return false
	for mob in game.mobs:
		if not is_instance_valid(mob) or not mob.is_alive():
			continue
		if mob.thorn or mob.boss:
			continue
		return true
	return false


func _is_skirmish_engaged(game) -> bool:
	if game == null or not is_instance_valid(game.hero):
		return false
	if game.falling:
		return false
	var hero_pos: Vector2 = game.hero.position
	for mob in game.mobs:
		if not is_instance_valid(mob) or not mob.is_alive():
			continue
		if mob.thorn or mob.boss:
			continue
		if mob.hedgehog != null:
			if mob.hedgehog.engaged:return true
		elif mob.crow != null:
			if mob.crow.state not in [mob.crow.REST,mob.crow.RETURN]:return true
		elif mob.rabbit != null:
			var r = mob.rabbit
			if r.pursuing or r.state in [r.COIL, r.POUNCE, r.BACK, r.WINDUP, r.KICK, r.RECOVER, r.STUN]:
				return true
			var dx := absf(hero_pos.x - mob.position.x)
			var dy := absf(hero_pos.y - (mob.position.y + r.altitude))
			var on_bridge_approach: bool = (not game.portal) or (hero_pos.x >= game.Portal.EDGE - 80.0 and hero_pos.x <= game.Portal.BRIDGE_END + 160.0)
			if on_bridge_approach and dx <= r.SIGHT + 60.0 and dy < 385.0:
				return true
		else:
			var dx := absf(hero_pos.x - mob.position.x)
			var dy := absf(hero_pos.y - mob.position.y)
			if mob.attack >= 0.0 and dx <= 1050.0 and dy < 520.0:
				return true
			if dx <= 760.0 and dy < 470.0:
				return true
	return false


func _ensure_synced_playback() -> void:
	var players := _all_players()
	if not started:
		for p in players:
			p.volume_db = -80.0
		for p in players:
			p.play()
		started = true
		return
	var anchor: AudioStreamPlayer = null
	for p in players:
		if p.playing:
			anchor = p
			break
	if anchor == null:
		for p in players:
			p.play()
		return
	var pos := anchor.get_playback_position()
	for p in players:
		if not p.playing:
			p.play(pos)


func _gain_to_db(gain: float) -> float:
	return -80.0 if gain <= 0.0001 else LEVEL_DB + linear_to_db(gain)


func _apply_mix() -> void:
	var b := smoothstep(0.0, 1.0, clampf(base_blend, 0.0, 1.0))
	var s := smoothstep(0.0, 1.0, clampf(skirmish_blend, 0.0, 1.0))
	var w := smoothstep(0.0, 1.0, clampf(twilight_blend, 0.0, 1.0))
	var p := smoothstep(0.0, 1.0, clampf(pause_blend, 0.0, 1.0))
	var live_bed := b * cos(p * PI * 0.5)
	var live_accent := b * pow(1.0 - p, 1.5)

	explore_player.volume_db = _gain_to_db(live_bed * (1.0 - w))
	twilight_player.volume_db = _gain_to_db(live_bed * w)
	skirmish_player.volume_db = _gain_to_db(live_accent * s)
	twilight_watch_player.volume_db = _gain_to_db(live_accent * w * s)
	pause_player.volume_db = _gain_to_db(b * sin(p * PI * 0.5))


func begin_death_fade() -> void:
	if not started or base_blend <= 0.0005:
		stop_immediately()
		return
	death_fading = true
	active = false
	engaged = false
	hold_timer = 0.0
	surge_timer = 0.0
	# Instant vacuum duck on lethal freeze so the famed-blade fracture owns the stage
	base_blend = minf(base_blend, 0.56)
	skirmish_blend *= 0.25
	pause_blend = maxf(pause_blend, 0.45)
	_apply_mix()


func step_death_fade(dt: float) -> void:
	if not death_fading or dt <= 0.0:
		return
	if not started:
		death_fading = false
		return
	skirmish_blend = maxf(0.0, skirmish_blend - dt / DEATH_FADE_SKIRMISH)
	pause_blend = minf(0.85, pause_blend + dt / DEATH_FADE_PAUSE)
	base_blend = maxf(0.0, base_blend - dt / DEATH_FADE_BASE)
	_apply_mix()
	if base_blend <= 0.0005:
		stop_immediately()


func tick_pause(dt: float, paused_override: int = -1) -> void:
	if dt <= 0.0 or not started or death_fading:
		return
	var want_pause: bool = is_pause_softened() if paused_override < 0 else (paused_override != 0)
	if want_pause:
		pause_blend = minf(1.0, pause_blend + dt / PAUSE_FADE_IN)
	else:
		pause_blend = maxf(0.0, pause_blend - dt / PAUSE_FADE_OUT)
	_ensure_synced_playback()
	_apply_mix()


func _process(dt: float) -> void:
	if not started:
		return
	tick_pause(clampf(dt, 0.0, 0.05))


func advance(dt: float, game) -> void:
	if dt <= 0.0 or game == null:
		return
	_game = game
	if death_fading:
		step_death_fade(dt)
		return
	var audio_bridge := TitleAudioBridge.peek_inst()
	var held_by_title := audio_bridge != null and audio_bridge.should_hold_gameplay_bgm()
	var want_active: bool = (not held_by_title) and game.valley_music_active()
	active = want_active

	var want_twilight: bool = int(game.hp) == 1
	if want_active:
		if not started and want_twilight:
			twilight_blend = 1.0
		_ensure_synced_playback()
		base_blend = minf(1.0, base_blend + dt / BASE_FADE_IN)
	else:
		if started:
			base_blend = maxf(0.0, base_blend - dt / BASE_FADE_OUT)
			skirmish_blend = maxf(0.0, skirmish_blend - dt / BASE_FADE_OUT)
			twilight_blend = maxf(0.0, twilight_blend - dt / BASE_FADE_OUT)
			engaged = false
			hold_timer = 0.0
			surge_timer = 0.0
			_apply_mix()
			if base_blend <= 0.0005:
				stop_immediately()
		return

	if want_twilight:
		twilight_blend = minf(1.0, twilight_blend + dt / TWILIGHT_FADE_IN)
	else:
		twilight_blend = maxf(0.0, twilight_blend - dt / TWILIGHT_FADE_OUT)

	surge_timer = maxf(0.0, surge_timer - dt)
	var has_mob := _has_living_regular_mob(game)
	var now_engaged := _is_skirmish_engaged(game)

	if now_engaged:
		engaged = true
		hold_timer = DISENGAGE_HOLD
		var fade_in := SKIRMISH_SURGE_IN if surge_timer > 0.0 else SKIRMISH_FADE_IN
		skirmish_blend = minf(1.0, skirmish_blend + dt / fade_in)
	else:
		# If the encounter was just cleared, let the final phrase exhale slightly sooner.
		if _had_living_mob and not has_mob and hold_timer > VICTORY_HOLD:
			hold_timer = VICTORY_HOLD
		if hold_timer > 0.0:
			hold_timer = maxf(0.0, hold_timer - dt)
		else:
			engaged = false
			skirmish_blend = maxf(0.0, skirmish_blend - dt / SKIRMISH_FADE_OUT)

	_had_living_mob = has_mob
	_apply_mix()
