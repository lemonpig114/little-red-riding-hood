extends Node

# All layers start together. Gain alone follows the journey, including on a stop.
# Keeps playing continuously on pause (Ender Lilies style): strips intense/driving
# layers (percussion, spiccato strings, bassoon, flute, high strings) and crossfades
# phase-locked into intimate felt piano + delicate harp stems.
const TRACKS = [
	preload("morning/pulse.wav"), preload("morning/melody.wav"),
	preload("morning/pizz.wav"), preload("morning/harp.wav"),
	preload("morning/flute.wav"), preload("morning/strings.wav")
]
# On pause in Morning Meadow: keep softened piano (pulse/melody) + whisper harp; strip pizz, flute, strings.
const MEADOW_PAUSE_KEEP = [0.58, 0.62, 0.0, 0.52, 0.0, 0.0]
const LEVEL_DB = -5.0
const APPROACH = 6720.0
const RETURN_APPROACH = 7430.0
var greeting: AudioStreamWAV
var greeting_pause: AudioStreamWAV
var reunion: AudioStreamWAV
var reunion_pause: AudioStreamWAV
const BEAT = 60.0 / 108.0
const MEADOW_BAR = 3.0 * BEAT
const PICKUP = .16
# Matches dawn_music_accel.py. The intro is played once, including its release.
const CUE_HEAD = .72
const TALK_BEAT = 60. / 116.
const RUN_BEAT = 60. / 132.
const RAMP = 480. / (116. + 132.)
const RUN_START = CUE_HEAD + RAMP
const FADE_BEATS = [6., 3., 4., 5., 3., 6.]
const INTRO = 6.0 * BEAT
const BAR = 4.0 * BEAT
enum Phase { MEADOW, APPROACHING, VISIT, FAREWELL, VESPER, ENDED }
const HANDOFF = PICKUP + 31. * BEAT - .24
const VALLEY_YIELD_FADE = 1.6
const PAUSE_FADE_IN = 0.45
const PAUSE_FADE_OUT = 0.55

var vesper = preload("vesper_music.gd").new()
var phase := Phase.MEADOW
var visit := AudioStreamPlayer.new()
var visit_pause := AudioStreamPlayer.new()
var hill := AudioStreamPlayer.new()
var sprint := AudioStreamPlayer.new()
var sprint_pause := AudioStreamPlayer.new()
var answer := AudioStreamPlayer.new()
var answer_pause := AudioStreamPlayer.new()
var answer_age := -1.
var farewell := AudioStreamPlayer.new()
var farewell_pause := AudioStreamPlayer.new()
var delay := 0.0
var players: Array[AudioStreamPlayer] = []
var meadow_gains: Array[float] = [0., 0., 0., 0., 0., 0.]
var started := false
var valley_yield := 0.0
var pause_blend := 0.0
var _visit_gain := 0.0
var _hill_gain := 0.0
var _sprint_gain := 0.0
var _answer_gain := 1.0
var _farewell_gain := 1.0


func _loop(source: AudioStreamWAV, pickup := INTRO) -> AudioStreamWAV:
	var song: AudioStreamWAV = source.duplicate()
	song.loop_begin = roundi(pickup * song.mix_rate)
	song.loop_end = roundi(song.get_length() * song.mix_rate)
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return song


func _ready():
	# Continue music uninterrupted while SceneTree.paused is true.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(vesper)
	greeting = _loop(preload("morning/wolf_visit.wav"))
	greeting_pause = _loop(preload("morning/wolf_visit_pause.wav"))
	reunion = _loop(preload("morning/wolf_reunion.wav"), 6. * TALK_BEAT)
	reunion_pause = _loop(preload("morning/wolf_reunion_pause.wav"), 6. * TALK_BEAT)
	visit.stream = greeting
	visit_pause.stream = greeting_pause
	hill.stream = _loop(preload("morning/wolf_hill.wav"))
	farewell.stream = preload("morning/wolf_farewell.wav")
	farewell_pause.stream = preload("morning/wolf_farewell_pause.wav")
	var track: AudioStreamWAV = preload("morning/wolf_accel.wav")
	sprint.stream = _loop(track, track.get_length() - 64. * RUN_BEAT)
	var track_p: AudioStreamWAV = preload("morning/wolf_accel_pause.wav")
	sprint_pause.stream = _loop(track_p, track_p.get_length() - 64. * RUN_BEAT)
	answer.stream = preload("morning/wolf_landing.wav")
	answer_pause.stream = preload("morning/wolf_landing_pause.wav")
	var music_bus := &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	for player in [visit, hill, farewell, sprint, answer]:
		player.bus = music_bus
		player.volume_db = LEVEL_DB
		add_child(player)
	for p_player in [visit_pause, farewell_pause, sprint_pause, answer_pause]:
		p_player.bus = music_bus
		p_player.volume_db = -80.0
		add_child(p_player)
	for sound in TRACKS:
		var player := AudioStreamPlayer.new()
		var wav: AudioStreamWAV = sound.duplicate()
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		player.stream = wav
		player.bus = music_bus
		player.volume_db = -80
		add_child(player)
		players.append(player)


func _exit_tree():
	for player in players:
		if is_instance_valid(player):
			player.stop()
	for player in [visit, visit_pause, hill, farewell, farewell_pause, sprint, sprint_pause, answer, answer_pause]:
		if is_instance_valid(player):
			player.stop()


func reset_for_travel(departed: bool):
	for i in players.size():
		players[i].stop()
		players[i].volume_db = -80
		meadow_gains[i] = 0.0
	for player in [visit, hill, farewell, sprint, answer]:
		player.stop()
		player.volume_db = LEVEL_DB
	for p_player in [visit_pause, farewell_pause, sprint_pause, answer_pause]:
		p_player.stop()
		p_player.volume_db = -80.0
	visit.stream = greeting
	visit_pause.stream = greeting_pause
	answer_age = -1.
	started = false
	valley_yield = 0.0
	pause_blend = 0.0
	_visit_gain = 0.0
	_hill_gain = 0.0
	_sprint_gain = 0.0
	_answer_gain = 1.0
	_farewell_gain = 1.0
	vesper.reset()
	vesper.apply_pause(0.0)
	phase = Phase.VESPER if departed else Phase.MEADOW


func back_outside():
	valley_yield = 0.0
	phase = Phase.VESPER
	vesper.back_outside()


func indoors(dt: float):
	if phase == Phase.ENDED: return
	vesper.indoors(dt)
	if vesper.current < 0:
		reset_for_travel(false)
		phase = Phase.ENDED


func _has_active_audio() -> bool:
	if started or vesper.is_playing():
		return true
	for player in [visit, hill, farewell, sprint, answer]:
		if player.playing:
			return true
	for player in players:
		if player.playing:
			return true
	return false


func _yield_scale() -> float:
	if valley_yield <= 0.0:
		return 1.0
	return pow(1.0 - smoothstep(0.0, 1.0, clampf(valley_yield, 0.0, 1.0)), 1.6)


func yield_to_valley(dt: float):
	if not _has_active_audio():
		valley_yield = 1.0
		return
	valley_yield = minf(1.0, valley_yield + dt / VALLEY_YIELD_FADE)
	var gain := _yield_scale()
	_apply_all_mix()
	vesper.damp_for_yield(gain)
	if valley_yield >= 1.0:
		var after_wolf := phase in [Phase.VISIT, Phase.FAREWELL, Phase.VESPER]
		reset_for_travel(after_wolf)
		valley_yield = 1.0


func presence() -> float:
	if valley_yield >= 1.0:
		return 0.0
	var base := 1.0
	if phase == Phase.VESPER:
		base = vesper.presence()
	elif phase == Phase.ENDED:
		base = 0.0
	elif phase == Phase.FAREWELL:
		base = lerpf(1.0, 0.55, pause_blend)
	else:
		base = lerpf(1.0, 0.55, pause_blend)
	return base * (1.0 - valley_yield)


func _sync_pause_pair(live: AudioStreamPlayer, pause_p: AudioStreamPlayer) -> void:
	if live.playing and not pause_p.playing:
		pause_p.volume_db = -80.0
		pause_p.play(live.get_playback_position())


func _apply_meadow_mix() -> void:
	var p := smoothstep(0.0, 1.0, clampf(pause_blend, 0.0, 1.0))
	var ys := _yield_scale()
	for i in players.size():
		if not players[i].playing:
			continue
		var keep := lerpf(1.0, MEADOW_PAUSE_KEEP[i], p)
		var g := meadow_gains[i] * keep * ys
		players[i].volume_db = -80.0 if g <= 0.0001 else LEVEL_DB + linear_to_db(g)


func _apply_visit_mix() -> void:
	var p := smoothstep(0.0, 1.0, clampf(pause_blend, 0.0, 1.0))
	var live_c := cos(p * PI * 0.5)
	var pause_s := sin(p * PI * 0.5)
	var ys := _yield_scale()
	if visit.playing:
		visit.volume_db = LEVEL_DB + linear_to_db(maxf(.00001, _visit_gain * live_c * ys))
	if hill.playing:
		hill.volume_db = LEVEL_DB + linear_to_db(maxf(.00001, _hill_gain * live_c * ys))
	if visit.playing or hill.playing:
		var expected_stream := reunion_pause if visit.stream == reunion else greeting_pause
		if visit_pause.stream != expected_stream:
			visit_pause.stream = expected_stream
		var anchor := visit if visit.playing else hill
		_sync_pause_pair(anchor, visit_pause)
		var total_g := (_visit_gain + _hill_gain) * pause_s * ys
		visit_pause.volume_db = -80.0 if total_g <= 0.0001 else LEVEL_DB + linear_to_db(total_g)


func _apply_pair_mix(live: AudioStreamPlayer, pause_p: AudioStreamPlayer, base_gain: float) -> void:
	if not live.playing:
		if pause_p.playing:
			pause_p.stop()
			pause_p.volume_db = -80.0
		return
	var p := smoothstep(0.0, 1.0, clampf(pause_blend, 0.0, 1.0))
	var live_c := cos(p * PI * 0.5)
	var pause_s := sin(p * PI * 0.5)
	var ys := _yield_scale()
	_sync_pause_pair(live, pause_p)
	live.volume_db = LEVEL_DB + linear_to_db(maxf(.00001, base_gain * live_c * ys))
	var pg := base_gain * pause_s * ys
	pause_p.volume_db = -80.0 if pg <= 0.0001 else LEVEL_DB + linear_to_db(pg)


func _apply_all_mix() -> void:
	_apply_meadow_mix()
	_apply_visit_mix()
	_apply_pair_mix(sprint, sprint_pause, _sprint_gain)
	_apply_pair_mix(answer, answer_pause, _answer_gain)
	_apply_pair_mix(farewell, farewell_pause, _farewell_gain)


func tick_pause(dt: float, paused_override: int = -1) -> void:
	if dt <= 0.0:
		return
	var tree := get_tree()
	var want_pause: bool = (tree != null and tree.paused) if paused_override < 0 else (paused_override != 0)
	if not _has_active_audio():
		pause_blend = 0.0
		vesper.apply_pause(0.0)
		return
	if want_pause:
		pause_blend = minf(1.0, pause_blend + dt / PAUSE_FADE_IN)
	else:
		pause_blend = maxf(0.0, pause_blend - dt / PAUSE_FADE_OUT)
	_apply_all_mix()
	vesper.apply_pause(pause_blend)


func _process(dt: float) -> void:
	if not _has_active_audio():
		if pause_blend > 0.0:
			pause_blend = 0.0
			vesper.apply_pause(0.0)
		return
	tick_pause(clampf(dt, 0.0, 0.05))


func _visit_mix(reached: float, gain: float):
	# Crossfade before the first flower is reachable, even if the wolf is still on screen.
	var blend := 0. if visit.stream == reunion else smoothstep(13600., 14300., reached)
	_visit_gain = gain * (1. - blend)
	_hill_gain = gain * blend
	_apply_visit_mix()


# Cue each track from inside its silent lead-in. Only one beat grid sounds at a time.
func _on_beat(source: AudioStreamPlayer, target: AudioStreamPlayer, origin: float, beat: float, pause_target: AudioStreamPlayer = null):
	var pos := source.get_playback_position() + AudioServer.get_time_since_last_mix()
	var wait := .16 + fposmod(origin - pos - .16, beat)
	target.volume_db = LEVEL_DB
	target.play(CUE_HEAD - wait)
	if pause_target != null:
		pause_target.volume_db = -80.0
		pause_target.play(CUE_HEAD - wait)


func _race(dt: float, morning):
	if answer_age < 0. and not sprint.playing:
		_sprint_gain = 1.0
		_on_beat(visit, sprint, PICKUP, TALK_BEAT, sprint_pause)
		_apply_pair_mix(sprint, sprint_pause, _sprint_gain)
	if visit.playing:
		var blend := smoothstep(CUE_HEAD - .145, CUE_HEAD + .055, sprint.get_playback_position())
		_visit_mix(0., 1. - blend)
		if blend >= 1.:
			visit.stop()
			visit_pause.stop()
	if morning.jumping and answer_age < 0.:
		_answer_gain = 1.0
		_on_beat(sprint, answer, RUN_START, RUN_BEAT, answer_pause)
		_apply_pair_mix(answer, answer_pause, _answer_gain)
		answer_age = 0.
	if answer_age >= 0.:
		answer_age += dt
		if sprint.playing:
			var fade := smoothstep(CUE_HEAD - .145, CUE_HEAD + .055, answer.get_playback_position())
			_sprint_gain = 1. - fade
			_apply_pair_mix(sprint, sprint_pause, _sprint_gain)
			if fade >= 1.:
				sprint.stop()
				sprint_pause.stop()
		if answer.playing:
			_apply_pair_mix(answer, answer_pause, _answer_gain)


func advance(dt: float, elapsed: float, reached: float, departed: bool, morning = null):
	if valley_yield > 0.0:
		if valley_yield < 1.0:
			reset_for_travel(departed)
		else:
			valley_yield = 0.0
	if phase == Phase.ENDED:
		return
	if phase == Phase.VESPER:
		vesper.advance(dt, reached)
		return
	var again: bool = morning != null and morning.active
	if phase == Phase.MEADOW and reached >= (RETURN_APPROACH if again else APPROACH):
		visit.stream = reunion if again else greeting
		visit_pause.stream = reunion_pause if again else greeting_pause
		# Align the two pickup bars with the meadow's downbeat.
		delay = fposmod(.32 - PICKUP - players[0].get_playback_position(), MEADOW_BAR) if started else 0.
		phase = Phase.APPROACHING
	if phase == Phase.APPROACHING:
		delay -= dt
		if delay <= 0.:
			visit.play()
			visit_pause.volume_db = -80.0
			visit_pause.play()
			if visit.stream == greeting:
				hill.play()
			_visit_mix(reached, 0. if started else 1.)
			phase = Phase.VISIT
	if phase == Phase.VISIT and again and morning.running:
		_race(dt, morning)
		if departed and answer_age >= 4.:
			_farewell_gain = 1.0
			farewell.play()
			farewell_pause.volume_db = -80.0
			farewell_pause.play()
			_apply_pair_mix(farewell, farewell_pause, _farewell_gain)
			phase = Phase.FAREWELL
		return
	if phase == Phase.VISIT:
		var pos := visit.get_playback_position()
		var entry := lerpf(.04, 1., smoothstep(0., 4. * BEAT, pos)) if started else 1.
		_visit_mix(reached, entry)
		if started and pos >= INTRO + PICKUP:
			for i in players.size():
				players[i].stop()
				players[i].volume_db = -80
				meadow_gains[i] = 0.0
			started = false
		# Leave on a bar line only after the wolf is hidden beyond the rail.
		if departed:
			var offset := fposmod(pos - INTRO, BAR)
			if offset < .12:
				_farewell_gain = 1.0
				farewell.play(offset)
				farewell_pause.volume_db = -80.0
				farewell_pause.play(offset)
				_apply_pair_mix(farewell, farewell_pause, _farewell_gain)
				phase = Phase.FAREWELL
		if not started:
			return
	if phase == Phase.FAREWELL:
		var t := farewell.get_playback_position()
		_visit_mix(reached, 1. - smoothstep(0., BAR, t))
		_apply_pair_mix(farewell, farewell_pause, _farewell_gain)
		if t >= BAR and visit.playing:
			visit.stop()
			visit_pause.stop()
			hill.stop()
		if t >= HANDOFF or not farewell.playing:
			visit.stop()
			visit_pause.stop()
			hill.stop()
			phase = Phase.VESPER
			vesper.advance(dt, reached)
		return

	_mix_meadow(dt, elapsed, reached)


func _mix_meadow(dt: float, elapsed: float, reached: float):
	if not started:
		if elapsed < 1.25:
			return
		for i in players.size():
			meadow_gains[i] = 0.0
			players[i].volume_db = -80.0
			players[i].play()
		started = true
	# Keep the piano audible at the door; let the meadow open up behind it.
	var levels := [
		1.0, 1.0, smoothstep(30., 1200., reached),
		smoothstep(400., 2450., reached), smoothstep(1200., 3350., reached),
		smoothstep(2250., 4300., reached)
	]
	var pos := visit.get_playback_position() if phase == Phase.VISIT else 0.
	for i in players.size():
		# Leave the pulse and sustained strings behind the first bassoon notes.
		var fade := 1. - smoothstep(0., BEAT * FADE_BEATS[i], pos)
		var speed := 12. if phase == Phase.VISIT else 1.8
		meadow_gains[i] = lerpf(meadow_gains[i], levels[i] * fade, 1.0 - exp(-dt * speed))
	_apply_meadow_mix()
