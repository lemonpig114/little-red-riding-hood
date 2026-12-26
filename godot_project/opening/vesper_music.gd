extends Node

# Each cue carries its own room decay across the loop. All downbeats have 240 ms preroll.
# Pause stems stay phase-locked on the exact same bar grid and replace strings/winds with
# softened felt piano and delicate harp whenever the game is paused.
const CUES = [
	preload("morning/afterglow.wav"), preload("morning/sunset.wav"),
	preload("morning/blue_hour.wav"), preload("morning/porch.wav")
]
const PAUSE_CUES = [
	preload("morning/afterglow_pause.wav"), preload("morning/sunset_pause.wav"),
	preload("morning/blue_hour_pause.wav"), preload("morning/porch_pause.wav")
]
const TEMPO = [100., 96., 86., 76.]
const LEVEL_DB = -5.
const LAST = 3
const DOOR_FADE = 2.6
var current := -1
var voices: Array[AudioStreamPlayer] = []
var pause_voices: Array[AudioStreamPlayer] = []
var wait := -1.
var fade_length := 0.
var door_time := 0.
var entrance := 0.
var outgoing: Tween
var returning := false
var return_gain := 0.
var current_gain := 0.
var pause_blend := 0.


func _make_loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var sound: AudioStreamWAV = source.duplicate()
	sound.loop_begin = 0
	sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return sound


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var music_bus := &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	for i in CUES.size():
		var player := AudioStreamPlayer.new()
		player.stream = _make_loop(CUES[i])
		player.bus = music_bus
		player.volume_db = -80.
		add_child(player)
		voices.append(player)

		var p_player := AudioStreamPlayer.new()
		p_player.stream = _make_loop(PAUSE_CUES[i])
		p_player.bus = music_bus
		p_player.volume_db = -80.
		add_child(p_player)
		pause_voices.append(p_player)


func _exit_tree():
	reset()


func reset():
	if outgoing and outgoing.is_valid():
		outgoing.kill()
	for player in voices:
		player.stop()
		player.volume_db = -80.
	for p_player in pause_voices:
		p_player.stop()
		p_player.volume_db = -80.
	current = -1
	wait = -1.
	door_time = 0.
	returning = false
	current_gain = 0.


func section(x: float) -> int:
	if x >= 25400.: return LAST
	if x >= 22950.: return 2
	if x >= 16900.: return 1
	return 0


func _apply_voice_mix(index: int, base_gain: float) -> void:
	if index < 0 or index >= voices.size():
		return
	var p := smoothstep(0., 1., clampf(pause_blend, 0., 1.))
	var live_g := base_gain * cos(p * PI * .5)
	var pause_g := base_gain * sin(p * PI * .5)
	voices[index].volume_db = -80. if live_g <= .0001 else LEVEL_DB + linear_to_db(live_g)
	pause_voices[index].volume_db = -80. if pause_g <= .0001 else LEVEL_DB + linear_to_db(pause_g)


func start(index: int):
	current = index
	entrance = 0.
	wait = -1.
	current_gain = 0.
	voices[index].volume_db = -80.
	pause_voices[index].volume_db = -80.
	voices[index].play()
	pause_voices[index].play()


func advance(dt: float, reached: float):
	var wanted := section(reached)
	if current < 0:
		start(wanted)
		return
	var player := voices[current]
	if not player.playing:
		return
	var p_player := pause_voices[current]
	if not p_player.playing:
		p_player.play(player.get_playback_position())
	var pos := player.get_playback_position()
	entrance += dt
	var gain := smoothstep(0., .22, entrance)
	if returning:
		gain = lerpf(return_gain, 1., smoothstep(0., 1.1, entrance))
		if entrance >= 1.1:
			returning = false
	if wanted > current:
		# Let the last chord ring through the third beat. Never change the tempo mid-bar.
		if wait < 0.:
			var bar: float = 180. / TEMPO[current]
			wait = bar - fposmod(pos, bar)
			if wait < .48: wait += bar
			fade_length = minf(wait, .72)
		wait -= dt
		gain *= smoothstep(-.2, fade_length, wait)
		if wait <= 0.:
			# The next voice's preroll overlaps the last 200 ms of the outgoing room.
			var prev_live := player
			var prev_pause := p_player
			outgoing = create_tween()
			outgoing.set_parallel(true)
			outgoing.tween_property(prev_live, "volume_db", -80., .20)
			outgoing.tween_property(prev_pause, "volume_db", -80., .20)
			outgoing.chain().tween_callback(func():
				prev_live.stop()
				prev_pause.stop()
			)
			start(wanted)
			return
	current_gain = gain
	_apply_voice_mix(current, current_gain)


func apply_pause(p: float) -> void:
	pause_blend = clampf(p, 0., 1.)
	if current < 0 or current >= voices.size():
		return
	if not voices[current].playing:
		return
	if not pause_voices[current].playing:
		pause_voices[current].play(voices[current].get_playback_position())
	_apply_voice_mix(current, current_gain)


func back_outside():
	# Continue the same phrase if the player turned back during the fade.
	if current < 0:
		start(LAST)
	door_time = 0.
	entrance = 0.
	return_gain = clampf(current_gain, 0., 1.)
	returning = true


func indoors(dt: float):
	if current < 0: return
	door_time += dt
	# Leave the first touch intact and tuck later notes behind the door.
	var gain := pow(1. - smoothstep(.06, DOOR_FADE, door_time), 1.7)
	current_gain = minf(current_gain, gain)
	var cap_db := -80. if gain <= .0001 else LEVEL_DB + linear_to_db(gain)
	for i in voices.size():
		if voices[i].playing:
			if i == current:
				_apply_voice_mix(i, current_gain)
			else:
				voices[i].volume_db = minf(voices[i].volume_db, cap_db)
				if pause_voices[i].playing:
					pause_voices[i].volume_db = minf(pause_voices[i].volume_db, cap_db)
	if door_time >= DOOR_FADE:
		reset()


func is_playing() -> bool:
	for player in voices:
		if player.playing:
			return true
	return false


func damp_for_yield(gain: float) -> void:
	if outgoing and outgoing.is_valid():
		outgoing.kill()
	current_gain = minf(current_gain, gain)
	var cap_db := -80.0 if gain <= 0.0001 else LEVEL_DB + linear_to_db(gain)
	for i in voices.size():
		if voices[i].playing:
			if i == current:
				_apply_voice_mix(i, current_gain)
			else:
				voices[i].volume_db = minf(voices[i].volume_db, cap_db)
				if pause_voices[i].playing:
					pause_voices[i].volume_db = minf(pause_voices[i].volume_db, cap_db)


func presence() -> float:
	if current < 0 or not voices[current].playing: return 0.
	var base := .52 if current == LAST else (.9 if current < 2 else .72)
	return base * lerpf(1.0, 0.55, pause_blend)
