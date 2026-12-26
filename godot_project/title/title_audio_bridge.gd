extends Node
class_name TitleAudioBridge
## Root-mounted persistent audio bridge for Little Red title screen -> gameplay transitions.
## Keep the theme at menu volume through loading, then fade into gameplay.

enum State {
	IDLE,
	IGNITE_FADE_IN,
	BLOWOUT_AND_LOAD,
	GAMEPLAY_FADEOUT,
	DONE,
}

const THEME_BASE_DB := -3.0
const THEME_GAMEPLAY_FADE_DUR := 1.55
const BGM_HANDOFF_THRESHOLD_DB := -25.0

var snuff_player: AudioStreamPlayer
var theme_player: AudioStreamPlayer

var state: int = State.IDLE
var _t: float = 0.0
var _fadeout_start_db: float = THEME_BASE_DB
var _fadeout_dur: float = THEME_GAMEPLAY_FADE_DUR
var _players_built: bool = false
var _pending_theme_play: bool = false
var _pending_theme_seek: float = -1.0

static var _singleton: TitleAudioBridge = null


static func get_inst() -> TitleAudioBridge:
	if is_instance_valid(_singleton):
		_singleton._ensure_players()
		return _singleton
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var root := (ml as SceneTree).root
		var existing := root.get_node_or_null("TitleAudioHost")
		if existing == null:
			existing = root.get_node_or_null("TitleAudioBridge")
		if existing is TitleAudioBridge:
			_singleton = existing
			_singleton._ensure_players()
			return _singleton
		var created := TitleAudioBridge.new()
		created.name = "TitleAudioHost"
		created._ensure_players()
		_singleton = created
		if root.is_node_ready():
			root.add_child(created)
		else:
			root.call_deferred("add_child", created)
		return _singleton
	return null


static func peek_inst() -> TitleAudioBridge:
	if is_instance_valid(_singleton):
		return _singleton
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var existing := (ml as SceneTree).root.get_node_or_null("TitleAudioHost")
		if existing == null:
			existing = (ml as SceneTree).root.get_node_or_null("TitleAudioBridge")
		if existing is TitleAudioBridge:
			_singleton = existing
			return _singleton
	return null


func _ready() -> void:
	_singleton = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_players()
	if _pending_theme_play and theme_player.stream != null:
		_pending_theme_play = false
		if _pending_theme_seek >= 0.0:
			theme_player.play(_pending_theme_seek)
		else:
			theme_player.play()
		_pending_theme_seek = -1.0


func _ensure_players() -> void:
	if _players_built and is_instance_valid(theme_player) and is_instance_valid(snuff_player):
		return
	_players_built = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	snuff_player = _make_player("PersistentCandleSnuff", &"SFX", -10.0)
	theme_player = _make_player("PersistentThemeMusic", &"Music", THEME_BASE_DB)
	_load_streams()


func _make_player(node_name: String, bus_name: StringName, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"
	p.volume_db = vol_db
	add_child(p)
	return p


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


func _load_streams() -> void:
	var theme := _load_stream("res://title/audio/little_red_theme.ogg")
	if theme is AudioStreamOggVorbis:
		(theme as AudioStreamOggVorbis).loop = true
	theme_player.stream = theme
	snuff_player.stream = _load_stream("res://title/audio/title_candle_snuff.wav")


func reset_for_title_boot() -> void:
	_ensure_players()
	state = State.IDLE
	_t = 0.0
	_pending_theme_play = false
	_pending_theme_seek = -1.0
	snuff_player.stop()
	if is_instance_valid(theme_player):
		theme_player.stop()
		theme_player.volume_db = THEME_BASE_DB


func begin_theme_after_ignite() -> void:
	_ensure_players()
	if state == State.BLOWOUT_AND_LOAD or theme_player.stream == null:
		return
	if not theme_player.playing:
		state = State.IGNITE_FADE_IN
		_t = 0.0
		theme_player.volume_db = THEME_BASE_DB - 14.0
		if theme_player.is_inside_tree():
			theme_player.play()
		else:
			_pending_theme_play = true
			_pending_theme_seek = -1.0


func start_idle_theme(seek_sec: float = -1.0) -> void:
	_ensure_players()
	state = State.IDLE
	_t = 0.0
	theme_player.volume_db = THEME_BASE_DB
	if theme_player.stream:
		if not theme_player.is_inside_tree():
			_pending_theme_play = true
			_pending_theme_seek = seek_sec
		elif seek_sec >= 0.0:
			theme_player.play(seek_sec)
		elif not theme_player.playing:
			theme_player.play()


func seek_theme_for_test(seek_sec: float) -> void:
	if theme_player.stream:
		theme_player.play(maxf(0.0, seek_sec))
		theme_player.volume_db = THEME_BASE_DB
		state = State.IDLE


func begin_blowout() -> void:
	state = State.BLOWOUT_AND_LOAD
	_t = 0.0
	theme_player.volume_db = THEME_BASE_DB
	if theme_player.stream and not theme_player.playing:
		theme_player.play()


func trigger_snuff() -> void:
	if snuff_player.stream:
		snuff_player.play()


func notify_gameplay_ready(fade_dur: float = THEME_GAMEPLAY_FADE_DUR) -> void:
	if state != State.BLOWOUT_AND_LOAD and state != State.GAMEPLAY_FADEOUT:
		return
	state = State.GAMEPLAY_FADEOUT
	_t = 0.0
	_fadeout_dur = maxf(0.4, fade_dur)
	_fadeout_start_db = theme_player.volume_db if theme_player.playing else -80.0


func should_hold_gameplay_bgm() -> bool:
	if state == State.BLOWOUT_AND_LOAD:
		return true
	if state == State.GAMEPLAY_FADEOUT and theme_player.playing and theme_player.volume_db > BGM_HANDOFF_THRESHOLD_DB:
		return true
	return false


func recover_to_title() -> void:
	snuff_player.stop()
	state = State.IDLE
	_t = 0.0
	theme_player.volume_db = THEME_BASE_DB
	if theme_player.stream and not theme_player.playing:
		theme_player.play()


func stop_all_immediately() -> void:
	snuff_player.stop()
	state = State.DONE
	_t = 0.0
	if is_instance_valid(theme_player):
		theme_player.stop()


func _process(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.05)

	match state:
		State.IGNITE_FADE_IN:
			_t += step_dt
			var p_in := clampf(_t / 0.35, 0.0, 1.0)
			theme_player.volume_db = lerpf(THEME_BASE_DB - 14.0, THEME_BASE_DB, smoothstep(0.0, 1.0, p_in))
			if p_in >= 1.0:
				state = State.IDLE
				theme_player.volume_db = THEME_BASE_DB

		State.GAMEPLAY_FADEOUT:
			_t += step_dt
			var fp := clampf(_t / _fadeout_dur, 0.0, 1.0)
			var gain := pow(1.0 - smoothstep(0.0, 1.0, fp), 1.65)
			if not theme_player.playing or fp >= 1.0 or gain <= 0.0005:
				theme_player.volume_db = -80.0
				if theme_player.playing:
					theme_player.stop()
				state = State.DONE
			else:
				theme_player.volume_db = _fadeout_start_db + linear_to_db(gain)
