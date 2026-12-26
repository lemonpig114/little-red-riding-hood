extends Node
class_name SaveStore
## Mainline 3-slot save service for Little Red.
## Strictly isolated from standalone valley save (user://whiteflowers_v1.json)
## and from direct/dev scene launches.
##
## Features:
## - 3 independent journey slots (slot_1.json .. slot_3.json)
## - Envelope with schema_version, timestamp, and deterministic SHA-256 checksum
## - Atomic write (.tmp -> validate -> rotate previous verified primary to .bak -> replace)
## - Automatic corruption detection, unknown-future-version refusal, and backup recovery
## - Separate persistence of resume position, candle rest record, and boss-door retry record
## - Time-of-day waiting / revisiting rules that never overwrite rest records
## - Init write protection (is_restoring) so default spawn never clobbers a loaded save
## - Persistent narrative event flags (distinguishing wolf-in-bed vs real grandmother)

signal save_succeeded(slot_id: int, reason: String)
signal save_failed(slot_id: int, error_message: String)
signal slot_state_changed(slot_id: int)
signal event_unlocked(slot_id: int, event_name: String)

const GAME_ID := "little_red"
const SCHEMA_VERSION := 1
const SLOT_COUNT := 3
const DEFAULT_SAVE_ROOT := "user://saves/"

enum SlotStatus {
	EMPTY,
	VALID,
	RECOVERABLE_BACKUP,
	CORRUPT,
	UNSUPPORTED_VERSION,
}

const TIME_LABELS := {
	"morning": "清晨",
	"dusk": "黄昏",
	"night": "入夜",
}

var storage_root: String = DEFAULT_SAVE_ROOT
var active_slot: int = 0 # 0 = none / detached debug mode; 1..3 = formal mainline slot
var active_data: Dictionary = {}
var is_restoring: bool = false
var dev_isolated: bool = false
var pending_load_slot: int = 0
var pending_load_data: Dictionary = {}
var last_error: String = ""
var staged_entry_requested: bool = false
var prewarm_cache: Array[Resource] = []
var simulated_extra_load_sec: float = 0.0
var transition_profile: Dictionary = {}

var _session_active: bool = false
var _playtime_running: bool = false
var _force_write_fail_once: bool = false # Test hook for write-failure safety checks

static var _singleton: SaveStore = null


static func get_inst() -> SaveStore:
	if is_instance_valid(_singleton):
		return _singleton
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var existing := (ml as SceneTree).root.get_node_or_null("SaveManager")
		if existing is SaveStore:
			_singleton = existing
			return _singleton
		var created := SaveStore.new()
		created.name = "SaveManager"
		(ml as SceneTree).root.add_child(created)
		_singleton = created
		return _singleton
	return null


func _ready() -> void:
	_singleton = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_cmdline_args()
	_ensure_storage_dir()


func _process(dt: float) -> void:
	if _session_active and _playtime_running and not is_restoring and active_slot > 0 and not dev_isolated:
		if not get_tree().paused and active_data.has("meta"):
			active_data["meta"]["playtime_seconds"] = float(active_data["meta"].get("playtime_seconds", 0.0)) + dt


func _parse_cmdline_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save-root="):
			var custom := arg.substr("--save-root=".length()).strip_edges()
			if not custom.is_empty():
				set_storage_root(custom)
		elif arg.begins_with("--simulate-load-delay="):
			simulated_extra_load_sec = maxf(0.0, float(arg.substr("--simulate-load-delay=".length())))
		elif arg in ["dawn-spur-blade", "test", "survey", "preview", "first"]:
			dev_isolated = true


func set_storage_root(path: String) -> void:
	var p := path.strip_edges().replace("\\", "/")
	if not p.ends_with("/"):
		p += "/"
	storage_root = p
	_ensure_storage_dir()


func _abs_root() -> String:
	if storage_root.begins_with("user://") or storage_root.begins_with("res://"):
		return ProjectSettings.globalize_path(storage_root)
	return storage_root


func _ensure_storage_dir() -> bool:
	var abs_dir := _abs_root()
	if abs_dir.ends_with("/"):
		abs_dir = abs_dir.left(abs_dir.length() - 1)
	var err := DirAccess.make_dir_recursive_absolute(abs_dir)
	return err == OK or DirAccess.dir_exists_absolute(abs_dir)


func slot_path(slot_id: int) -> String:
	return _abs_root() + "slot_%d.json" % slot_id


func backup_path(slot_id: int) -> String:
	return _abs_root() + "slot_%d.json.bak" % slot_id


func temp_path(slot_id: int) -> String:
	return _abs_root() + "slot_%d.json.tmp" % slot_id


func index_path() -> String:
	return _abs_root() + "index.json"


func is_formal_session() -> bool:
	return _session_active and active_slot >= 1 and active_slot <= SLOT_COUNT and not dev_isolated


func set_playtime_running(running: bool) -> void:
	_playtime_running = running


func detach_for_dev_test() -> void:
	dev_isolated = true
	_playtime_running = false


func clear_session() -> void:
	_session_active = false
	_playtime_running = false
	active_slot = 0
	active_data = {}
	pending_load_slot = 0
	pending_load_data = {}
	is_restoring = false
	staged_entry_requested = false


func consume_staged_entry_requested() -> bool:
	var v := staged_entry_requested
	staged_entry_requested = false
	return v


func clear_prewarm_cache() -> void:
	prewarm_cache.clear()


static func create_default_data(slot_id: int) -> Dictionary:
	var now_unix := int(Time.get_unix_time_from_system())
	var now_iso := Time.get_datetime_string_from_system(false, true)
	return {
		"meta": {
			"slot_id": slot_id,
			"created_at_unix": now_unix,
			"updated_at_unix": now_unix,
			"updated_at_iso": now_iso,
			"playtime_seconds": 0.0,
			"location_name": "家门口",
			"time_of_day": "morning",
			"time_of_day_label": "清晨",
			"chapter": "act1_dawn",
			"summary_note": "",
		},
		"world": {
			"time_of_day": "morning",
			"unlocked_times": ["morning"],
			"is_revisiting_time": false,
		},
		"resume": {
			"scene": "res://opening/dawn.tscn",
			"area_mode": "road",
			"location_name": "家门口",
			"time_of_day": "morning",
			"position": [0.0, -1.0],
			"facing": 1,
			"valley_room": 0,
			"valley_via": -1,
			"valley_position": [0.0, 0.0],
			"valley_facing": 1,
		},
		"rest": {
			"has_rest": false,
			"scene": "res://opening/dawn.tscn",
			"area_mode": "grove",
			"room_id": 0,
			"location_name": "白花幽林 · 荆棘缺口",
			"time_of_day": "dusk",
			"position": [723.0, 0.0],
			"facing": 1,
		},
		"boss_retry": {
			"active": false,
			"boss_id": "",
			"scene": "",
			"room_id": -1,
			"location_name": "",
			"time_of_day": "dusk",
			"position": [0.0, 0.0],
			"facing": 1,
		},
		"opening": {
			"furthest": 0.0,
			"time": 0.0,
			"cue": -1,
			"cue_age": 0.0,
			"returned": false,
			"stranger": {
				"done": false,
				"sniffed": false,
				"sniff": 0.0,
				"progress": 0.0,
				"meeting": false,
			},
			"fork": {
				"line": -1,
				"age": 0.0,
				"flight": -1.0,
				"passed": false,
				"departed": false,
				"pickup_pending": false,
				"voice": -1.0,
			},
			"flowers_taken": [false, false, false, false],
			"gate": {
				"bird_flown": false,
				"visited": false,
				"narration_done": false,
			},
			"second_morning": {
				"active": false,
				"wake": 0.0,
				"encounter": -1.0,
				"chase": -1.0,
				"spotted": -1.0,
				"jumping": false,
				"leaving_trees": false,
				"trail": -1.0,
				"missed": -1.0,
				"at_thorn": false,
				"drawn": false,
				"running": false,
			},
			"spur": {
				"visits": 0,
				"cut": false,
			},
		},
		"valley": {
			"at": 0,
			"via": -1,
			"rest": 0,
			"seen": [],
			"taken": [],
			"cleared": [],
			"open": [],
			"cut": false,
			"dry": false,
			"wind": false,
			"pin": "",
			"hp": 4,
			"charge": 0,
			"guard": false,
		},
		"progress": {
			"items": ["cake", "wine"],
			"abilities": [],
			"defeated_bosses": [],
			"shortcuts": [],
			"events": {
				"met_wolf_disguised_as_grandmother": false,
				"first_watch_rewind": false,
				"met_real_grandmother": false,
			},
			"chapters": {
				"manor": {},
				"slumbering_lake": {},
				"vesper_village": {},
				"silent_corridor": {},
				"final_slope": {},
			},
		},
	}


# Deterministic canonical JSON serializer so int vs float JSON roundtrips always yield identical hashes.
static func _canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true" if bool(value) else "false"
		TYPE_INT:
			return str(int(value))
		TYPE_FLOAT:
			var f := float(value)
			if is_nan(f) or is_inf(f):
				return "0"
			if absf(f) < 1e12 and is_equal_approx(f, round(f)):
				return str(int(round(f)))
			return "%.4f" % f
		TYPE_STRING, TYPE_STRING_NAME:
			return JSON.stringify(str(value))
		TYPE_ARRAY:
			var arr: Array = value
			var parts: PackedStringArray = []
			for item in arr:
				parts.append(_canonical_json(item))
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var d: Dictionary = value
			var keys := d.keys()
			keys.sort_custom(func(a, b): return str(a) < str(b))
			var parts: PackedStringArray = []
			for k in keys:
				parts.append(JSON.stringify(str(k)) + ":" + _canonical_json(d[k]))
			return "{" + ",".join(parts) + "}"
		_:
			return JSON.stringify(str(value))


static func compute_checksum(data: Dictionary) -> String:
	return _canonical_json(data).sha256_text()


# Deep-merge defaults for forward/backward compatibility on optional missing keys
# while never silently repairing broken core section types.
static func _backfill_defaults(target: Dictionary, defaults: Dictionary) -> Dictionary:
	var out := target.duplicate(true)
	for k in defaults.keys():
		if not out.has(k):
			out[k] = defaults[k].duplicate(true) if (defaults[k] is Dictionary or defaults[k] is Array) else defaults[k]
		elif defaults[k] is Dictionary and out[k] is Dictionary:
			out[k] = _backfill_defaults(out[k], defaults[k])
	return out


static func _normalize_loaded_data(raw_data: Dictionary, slot_id: int) -> Dictionary:
	var defaults := create_default_data(slot_id)
	var data := _backfill_defaults(raw_data, defaults)
	data["meta"]["slot_id"] = slot_id
	# Coerce valley integer ID arrays
	var v: Dictionary = data["valley"]
	for key in ["seen", "taken", "cleared", "open"]:
		var arr: Array = []
		if v.get(key) is Array:
			for item in v[key]:
				arr.append(int(item))
		v[key] = arr
	v["at"] = int(v.get("at", 0))
	v["via"] = int(v.get("via", -1))
	v["rest"] = int(v.get("rest", 0))
	v["hp"] = maxi(1, int(v.get("hp", 4)))
	# Coerce flowers_taken length 4
	var flowers: Array = []
	var src_f: Variant = data["opening"].get("flowers_taken", [])
	for i in 4:
		flowers.append(bool(src_f[i]) if (src_f is Array and i < src_f.size()) else false)
	data["opening"]["flowers_taken"] = flowers
	# Ensure resume / rest numeric fields
	data["resume"]["facing"] = -1 if int(data["resume"].get("facing", 1)) < 0 else 1
	data["resume"]["valley_room"] = int(data["resume"].get("valley_room", 0))
	data["resume"]["valley_via"] = int(data["resume"].get("valley_via", -1))
	data["rest"]["room_id"] = int(data["rest"].get("room_id", 0))
	data["boss_retry"]["room_id"] = int(data["boss_retry"].get("room_id", -1))
	var tod := str(data["meta"].get("time_of_day", data["world"].get("time_of_day", "morning")))
	data["meta"]["time_of_day"] = tod
	data["meta"]["time_of_day_label"] = TIME_LABELS.get(tod, "清晨")
	return data


func _validate_file(abs_path: String, expected_slot: int) -> Dictionary:
	if not FileAccess.file_exists(abs_path):
		return {"ok": false, "status": SlotStatus.EMPTY, "error": "存档不存在"}
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "无法读取存档文件"}
	var text := f.get_as_text()
	f.close()
	if text.strip_edges().is_empty():
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "存档文件为空"}
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "存档 JSON 结构已损坏"}
	var env: Dictionary = json.data
	if str(env.get("game_id", "")) != GAME_ID:
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "非本游戏存档文件"}
	if not env.has("schema_version") or not (env["schema_version"] is int or env["schema_version"] is float):
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "缺少版本号"}
	var ver := int(env["schema_version"])
	if ver > SCHEMA_VERSION:
		return {
			"ok": false,
			"status": SlotStatus.UNSUPPORTED_VERSION,
			"version": ver,
			"error": "存档版本过高 (v%d > v%d)，请更新游戏后再读取" % [ver, SCHEMA_VERSION],
		}
	if ver < 1:
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "无效的存档版本号"}
	if not env.has("data") or not (env["data"] is Dictionary):
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "缺少核心存档数据"}
	var raw_data: Dictionary = env["data"]
	# Verify checksum
	var stored_sum := str(env.get("checksum", ""))
	var calc_sum := compute_checksum(raw_data)
	if stored_sum.is_empty() or stored_sum != calc_sum:
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "存档校验和不一致（文件已损坏）"}
	# Verify required core sections exist and have valid types
	for section in ["meta", "resume", "opening", "valley", "progress"]:
		if not raw_data.has(section) or not (raw_data[section] is Dictionary):
			return {"ok": false, "status": SlotStatus.CORRUPT, "error": "缺少必要段落: %s" % section}
	var res_sec: Dictionary = raw_data["resume"]
	if str(res_sec.get("scene", "")).is_empty():
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "缺少续玩场景路径"}
	if not (res_sec.get("position") is Array) or (res_sec["position"] as Array).size() < 2:
		return {"ok": false, "status": SlotStatus.CORRUPT, "error": "缺少续玩坐标"}
	var normalized := _normalize_loaded_data(raw_data, expected_slot)
	return {
		"ok": true,
		"status": SlotStatus.VALID,
		"version": ver,
		"saved_at_unix": int(env.get("saved_at_unix", normalized["meta"].get("updated_at_unix", 0))),
		"saved_at_iso": str(env.get("saved_at_iso", normalized["meta"].get("updated_at_iso", ""))),
		"data": normalized,
	}


func inspect_slot(slot_id: int) -> Dictionary:
	if slot_id < 1 or slot_id > SLOT_COUNT:
		return {"slot_id": slot_id, "status": SlotStatus.CORRUPT, "error": "无效槽位"}
	var primary := _validate_file(slot_path(slot_id), slot_id)
	if primary.ok:
		return _build_slot_summary(slot_id, SlotStatus.VALID, primary.data, false, "")
	var primary_status: int = int(primary.status)
	var primary_err: String = str(primary.error)
	if primary_status == SlotStatus.UNSUPPORTED_VERSION:
		return {
			"slot_id": slot_id,
			"status": SlotStatus.UNSUPPORTED_VERSION,
			"can_load": false,
			"has_backup": false,
			"error": primary_err,
			"met_real_grandmother": false,
			"data": {},
		}
	# Check backup whenever primary is missing or corrupt
	var bak := _validate_file(backup_path(slot_id), slot_id)
	if bak.ok:
		var summary := _build_slot_summary(slot_id, SlotStatus.RECOVERABLE_BACKUP, bak.data, true, primary_err)
		summary["primary_missing"] = (primary_status == SlotStatus.EMPTY)
		return summary
	if primary_status == SlotStatus.EMPTY:
		return {
			"slot_id": slot_id,
			"status": SlotStatus.EMPTY,
			"can_load": false,
			"has_backup": false,
			"error": "",
			"met_real_grandmother": false,
			"data": {},
		}
	return {
		"slot_id": slot_id,
		"status": SlotStatus.CORRUPT,
		"can_load": false,
		"has_backup": false,
		"error": primary_err,
		"met_real_grandmother": false,
		"data": {},
	}


func _build_slot_summary(slot_id: int, status: int, data: Dictionary, from_backup: bool, err_msg: String) -> Dictionary:
	var meta: Dictionary = data.get("meta", {})
	var resume: Dictionary = data.get("resume", {})
	var rest: Dictionary = data.get("rest", {})
	var events: Dictionary = data.get("progress", {}).get("events", {})
	var tod := str(resume.get("time_of_day", meta.get("time_of_day", "morning")))
	var loc := str(resume.get("location_name", meta.get("location_name", "家门口")))
	return {
		"slot_id": slot_id,
		"status": status,
		"can_load": true,
		"has_backup": from_backup,
		"error": err_msg,
		"location_name": loc,
		"time_of_day": tod,
		"time_of_day_label": TIME_LABELS.get(tod, "清晨"),
		"rest_location_name": str(rest.get("location_name", "")) if bool(rest.get("has_rest", false)) else "",
		"rest_time_of_day_label": TIME_LABELS.get(str(rest.get("time_of_day", "dusk")), "黄昏") if bool(rest.get("has_rest", false)) else "",
		"playtime_seconds": float(meta.get("playtime_seconds", 0.0)),
		"updated_at_unix": int(meta.get("updated_at_unix", 0)),
		"updated_at_iso": str(meta.get("updated_at_iso", "")),
		"met_real_grandmother": bool(events.get("met_real_grandmother", false)),
		"data": data,
	}


func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOT_COUNT + 1):
		out.append(inspect_slot(i))
	return out


func has_any_valid_save() -> bool:
	return get_most_recent_valid_slot() > 0


func has_any_occupied_or_corrupt_slot() -> bool:
	for s in list_slots():
		if int(s.status) != SlotStatus.EMPTY:
			return true
	return false


func get_first_empty_slot() -> int:
	for i in range(1, SLOT_COUNT + 1):
		if int(inspect_slot(i).status) == SlotStatus.EMPTY:
			return i
	return 0


func get_most_recent_valid_slot() -> int:
	var best_slot := 0
	var best_time := -1
	var indexed_last := _read_last_played_slot()
	for s in list_slots():
		var st := int(s.status)
		if st == SlotStatus.VALID:
			var ts := int(s.get("updated_at_unix", 0))
			if ts > best_time or (ts == best_time and int(s.slot_id) == indexed_last):
				best_time = ts
				best_slot = int(s.slot_id)
	# If no primary valid save exists, check recoverable backup slots
	if best_slot == 0:
		for s in list_slots():
			if int(s.status) == SlotStatus.RECOVERABLE_BACKUP:
				var ts := int(s.get("updated_at_unix", 0))
				if ts > best_time:
					best_time = ts
					best_slot = int(s.slot_id)
	return best_slot


func should_show_title_basket(slot_id: int) -> bool:
	if slot_id < 1 or slot_id > SLOT_COUNT:
		return false
	var info := inspect_slot(slot_id)
	if not bool(info.get("can_load", false)):
		return false
	return bool(info.get("met_real_grandmother", false))


func start_new_journey(slot_id: int) -> Dictionary:
	if slot_id < 1 or slot_id > SLOT_COUNT:
		return {"ok": false, "error": "无效存档槽位"}
	var fresh := create_default_data(slot_id)
	var write_res := _write_slot_atomic(slot_id, fresh, true)
	if not write_res.ok:
		return write_res
	active_slot = slot_id
	active_data = fresh.duplicate(true)
	pending_load_slot = slot_id
	pending_load_data = fresh.duplicate(true)
	dev_isolated = false
	_session_active = true
	_playtime_running = false
	slot_state_changed.emit(slot_id)
	return {"ok": true, "slot_id": slot_id, "data": active_data}


func load_journey(slot_id: int, allow_backup_recovery: bool = true) -> Dictionary:
	if slot_id < 1 or slot_id > SLOT_COUNT:
		return {"ok": false, "error": "无效存档槽位"}
	var info := inspect_slot(slot_id)
	var status := int(info.status)
	if status == SlotStatus.EMPTY:
		last_error = "该槽位为空"
		return {"ok": false, "error": last_error, "status": status}
	if status == SlotStatus.UNSUPPORTED_VERSION:
		last_error = str(info.error)
		return {"ok": false, "error": last_error, "status": status}
	if status == SlotStatus.CORRUPT:
		last_error = str(info.error)
		return {"ok": false, "error": last_error, "status": status}
	if status == SlotStatus.RECOVERABLE_BACKUP:
		if not allow_backup_recovery:
			last_error = "主存档损坏，需从备份恢复"
			return {"ok": false, "error": last_error, "status": status}
		var rec := recover_slot_from_backup(slot_id)
		if not rec.ok:
			return rec
		info = inspect_slot(slot_id)
	var data: Dictionary = (info.data as Dictionary).duplicate(true)
	active_slot = slot_id
	active_data = data
	pending_load_slot = slot_id
	pending_load_data = data.duplicate(true)
	dev_isolated = false
	_session_active = true
	_playtime_running = false
	_write_index(slot_id)
	return {"ok": true, "slot_id": slot_id, "data": data, "recovered_from_backup": status == SlotStatus.RECOVERABLE_BACKUP}


func recover_slot_from_backup(slot_id: int) -> Dictionary:
	var bak_check := _validate_file(backup_path(slot_id), slot_id)
	if not bak_check.ok:
		last_error = "备份存档无效或不存在"
		return {"ok": false, "error": last_error}
	# Preserve corrupt primary file as .corrupt for inspection instead of silently losing evidence
	var p := slot_path(slot_id)
	if FileAccess.file_exists(p):
		var corrupt_dst := p + ".corrupt"
		if FileAccess.file_exists(corrupt_dst):
			DirAccess.remove_absolute(corrupt_dst)
		DirAccess.rename_absolute(p, corrupt_dst)
	var write_res := _write_slot_atomic(slot_id, bak_check.data, false)
	if write_res.ok:
		slot_state_changed.emit(slot_id)
	return write_res


func consume_pending_load() -> Dictionary:
	if pending_load_slot <= 0 or pending_load_data.is_empty():
		return {}
	var out := pending_load_data.duplicate(true)
	pending_load_slot = 0
	pending_load_data = {}
	return out


func save_active(reason: String = "auto") -> Dictionary:
	if is_restoring:
		return {"ok": false, "skipped": true, "error": "正在读档初始化，跳过写入"}
	if not is_formal_session():
		return {"ok": false, "skipped": true, "error": "当前处于调试/隔离模式，不写入正式存档"}
	if active_data.is_empty():
		return {"ok": false, "error": "无有效存档数据"}
	var now_unix := int(Time.get_unix_time_from_system())
	var now_iso := Time.get_datetime_string_from_system(false, true)
	active_data["meta"]["slot_id"] = active_slot
	active_data["meta"]["updated_at_unix"] = now_unix
	active_data["meta"]["updated_at_iso"] = now_iso
	var tod := str(active_data["resume"].get("time_of_day", active_data["world"].get("time_of_day", "morning")))
	active_data["meta"]["time_of_day"] = tod
	active_data["meta"]["time_of_day_label"] = TIME_LABELS.get(tod, "清晨")
	active_data["meta"]["location_name"] = str(active_data["resume"].get("location_name", active_data["meta"].get("location_name", "家门口")))
	var res := _write_slot_atomic(active_slot, active_data, false)
	if res.ok:
		save_succeeded.emit(active_slot, reason)
		slot_state_changed.emit(active_slot)
	else:
		last_error = str(res.get("error", "存档写入失败"))
		save_failed.emit(active_slot, last_error)
	return res


func _write_slot_atomic(slot_id: int, data: Dictionary, is_new_overwrite: bool) -> Dictionary:
	if not _ensure_storage_dir():
		return {"ok": false, "error": "无法创建存档目录"}
	if _force_write_fail_once:
		_force_write_fail_once = false
		return {"ok": false, "error": "模拟写入失败（原存档已保留）"}
	var normalized := _normalize_loaded_data(data, slot_id)
	var now_unix := int(normalized["meta"].get("updated_at_unix", int(Time.get_unix_time_from_system())))
	var now_iso := str(normalized["meta"].get("updated_at_iso", Time.get_datetime_string_from_system(false, true)))
	var envelope := {
		"game_id": GAME_ID,
		"schema_version": SCHEMA_VERSION,
		"slot_id": slot_id,
		"saved_at_unix": now_unix,
		"saved_at_iso": now_iso,
		"checksum": compute_checksum(normalized),
		"data": normalized,
	}
	var payload_str := JSON.stringify(envelope, "  ", true)
	var tmp := temp_path(slot_id)
	var primary := slot_path(slot_id)
	var bak := backup_path(slot_id)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "无法创建临时存档文件"}
	f.store_string(payload_str)
	f.flush()
	f.close()
	# Validate temporary file before touching primary or backup
	var check := _validate_file(tmp, slot_id)
	if not check.ok:
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "error": "临时存档校验失败: %s" % str(check.error)}
	# Rotate previous verified primary to backup (on fresh new-game overwrite, also clear stale backup if primary wasn't valid)
	if FileAccess.file_exists(primary):
		var old_check := _validate_file(primary, slot_id)
		if old_check.ok and not is_new_overwrite:
			var bak_tmp := bak + ".tmp"
			var copy_err := DirAccess.copy_absolute(primary, bak_tmp)
			if copy_err == OK:
				if FileAccess.file_exists(bak):
					DirAccess.remove_absolute(bak)
				DirAccess.rename_absolute(bak_tmp, bak)
		elif is_new_overwrite:
			# Starting a brand-new journey in an overwritten slot should not resurrect the deleted journey as backup
			if FileAccess.file_exists(bak):
				DirAccess.remove_absolute(bak)
	# Replace primary with validated temp
	var replace_err := DirAccess.rename_absolute(tmp, primary)
	if replace_err != OK:
		# Windows cannot rename over an existing file directly; backup already holds previous valid version
		if FileAccess.file_exists(primary):
			DirAccess.remove_absolute(primary)
		replace_err = DirAccess.rename_absolute(tmp, primary)
		if replace_err != OK:
			DirAccess.remove_absolute(tmp)
			# Attempt restore from backup if primary vanished
			if not FileAccess.file_exists(primary) and FileAccess.file_exists(bak):
				DirAccess.copy_absolute(bak, primary)
			return {"ok": false, "error": "替换存档文件失败 (code %d)" % replace_err}
	var final_check := _validate_file(primary, slot_id)
	if not final_check.ok:
		return {"ok": false, "error": "落盘后复检失败"}
	_write_index(slot_id)
	return {"ok": true, "slot_id": slot_id, "path": primary}


func _write_index(last_slot: int) -> void:
	var idx_data := {
		"game_id": GAME_ID,
		"schema_version": SCHEMA_VERSION,
		"last_played_slot": last_slot,
		"updated_at_unix": int(Time.get_unix_time_from_system()),
	}
	var tmp := index_path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(idx_data, "  ", true))
	f.flush()
	f.close()
	var dst := index_path()
	if DirAccess.rename_absolute(tmp, dst) != OK:
		if FileAccess.file_exists(dst):
			DirAccess.remove_absolute(dst)
		DirAccess.rename_absolute(tmp, dst)


func _read_last_played_slot() -> int:
	var p := index_path()
	if not FileAccess.file_exists(p):
		return 0
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if parsed is Dictionary:
		return clampi(int(parsed.get("last_played_slot", 0)), 0, SLOT_COUNT)
	return 0


# ---------------------------------------------------------------------------
# Gameplay Domain Rules (Candle Rest / Time Wait & Revisit / Death / Boss Retry / Events)
# ---------------------------------------------------------------------------

## Rest at a candle: restores status and updates rest record to current location & active time-of-day.
func rest_at_candle(room_id: int, location_name: String, pos: Vector2, facing: int = 1, area_mode: String = "grove", scene_path: String = "res://opening/dawn.tscn", preserve_time: bool = false) -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	var current_tod := str(active_data["world"].get("time_of_day", "dusk"))
	if not preserve_time and current_tod == "morning":
		current_tod = "dusk"
		active_data["world"]["time_of_day"] = "dusk"
	if not preserve_time and "dusk" not in active_data["world"]["unlocked_times"]:
		active_data["world"]["unlocked_times"].append("dusk")
	active_data["world"]["is_revisiting_time"] = false
	active_data["rest"] = {
		"has_rest": true,
		"scene": scene_path,
		"area_mode": area_mode,
		"room_id": room_id,
		"location_name": location_name,
		"time_of_day": current_tod,
		"position": [pos.x, pos.y],
		"facing": -1 if facing < 0 else 1,
	}
	active_data["valley"]["rest"] = room_id
	active_data["resume"]["time_of_day"] = current_tod
	active_data["resume"]["location_name"] = location_name
	return save_active("candle_rest")


## Wait until next unlocked time-of-day (e.g. dusk -> night). Does NOT overwrite rest record.
func wait_to_time_of_day(target_time: String) -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	if not TIME_LABELS.has(target_time):
		return {"ok": false, "error": "未知时段"}
	if target_time not in active_data["world"]["unlocked_times"]:
		active_data["world"]["unlocked_times"].append(target_time)
	active_data["world"]["time_of_day"] = target_time
	active_data["world"]["is_revisiting_time"] = false
	active_data["resume"]["time_of_day"] = target_time
	active_data["meta"]["time_of_day"] = target_time
	active_data["meta"]["time_of_day_label"] = TIME_LABELS[target_time]
	return save_active("wait_time")


## Revisit an earlier time-of-day at a candle. Free, unlimited, and NEVER overwrites rest record.
func revisit_time_of_day(target_time: String) -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	if not TIME_LABELS.has(target_time):
		return {"ok": false, "error": "未知时段"}
	active_data["world"]["time_of_day"] = target_time
	active_data["world"]["is_revisiting_time"] = true
	active_data["resume"]["time_of_day"] = target_time
	active_data["meta"]["time_of_day"] = target_time
	active_data["meta"]["time_of_day_label"] = TIME_LABELS[target_time]
	return save_active("revisit_time")


## Enter a boss fight: creates temporary door retry record without touching the exploration rest record.
func enter_boss_challenge(boss_id: String, room_id: int, location_name: String, door_pos: Vector2, facing: int = 1, scene_path: String = "res://opening/dawn.tscn") -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	var cur_tod := str(active_data["world"].get("time_of_day", "dusk"))
	active_data["boss_retry"] = {
		"active": true,
		"boss_id": boss_id,
		"scene": scene_path,
		"room_id": room_id,
		"location_name": location_name,
		"time_of_day": cur_tod,
		"position": [door_pos.x, door_pos.y],
		"facing": -1 if facing < 0 else 1,
	}
	return save_active("boss_enter")


## Leave boss challenge: clears temporary boss retry record and restores normal rest record.
func leave_boss_challenge() -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	active_data["boss_retry"]["active"] = false
	active_data["boss_retry"]["boss_id"] = ""
	return save_active("boss_leave")


## Defeat boss: records permanent boss defeat, clears temporary retry record, and saves.
func mark_boss_defeated(boss_id: String) -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	var list: Array = active_data["progress"]["defeated_bosses"]
	if boss_id not in list:
		list.append(boss_id)
	active_data["boss_retry"]["active"] = false
	active_data["boss_retry"]["boss_id"] = ""
	return save_active("boss_defeated")


## Resolve respawn target on death:
## - If inside an active boss challenge -> returns temporary boss_retry record (door + original time).
## - Otherwise -> rewinds to rest record's room & time-of-day (preserving collectibles, abilities, shortcuts, defeated bosses).
func resolve_death_respawn() -> Dictionary:
	if not is_formal_session():
		return {"mode": "rest", "room_id": 0, "time_of_day": "dusk"}
	active_data["resume"]["seated_at_bench"] = false
	var br: Dictionary = active_data.get("boss_retry", {})
	if bool(br.get("active", false)):
		var br_tod := str(br.get("time_of_day", "dusk"))
		active_data["world"]["time_of_day"] = br_tod
		active_data["resume"]["time_of_day"] = br_tod
		active_data["resume"]["valley_room"] = int(br.get("room_id", 0))
		active_data["resume"]["valley_position"] = br.get("position", [238.0, 0.0]).duplicate()
		save_active("boss_retry")
		return {
			"mode": "boss_retry",
			"boss_id": str(br.get("boss_id", "")),
			"room_id": int(br.get("room_id", 0)),
			"time_of_day": br_tod,
			"position": Vector2(float(br["position"][0]), float(br["position"][1])),
			"facing": int(br.get("facing", 1)),
			"location_name": str(br.get("location_name", "")),
		}
	var rest_rec: Dictionary = active_data.get("rest", {})
	var rest_room := int(rest_rec.get("room_id", active_data["valley"].get("rest", 0)))
	var rest_tod := str(rest_rec.get("time_of_day", "dusk"))
	active_data["world"]["time_of_day"] = rest_tod
	active_data["world"]["is_revisiting_time"] = false
	active_data["resume"]["time_of_day"] = rest_tod
	active_data["resume"]["valley_room"] = rest_room
	active_data["resume"]["location_name"] = str(rest_rec.get("location_name", "白花幽林 · 荆棘缺口"))
	active_data["valley"]["at"] = rest_room
	active_data["valley"]["via"] = -1
	save_active("death_rewind")
	return {
		"mode": "rest",
		"room_id": rest_room,
		"time_of_day": rest_tod,
		"position": Vector2(float(rest_rec["position"][0]), float(rest_rec["position"][1])),
		"facing": int(rest_rec.get("facing", 1)),
		"location_name": str(rest_rec.get("location_name", "白花幽林 · 荆棘缺口")),
	}


## Opening story special case: first bedside pocket-watch rewind.
## Handled separately from candle rest (never marks met_real_grandmother!).
func record_first_watch_rewind() -> Dictionary:
	if not is_formal_session():
		return {"ok": false, "skipped": true}
	var events: Dictionary = active_data["progress"]["events"]
	events["met_wolf_disguised_as_grandmother"] = true
	events["first_watch_rewind"] = true
	# Explicitly guarantee wolf-in-bed NEVER unlocks the real grandmother basket!
	active_data["opening"]["returned"] = true
	return save_active("first_watch_rewind")


## Persistent narrative event API.
## Use unlock_event("met_real_grandmother") when the real grandmother meeting occurs.
func unlock_event(event_name: String, slot_id: int = -1) -> Dictionary:
	if slot_id <= 0:
		if not is_formal_session():
			return {"ok": false, "error": "当前无活动正式存档槽"}
		active_data["progress"]["events"][event_name] = true
		var res := save_active("event:" + event_name)
		if res.ok:
			event_unlocked.emit(active_slot, event_name)
		return res
	# Explicit slot update (useful for isolated tests & cross-chapter hooks)
	var info := inspect_slot(slot_id)
	if not bool(info.get("can_load", false)):
		return {"ok": false, "error": "目标槽位无有效存档"}
	var d: Dictionary = (info.data as Dictionary).duplicate(true)
	d["progress"]["events"][event_name] = true
	d["meta"]["updated_at_unix"] = int(Time.get_unix_time_from_system())
	d["meta"]["updated_at_iso"] = Time.get_datetime_string_from_system(false, true)
	var wres := _write_slot_atomic(slot_id, d, false)
	if wres.ok:
		if active_slot == slot_id and not active_data.is_empty():
			active_data["progress"]["events"][event_name] = true
		event_unlocked.emit(slot_id, event_name)
		slot_state_changed.emit(slot_id)
	return wres


func unlock_met_real_grandmother(slot_id: int = -1) -> Dictionary:
	return unlock_event("met_real_grandmother", slot_id)


func has_event(event_name: String) -> bool:
	if active_data.is_empty():
		return false
	return bool(active_data.get("progress", {}).get("events", {}).get(event_name, false))


static func format_playtime(seconds: float) -> String:
	var total := maxi(0, int(floor(seconds)))
	var h := total / 3600
	var m := (total % 3600) / 60
	var s := total % 60
	if h > 0:
		return "%d:%02d:%02d" % [h, m, s]
	return "%02d:%02d" % [m, s]


static func format_save_time(iso: String) -> String:
	if iso.is_empty():
		return "--"
	# "2026-12-23T23:15:04" -> "2026-12-23 23:15"
	var clean := iso.replace("T", " ")
	if clean.length() >= 16:
		return clean.left(16)
	return clean
