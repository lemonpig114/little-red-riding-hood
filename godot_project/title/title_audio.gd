extends Node
class_name TitleAudio
## Audio director for Little Red title screen.
## Delegates persistent cross-scene theme music to TitleAudioBridge
## (which survives change_scene_to_packed on SceneTree.root without stopping or glitching),
## while managing title-local room air, lighter strike, and soft paper/wood UI foley.

const ROOM_AIR_BASE_DB := -25.0
const LIGHTER_STRIKE_DB := -6.0
const UI_MOVE_DB := -17.5
const UI_CONFIRM_DB := -13.5
const UI_CANCEL_DB := -17.0
const MOVE_COOLDOWN := 0.068

var room_air_player: AudioStreamPlayer
var lighter_player: AudioStreamPlayer
var ui_move_player: AudioStreamPlayer
var ui_confirm_player: AudioStreamPlayer
var ui_cancel_player: AudioStreamPlayer

var _fading_room_air: bool = false
var _air_fade_t: float = 0.0
var _last_move_msec: int = -1000
var _last_confirm_msec: int = -1000

var theme_player: AudioStreamPlayer:
	get:
		return _bridge().theme_player


func _bridge() -> TitleAudioBridge:
	return TitleAudioBridge.get_inst()


func _ready() -> void:
	_bridge().reset_for_title_boot()
	room_air_player = _make_player("RoomAir", &"Ambience", ROOM_AIR_BASE_DB)
	lighter_player = _make_player("LighterIgnite", &"SFX", LIGHTER_STRIKE_DB)
	ui_move_player = _make_player("UIMove", &"SFX", UI_MOVE_DB)
	ui_confirm_player = _make_player("UIConfirm", &"SFX", UI_CONFIRM_DB)
	ui_cancel_player = _make_player("UICancel", &"SFX", UI_CANCEL_DB)

	_load_streams()
	start_dark_room_only()


func _make_player(node_name: String, bus_name: StringName, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"
	p.volume_db = vol_db
	add_child(p)
	return p


func _load_streams() -> void:
	var room := _load_stream("res://title/audio/title_room_air.wav")
	if room is AudioStreamWAV:
		var rwav := (room as AudioStreamWAV).duplicate() as AudioStreamWAV
		rwav.loop_begin = 0
		rwav.loop_end = roundi(rwav.get_length() * rwav.mix_rate)
		rwav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		room_air_player.stream = rwav
	else:
		room_air_player.stream = room

	lighter_player.stream = _load_stream("res://title/audio/title_lighter_ignite.wav")
	ui_move_player.stream = _load_stream("res://title/audio/title_ui_move.wav")
	ui_confirm_player.stream = _load_stream("res://title/audio/title_ui_confirm.wav")
	ui_cancel_player.stream = _load_stream("res://title/audio/title_ui_cancel.wav")


func _load_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var s := ResourceLoader.load(res_path) as AudioStream
		if s != null:
			return s
	var abs_p := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_p):
		return null
	if res_path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(abs_p)
	if res_path.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(abs_p)
	return null


func start_dark_room_only() -> void:
	_fading_room_air = false
	_air_fade_t = 0.0
	room_air_player.volume_db = ROOM_AIR_BASE_DB
	if room_air_player.stream and not room_air_player.playing:
		room_air_player.play()


func play_lighter_strike() -> void:
	if lighter_player.stream == null:
		return
	lighter_player.stop()
	lighter_player.volume_db = LIGHTER_STRIKE_DB
	lighter_player.play()


func begin_theme_after_ignite() -> void:
	_bridge().begin_theme_after_ignite()


func start_idle_audio() -> void:
	_fading_room_air = false
	_air_fade_t = 0.0
	room_air_player.volume_db = ROOM_AIR_BASE_DB
	if room_air_player.stream and not room_air_player.playing:
		room_air_player.play()
	_bridge().start_idle_theme()


func play_move() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_move_msec < int(MOVE_COOLDOWN * 1000.0):
		return
	_last_move_msec = now
	if ui_move_player.stream == null:
		return
	ui_move_player.stop()
	ui_move_player.pitch_scale = randf_range(0.96, 1.04)
	ui_move_player.play()


func play_confirm() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_confirm_msec < 90:
		return
	_last_confirm_msec = now
	if ui_confirm_player.stream == null:
		return
	ui_confirm_player.stop()
	ui_confirm_player.pitch_scale = randf_range(0.98, 1.02)
	ui_confirm_player.play()


func play_cancel() -> void:
	if ui_cancel_player.stream == null:
		return
	ui_cancel_player.stop()
	ui_cancel_player.pitch_scale = 1.0
	ui_cancel_player.play()


func begin_blowout() -> void:
	_fading_room_air = true
	_air_fade_t = 0.0
	_bridge().begin_blowout()


func trigger_snuff() -> void:
	_bridge().trigger_snuff()


func prepare_for_scene_handoff() -> void:
	# Stop only title-local room air & UI SFX; persistent theme continues into gameplay!
	_fading_room_air = false
	for p in [room_air_player, lighter_player, ui_move_player, ui_confirm_player, ui_cancel_player]:
		if is_instance_valid(p):
			p.stop()


func recover_after_error() -> void:
	_fading_room_air = false
	_air_fade_t = 0.0
	room_air_player.volume_db = ROOM_AIR_BASE_DB
	if room_air_player.stream and not room_air_player.playing:
		room_air_player.play()
	_bridge().recover_to_title()


func stop_all() -> void:
	_fading_room_air = false
	for p in [room_air_player, lighter_player, ui_move_player, ui_confirm_player, ui_cancel_player]:
		if is_instance_valid(p):
			p.stop()
	_bridge().stop_all_immediately()


func _process(dt: float) -> void:
	if not _fading_room_air:
		return
	_air_fade_t += clampf(dt, 0.0, 0.05)
	var air_fade := 1.0 - smoothstep(0.65, 1.45, _air_fade_t)
	if air_fade <= 0.001:
		room_air_player.volume_db = -80.0
		if room_air_player.playing:
			room_air_player.stop()
		_fading_room_air = false
	else:
		room_air_player.volume_db = ROOM_AIR_BASE_DB + linear_to_db(air_fade)
