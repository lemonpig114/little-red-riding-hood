extends Node
class_name SFXManager

## 多层暗黑动作音效管理器（支持真实 CC0 候选库实时逐一试听切换 + 原版 44.1kHz 物理合成兜底）
## - 剑呼啸声 (whoosh) 与 剑命中声 (hit) 完全分离
## - 独立弹刀金属声 (parry)、石砖脚步/落地 (footstep)、披风/冲刺 (dash)、墓室底噪 (ambience)
## - 内置暗沉暖色低通滤镜 + 轻微哥特石室混响 + 防爆音 Limiter，告别刺耳毛刺

const SAMPLE_RATE := 44100
const POOL_SIZE := 14
const MANIFEST_PATH := "res://assets/audio/candidates/manifest.json"
const SELECTION_SAVE_PATH := "res://assets/audio/sfx_selection.json"

const DARK_BUS_NAME := &"SFX_Dark"
const AMBIENCE_BUS_NAME := &"SFX_Ambience"

const CATEGORY_ORDER: Array[String] = [
	"whoosh",
	"hit",
	"parry",
	"footstep",
	"dash",
	"ambience",
]

static var _instance: Node = null
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _ambience_player: AudioStreamPlayer = null
var _rng := RandomNumberGenerator.new()

# 候选音效库：{ cat_id: { "title": String, "items": Array[Dictionary], "streams": Array[AudioStream] } }
var _banks: Dictionary = {}
# 当前各分类选中索引：0 = 原版程序合成(ambience 为关闭)；1..N = 对应真实候选；N+1 = 随机轮播池(非 ambience)
var _selected: Dictionary = {
	"whoosh": 1,
	"hit": 1,
	"parry": 1,
	"footstep": 1,
	"dash": 1,
	"ambience": 1,
}
var _last_random_pick: Dictionary = {}
var _dark_filter_enabled: bool = true
var _reverb_enabled: bool = true
var _dark_bus_idx: int = -1
var _ambience_bus_idx: int = -1


var combat_only := false

static func get_or_create(host: Node, effects_only := false) -> Node:
	if is_instance_valid(_instance):
		return _instance
	if host == null:
		return null
	var mgr: Node = new()
	mgr.set("combat_only", effects_only)
	mgr.name = "SFXManager"
	host.add_child(mgr)
	_instance = mgr
	return mgr


func _ready() -> void:
	_rng.randomize()
	_setup_audio_buses()
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = DARK_BUS_NAME if _dark_bus_idx >= 0 else &"Master"
		add_child(p)
		_players.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = AMBIENCE_BUS_NAME if _ambience_bus_idx >= 0 else &"Master"
	_ambience_player.volume_db = -16.5
	add_child(_ambience_player)

	_build_all_sounds()
	_load_candidate_banks()
	_load_saved_selection()
	if not combat_only:
		_apply_ambience_selection()


func _exit_tree() -> void:
	_ambience_player.stop()
	_ambience_player.stream = null
	for player in _players:
		player.stop()
		player.stream = null
	if _instance == self:
		_instance = null


func _setup_audio_buses() -> void:
	_dark_bus_idx = AudioServer.get_bus_index(DARK_BUS_NAME)
	if _dark_bus_idx < 0:
		_dark_bus_idx = AudioServer.bus_count
		AudioServer.add_bus(_dark_bus_idx)
		AudioServer.set_bus_name(_dark_bus_idx, DARK_BUS_NAME)
		AudioServer.set_bus_send(_dark_bus_idx, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")

		# Effect 0: 柔和暗沉低通滤镜（削掉 4.2kHz 以上尖锐刺耳毛刺）
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 4200.0
		lp.resonance = 0.55
		AudioServer.add_bus_effect(_dark_bus_idx, lp, 0)

		# Effect 1: 极克制哥特石室空间混响
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.36
		rev.damping = 0.76
		rev.spread = 0.65
		rev.wet = 0.085
		rev.dry = 0.96
		AudioServer.add_bus_effect(_dark_bus_idx, rev, 1)

		# Effect 2: 限幅防连斩爆音
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.threshold_db = -3.0
		AudioServer.add_bus_effect(_dark_bus_idx, lim, 2)

	_ambience_bus_idx = AudioServer.get_bus_index(AMBIENCE_BUS_NAME)
	if _ambience_bus_idx < 0:
		_ambience_bus_idx = AudioServer.bus_count
		AudioServer.add_bus(_ambience_bus_idx)
		AudioServer.set_bus_name(_ambience_bus_idx, AMBIENCE_BUS_NAME)
		AudioServer.set_bus_send(_ambience_bus_idx, &"Master")

	_sync_bus_effects()


func _sync_bus_effects() -> void:
	if _dark_bus_idx >= 0:
		if AudioServer.get_bus_effect_count(_dark_bus_idx) > 0:
			AudioServer.set_bus_effect_enabled(_dark_bus_idx, 0, _dark_filter_enabled)
		if AudioServer.get_bus_effect_count(_dark_bus_idx) > 1:
			AudioServer.set_bus_effect_enabled(_dark_bus_idx, 1, _reverb_enabled)


func _load_audio_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as AudioStream
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var low := res_path.to_lower()
	if low.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(abs_path)
	if low.ends_with(".ogg"):
		var ogg := AudioStreamOggVorbis.load_from_file(abs_path)
		if ogg != null:
			ogg.loop = true
		return ogg
	return null


func _load_candidate_banks() -> void:
	_banks.clear()
	var abs_manifest := ProjectSettings.globalize_path(MANIFEST_PATH)
	if not FileAccess.file_exists(abs_manifest):
		return
	var txt := FileAccess.get_file_as_string(abs_manifest)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var cats: Array = parsed.get("categories", [])
	for cat_v in cats:
		if typeof(cat_v) != TYPE_DICTIONARY:
			continue
		var cat: Dictionary = cat_v
		var cid: String = str(cat.get("id", ""))
		if cid.is_empty():
			continue
		var items_out: Array[Dictionary] = []
		var streams_out: Array[AudioStream] = []
		for item_v in cat.get("items", []):
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = item_v
			var res_p: String = str(item.get("res_path", ""))
			var st := _load_audio_stream(res_p)
			if st != null:
				if cid == "ambience" and st is AudioStreamOggVorbis:
					(st as AudioStreamOggVorbis).loop = true
				items_out.append(item)
				streams_out.append(st)
		_banks[cid] = {
			"title": str(cat.get("title", cid)),
			"items": items_out,
			"streams": streams_out,
		}
		if not streams_out.is_empty():
			if cid == "footstep":
				# 默认启用「石砖轮播 + 重落地」模式，也可逐一手动切 1..5 细听
				_selected[cid] = streams_out.size() + 1
			else:
				_selected[cid] = 1
		else:
			_selected[cid] = 0


func _load_saved_selection() -> void:
	var abs_p := ProjectSettings.globalize_path(SELECTION_SAVE_PATH)
	if not FileAccess.file_exists(abs_p):
		return
	var txt := FileAccess.get_file_as_string(abs_p)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	if data.has("dark_filter"):
		_dark_filter_enabled = bool(data["dark_filter"])
	if data.has("reverb"):
		_reverb_enabled = bool(data["reverb"])
	_sync_bus_effects()
	var sel: Variant = data.get("selected_index", {})
	var files: Dictionary = data.get("selected_file", {})
	if typeof(sel) == TYPE_DICTIONARY:
		for cid in CATEGORY_ORDER:
			if sel.has(cid):
				var max_idx := _get_max_index(cid)
				var saved_path := str(files.get(cid, ""))
				var index := clampi(int(sel[cid]), 0, max_idx)
				if saved_path == "RANDOM_POOL":
					index = max_idx
				elif _banks.has(cid) and saved_path.begins_with("res://"):
					var items: Array = _banks[cid].items
					for i in range(items.size()):
						if items[i].res_path == saved_path:
							index = i + 1
							break
				_selected[cid] = index


func _get_max_index(cat_id: String) -> int:
	if not _banks.has(cat_id):
		return 0
	var streams: Array = _banks[cat_id]["streams"]
	if streams.is_empty():
		return 0
	if cat_id == "ambience":
		return streams.size()
	return streams.size() + 1


func get_category_ids() -> Array[String]:
	return CATEGORY_ORDER.duplicate()


func get_category_title(cat_id: String) -> String:
	if _banks.has(cat_id):
		return str(_banks[cat_id]["title"])
	return cat_id


func get_current_label(cat_id: String) -> String:
	var idx: int = int(_selected.get(cat_id, 0))
	if not _banks.has(cat_id):
		return "0. 原版程序合成" if cat_id != "ambience" else "0. 关闭环境音"
	var items: Array = _banks[cat_id]["items"]
	if idx <= 0 or items.is_empty():
		return "0. 关闭环境音" if cat_id == "ambience" else "0. 原版程序合成"
	if idx <= items.size():
		return str(items[idx - 1].get("label", "#%d" % idx))
	if cat_id == "footstep":
		return "随机: 4步石砖轮播+重落地"
	return "随机: 全部候选防重复轮播"


func get_category_progress_text(cat_id: String) -> String:
	var idx: int = int(_selected.get(cat_id, 0))
	var max_idx := _get_max_index(cat_id)
	return "%d/%d" % [idx, max_idx]


func cycle_category(cat_id: String, step: int = 1, auto_preview: bool = true) -> String:
	var max_idx := _get_max_index(cat_id)
	if max_idx <= 0:
		return get_current_label(cat_id)
	var cur: int = int(_selected.get(cat_id, 0))
	var count := max_idx + 1
	var nxt := (cur + step) % count
	if nxt < 0:
		nxt += count
	_selected[cat_id] = nxt
	if cat_id == "ambience":
		_apply_ambience_selection()
	elif auto_preview:
		preview_category(cat_id)
	return get_current_label(cat_id)


func preview_category(cat_id: String) -> void:
	match cat_id:
		"whoosh":
			play("slash_1", -2.5, 0.02, 1.0)
		"hit":
			play("hit_light", -1.5, 0.02, 1.0)
		"parry":
			play("parry", -1.5, 0.02, 1.0)
		"footstep":
			play("land", -4.0, 0.02, 1.0)
		"dash":
			play("dash", -3.0, 0.02, 1.0)
		"ambience":
			_apply_ambience_selection()


func toggle_dark_filter() -> bool:
	_dark_filter_enabled = not _dark_filter_enabled
	_sync_bus_effects()
	return _dark_filter_enabled


func is_dark_filter_enabled() -> bool:
	return _dark_filter_enabled


func toggle_reverb() -> bool:
	_reverb_enabled = not _reverb_enabled
	_sync_bus_effects()
	return _reverb_enabled


func is_reverb_enabled() -> bool:
	return _reverb_enabled


func save_selection() -> Dictionary:
	var labels: Dictionary = {}
	var files: Dictionary = {}
	for cid in CATEGORY_ORDER:
		labels[cid] = get_current_label(cid)
		var idx: int = int(_selected.get(cid, 0))
		if _banks.has(cid):
			var items: Array = _banks[cid]["items"]
			if idx >= 1 and idx <= items.size():
				files[cid] = str(items[idx - 1].get("res_path", ""))
			elif idx > items.size():
				files[cid] = "RANDOM_POOL"
			else:
				files[cid] = "SYNTH_OR_OFF"
	var payload := {
		"selected_index": _selected.duplicate(),
		"selected_label": labels,
		"selected_file": files,
		"dark_filter": _dark_filter_enabled,
		"reverb": _reverb_enabled,
	}
	var abs_p := ProjectSettings.globalize_path(SELECTION_SAVE_PATH)
	var f := FileAccess.open(abs_p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
	print("[SFXManager] 已保存当前音效组合至 ", SELECTION_SAVE_PATH, " -> ", labels)
	return payload


func _apply_ambience_selection() -> void:
	if _ambience_player == null:
		return
	var idx: int = int(_selected.get("ambience", 0))
	if idx <= 0 or not _banks.has("ambience"):
		_ambience_player.stop()
		return
	var streams: Array = _banks["ambience"]["streams"]
	if idx > streams.size():
		_ambience_player.stop()
		return
	var st: AudioStream = streams[idx - 1]
	if _ambience_player.stream != st or not _ambience_player.playing:
		_ambience_player.stream = st
		_ambience_player.volume_db = -17.0 if idx == 1 else -15.5
		_ambience_player.play()


func _pick_bank_stream(cat_id: String, force_last_for_land: bool = false) -> AudioStream:
	if not _banks.has(cat_id):
		return null
	var streams: Array = _banks[cat_id]["streams"]
	if streams.is_empty():
		return null
	var idx: int = int(_selected.get(cat_id, 0))
	if idx <= 0:
		return null
	if idx <= streams.size():
		return streams[idx - 1]
	# 随机轮播模式（避免连续抽中同一条）
	if cat_id == "footstep":
		if force_last_for_land and streams.size() >= 5:
			return streams[4]
		var step_count := mini(4, streams.size())
		var prev_s: int = int(_last_random_pick.get(cat_id, -1))
		var pick_s := _rng.randi_range(0, step_count - 1)
		if step_count > 1 and pick_s == prev_s:
			pick_s = (pick_s + 1) % step_count
		_last_random_pick[cat_id] = pick_s
		return streams[pick_s]
	var prev: int = int(_last_random_pick.get(cat_id, -1))
	var pick := _rng.randi_range(0, streams.size() - 1)
	if streams.size() > 1 and pick == prev:
		pick = (pick + 1 + _rng.randi_range(0, streams.size() - 2)) % streams.size()
	_last_random_pick[cat_id] = pick
	return streams[pick]


func _play_stream(stream: AudioStream, volume_db: float, pitch_jitter: float, base_pitch: float) -> void:
	if stream == null or _players.is_empty():
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(base_pitch + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.35)
	p.play()


func play(sfx_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.07, base_pitch: float = 1.0) -> void:
	# 1. 剑呼啸声 (与命中声彻底分离)
	if sfx_name == "slash_1" or sfx_name == "slash_2" or sfx_name == "dash_slash" or sfx_name == "heavy_slash":
		var st := _pick_bank_stream("whoosh")
		if st != null:
			var p_mult := 1.0
			var v_off := -1.5
			if sfx_name == "slash_2":
				p_mult = 1.05
			elif sfx_name == "dash_slash":
				p_mult = 1.12
				v_off = -0.5
			elif sfx_name == "heavy_slash":
				p_mult = 0.78
				v_off = 0.0
				# 重斩叠一层极低沉重锤空气推力
				if _streams.has("sub_boom"):
					_play_stream(_streams["sub_boom"], volume_db - 8.0, 0.03, 0.92)
			_play_stream(st, volume_db + v_off, pitch_jitter, base_pitch * p_mult)
			return

	# 2. 剑命中声 (仅命中时触发，轻/重/击杀分层递进)
	if sfx_name == "hit_light" or sfx_name == "hit_heavy" or sfx_name == "hit_kill":
		var st := _pick_bank_stream("hit")
		if st != null:
			var kill := sfx_name == "hit_kill"
			var heavy := sfx_name == "hit_heavy" or kill
			var pitch := 0.91 if kill else (0.955 if heavy else 1.0)
			_play_stream(st, volume_db, pitch_jitter * 0.66, base_pitch * pitch)
			if heavy:
				var layer: AudioStream = _streams["sub_kill_tail" if kill else "sub_boom"]
				_play_stream(layer, volume_db - 5.4, 0.025, 0.96)
				_play_stream(_streams["steel_tail"], volume_db - (6.2 if kill else 9.0), 0.025, pitch)
			return

	# 3. 弹刀声 (独立金属弹反槽位)
	if sfx_name == "parry" or sfx_name == "hit_pogo":
		var st := _pick_bank_stream("parry")
		if st != null:
			_play_stream(st, volume_db + 0.5, pitch_jitter * 0.7, base_pitch)
			return
		sfx_name = "hit_pogo"

	# 4. 石砖脚步与落地
	if sfx_name == "footstep" or sfx_name == "land":
		var is_land := (sfx_name == "land")
		var st := _pick_bank_stream("footstep", is_land)
		if st != null:
			var p_mult := 0.82 if is_land else 1.02
			var v_off := 1.0 if is_land else -2.0
			_play_stream(st, volume_db + v_off, pitch_jitter, base_pitch * p_mult)
			return

	# 5. 冲刺与起跳（低沉披风/气浪）
	if sfx_name == "dash" or sfx_name == "jump":
		var st := _pick_bank_stream("dash")
		if st != null:
			if sfx_name == "jump" and st.resource_path.ends_with("07_velvet_rush.wav"):
				_play_stream(_streams["jump"], volume_db - 1.5, pitch_jitter, base_pitch)
				return
			var p_mult := 1.12 if sfx_name == "jump" else 0.96
			var v_off := -2.5 if sfx_name == "jump" else 0.5
			_play_stream(st, volume_db + v_off, pitch_jitter, base_pitch * p_mult)
			return

	# 回退：原版程序合成音效（含 charge_ready / respawn 以及选到 0 号时的全套原版对比）
	if _streams.has(sfx_name):
		_play_stream(_streams[sfx_name], volume_db, pitch_jitter, base_pitch)


func _build_all_sounds() -> void:
	_streams["slash_1"] = _synth_sword_slash(0.16, 2600.0, 520.0, 3150.0, 0.72)
	_streams["slash_2"] = _synth_sword_slash(0.16, 2950.0, 620.0, 3550.0, 0.76)
	_streams["dash_slash"] = _synth_sword_slash(0.21, 3900.0, 740.0, 4200.0, 0.92)
	_streams["heavy_slash"] = _synth_heavy_slash(0.34)
	_streams["hit_light"] = _synth_hit_impact(0.15, false)
	_streams["hit_heavy"] = _synth_hit_impact(0.26, true)
	_streams["hit_kill"] = _synth_kill_impact(0.48)
	_streams["hit_pogo"] = _synth_pogo_ping(0.17)
	_streams["charge_ready"] = _synth_charge_chime(0.28)
	_streams["dash"] = _synth_dash_whoosh(0.19)
	_streams["jump"] = _synth_jump_rustle(0.12)
	_streams["land"] = _synth_stone_thud(0.15, 118.0, 1.0)
	_streams["footstep"] = _synth_stone_thud(0.065, 155.0, 0.55)
	_streams["respawn"] = _synth_respawn_whisper(0.34)
	# 专门叠加在真实重斩/击杀底下的纯低频胸腔托底层（无高频刺耳声）
	_streams["steel_tail"] = _synth_steel_tail()
	_streams["sub_boom"] = _synth_sub_boom(0.22, 138.0, 36.0)
	_streams["sub_kill_tail"] = _synth_sub_kill_tail(0.46)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(roundf(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


# 短促的非整数倍泛音。起音延迟 12ms，给刃口瞬态留出空间。
func _synth_steel_tail() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(0.24 * SAMPLE_RATE))
	for i in range(samples.size()):
		var t := maxf(float(i) / SAMPLE_RATE - 0.012, 0.0)
		var attack := 1.0 - exp(-t * 950.0)
		var ring := 0.36 * sin(TAU * 1283.0 * t) * exp(-t * 24.0)
		ring += 0.28 * sin(TAU * 2185.0 * t) * exp(-t * 31.0)
		ring += 0.18 * sin(TAU * 3487.0 * t) * exp(-t * 46.0)
		samples[i] = ring * attack * (1.0 - smoothstep(0.17, 0.22, t))
	return _make_wav(samples)


func _synth_sub_boom(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var freq := lerpf(f0, f1, pow(p, 0.36))
		phase += TAU * freq / SAMPLE_RATE
		var env := sin(minf(p / 0.04, 1.0) * PI * 0.5) * exp(-t * 14.5)
		buf[i] = tanh(sin(phase) * env * 1.15)
	return _make_wav(buf)


func _synth_sub_kill_tail(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var freq := lerpf(135.0, 28.0, pow(p, 0.38))
		phase += TAU * freq / SAMPLE_RATE
		var boom := sin(phase) * exp(-t * 7.8) * 0.92
		var white := _rng.randf_range(-1.0, 1.0)
		var mf := lerpf(980.0, 210.0, p)
		var a := clampf(TAU * mf / (SAMPLE_RATE + TAU * mf), 0.004, 0.72)
		lp += a * (white - lp)
		var mist := lp * sin(minf(p / 0.16, 1.0) * PI * 0.5) * pow(1.0 - p, 1.45) * 0.42
		buf[i] = tanh((boom + mist) * 1.05)
	return _make_wav(buf)


func _synth_sword_slash(dur: float, f_start: float, f_end: float, ring_freq: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var hp_prev := 0.0
	var hp_out := 0.0
	var phase1 := 0.0
	var phase2 := 0.0
	var sub_phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)
		var cutoff := lerpf(f_start, f_end, pow(p, 0.62))
		var alpha_lp := clampf(TAU * cutoff / (SAMPLE_RATE + TAU * cutoff), 0.005, 0.92)
		lp += alpha_lp * (white - lp)
		var alpha_hp := 0.94
		hp_out = alpha_hp * (hp_out + lp - hp_prev)
		hp_prev = lp

		var env := sin(minf(p / 0.22, 1.0) * PI * 0.5) * pow(1.0 - p, 1.55)
		var ring_f := lerpf(ring_freq, ring_freq * 0.82, p)
		phase1 += TAU * ring_f / SAMPLE_RATE
		phase2 += TAU * (ring_f * 1.49) / SAMPLE_RATE
		var steel := (sin(phase1) * 0.65 + sin(phase2) * 0.35) * exp(-p * 7.5) * 0.16

		var sub_f := lerpf(210.0, 82.0, p)
		sub_phase += TAU * sub_f / SAMPLE_RATE
		var body := sin(sub_phase) * exp(-p * 5.2) * 0.26

		buf[i] = tanh((hp_out * 1.85 * env + steel + body * env) * gain * 1.35)
	return _make_wav(buf)


func _synth_heavy_slash(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var sub_phase := 0.0
	var ring_p1 := 0.0
	var ring_p2 := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)
		var cutoff := lerpf(3200.0, 340.0, pow(p, 0.55))
		var a := clampf(TAU * cutoff / (SAMPLE_RATE + TAU * cutoff), 0.004, 0.92)
		lp += a * (white - lp)

		var env := sin(minf(p / 0.12, 1.0) * PI * 0.5) * pow(1.0 - p, 1.35)
		var sub_f := lerpf(155.0, 44.0, pow(p, 0.5))
		sub_phase += TAU * sub_f / SAMPLE_RATE
		var boom := sin(sub_phase) * exp(-p * 3.8) * 0.58

		ring_p1 += TAU * lerpf(2100.0, 1520.0, p) / SAMPLE_RATE
		ring_p2 += TAU * lerpf(3320.0, 2400.0, p) / SAMPLE_RATE
		var shimmer := (sin(ring_p1) * 0.6 + sin(ring_p2) * 0.4) * exp(-p * 5.0) * 0.20

		buf[i] = tanh((lp * 2.1 * env + boom + shimmer) * 1.15)
	return _make_wav(buf)


func _synth_hit_impact(dur: float, is_heavy: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var sub_phase := 0.0
	var metallic_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)

		var snap := white * exp(-t * (320.0 if not is_heavy else 200.0)) * (1.12 if is_heavy else 0.96)
		var sub_f := lerpf(240.0 if not is_heavy else 195.0, 48.0 if not is_heavy else 34.0, pow(p, 0.32))
		sub_phase += TAU * sub_f / SAMPLE_RATE
		var punch := sin(sub_phase) * exp(-t * (24.0 if not is_heavy else 15.0)) * (1.02 if is_heavy else 0.84)
		var cut_f := lerpf(5200.0, 880.0, p)
		var a := clampf(TAU * cut_f / (SAMPLE_RATE + TAU * cut_f), 0.01, 0.92)
		lp += a * (white - lp)
		var slice := lp * exp(-t * (21.0 if not is_heavy else 13.0)) * 0.72
		metallic_p += TAU * (1860.0 if not is_heavy else 1320.0) / SAMPLE_RATE
		var ring := sin(metallic_p) * exp(-t * 34.0) * 0.20

		buf[i] = tanh((snap + punch + slice + ring) * (1.38 if is_heavy else 1.22))
	return _make_wav(buf)


func _synth_kill_impact(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var mist_lp := 0.0
	var sub_phase := 0.0
	var ring1 := 0.0
	var ring2 := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)

		var crack1 := white * exp(-t * 240.0) * 1.25
		var crack2 := white * exp(-maxf(t - 0.018, 0.0) * 160.0) * (0.75 if t >= 0.018 else 0.0)
		var sub_f := lerpf(165.0, 28.0, pow(p, 0.38))
		sub_phase += TAU * sub_f / SAMPLE_RATE
		var boom := sin(sub_phase) * exp(-t * 8.2) * 1.18
		var cut_f := lerpf(4200.0, 360.0, pow(p, 0.55))
		var a := clampf(TAU * cut_f / (SAMPLE_RATE + TAU * cut_f), 0.008, 0.92)
		lp += a * (white - lp)
		var tear := lp * exp(-t * 9.5) * 0.85

		var mist_f := lerpf(1800.0, 260.0, p)
		var ma := clampf(TAU * mist_f / (SAMPLE_RATE + TAU * mist_f), 0.004, 0.85)
		mist_lp += ma * (white - mist_lp)
		var mist_env := sin(minf(p / 0.18, 1.0) * PI * 0.5) * pow(1.0 - p, 1.25)
		var mist := mist_lp * mist_env * 0.52
		ring1 += TAU * lerpf(1180.0, 890.0, p) / SAMPLE_RATE
		ring2 += TAU * lerpf(1760.0, 1340.0, p) / SAMPLE_RATE
		var chime := (sin(ring1) * 0.58 + sin(ring2) * 0.42) * exp(-t * 10.5) * 0.24

		buf[i] = tanh((crack1 + crack2 + boom + tear + mist + chime) * 1.22)
	return _make_wav(buf)


func _synth_respawn_whisper(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var sub_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)
		var f := lerpf(280.0, 1450.0, pow(p, 0.7))
		var a := clampf(TAU * f / (SAMPLE_RATE + TAU * f), 0.004, 0.85)
		lp += a * (white - lp)
		var env := sin(p * PI)
		sub_p += TAU * lerpf(58.0, 132.0, p) / SAMPLE_RATE
		var hum := sin(sub_p) * env * 0.32
		buf[i] = tanh((lp * 1.15 * env + hum) * 0.72)
	return _make_wav(buf)


func _synth_pogo_ping(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	var sub_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		# 偏低沉不刺耳的冷铁弹刀原版合成兜底
		p1 += TAU * lerpf(980.0, 1120.0, p * 0.25) / SAMPLE_RATE
		p2 += TAU * lerpf(1920.0, 2100.0, p * 0.25) / SAMPLE_RATE
		sub_p += TAU * lerpf(210.0, 82.0, p) / SAMPLE_RATE
		var chime := (sin(p1) * 0.62 + sin(p2) * 0.38) * exp(-t * 20.0) * 0.45
		var thump := sin(sub_p) * exp(-t * 28.0) * 0.58
		var click := _rng.randf_range(-1.0, 1.0) * exp(-t * 290.0) * 0.38
		buf[i] = tanh((chime + thump + click) * 1.12)
	return _make_wav(buf)


func _synth_charge_chime(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		# 更低沉柔和的暗黑哥特剑鸣（降八度不刺耳）
		p1 += TAU * 440.0 / SAMPLE_RATE
		p2 += TAU * 660.0 / SAMPLE_RATE
		p3 += TAU * 1100.0 / SAMPLE_RATE
		var env := sin(minf(p / 0.08, 1.0) * PI * 0.5) * exp(-t * 10.0)
		buf[i] = (sin(p1) * 0.52 + sin(p2) * 0.34 + sin(p3) * 0.14) * env * 0.62
	return _make_wav(buf)


func _synth_dash_whoosh(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var sub_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)
		var f := lerpf(1550.0, 240.0, pow(p, 0.58))
		var a := clampf(TAU * f / (SAMPLE_RATE + TAU * f), 0.005, 0.88)
		lp += a * (white - lp)
		var env := sin(minf(p / 0.16, 1.0) * PI * 0.5) * pow(1.0 - p, 1.4)
		sub_p += TAU * lerpf(145.0, 58.0, p) / SAMPLE_RATE
		var air := sin(sub_p) * exp(-p * 4.5) * 0.28
		buf[i] = tanh((lp * 1.7 * env + air) * 0.92)
	return _make_wav(buf)


func _synth_jump_rustle(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var sub_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)
		var f := lerpf(620.0, 1450.0, p)
		var a := clampf(TAU * f / (SAMPLE_RATE + TAU * f), 0.005, 0.85)
		lp += a * (white - lp)
		var env := sin(p * PI) * (1.0 - p * 0.45)
		sub_p += TAU * lerpf(115.0, 200.0, p) / SAMPLE_RATE
		var lift := sin(sub_p) * exp(-p * 6.0) * 0.24
		buf[i] = (lp * 0.72 * env + lift) * 0.72
	return _make_wav(buf)


func _synth_stone_thud(dur: float, start_f: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var sub_p := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var white := _rng.randf_range(-1.0, 1.0)
		var grit_f := lerpf(1250.0, 280.0, p)
		var a := clampf(TAU * grit_f / (SAMPLE_RATE + TAU * grit_f), 0.01, 0.85)
		lp += a * (white - lp)
		var grit := lp * exp(-t * 58.0) * 0.44
		sub_p += TAU * lerpf(start_f, 42.0, pow(p, 0.4)) / SAMPLE_RATE
		var thud := sin(sub_p) * exp(-t * 34.0) * 0.68
		buf[i] = tanh((grit + thud) * gain)
	return _make_wav(buf)
