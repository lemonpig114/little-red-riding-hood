extends Node2D
class_name ValleySceneInteract

## Whiteflower Valley (Rooms 0 -> 1 -> 2) tactile scene interaction engine:
## - Surface-aware footsteps & landings (grass / earth / stone / wood) with real CC0 SFX & painterly debris
## - Sword airwave shockwaves (gust0..gust3) flattening & rebounding 2D wildflowers, meadow ivy & 3D flora
## - Play-plane cuttable flora (2D wildflowers + 3D Whiteflower Pass anemones/ferns) leaving real stubs + tumbling painted petals/blossoms/fronds
## - Play-plane solid strikes (enemies ALWAYS take priority; open ground/background never clangs!):
##     * Stone: restrained Hollow-Knight clang, bright sparks, micro-recoil, strictly-clipped carved granite scars
##     * Wood: warm dry timber chop, painted oak splinters/bark/leaves, 3D post/stump wobble, strictly-clipped carved wood scars
##     * Iron (bridge lantern): metallic bell ring, golden sparks, realistic away-from-blow pendulum swing & vertical chain jolt
## - Randomized scar positions + direction & scale driven by actual sword swing arc & force

const INTERACT_JSON := "res://valley/grove/whiteflower_interact.json"
const DEBRIS_ATLAS := preload("vfx/debris_atlas.png")
const SCARS_ATLAS := preload("vfx/scars_atlas.png")
const SCAR_2D_SHADER := preload("scar_2d.gdshader")
const DEBRIS_LIT_SHADER := preload("debris_lit.gdshader")
const DEBRIS_CELL := 256.0
const SCAR_CELL := 256.0

const MAX_GUSTS := 4
const MAX_SCARS_2D := 36
const MAX_PARTICLES := 140
const SFX_POOL_SIZE := 10

# Debris atlas (4 cols x 3 rows, 256x256 per cell):
#   Row 0: 0=anemone_petal_a, 1=anemone_petal_b, 2=anemone_blossom, 3=wildflower_star
#   Row 1: 4=fern_frond,      5=anemone_leaf,    6=oak_leaf,        7=grass_blade
#   Row 2: 8=wood_splinter,   9=wood_bark,      10=stone_chip,     11=stone_moss_chip
const D_PETAL_A := 0
const D_PETAL_B := 1
const D_ANEMONE_HEAD := 2
const D_STAR_HEAD := 3
const D_FERN_FROND := 4
const D_ANEMONE_LEAF := 5
const D_OAK_LEAF := 6
const D_GRASS_BLADE := 7
const D_WOOD_SPLINTER := 8
const D_WOOD_BARK := 9
const D_STONE_CHIP := 10
const D_STONE_MOSS := 11

const SFX_FILES := {
	"step_grass": ["step_grass_0.wav", "step_grass_1.wav", "step_grass_2.wav"],
	"step_earth": ["step_earth_0.wav", "step_earth_1.wav", "step_earth_2.wav"],
	"step_stone": ["step_stone_0.wav", "step_stone_1.wav", "step_stone_2.wav"],
	"step_wood": ["step_wood_0.wav", "step_wood_1.wav", "step_wood_2.wav"],
	"land_grass": ["land_grass.wav"],
	"land_earth": ["land_earth.wav"],
	"land_stone": ["land_stone.wav"],
	"land_wood": ["land_wood.wav"],
	"hit_stone": ["hit_stone_0.wav", "hit_stone_1.wav", "hit_stone_2.wav"],
	"hit_wood": ["hit_wood_0.wav", "hit_wood_1.wav", "hit_wood_2.wav"],
	"hit_iron": ["hit_iron_0.wav", "hit_iron_1.wav"],
	"cut_flora": ["cut_flora_0.wav", "cut_flora_1.wav", "cut_flora_2.wav"],
	"brush_flora": ["brush_flora.wav"],
}

var game
var portal
var rng := RandomNumberGenerator.new()

var _sfx_banks: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _last_pick: Dictionary = {}

# Active shader gusts: each is {pos: Vector2, dir_strength: float, age: float}
var _gusts: Array[Dictionary] = []
# Play-plane solid targets (Room 0/1 authored + Room 2 exported from Blender)
var targets: Array[Dictionary] = []
# Cuttable 3D flora tufts exported from Blender
var tufts3d: Array[Dictionary] = []
var east_ledges: Array[Dictionary] = []
var shoulder_boulders: Array[Dictionary] = []

# Persistent scars metadata + 2D clipped decal nodes
var scars: Array[Dictionary] = []
var _scar_nodes_2d: Array[Sprite2D] = []
var _last_target_scar_pos: Dictionary = {}
# Transient particles: painted debris (petals/blossoms/leaves/splinters/chips), sparks, dust
var particles: Array[Dictionary] = []
var impact_flashes: Array[Dictionary] = []
var _scar_layer: Node2D
var _emissive_layer: Node2D
var _lit_mat: ShaderMaterial
var _day_loss := 0.0
var _sky_fill := Color.WHITE
var _grove_amount := 1.0
var _wick := Vector3.ZERO
var _canopy_tex: Texture2D

# Footstep & physical prop dynamics
var stride_acc := 0.0
var air_time := 0.0
var brush_cooldown := 0.0
var _prev_on_floor := true
var _prev_vy := 0.0
var _was_dashing := false
var _last_branch_contact := false
var lamp_ang := 0.0
var lamp_vel := 0.0
var lamp_jolt := 0.0
var lamp_jolt_vel := 0.0
var lamp_flare := 0.0
var last_surface := "grass"

# Counters for verification & tuning
var stats := {
	"steps": {"grass": 0, "earth": 0, "stone": 0, "wood": 0},
	"lands": {"grass": 0, "earth": 0, "stone": 0, "wood": 0},
	"cuts_2d": 0,
	"cuts_3d": 0,
	"hits": {"stone": 0, "wood": 0, "iron": 0},
	"gusts": 0,
	"scars": 0,
	"scars_3d": 0,
	"scars_2d": 0,
	"slam_scars": 0,
	"last_hit_target": "",
	"last_hit_material": "",
}


func setup(g, p) -> void:
	game = g
	portal = p
	rng.randomize()
	z_index = 42
	name = "SceneInteract"
	_init_audio()
	_scar_layer = Node2D.new()
	_scar_layer.name = "SlashScars"
	_scar_layer.z_index = -2
	g.world.add_child(_scar_layer)
	# Physical debris (petals, leaves, splinters, stone shards, dust) receives full valley lighting!
	_lit_mat = ShaderMaterial.new()
	_lit_mat.shader = DEBRIS_LIT_SHADER
	material = _lit_mat
	# Incandescent sparks & steel clang flashes stay self-luminous on a separate unshaded layer
	_emissive_layer = Node2D.new()
	_emissive_layer.name = "EmissiveSparks"
	_emissive_layer.z_index = 1
	_emissive_layer.draw.connect(_draw_emissive)
	add_child(_emissive_layer)
	g.world.add_child(self)
	_build_targets()
	_load_exported_data()
	_day_loss = float(game.daylight_loss) if game != null else 0.0
	_sync_lighting(true)
	if is_instance_valid(game.hero):
		_prev_on_floor = game.hero.is_on_floor()
		_prev_vy = game.hero.velocity.y
		last_surface = surface_at(game.hero)


func _init_audio() -> void:
	var bus_name := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	for _i in SFX_POOL_SIZE:
		var pl := AudioStreamPlayer.new()
		pl.bus = bus_name
		add_child(pl)
		_sfx_players.append(pl)
	for key in SFX_FILES:
		var list: Array[AudioStream] = []
		for fname in SFX_FILES[key]:
			var path := "res://valley/sfx/" + String(fname)
			var st: AudioStream = null
			if ResourceLoader.exists(path):
				st = ResourceLoader.load(path) as AudioStream
			if st == null:
				var abs_p := ProjectSettings.globalize_path(path)
				if FileAccess.file_exists(abs_p):
					st = AudioStreamWAV.load_from_file(abs_p)
			if st != null:
				list.append(st)
		_sfx_banks[key] = list


func _play_bank(key: String, vol_db: float = -6.0, jitter: float = 0.06, pitch: float = 1.0) -> void:
	if not _sfx_banks.has(key):
		return
	var list: Array = _sfx_banks[key]
	if list.is_empty() or _sfx_players.is_empty():
		return
	var prev: int = int(_last_pick.get(key, -1))
	var idx := rng.randi_range(0, list.size() - 1)
	if list.size() > 1 and idx == prev:
		idx = (idx + 1) % list.size()
	_last_pick[key] = idx
	var pl := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	pl.stream = list[idx]
	pl.volume_db = vol_db
	pl.pitch_scale = clampf(pitch + rng.randf_range(-jitter, jitter), 0.55, 1.55)
	pl.play()


func _build_targets() -> void:
	targets.clear()
	# Room 0 & Room 1 play-plane landmarks & real vertical collision faces (no background scenery!)
	var bench_y: float = float(game.floor_at(723.0))
	targets.append({"id": "Bench_0", "material": "wood", "x": 723.0, "y": bench_y, "half_w": 92.0, "height": 106.0, "wobble": false, "style": "bench", "clip": "bench"})
	var oak_y: float = float(game.floor_at(2115.0))
	targets.append({"id": "GreatOak_Trunk", "material": "wood", "x": 2115.0, "y": oak_y, "half_w": 95.0, "height": 330.0, "wobble": false, "style": "tree", "clip": "oak"})
	targets.append({"id": "HoistPost_W", "material": "wood", "x": 2834.0, "y": 257.0, "half_w": 11.0, "height": 74.0, "wobble": false, "style": "post", "clip": "box"})
	targets.append({"id": "HoistPost_E", "material": "wood", "x": 2974.0, "y": 294.0, "half_w": 11.0, "height": 74.0, "wobble": false, "style": "post", "clip": "box"})
	# Exact vertical granite step walls from portal.gd (3040, 3450, 3890)
	targets.append({"id": "StepWall_0", "material": "stone", "x": 3040.0, "y": 370.0, "half_w": 24.0, "height": 225.0, "wobble": false, "style": "wall", "clip": "steps"})
	targets.append({"id": "StepWall_1", "material": "stone", "x": 3450.0, "y": 140.0, "half_w": 24.0, "height": 172.0, "wobble": false, "style": "wall", "clip": "steps"})
	targets.append({"id": "StepWall_2", "material": "stone", "x": 3890.0, "y": -38.0, "half_w": 28.0, "height": 164.0, "wobble": false, "style": "wall", "clip": "bridge"})
	# Old Post Bridge stone piers & hanging wrought-iron lantern
	targets.append({"id": "BridgePier_W", "material": "stone", "x": 3938.0, "y": -208.0, "half_w": 30.0, "height": 135.0, "wobble": false, "style": "pier", "clip": "bridge"})
	targets.append({"id": "BridgeLamp", "material": "iron", "x": 5910.0, "y": -346.0, "half_w": 46.0, "height": 196.0, "wobble": true, "style": "lamp", "clip": "none"})
	targets.append({"id": "BridgePier_E", "material": "stone", "x": 6218.0, "y": -208.0, "half_w": 30.0, "height": 135.0, "wobble": false, "style": "pier", "clip": "bridge"})


func _load_exported_data() -> void:
	tufts3d.clear()
	east_ledges.clear()
	shoulder_boulders.clear()
	var abs_p := ProjectSettings.globalize_path(INTERACT_JSON)
	if not FileAccess.file_exists(abs_p):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for t_v in parsed.get("tufts", []):
		if typeof(t_v) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = t_v.duplicate()
		d["cut"] = false
		tufts3d.append(d)
	for p_v in parsed.get("props", []):
		if typeof(p_v) != TYPE_DICTIONARY:
			continue
		var pd: Dictionary = p_v.duplicate()
		pd["clip"] = "3d"
		targets.append(pd)
	for l_v in parsed.get("east_ledges", []):
		if typeof(l_v) == TYPE_DICTIONARY:
			east_ledges.append(l_v.duplicate())
	for b_v in parsed.get("shoulder_boulders", []):
		if typeof(b_v) == TYPE_DICTIONARY:
			shoulder_boulders.append(b_v.duplicate())


func surface_at(hero: Node2D) -> String:
	if hero == null or portal == null:
		return "grass"
	var sup = portal.support(hero)
	if sup != null:
		if sup == portal.branch or sup == portal.buttress:
			return "wood"
		if portal.roots != null:
			var rsurf: String = portal.roots.surface_for(sup)
			if rsurf != "":
				return rsurf
		var b_idx: int = portal.boulders.find(sup)
		if b_idx >= 0:
			if b_idx == 4 or b_idx == 5:
				return "wood"
			if b_idx <= 6:
				return "stone"
	var x: float = hero.position.x
	var y: float = hero.position.y
	if x >= 16200.0:
		if (x >= 19200.0 and x <= 21400.0) or (x >= 27000.0 and x <= 28600.0):
			return "earth"
		return "grass"
	if x >= 3875.0 and x <= 6380.0:
		return "stone"
	if x >= 3020.0 and x < 3875.0:
		if absf(y - 133.0) < 28.0 or absf(y + 45.0) < 28.0:
			return "stone"
		return "earth"
	if x >= 2320.0 and x < 3020.0:
		return "earth"
	if x >= 6380.0 and x < 6600.0:
		return "earth"
	if x >= 6800.0 and x <= 7480.0:
		return "earth"
	if x >= 14650.0 and x <= 15580.0 and absf(y - float(game.floor_at(x))) < 34.0:
		return "earth"
	return "grass"


func emit_gust(world_pos: Vector2, signed_dir_strength: float) -> void:
	_gusts.push_front({"pos": world_pos, "dir_strength": signed_dir_strength, "age": 0.0})
	while _gusts.size() > MAX_GUSTS:
		_gusts.pop_back()
	stats["gusts"] = int(stats["gusts"]) + 1


func reset_for_rest() -> void:
	if portal and portal.flowers:
		portal.flowers.reset_cuts()
	for t in tufts3d:
		t["cut"] = false
	if portal and portal.vista and portal.vista.grove:
		portal.vista.grove.reset_flora_cuts()


func set_day_loss(loss: float, fill: Color) -> void:
	_day_loss = loss
	_sky_fill = fill
	_sync_lighting(true)


func _sync_lighting(force: bool = false) -> void:
	if portal == null:
		return
	var cap: Texture2D = null
	if portal.vista and portal.vista.grove and portal.vista.grove.canopy:
		cap = portal.vista.grove.canopy
	var g_amt := 1.0
	if portal.vista:
		g_amt = clampf(portal.vista.modulate.a * portal.modulate.a, 0.0, 1.0)
	var loss: float = float(game.daylight_loss) if game != null else _day_loss
	var wick_v := Vector3.ZERO
	if is_instance_valid(portal.lamp) and is_instance_valid(portal.light):
		var tip: Vector2 = portal.lamp.transform * Vector2(0.0, 108.0)
		var night_p: float = portal.light.modulate.a * smoothstep(0.22, 0.66, loss)
		var local_p: float = (0.14 + lamp_flare * 0.55) * portal.light.modulate.a
		wick_v = Vector3(tip.x, tip.y, maxf(night_p, local_p))
	var changed := force or cap != _canopy_tex or absf(loss - _day_loss) > 0.0005 or absf(g_amt - _grove_amount) > 0.002 or wick_v.distance_squared_to(_wick) > 0.0004
	if not changed:
		return
	_canopy_tex = cap
	_day_loss = loss
	_grove_amount = g_amt
	_wick = wick_v
	var fill_v := Vector3(_sky_fill.r, _sky_fill.g, _sky_fill.b)
	if _lit_mat != null:
		if _canopy_tex != null:
			_lit_mat.set_shader_parameter("canopy", _canopy_tex)
		_lit_mat.set_shader_parameter("day_loss", _day_loss)
		_lit_mat.set_shader_parameter("wick", _wick)
		_lit_mat.set_shader_parameter("sky_fill", fill_v)
		_lit_mat.set_shader_parameter("grove_amount", _grove_amount)
	for sp in _scar_nodes_2d:
		if is_instance_valid(sp) and sp.material is ShaderMaterial:
			var sm: ShaderMaterial = sp.material
			if _canopy_tex != null:
				sm.set_shader_parameter("canopy", _canopy_tex)
			sm.set_shader_parameter("day_loss", _day_loss)
			sm.set_shader_parameter("wick", _wick)
			sm.set_shader_parameter("sky_fill", fill_v)
			sm.set_shader_parameter("grove_amount", _grove_amount)
	if is_instance_valid(_emissive_layer):
		# Incandescent sparks stay bright through dusk & blue twilight, only fading during death blackout
		var black_fade := 1.0 - 0.82 * smoothstep(0.80, 1.0, _day_loss)
		_emissive_layer.modulate = Color(black_fade, black_fade, black_fade, 1.0)


func tick(dt: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.hero) or portal == null:
		return
	var hero = game.hero
	brush_cooldown = maxf(0.0, brush_cooldown - dt)

	# 1. Advance active airwave gusts
	for i in range(_gusts.size() - 1, -1, -1):
		_gusts[i]["age"] = float(_gusts[i]["age"]) + dt
		if float(_gusts[i]["age"]) > 1.40:
			_gusts.remove_at(i)

	# 2. Detect footsteps, landings, branch landings, and dash airwaves
	var on_floor: bool = hero.is_on_floor()
	var posing: bool = (game.bench != null and game.bench.posing()) or (game.ledge != null and game.ledge.is_active())
	var surf := surface_at(hero) if on_floor else last_surface
	if on_floor:
		last_surface = surf

	if not posing:
		if on_floor and not _prev_on_floor and _prev_vy > 155.0 and air_time >= 0.06:
			var impact := clampf(_prev_vy / 840.0, 0.28, 1.25)
			on_land(hero.position, surf, impact)
		if on_floor:
			air_time = 0.0
		else:
			air_time += dt

		var dashing_now: bool = bool(hero.get("_is_dashing"))
		if dashing_now and not _was_dashing:
			on_dash(hero.position, int(hero._facing), surf if on_floor else "")
		_was_dashing = dashing_now

		var on_branch: bool = on_floor and portal.support(hero) == portal.branch
		if on_branch and not _last_branch_contact:
			_spawn_leaves(hero.position + Vector2(rng.randf_range(-90.0, 90.0), -170.0), 4, Color.WHITE)
		_last_branch_contact = on_branch

		var grounded_run := (on_floor or air_time < 0.06) and not dashing_now and not bool(hero.get("_is_attacking"))
		if grounded_run and absf(hero.velocity.x) > 42.0:
			var stride_step := 96.0 * maxf(0.55, absf(hero.scale.x))
			stride_acc += absf(hero.velocity.x) * dt
			if stride_acc >= stride_step:
				stride_acc = fmod(stride_acc, stride_step)
				on_footstep(hero.position, surf, absf(hero.velocity.x) / maxf(hero.move_speed, 1.0), int(hero._facing))
		elif on_floor and absf(hero.velocity.x) <= 20.0:
			stride_acc = maxf(stride_acc, 48.0)
		elif air_time >= 0.14:
			stride_acc = 48.0
	else:
		_was_dashing = false
		air_time = 0.0

	_prev_on_floor = on_floor
	_prev_vy = hero.velocity.y

	# 3. Physically realistic hanging bridge lantern pendulum (non-linear gravity + chain jolt)
	if absf(lamp_ang) > 0.0005 or absf(lamp_vel) > 0.001 or absf(lamp_jolt) > 0.05 or absf(lamp_jolt_vel) > 0.1 or lamp_flare > 0.001:
		lamp_vel += (-23.5 * sin(lamp_ang) - 1.55 * lamp_vel) * dt
		lamp_ang = clampf(lamp_ang + lamp_vel * dt, -0.94, 0.94)
		lamp_jolt_vel += (-220.0 * lamp_jolt - 18.0 * lamp_jolt_vel) * dt
		lamp_jolt = clampf(lamp_jolt + lamp_jolt_vel * dt, -10.0, 4.0)
		if absf(lamp_ang) < 0.0005 and absf(lamp_vel) < 0.002:
			lamp_ang = 0.0
			lamp_vel = 0.0
		if absf(lamp_jolt) < 0.05 and absf(lamp_jolt_vel) < 0.15:
			lamp_jolt = 0.0
			lamp_jolt_vel = 0.0
		lamp_flare = maxf(0.0, lamp_flare - dt * 2.6)
	if is_instance_valid(portal.lamp):
		portal.lamp.rotation += lamp_ang
		portal.lamp.position = portal.lamp_base_pos + Vector2(0.0, lamp_jolt)
	if is_instance_valid(portal.light) and lamp_flare > 0.001:
		portal.light.modulate.a = clampf(portal.light.modulate.a + lamp_flare * 0.45, 0.0, 1.35)
	_sync_lighting()

	# 4. Sync gusts & hero to 2D shaders (wildflowers + meadow) and 3D shader (riverwood)
	var g2d: Array[Vector4] = []
	var g3d: Array[Vector4] = []
	for i in MAX_GUSTS:
		if i < _gusts.size():
			var g: Dictionary = _gusts[i]
			var p: Vector2 = g["pos"]
			var ds: float = float(g["dir_strength"])
			var age: float = float(g["age"])
			g2d.append(Vector4(p.x, p.y, ds, age))
			g3d.append(Vector4(p.x * 0.01, -p.y * 0.01, ds, age))
		else:
			g2d.append(Vector4(-9999.0, 0.0, 0.0, 9.0))
			g3d.append(Vector4(-999.0, 0.0, 0.0, 9.0))
	if portal.flowers:
		portal.flowers.set_gusts(g2d[0], g2d[1], g2d[2], g2d[3])
	for mat in portal.wind_materials.values():
		mat.set_shader_parameter("gust0", g2d[0])
		mat.set_shader_parameter("gust1", g2d[1])
		mat.set_shader_parameter("gust2", g2d[2])
		mat.set_shader_parameter("gust3", g2d[3])
	if portal.vista and portal.vista.grove:
		portal.vista.grove.sync_interaction(hero.position, hero.velocity, g3d, dt)

	# 5. Advance particles & impact flashes
	var redraw_fx := false
	if not particles.is_empty():
		redraw_fx = true
		for i in range(particles.size() - 1, -1, -1):
			var pt: Dictionary = particles[i]
			pt["age"] = float(pt["age"]) + dt
			if float(pt["age"]) >= float(pt["life"]):
				particles.remove_at(i)
				continue
			var kind: String = pt["kind"]
			var vel: Vector2 = pt["vel"]
			var pos: Vector2 = pt["pos"]
			if kind == "flora":
				var ph: float = float(pt["phase"]) + float(pt["age"]) * float(pt["freq"])
				vel.x *= exp(-dt * 2.3)
				vel.x += sin(ph) * float(pt["flutter"]) * dt
				vel.y = minf(vel.y + float(pt["grav"]) * dt, float(pt["max_vy"]))
				pt["rot"] = float(pt["rot"]) + (float(pt["spin"]) + cos(ph) * 2.2) * dt
				pt["flip"] = float(pt["flip"]) + float(pt["flip_spd"]) * dt
				pos += vel * dt
			elif kind == "spark":
				vel *= exp(-dt * 4.0)
				vel.y += 500.0 * dt
				pos += vel * dt
			elif kind == "rigid":
				vel.y += 1080.0 * dt
				vel.x *= exp(-dt * 1.1)
				pos += vel * dt
				pt["rot"] = float(pt["rot"]) + float(pt["spin"]) * dt
				var fy: float = float(pt["floor_y"])
				if pos.y > fy:
					pos.y = fy
					vel.y = -absf(vel.y) * 0.28
					vel.x *= 0.56
					pt["spin"] = float(pt["spin"]) * 0.45
			elif kind == "dust":
				vel *= exp(-dt * 5.0)
				vel.y -= 24.0 * dt
				pos += vel * dt
			pt["pos"] = pos
			pt["vel"] = vel

	if not impact_flashes.is_empty():
		redraw_fx = true
		for i in range(impact_flashes.size() - 1, -1, -1):
			impact_flashes[i]["age"] = float(impact_flashes[i]["age"]) + dt
			if float(impact_flashes[i]["age"]) >= float(impact_flashes[i]["life"]):
				impact_flashes.remove_at(i)

	if redraw_fx or not particles.is_empty() or not impact_flashes.is_empty():
		queue_redraw()
		if is_instance_valid(_emissive_layer):
			_emissive_layer.queue_redraw()


func on_footstep(pos: Vector2, surf: String, speed_ratio: float, facing: int) -> void:
	stats["steps"][surf] = int(stats["steps"].get(surf, 0)) + 1
	# ~20% gentler volume + grounded lower pitch (WAVs also tuned ~14% deeper & -2 dB)
	var vol := lerpf(-14.2, -8.2, clampf(speed_ratio, 0.2, 1.0))
	_play_bank("step_" + surf, vol, 0.06, lerpf(0.90, 0.98, clampf(speed_ratio, 0.0, 1.0)))

	var back := -float(facing)
	match surf:
		"grass":
			_spawn_dust(pos + Vector2(back * 8.0, -3.0), back, 2, Color(0.36, 0.46, 0.24, 0.32), 0.7)
			if _near_flora(pos) and speed_ratio > 0.45:
				if rng.randf() < 0.60:
					_spawn_anemone_petals(pos + Vector2(rng.randf_range(-14.0, 14.0), -10.0), facing, 2 if pos.x > 8200.0 else 1, Color.WHITE if pos.x >= 6260.0 else Color("fff0c8"), 0.52, false)
				if brush_cooldown <= 0.0:
					brush_cooldown = 0.46
					_play_bank("brush_flora", -13.5, 0.08, 0.94)
		"earth":
			_spawn_dust(pos + Vector2(back * 6.0, -3.0), back, 2, Color(0.30, 0.24, 0.18, 0.40), 0.85)
			if speed_ratio > 0.6:
				_spawn_rigid_debris(pos, Vector2(back * 75.0, -90.0), 2, D_WOOD_BARK, Color("614a37"), pos.y, 0.55)
		"stone":
			_spawn_dust(pos + Vector2(back * 6.0, -2.0), back, 2, Color(0.68, 0.67, 0.64, 0.28), 0.7)
			if speed_ratio > 0.75 and rng.randf() < 0.55:
				_spawn_rigid_debris(pos, Vector2(back * 90.0, -85.0), 1, D_STONE_CHIP, Color.WHITE, pos.y, 0.52)
		"wood":
			_spawn_dust(pos + Vector2(back * 6.0, -3.0), back, 2, Color(0.46, 0.34, 0.24, 0.34), 0.75)


func on_land(pos: Vector2, surf: String, impact: float) -> void:
	stats["lands"][surf] = int(stats["lands"].get(surf, 0)) + 1
	var vol := lerpf(-12.2, -5.0, clampf(impact, 0.2, 1.15))
	_play_bank("land_" + surf, vol, 0.05, lerpf(0.98, 0.84, clampf(impact, 0.0, 1.2)))
	if impact >= 0.42:
		emit_gust(pos + Vector2(0.0, -18.0), 2.0 + clampf(impact * 0.78, 0.35, 1.10))
	match surf:
		"grass":
			_spawn_dust(pos, 0.0, 5, Color(0.38, 0.48, 0.26, 0.38), 1.05 * impact)
			_spawn_foliage_pieces(pos + Vector2(0.0, -6.0), 0, int(round(3.0 + impact * 3.0)), D_GRASS_BLADE, Color.WHITE, 0.82)
			if _near_flora(pos):
				_spawn_anemone_petals(pos + Vector2(0.0, -12.0), 0, int(round(2.0 + impact * 3.0)), Color.WHITE if pos.x >= 6260.0 else Color("fff0c8"), 0.88, false)
		"earth":
			_spawn_dust(pos, 0.0, 6, Color(0.31, 0.24, 0.18, 0.46), 1.1 * impact)
			_spawn_rigid_debris(pos, Vector2(0.0, -160.0 * impact), int(round(3.0 + impact * 3.0)), D_WOOD_BARK, Color("624a36"), pos.y, 0.65)
		"stone":
			_spawn_dust(pos, 0.0, 5, Color(0.72, 0.71, 0.67, 0.34), 1.0 * impact)
			_spawn_rigid_debris(pos, Vector2(0.0, -170.0 * impact), int(round(3.0 + impact * 3.0)), D_STONE_CHIP, Color.WHITE, pos.y, 0.68)
		"wood":
			_spawn_dust(pos, 0.0, 5, Color(0.49, 0.36, 0.24, 0.40), 1.0 * impact)
			_spawn_wood_chips(pos, 0, int(round(3.0 + impact * 3.0)), pos.y, 0.75)


func on_dash(pos: Vector2, facing: int, surf: String) -> void:
	emit_gust(pos + Vector2(0.0, -48.0), float(facing) * 1.15)
	if surf == "grass" and _near_flora(pos):
		_spawn_anemone_petals(pos + Vector2(0.0, -16.0), -facing, 4, Color.WHITE if pos.x >= 6260.0 else Color("fff0c8"), 0.90, false)
		_spawn_foliage_pieces(pos + Vector2(0.0, -8.0), -facing, 3, D_GRASS_BLADE, Color.WHITE, 0.90)
	elif surf == "earth":
		_spawn_rigid_debris(pos, Vector2(-float(facing) * 180.0, -110.0), 3, D_WOOD_BARK, Color("624a36"), pos.y, 0.60)
	elif surf == "stone":
		_spawn_rigid_debris(pos, Vector2(-float(facing) * 195.0, -115.0), 3, D_STONE_CHIP, Color.WHITE, pos.y, 0.62)


func _near_flora(pos: Vector2) -> bool:
	if pos.x < 6350.0 and portal.flowers:
		return portal.flowers.has_uncut_near(pos.x, pos.y, 92.0)
	for t in tufts3d:
		if not bool(t["cut"]) and absf(float(t["x"]) - pos.x) <= float(t["r"]) + 65.0 and absf(float(t["y"]) - pos.y) <= 95.0:
			return true
	return pos.x >= 8400.0 and pos.x <= 13800.0


func on_sword_swing(info: Dictionary) -> Dictionary:
	var result := {"hit_solid": false, "material": "", "target_id": "", "cut_count": 0}
	if portal == null or not is_instance_valid(game.hero):
		return result
	var did_hit_enemy: bool = bool(info.get("did_hit_enemy", false))
	var kind: String = String(info.get("kind", "slash_1"))
	var facing: int = int(info.get("facing", 1))
	var origin: Vector2 = info.get("origin", game.hero.position)
	var reach: float = float(info.get("reach", 220.0))
	var center_y_off: float = float(info.get("center_y_off", -122.0))
	var half_h: float = float(info.get("half_h", 122.0))
	var angle_deg: float = float(info.get("angle_deg", 24.0))
	var heavy: bool = bool(info.get("heavy", false))

	# 1. ALWAYS push a directional sword airwave into 2D & 3D flora!
	var gust_power := 1.65 if kind == "charged_finisher" else (1.30 if kind == "dash_thrust" else 1.08)
	var gust_origin := origin + Vector2(float(facing) * reach * 0.42, center_y_off * 0.45)
	emit_gust(gust_origin, float(facing) * gust_power)

	# 2. ALWAYS check play-plane cuttable flora (2D wildflowers + 3D Whiteflower Pass tufts)
	var min_x := origin.x - 16.0 if facing > 0 else origin.x - reach
	var max_x := origin.x + reach if facing > 0 else origin.x + 16.0
	var top_y := origin.y + center_y_off - half_h
	var bot_y := maxf(origin.y + center_y_off + half_h, origin.y + 26.0)
	var flora_rect := Rect2(Vector2(min_x, top_y), Vector2(max_x - min_x, bot_y - top_y))
	var cut_n := _cut_flora_in_rect(flora_rect, facing, heavy)
	result["cut_count"] = cut_n
	if cut_n > 0:
		_play_bank("cut_flora", -8.5 if did_hit_enemy else (-5.0 if heavy else -6.2), 0.08, 0.96 if heavy else 1.04)

	# 3. Play-plane solid surface / prop strike — STRICT PRIORITY: monsters first!
	if did_hit_enemy:
		return result

	var solid := _find_play_plane_strike(origin, facing, reach, center_y_off, half_h)
	if solid.is_empty():
		return result

	var mat: String = String(solid["material"])
	var tid: String = String(solid["id"])
	var hit_pos: Vector2 = solid["contact"]
	result["hit_solid"] = true
	result["material"] = mat
	result["target_id"] = tid
	stats["hits"][mat] = int(stats["hits"].get(mat, 0)) + 1
	stats["last_hit_target"] = tid
	stats["last_hit_material"] = mat

	_apply_solid_strike(solid, hit_pos, kind, facing, angle_deg, heavy)
	return result


func on_heavy_slam(origin: Vector2, facing: int) -> void:
	if portal == null or not is_instance_valid(game.hero):
		return
	var surf := surface_at(game.hero)
	var strike_x := clampf(origin.x + float(facing) * rng.randf_range(76.0, 108.0), 60.0, game.width - 60.0)
	var strike_y := origin.y
	var on_ground: bool = absf(origin.y - float(game.floor_at(origin.x))) < 26.0
	if on_ground:
		strike_y = float(game.floor_at(strike_x))
	var slope_deg := rad_to_deg(atan2(float(game.floor_at(strike_x + 28.0)) - float(game.floor_at(strike_x - 28.0)), 56.0)) if on_ground else 0.0

	emit_gust(Vector2(strike_x, strike_y - 24.0), 2.0 + 1.48)
	var slam_rect := Rect2(Vector2(strike_x - 95.0, strike_y - 120.0), Vector2(190.0, 145.0))
	var cut_n := _cut_flora_in_rect(slam_rect, facing, true)
	if cut_n > 0:
		_play_bank("cut_flora", -6.5, 0.07, 0.90)

	# Textured ground slam scar: 3D world-projected in Whiteflower Pass, alpha-clipped 2D on bridge/Room 0
	var slam_ang := deg_to_rad(slope_deg + rng.randf_range(-5.5, 5.5))
	var scar_mat := "stone" if surf == "stone" else ("wood" if surf == "wood" else "earth")
	var tile_col := 3 if scar_mat == "stone" else rng.randi_range(2, 3)
	if strike_x >= 6280.0 and portal.vista and portal.vista.grove:
		portal.vista.grove.add_world_scar(Vector2(strike_x, strike_y), 0.12, 0.85, slam_ang, 128.0, 104.0, tile_col, scar_mat, true, 1.05)
		stats["scars_3d"] = int(stats["scars_3d"]) + 1
	else:
		var clip_kind := "bridge" if (strike_x >= 3880.0 and strike_x <= 6260.0) else "box"
		var box := Vector4(strike_x - 86.0, strike_y - 26.0, strike_x + 86.0, strike_y + 26.0)
		_spawn_scar_2d(Vector2(strike_x, strike_y - 1.0), slam_ang, 110.0, 86.0, tile_col, scar_mat, clip_kind, box, 1.05)
	stats["scars"] = int(stats["scars"]) + 1
	stats["slam_scars"] = int(stats["slam_scars"]) + 1

	match surf:
		"stone":
			_play_bank("hit_stone", -5.2, 0.05, 0.88)
			_spawn_sparks(Vector2(strike_x, strike_y - 4.0), -facing, 12, Color("fff3d4"), Color("ffae52"))
			_spawn_rigid_debris(Vector2(strike_x, strike_y - 2.0), Vector2(float(facing) * 140.0, -250.0), 7, D_STONE_CHIP, Color.WHITE, strike_y, 0.85)
		"wood":
			_play_bank("hit_wood", -4.8, 0.05, 0.88)
			_spawn_wood_chips(Vector2(strike_x, strike_y - 4.0), facing, 9, strike_y, 1.15)
		"grass":
			_play_bank("land_grass", -4.0, 0.06, 0.84)
			_spawn_foliage_pieces(Vector2(strike_x, strike_y - 6.0), facing, 8, D_GRASS_BLADE, Color.WHITE, 1.18)
			_spawn_anemone_petals(Vector2(strike_x, strike_y - 10.0), facing, 6, Color.WHITE if strike_x >= 6260.0 else Color("fff0c8"), 1.18, true)
		_:
			_play_bank("land_earth", -4.0, 0.06, 0.85)
			_spawn_rigid_debris(Vector2(strike_x, strike_y - 2.0), Vector2(float(facing) * 130.0, -230.0), 8, D_WOOD_BARK, Color("5a4431"), strike_y, 0.80)


func _cut_flora_in_rect(area: Rect2, facing: int, heavy: bool) -> int:
	var count := 0
	var boost := 1.28 if heavy else 1.0
	# 1. Room 0 & Room 1 2D Wildflowers
	if portal.flowers and area.position.x < 6420.0:
		var severed: Array = portal.flowers.cut_in_rect(area)
		for st in severed:
			count += 1
			stats["cuts_2d"] = int(stats["cuts_2d"]) + 1
			var base_p := Vector2(float(st["x"]), float(st["y"]) - float(st["h"]) * 0.55)
			var kind: int = int(st["kind"])
			match kind:
				0: # Cream starflowers
					_spawn_wildflower_burst(base_p, facing, Color("fff3cf"), boost)
					_spawn_foliage_pieces(base_p + Vector2(0.0, 12.0), facing, 2, D_GRASS_BLADE, Color.WHITE, boost * 0.9)
				1: # Blue bells
					_spawn_wildflower_burst(base_p, facing, Color("c1c0f0"), boost)
					_spawn_foliage_pieces(base_p + Vector2(0.0, 12.0), facing, 2, D_GRASS_BLADE, Color.WHITE, boost * 0.9)
				2: # Honey seed heads
					_spawn_wildflower_burst(base_p, facing, Color("f0d78c"), boost)
					_spawn_foliage_pieces(base_p + Vector2(0.0, 12.0), facing, 2, D_GRASS_BLADE, Color.WHITE, boost * 0.9)
				_: # Bracken / ferns
					_spawn_foliage_pieces(base_p, facing, 3, D_FERN_FROND, Color.WHITE, boost)
					_spawn_foliage_pieces(base_p + Vector2(0.0, 10.0), facing, 2, D_GRASS_BLADE, Color.WHITE, boost * 0.9)

	# 2. Room 2 3D Whiteflower Pass cuttable tufts (synced via UV2 cut_mask!)
	var grove = portal.vista.grove if (portal.vista and portal.vista.grove) else null
	if grove != null and area.end.x >= 6200.0:
		for t in tufts3d:
			if bool(t["cut"]):
				continue
			var tx: float = float(t["x"])
			var ty: float = float(t["y"])
			var tr: float = float(t["r"])
			if tx + tr < area.position.x or tx - tr > area.end.x:
				continue
			if ty < area.position.y - 18.0 or ty - 72.0 > area.end.y:
				continue
			t["cut"] = true
			grove.mark_flora_cut(int(t["slot"]))
			count += 1
			stats["cuts_3d"] = int(stats["cuts_3d"]) + 1
			var spawn_p := Vector2(tx, ty - 26.0)
			var t_kind: String = String(t["kind"])
			var stems: int = mini(int(t.get("count", 3)), 5)
			if t_kind == "anemone":
				# Authentic white wood-anemone scatter: cupped petals + 1-2 severed 6-petal blossoms + 3-lobed leaves!
				_spawn_anemone_petals(spawn_p, facing, clampi(stems + 2, 3, 6), Color.WHITE, boost, true)
				_spawn_foliage_pieces(spawn_p + Vector2(0.0, 10.0), facing, 2, D_ANEMONE_LEAF, Color.WHITE, boost * 0.92)
			else:
				_spawn_foliage_pieces(spawn_p, facing, clampi(stems + 2, 3, 5), D_FERN_FROND, Color.WHITE, boost)
				_spawn_foliage_pieces(spawn_p + Vector2(0.0, 8.0), facing, 2, D_GRASS_BLADE, Color.WHITE, boost * 0.85)
	return count


func _find_play_plane_strike(origin: Vector2, facing: int, reach: float, center_y_off: float, half_h: float) -> Dictionary:
	var best: Dictionary = {}
	var best_dx := INF
	var swing_y0 := origin.y + center_y_off - half_h * 0.85
	var swing_y1 := origin.y + center_y_off + half_h * 0.85
	var max_reach := reach * 0.92
	for t in targets:
		var tx: float = float(t["x"])
		var ty: float = float(t["y"])
		var hw: float = float(t["half_w"])
		var th: float = float(t["height"])
		var style: String = String(t.get("style", "prop"))
		var front_edge := (tx - float(facing) * hw - origin.x) * float(facing)
		var back_edge := (tx + float(facing) * hw - origin.x) * float(facing)
		if back_edge < 8.0 or front_edge > max_reach:
			continue
		var top_y := ty - th
		if ty < swing_y0 or top_y > swing_y1:
			continue
		if style == "boulder" and origin.y <= top_y + 22.0:
			continue
		if style == "wall":
			if origin.y <= top_y + 26.0:
				continue
			if facing < 0 and origin.x < tx:
				continue
			if facing > 0 and origin.x > tx + hw:
				continue
		var dist_x := maxf(0.0, front_edge)
		if dist_x < best_dx:
			best_dx = dist_x
			# Compute real intersection window so randomized scar lands naturally within the blade's overlap!
			var ov_y0 := maxf(top_y + 18.0, swing_y0 + 14.0)
			var ov_y1 := minf(ty - 16.0, swing_y1 - 14.0)
			if ov_y1 < ov_y0:
				var mid_y := clampf(origin.y + center_y_off * 0.85, top_y + 12.0, ty - 12.0)
				ov_y0 = mid_y
				ov_y1 = mid_y
			var base_x := clampf(origin.x + float(facing) * clampf(dist_x + 14.0, 26.0, max_reach), tx - hw * 0.68, tx + hw * 0.68)
			var base_y := clampf(origin.y + center_y_off * 0.82, ov_y0, ov_y1)
			best = t.duplicate()
			best["contact"] = Vector2(base_x, base_y)
			best["ov_y0"] = ov_y0
			best["ov_y1"] = ov_y1
	return best


func _compute_scar_placement(solid: Dictionary, base_contact: Vector2, kind: String, facing: int, angle_deg: float, heavy: bool) -> Dictionary:
	var tid: String = String(solid["id"])
	var tx: float = float(solid["x"])
	var ty: float = float(solid["y"])
	var hw: float = float(solid["half_w"])
	var th: float = float(solid["height"])
	var style: String = String(solid.get("style", "prop"))
	var ov_y0: float = float(solid.get("ov_y0", ty - th * 0.7))
	var ov_y1: float = float(solid.get("ov_y1", ty - 18.0))

	# 1. Randomized position inside the real blade-object overlap (biased away from edges & previous scar!)
	var jx_max := minf(hw * 0.45, 24.0) if style not in ["waypost", "post"] else minf(hw * 0.25, 6.0)
	var jy_span := maxf(0.0, ov_y1 - ov_y0)
	var px := clampf(base_contact.x + rng.randf_range(-jx_max, jx_max), tx - hw * 0.72, tx + hw * 0.72)
	var py := lerpf(ov_y0, ov_y1, rng.randf_range(0.15, 0.85)) if jy_span > 16.0 else clampf(base_contact.y + rng.randf_range(-10.0, 10.0), ty - th + 14.0, ty - 14.0)
	# Keep scars on thin posts centered on the trunk column so they carve right across the post
	if style in ["waypost", "post"]:
		px = tx + rng.randf_range(-hw * 0.18, hw * 0.18)

	# Anti-stacking nudge: avoid dropping a second scar dead on top of the last one on this prop
	if _last_target_scar_pos.has(tid):
		var prev_p: Vector2 = _last_target_scar_pos[tid]
		if Vector2(px, py).distance_to(prev_p) < 20.0 and jy_span > 24.0:
			var shift := rng.randf_range(18.0, 34.0) * (-1.0 if prev_p.y > (ov_y0 + ov_y1) * 0.5 else 1.0)
			py = clampf(prev_p.y + shift, ov_y0, ov_y1)
	_last_target_scar_pos[tid] = Vector2(px, py)

	# 2. Direction driven by exact sword swing kind, facing & force + organic randomness
	var base_deg: float
	var len_mult := 1.0
	var wid_mult := 1.0
	var tile_col := 0
	var intensity := 1.0
	match kind:
		"slash_1":
			# Forward-downward diagonal cleave
			base_deg = 31.0 * float(facing) + rng.randf_range(-11.0, 11.0)
			len_mult = rng.randf_range(0.86, 1.04)
			wid_mult = len_mult
			tile_col = rng.randi_range(0, 2)
			intensity = 0.92
		"slash_2":
			# Forward-upward reverse cleave (1-2 combo carves natural crossing X-slashes!)
			base_deg = -32.0 * float(facing) + rng.randf_range(-11.0, 11.0)
			len_mult = rng.randf_range(0.88, 1.06)
			wid_mult = len_mult
			tile_col = rng.randi_range(0, 2)
			intensity = 0.96
		"dash_thrust":
			# Sleek piercing horizontal lunge scratch
			base_deg = rng.randf_range(-8.5, 8.5)
			len_mult = rng.randf_range(1.16, 1.32)
			wid_mult = 0.78
			tile_col = 2 if rng.randf() < 0.6 else 0
			intensity = 1.02
		"charged_finisher":
			# Forceful heavy overhead cleave with deep fracture / splintering
			base_deg = 38.0 * float(facing) + rng.randf_range(-9.0, 9.0)
			len_mult = rng.randf_range(1.26, 1.44)
			wid_mult = rng.randf_range(1.18, 1.36)
			tile_col = 3 if rng.randf() < 0.75 else 1
			intensity = 1.18
		_:
			base_deg = angle_deg * float(facing) + rng.randf_range(-10.0, 10.0)
			tile_col = rng.randi_range(0, 2)

	# Keep scar sized sensibly to the object (3D/2D shaders ALSO strictly clip any overhang to 0 px!)
	var base_len := 88.0 if heavy else 66.0
	if style in ["waypost", "post"]:
		base_len = minf(base_len, maxf(38.0, hw * 2.55))
	elif style in ["stump", "cairn"]:
		base_len = minf(base_len, maxf(62.0, hw * 2.25))
	var final_len := base_len * len_mult
	var final_wid := base_len * wid_mult * 1.15

	return {
		"pos": Vector2(px, py),
		"angle": deg_to_rad(base_deg),
		"len": final_len,
		"wid": final_wid,
		"tile_col": tile_col,
		"intensity": intensity,
	}


func _apply_solid_strike(solid: Dictionary, hit_pos: Vector2, kind: String, facing: int, angle_deg: float, heavy: bool) -> void:
	var mat: String = String(solid["material"])
	var tid: String = String(solid["id"])
	var style: String = String(solid.get("style", "prop"))
	var hero = game.hero

	match mat:
		"stone":
			var sc := _compute_scar_placement(solid, hit_pos, kind, facing, angle_deg, heavy)
			var contact: Vector2 = sc["pos"]
			_play_bank("hit_stone", -3.4 if heavy else -5.2, 0.06, 0.93 if heavy else 1.02)
			_spawn_sparks(contact, -facing, 15 if heavy else 10, Color("fff8e3"), Color("ffb357"))
			_spawn_rigid_debris(contact, Vector2(-float(facing) * 185.0, -175.0), 6 if heavy else 4, D_STONE_CHIP, Color.WHITE, float(solid["y"]), 0.78 if heavy else 0.62, true)
			_spawn_impact_flash(contact, Color("fff3d1"), 46.0 if heavy else 32.0)
			_place_surface_scar(solid, sc, "stone")
			# Restrained Hollow-Knight micro-clang recoil (no input lock, enemy priority preserved!)
			hero._dagger_glow = maxf(hero._dagger_glow, 1.05 if heavy else 0.86)
			hero._trigger_hitstop(0.042 if heavy else 0.024, 0.02)
			hero._trigger_hit_recoil(165.0 if heavy else 125.0, 0.056 if heavy else 0.046, false)
			hero._trigger_camera_shake(6.8 if heavy else 4.2, 0.095 if heavy else 0.070, Vector2(-float(facing), -0.18))

		"iron":
			_play_bank("hit_iron", -2.8 if heavy else -4.2, 0.05, 0.95 if heavy else 1.03)
			_spawn_sparks(hit_pos, -facing, 18 if heavy else 13, Color("fffbe6"), Color("ffd05b"))
			_spawn_impact_flash(hit_pos, Color("ffebb3"), 56.0 if heavy else 40.0)
			if style == "lamp":
				# Godot 2D: hanging +Y vector rotated by -theta swings RIGHT (+X); +theta swings LEFT (-X)!
				# So a blow moving in +facing MUST apply NEGATIVE angular impulse (-facing) to swing AWAY!
				var pivot_y: float = portal.lamp_base_pos.y
				var lever := clampf((hit_pos.y - pivot_y) / 170.0, 0.42, 1.18)
				var base_imp := 7.0 if heavy else (5.6 if kind == "dash_thrust" else 4.6)
				lamp_vel -= float(facing) * base_imp * lever
				lamp_vel = clampf(lamp_vel, -10.5, 10.5)
				lamp_jolt_vel = -58.0 if heavy else -38.0
				lamp_flare = 1.0
			hero._dagger_glow = maxf(hero._dagger_glow, 1.12)
			hero._trigger_hitstop(0.044 if heavy else 0.028, 0.02)
			hero._trigger_hit_recoil(140.0 if heavy else 105.0, 0.050, false)
			hero._trigger_camera_shake(6.2 if heavy else 4.4, 0.09, Vector2(-float(facing), -0.22))

		"wood":
			var sc := _compute_scar_placement(solid, hit_pos, kind, facing, angle_deg, heavy)
			var contact: Vector2 = sc["pos"]
			_play_bank("hit_wood", -3.0 if heavy else -4.6, 0.07, 0.92 if heavy else 1.03)
			_spawn_wood_chips(contact, -facing, 10 if heavy else 6, float(solid["y"]), 1.15 if heavy else 0.88)
			_spawn_dust(contact, -float(facing), 4, Color(0.55, 0.40, 0.25, 0.40), 1.0)
			if style == "tree" or style == "waypost":
				_spawn_leaves(contact + Vector2(rng.randf_range(-55.0, 55.0), -130.0 if style == "tree" else -45.0), 5 if style == "tree" else 3, Color.WHITE)
			_place_surface_scar(solid, sc, "wood")
			if bool(solid.get("wobble", false)) and portal.vista and portal.vista.grove:
				portal.vista.grove.rock_prop(tid, float(facing), 1.38 if heavy else 0.98)
			# Absorbent wood bite — no clang bounce-back!
			if heavy:
				hero._trigger_hitstop(0.022, 0.02)
				hero._trigger_camera_shake(4.0, 0.075, Vector2(float(facing), 0.12))
			else:
				hero._trigger_camera_shake(2.2, 0.055, Vector2(float(facing), 0.08))


func _place_surface_scar(solid: Dictionary, sc: Dictionary, mat_kind: String) -> void:
	var tid: String = String(solid["id"])
	var clip: String = String(solid.get("clip", "box"))
	var pos: Vector2 = sc["pos"]
	var ang: float = float(sc["angle"])
	var slen: float = float(sc["len"])
	var swid: float = float(sc["wid"])
	var tile_col: int = int(sc["tile_col"])
	var inten: float = float(sc["intensity"])

	scars.append({"pos": pos, "angle": ang, "len": slen, "mat": mat_kind, "prop_id": tid})
	stats["scars"] = int(stats["scars"]) + 1

	var grove = portal.vista.grove if (portal.vista and portal.vista.grove) else null
	if clip == "3d" and grove != null:
		# Strictly projected onto the real 3D Blender mesh — ZERO overhang mathematically!
		if grove.interact_props.has(tid):
			grove.add_prop_scar(tid, pos, ang, slen, swid, tile_col, mat_kind, inten)
		else:
			var depth_m: float = float(solid.get("depth_m", 0.0))
			grove.add_world_scar(pos, depth_m, 1.35, ang, slen, swid, tile_col, mat_kind, false, inten)
		stats["scars_3d"] = int(stats["scars_3d"]) + 1
		return

	# 2D Room 0 / Room 1 strictly clipped to target sprite alpha mask & tight bounding box!
	var tx: float = float(solid["x"])
	var ty: float = float(solid["y"])
	var hw: float = float(solid["half_w"])
	var th: float = float(solid["height"])
	var box := Vector4(tx - hw, ty - th, tx + hw, ty)
	_spawn_scar_2d(pos, ang, slen, swid, tile_col, mat_kind, clip, box, inten)


func _spawn_scar_2d(pos: Vector2, angle: float, slen: float, swid: float, tile_col: int, mat_kind: String, clip_mode: String, box: Vector4, inten: float) -> void:
	if not is_instance_valid(_scar_layer):
		return
	while _scar_nodes_2d.size() >= MAX_SCARS_2D:
		var old: Sprite2D = _scar_nodes_2d.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var sp := Sprite2D.new()
	sp.texture = SCARS_ATLAS
	sp.region_enabled = true
	var row := 0 if mat_kind == "stone" else 1
	sp.region_rect = Rect2(float(tile_col) * SCAR_CELL, float(row) * SCAR_CELL, SCAR_CELL, SCAR_CELL)
	sp.position = pos
	sp.rotation = angle
	sp.scale = Vector2(slen / SCAR_CELL, swid / SCAR_CELL)

	var mat := ShaderMaterial.new()
	mat.shader = SCAR_2D_SHADER
	var mcode := 0 if mat_kind == "stone" else (1 if mat_kind == "wood" else 2)
	mat.set_shader_parameter("mat_kind", mcode)
	mat.set_shader_parameter("strength", inten)
	mat.set_shader_parameter("box_clip", box)
	if _canopy_tex != null:
		mat.set_shader_parameter("canopy", _canopy_tex)
	mat.set_shader_parameter("day_loss", _day_loss)
	mat.set_shader_parameter("wick", _wick)
	mat.set_shader_parameter("sky_fill", Vector3(_sky_fill.r, _sky_fill.g, _sky_fill.b))
	mat.set_shader_parameter("grove_amount", _grove_amount)

	var target_sprite: Sprite2D = null
	if clip_mode == "oak" and is_instance_valid(portal.oak_sprite):
		target_sprite = portal.oak_sprite
	elif clip_mode == "steps" and is_instance_valid(portal.steps_sprite):
		target_sprite = portal.steps_sprite
	elif clip_mode == "bridge" and is_instance_valid(portal.bridge_sprite):
		target_sprite = portal.bridge_sprite
	elif clip_mode == "bench" and game.bench != null and game.bench.model != null and is_instance_valid(game.bench.model.picture):
		var pic: Sprite2D = game.bench.model.picture
		var sz: Vector2 = pic.texture.get_size() * pic.global_scale
		var top_left: Vector2 = pic.global_position - sz * 0.5
		mat.set_shader_parameter("clip_tex", pic.texture)
		mat.set_shader_parameter("clip_rect", Vector4(top_left.x, top_left.y, sz.x, sz.y))
		mat.set_shader_parameter("use_clip_tex", true)

	if target_sprite != null and target_sprite.texture != null:
		var tsz: Vector2 = target_sprite.texture.get_size() * target_sprite.scale
		mat.set_shader_parameter("clip_tex", target_sprite.texture)
		mat.set_shader_parameter("clip_rect", Vector4(target_sprite.position.x, target_sprite.position.y, tsz.x, tsz.y))
		mat.set_shader_parameter("use_clip_tex", true)

	sp.material = mat
	_scar_layer.add_child(sp)
	_scar_nodes_2d.append(sp)
	stats["scars_2d"] = int(stats["scars_2d"]) + 1


func _push_particle(pt: Dictionary) -> void:
	if particles.size() >= MAX_PARTICLES:
		particles.pop_front()
	particles.append(pt)


func _spawn_impact_flash(pos: Vector2, col: Color, radius: float) -> void:
	impact_flashes.append({"pos": pos, "col": col, "radius": radius * 1.25, "age": 0.0, "life": 0.15, "rot": rng.randf_range(0.0, PI)})
	if is_instance_valid(_emissive_layer):
		_emissive_layer.queue_redraw()


func _spawn_sparks(pos: Vector2, dir_x: int, count: int, core: Color, tail: Color) -> void:
	var base_dir := float(dir_x) if dir_x != 0 else 1.0
	for _i in count:
		var ang := rng.randf_range(-1.25, 0.95)
		var spd := rng.randf_range(310.0, 790.0)
		var v := Vector2(base_dir * cos(ang) * spd, sin(ang) * spd - rng.randf_range(55.0, 185.0))
		_push_particle({
			"kind": "spark",
			"pos": pos + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0)),
			"vel": v,
			"age": 0.0,
			"life": rng.randf_range(0.20, 0.40),
			"size": rng.randf_range(1.55, 2.25) if _i % 3 == 0 else rng.randf_range(0.65, 1.18),
			"col": core,
			"tail": tail,
		})


func _spawn_anemone_petals(pos: Vector2, facing: int, count: int, tint: Color, boost: float, include_blossom: bool) -> void:
	for i in count:
		var dir_x := float(facing) if facing != 0 else (-1.0 if rng.randf() < 0.5 else 1.0)
		var is_head := include_blossom and (i == 0 or (count >= 5 and i == 3))
		var cell := D_ANEMONE_HEAD if is_head else (D_PETAL_A if rng.randf() < 0.55 else D_PETAL_B)
		var vx := dir_x * rng.randf_range(95.0, 290.0) * boost + rng.randf_range(-55.0, 55.0)
		var vy := -rng.randf_range(125.0, 275.0) * boost
		_push_particle({
			"kind": "flora",
			"cell": cell,
			"pos": pos + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-20.0, 8.0)),
			"vel": Vector2(vx, vy),
			"age": 0.0,
			"life": rng.randf_range(1.05, 1.85),
			"size": rng.randf_range(26.0, 34.0) if is_head else rng.randf_range(17.0, 25.0),
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-3.6, 3.6) if is_head else rng.randf_range(-5.2, 5.2),
			"flip": rng.randf_range(0.0, TAU),
			"flip_spd": rng.randf_range(3.2, 6.4) if is_head else rng.randf_range(5.0, 9.2),
			"phase": rng.randf_range(0.0, TAU),
			"freq": rng.randf_range(4.6, 7.8),
			"flutter": rng.randf_range(125.0, 215.0),
			"grav": rng.randf_range(150.0, 225.0),
			"max_vy": rng.randf_range(64.0, 108.0),
			"col": tint,
		})


func _spawn_wildflower_burst(pos: Vector2, facing: int, tint: Color, boost: float) -> void:
	for i in 4:
		var dir_x := float(facing) if facing != 0 else (-1.0 if rng.randf() < 0.5 else 1.0)
		var is_head := (i == 0)
		var cell := D_STAR_HEAD if is_head else (D_PETAL_A if i % 2 == 0 else D_PETAL_B)
		var vx := dir_x * rng.randf_range(95.0, 280.0) * boost + rng.randf_range(-55.0, 55.0)
		var vy := -rng.randf_range(120.0, 265.0) * boost
		_push_particle({
			"kind": "flora",
			"cell": cell,
			"pos": pos + Vector2(rng.randf_range(-18.0, 18.0), rng.randf_range(-18.0, 8.0)),
			"vel": Vector2(vx, vy),
			"age": 0.0,
			"life": rng.randf_range(0.95, 1.70),
			"size": rng.randf_range(24.0, 32.0) if is_head else rng.randf_range(16.0, 23.0),
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-4.5, 4.5),
			"flip": rng.randf_range(0.0, TAU),
			"flip_spd": rng.randf_range(4.2, 8.2),
			"phase": rng.randf_range(0.0, TAU),
			"freq": rng.randf_range(4.8, 8.2),
			"flutter": rng.randf_range(115.0, 200.0),
			"grav": rng.randf_range(155.0, 230.0),
			"max_vy": rng.randf_range(66.0, 112.0),
			"col": tint,
		})


func _spawn_foliage_pieces(pos: Vector2, facing: int, count: int, cell: int, tint: Color, boost: float) -> void:
	for _i in count:
		var dir_x := float(facing) if facing != 0 else (-1.0 if rng.randf() < 0.5 else 1.0)
		var vx := dir_x * rng.randf_range(95.0, 275.0) * boost + rng.randf_range(-65.0, 65.0)
		var vy := -rng.randf_range(125.0, 265.0) * boost
		var sz := rng.randf_range(28.0, 40.0) if cell == D_FERN_FROND else (rng.randf_range(24.0, 32.0) if cell == D_ANEMONE_LEAF else rng.randf_range(22.0, 32.0))
		_push_particle({
			"kind": "flora",
			"cell": cell,
			"pos": pos + Vector2(rng.randf_range(-18.0, 18.0), rng.randf_range(-16.0, 8.0)),
			"vel": Vector2(vx, vy),
			"age": 0.0,
			"life": rng.randf_range(0.85, 1.50),
			"size": sz,
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-6.5, 6.5),
			"flip": rng.randf_range(0.0, TAU),
			"flip_spd": rng.randf_range(4.0, 7.6),
			"phase": rng.randf_range(0.0, TAU),
			"freq": rng.randf_range(5.2, 8.4),
			"flutter": rng.randf_range(105.0, 185.0),
			"grav": rng.randf_range(215.0, 315.0),
			"max_vy": rng.randf_range(98.0, 155.0),
			"col": tint,
		})


func _spawn_leaves(pos: Vector2, count: int, tint: Color) -> void:
	for _i in count:
		_push_particle({
			"kind": "flora",
			"cell": D_OAK_LEAF,
			"pos": pos + Vector2(rng.randf_range(-42.0, 42.0), rng.randf_range(-24.0, 24.0)),
			"vel": Vector2(rng.randf_range(-55.0, 55.0), rng.randf_range(-35.0, 25.0)),
			"age": 0.0,
			"life": rng.randf_range(1.35, 2.35),
			"size": rng.randf_range(24.0, 34.0),
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-3.2, 3.2),
			"flip": rng.randf_range(0.0, TAU),
			"flip_spd": rng.randf_range(2.8, 5.4),
			"phase": rng.randf_range(0.0, TAU),
			"freq": rng.randf_range(3.6, 6.0),
			"flutter": rng.randf_range(115.0, 190.0),
			"grav": rng.randf_range(92.0, 140.0),
			"max_vy": rng.randf_range(56.0, 92.0),
			"col": tint,
		})


func _spawn_wood_chips(pos: Vector2, dir_x: int, count: int, floor_y: float, scale_m: float) -> void:
	var bx := float(dir_x) if dir_x != 0 else 0.0
	for i in count:
		var spread := (bx * rng.randf_range(95.0, 290.0)) if dir_x != 0 else rng.randf_range(-210.0, 210.0)
		var cell := D_WOOD_SPLINTER if (i % 3 != 0) else D_WOOD_BARK
		_push_particle({
			"kind": "rigid",
			"cell": cell,
			"pos": pos + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-14.0, 10.0)),
			"vel": Vector2(spread, -rng.randf_range(120.0, 305.0) * scale_m),
			"age": 0.0,
			"life": rng.randf_range(0.48, 0.90),
			"size": rng.randf_range(18.0, 28.0) * scale_m if cell == D_WOOD_SPLINTER else rng.randf_range(13.0, 21.0) * scale_m,
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-13.0, 13.0),
			"col": Color.WHITE,
			"floor_y": floor_y + rng.randf_range(-2.0, 5.0),
		})


func _spawn_rigid_debris(pos: Vector2, base_vel: Vector2, count: int, cell: int, tint: Color, floor_y: float, scale_m: float, mix_moss: bool = false) -> void:
	for i in count:
		var vx := base_vel.x * rng.randf_range(0.45, 1.35) + rng.randf_range(-115.0, 115.0)
		var vy := base_vel.y * rng.randf_range(0.60, 1.35) - rng.randf_range(30.0, 120.0)
		var c_idx := D_STONE_MOSS if (mix_moss and i % 3 == 0) else cell
		_push_particle({
			"kind": "rigid",
			"cell": c_idx,
			"pos": pos + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 4.0)),
			"vel": Vector2(vx, vy),
			"age": 0.0,
			"life": rng.randf_range(0.42, 0.80),
			"size": rng.randf_range(12.0, 20.0) * scale_m,
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-11.0, 11.0),
			"col": tint,
			"floor_y": floor_y + rng.randf_range(-3.0, 4.0),
		})


func _spawn_dust(pos: Vector2, dir_x: float, count: int, col: Color, scale_m: float) -> void:
	for _i in count:
		var vx := (dir_x * rng.randf_range(35.0, 125.0)) if absf(dir_x) > 0.01 else rng.randf_range(-115.0, 115.0)
		_push_particle({
			"kind": "dust",
			"pos": pos + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-5.0, 1.0)),
			"vel": Vector2(vx, -rng.randf_range(12.0, 46.0) * scale_m),
			"age": 0.0,
			"life": rng.randf_range(0.24, 0.44),
			"size": rng.randf_range(4.5, 9.5) * scale_m,
			"col": col,
		})


func _debris_src_rect(cell: int) -> Rect2:
	var c := cell % 4
	var r := cell / 4
	return Rect2(float(c) * DEBRIS_CELL, float(r) * DEBRIS_CELL, DEBRIS_CELL, DEBRIS_CELL)


func _draw_emissive() -> void:
	# Self-luminous incandescent sparks & steel clang cross-flashes (stay vivid in dusk/twilight!)
	for fl in impact_flashes:
		var t := clampf(float(fl["age"]) / float(fl["life"]), 0.0, 1.0)
		var alpha := (1.0 - t) * (1.0 - t)
		var r: float = float(fl["radius"]) * (0.45 + 0.85 * sqrt(t))
		var c: Vector2 = fl["pos"]
		var col: Color = fl["col"]
		var rot: float = float(fl["rot"])
		for k in 4:
			var ray := Vector2.from_angle(rot + k * PI * 0.5)
			var span := r * (1.0 if k % 2 == 0 else 0.56)
			_glint(c, ray, span, 3.4 * (1.0 - t), col, alpha)
		_heat(c, r * 0.47, col, alpha)

	for pt in particles:
		if String(pt["kind"]) != "spark":
			continue
		var t := clampf(float(pt["age"]) / float(pt["life"]), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.32, 1.0, t)
		var pos: Vector2 = pt["pos"]
		var vel: Vector2 = pt["vel"]
		var size: float = pt["size"]
		var width := size * (1.0 - 0.53 * t)
		var span := maxf(width, vel.length() * size * 0.024 * (1.0 - t))
		var hot: Color = pt["col"]
		var gold: Color = pt["tail"]
		var ember := gold.lerp(Color("e65e29"), t*t)
		_glint(pos, -vel.normalized(), span, width, ember, fade)
		_heat(pos, width * 3.6, ember, fade * 0.62)
		_emissive_layer.draw_circle(pos, width * .82, Color(hot.lerp(ember,t*t),fade),true,-1,true)


func _heat(center: Vector2, radius: float, color: Color, opacity: float) -> void:
	for i in 4:
		_emissive_layer.draw_circle(center, radius * (1.0 - i * .23), Color(color, opacity * (.07 + i * .06)),true,-1,true)


func _glint(head: Vector2, direction: Vector2, span: float, width: float, color: Color, opacity: float) -> void:
	if opacity<=.001 or width<=.01 or span<=.01 or direction.is_zero_approx():return
	# Build tiny sparks locally. At far slope coordinates, world-space polygon
	# area calculations can round a sub-pixel ember to a degenerate quad.
	_emissive_layer.draw_set_transform(head)
	head=Vector2.ZERO
	var normal := direction.orthogonal() * width
	var tip := head + direction * span
	var shoulder := head + direction * span * .14
	var bright := Color(color.lerp(Color("fff9cf"), .55), opacity)
	var edge := Color(color, opacity * .81)
	_emissive_layer.draw_polygon(PackedVector2Array([head-direction*width, shoulder+normal, tip, shoulder-normal]),
		PackedColorArray([bright,edge,Color(color,0),edge]))
	_emissive_layer.draw_line(head,tip.lerp(head,.61),bright,width*.84,true)
	_emissive_layer.draw_set_transform(Vector2.ZERO)



func _draw() -> void:
	# Physically lit tumbling botanical/wood/stone sprites & soft dust (shaded via debris_lit.gdshader)
	for pt in particles:
		var kind: String = pt["kind"]
		if kind == "spark":
			continue
		var t := clampf(float(pt["age"]) / float(pt["life"]), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.65, 1.0, t)
		var pos: Vector2 = pt["pos"]
		if kind == "flora":
			var s: float = float(pt["size"])
			var flip_scale := 0.28 + 0.72 * absf(cos(float(pt["flip"])))
			var col: Color = pt["col"]
			var src := _debris_src_rect(int(pt["cell"]))
			draw_set_transform(pos, float(pt["rot"]), Vector2(1.0, flip_scale))
			draw_texture_rect_region(DEBRIS_ATLAS, Rect2(-s * 0.5, -s * 0.5, s, s), src, Color(col.r, col.g, col.b, fade * 0.96))
			draw_set_transform(Vector2.ZERO)
		elif kind == "rigid":
			var s: float = float(pt["size"])
			var col: Color = pt["col"]
			var src := _debris_src_rect(int(pt["cell"]))
			draw_set_transform(pos, float(pt["rot"]), Vector2.ONE)
			draw_texture_rect_region(DEBRIS_ATLAS, Rect2(-s * 0.5, -s * 0.5, s, s), src, Color(col.r, col.g, col.b, fade * 0.96))
			draw_set_transform(Vector2.ZERO)
		elif kind == "dust":
			var r: float = float(pt["size"]) * (0.65 + 1.15 * t)
			var col: Color = pt["col"]
			draw_circle(pos, r, Color(col.r, col.g, col.b, col.a * (1.0 - t)))
