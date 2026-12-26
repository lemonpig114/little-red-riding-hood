extends Node2D
## Real 3D Storybook Gouache Midground for Act I (Dawn).
## Renders a unified 3D World3D through two synchronized transparent SubViewports:
##   - Far Midground  (Layer 2 -> z_index = -58, behind ford_backwater at -36, in front of ford_hills at -65)
##   - Near Midground (Layer 1 -> z_index = -34, in front of ford_backwater at -36, behind foreground birches -12 & bridge -8)
## Supports exact 2D-camera-registered weak perspective (FOV_BASE = 22 deg, D_ROAD = 27.78 m),
## unified DirectionalLight3D synced to daylight.solar.view_to_sun / dusk / late, unified wind field,
## and full debug inspection (orbit yaw/pitch, clay/wireframe/ID/depth, sun override, enable toggle).

const FOV_BASE := 22.0
const D_ROAD := 27.7834  # (10.8 / 2) / tan(deg_to_rad(22.0) / 2)
const UNIT_SCALE := 0.01  # 1 m = 100 Godot 2D drawing units

const SH_TERRAIN := preload("res://opening/midground/shaders/midground_terrain.gdshader")
const SH_BARK := preload("res://opening/midground/shaders/midground_bark.gdshader")
const SH_FOLIAGE := preload("res://opening/midground/shaders/midground_foliage.gdshader")
const SH_GRASS := preload("res://opening/midground/shaders/midground_grass.gdshader")
const SH_COTTAGE := preload("res://opening/midground/shaders/midground_cottage.gdshader")

const TEX_TERRAIN := preload("res://opening/midground/textures/terrain_forest_meadow.png")
const TEX_BARK_OAK := preload("res://opening/midground/textures/bark_oak.png")
const TEX_BARK_BIRCH := preload("res://opening/midground/textures/bark_birch_mid.png")
const TEX_LEAF_OAK := preload("res://opening/midground/textures/foliage_cluster_oak.png")
const TEX_LEAF_SHRUB := preload("res://opening/midground/textures/foliage_cluster_shrub.png")
const TEX_LEAF_BIRCH := preload("res://opening/midground/textures/foliage_cluster_birch.png")
const TEX_GRASS := preload("res://opening/midground/textures/grass_tuft_atlas.png")
const TEX_COTTAGE := preload("res://opening/midground/textures/cottage_atlas.png")
const TEX_PAPER := preload("res://opening/midground/textures/paper_grain.png")

const NEAR_RES_SCALE := 0.85
const FAR_RES_SCALE := 0.72

var active := true
var far_vp: SubViewport
var near_vp: SubViewport
var far_cam: Camera3D
var near_cam: Camera3D
var far_sprite: Sprite2D
var near_sprite: Sprite2D
var sun_light: DirectionalLight3D
var world_root: Node3D
var world_env: WorldEnvironment

# Shared material list for per-frame lighting/wind/debug uniform updates
var all_materials: Array[ShaderMaterial] = []
var mat_terrain_near: ShaderMaterial
var mat_terrain_far: ShaderMaterial
var mat_bark_near: ShaderMaterial
var mat_bark_far: ShaderMaterial
var mat_bark_birch: ShaderMaterial
var mat_canopy_near: ShaderMaterial
var mat_canopy_far: ShaderMaterial
var mat_canopy_birch: ShaderMaterial
var mat_shrub_near: ShaderMaterial
var mat_shrub_far: ShaderMaterial
var mat_cottage: ShaderMaterial
var mat_grass_near: ShaderMaterial
var mat_grass_far: ShaderMaterial

# Spatial chunk containers for clean frustum/distance culling: [node, x_min_2d, x_max_2d]
var zone_nodes: Array = []

# Debug / QA inspection overrides (never active during normal gameplay!)
var debug_mode := 0              # 0=gouache, 1=clay, 2=object_id, 3=depth
var debug_wireframe := false
var debug_yaw_deg := 0.0         # Orbit yaw around look pivot (e.g., -20 / +20 deg!)
var debug_pitch_deg := 0.0
var debug_pivot_depth := 6.5     # Pivot distance behind road plane for orbit proofs
var debug_combined_view := false # Render both Layer 1+2 into near_cam for full-world orbit views
var debug_sun_override := false
var debug_sun_cast := Vector2(0.26, 0.105)
var debug_sun_dusk := 0.0
var debug_sun_late := 0.0
var debug_calibration_node: Node3D = null

var last_vp_size := Vector2i.ZERO
var last_near_size := Vector2i.ZERO
var last_far_size := Vector2i.ZERO
var _scene_ref = null


func _make_mat(shader: Shader, id_col: Color, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("paper_tex", TEX_PAPER)
	m.set_shader_parameter("object_id_color", id_col)
	for k in params:
		m.set_shader_parameter(k, params[k])
	all_materials.append(m)
	return m


func _init_materials() -> void:
	mat_terrain_near = _make_mat(SH_TERRAIN, Color("26c6da"), {
		"ground_tex": TEX_TERRAIN,
		"uv_tile": Vector2(0.085, 0.115),
		"aerial_near": 31.0,
		"aerial_far": 56.0,
		"aerial_max": 0.22,
	})
	mat_terrain_far = _make_mat(SH_TERRAIN, Color("00acc1"), {
		"ground_tex": TEX_TERRAIN,
		"uv_tile": Vector2(0.065, 0.095),
		"aerial_near": 32.0,
		"aerial_far": 54.0,
		"aerial_max": 0.36,
	})
	mat_bark_near = _make_mat(SH_BARK, Color("ec407a"), {
		"bark_tex": TEX_BARK_OAK,
		"uv_scale_y": 0.85,
		"aerial_near": 31.0,
		"aerial_far": 56.0,
		"aerial_max": 0.22,
	})
	mat_bark_far = _make_mat(SH_BARK, Color("ab47bc"), {
		"bark_tex": TEX_BARK_OAK,
		"uv_scale_y": 0.85,
		"aerial_near": 32.0,
		"aerial_far": 54.0,
		"aerial_max": 0.40,
	})
	mat_bark_birch = _make_mat(SH_BARK, Color("f06292"), {
		"bark_tex": TEX_BARK_BIRCH,
		"uv_scale_y": 0.85,
		"aerial_near": 30.0,
		"aerial_far": 54.0,
		"aerial_max": 0.34,
	})
	mat_canopy_near = _make_mat(SH_FOLIAGE, Color("9ccc65"), {
		"leaf_tex": TEX_LEAF_OAK,
		"alpha_cutoff": 0.40,
		"sway_amp": 0.10,
		"translucency_amt": 0.56,
		"rim_amt": 0.62,
		"aerial_near": 31.0,
		"aerial_far": 56.0,
		"aerial_max": 0.22,
	})
	mat_canopy_far = _make_mat(SH_FOLIAGE, Color("4db6ac"), {
		"leaf_tex": TEX_LEAF_OAK,
		"alpha_cutoff": 0.40,
		"sway_amp": 0.07,
		"translucency_amt": 0.52,
		"rim_amt": 0.60,
		"aerial_near": 32.0,
		"aerial_far": 54.0,
		"aerial_max": 0.38,
	})
	mat_canopy_birch = _make_mat(SH_FOLIAGE, Color("81c784"), {
		"leaf_tex": TEX_LEAF_BIRCH,
		"alpha_cutoff": 0.38,
		"sway_amp": 0.09,
		"translucency_amt": 0.55,
		"rim_amt": 0.54,
		"aerial_near": 30.0,
		"aerial_far": 54.0,
		"aerial_max": 0.34,
	})
	mat_shrub_near = _make_mat(SH_FOLIAGE, Color("ffa726"), {
		"leaf_tex": TEX_LEAF_SHRUB,
		"alpha_cutoff": 0.40,
		"sway_amp": 0.06,
		"translucency_amt": 0.34,
		"rim_amt": 0.44,
		"aerial_near": 31.0,
		"aerial_far": 56.0,
		"aerial_max": 0.22,
	})
	mat_shrub_far = _make_mat(SH_FOLIAGE, Color("ff7043"), {
		"leaf_tex": TEX_LEAF_SHRUB,
		"alpha_cutoff": 0.40,
		"sway_amp": 0.04,
		"translucency_amt": 0.34,
		"rim_amt": 0.48,
		"aerial_near": 32.0,
		"aerial_far": 54.0,
		"aerial_max": 0.38,
	})
	mat_cottage = _make_mat(SH_COTTAGE, Color("ff1744"), {
		"cottage_tex": TEX_COTTAGE,
		"aerial_near": 34.0,
		"aerial_far": 58.0,
		"aerial_max": 0.26,
	})
	mat_grass_near = _make_mat(SH_GRASS, Color("ffee58"), {
		"grass_atlas": TEX_GRASS,
		"alpha_cutoff": 0.36,
		"aerial_near": 31.0,
		"aerial_far": 56.0,
		"aerial_max": 0.20,
	})
	mat_grass_far = _make_mat(SH_GRASS, Color("ffd54f"), {
		"grass_atlas": TEX_GRASS,
		"alpha_cutoff": 0.36,
		"aerial_near": 32.0,
		"aerial_far": 54.0,
		"aerial_max": 0.36,
	})


func _configure_viewport(vp: SubViewport, size: Vector2i) -> void:
	vp.size = size
	vp.transparent_bg = true
	vp.gui_disable_input = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_debanding = false
	vp.positional_shadow_atlas_size = 0
	vp.mesh_lod_threshold = 2.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _configure_camera(cam: Camera3D, cull_mask: int) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = FOV_BASE
	cam.near = 1.5
	cam.far = 140.0
	cam.cull_mask = cull_mask
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _load_glb_mesh(parent: Node3D, res_path: String, mat: ShaderMaterial, layer_mask: int, cast_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path) as PackedScene
	if not packed:
		return null
	var inst := packed.instantiate()
	parent.add_child(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		mi.layers = layer_mask
		mi.material_override = mat
		mi.cast_shadow = cast_shadow
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return inst


func _extract_first_mesh(res_path: String) -> Mesh:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path) as PackedScene
	if not packed:
		return null
	var tmp := packed.instantiate()
	var found: Mesh = null
	for mi in tmp.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			found = mi.mesh
			break
	tmp.free()
	return found


func _build_flora_multimeshes(tuft_mesh: Mesh, json_path: String, chunk_parents: Dictionary) -> void:
	if tuft_mesh == null or not FileAccess.file_exists(json_path):
		return
	var text := FileAccess.get_file_as_string(json_path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_ARRAY:
		return
	var grouped: Dictionary = {}
	for item in data:
		var key: String = str(item["chunk"])
		if not grouped.has(key):
			grouped[key] = []
		grouped[key].append(item)

	for key in grouped:
		if not chunk_parents.has(key):
			continue
		var items: Array = grouped[key]
		if items.is_empty():
			continue
		var parent: Node3D = chunk_parents[key][0]
		var layer_mask: int = chunk_parents[key][1]
		var mat: ShaderMaterial = chunk_parents[key][2]

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = tuft_mesh
		mm.instance_count = items.size()

		for i in items.size():
			var it: Dictionary = items[i]
			var p: Array = it["pos"]
			var sl: Array = it["slope"]
			var sc: float = float(it["scale"])
			var yaw: float = float(it["yaw"])
			var cell: Array = it["cell"]
			var tint: Array = it["tint"]
			var phase: float = float(it["phase"])

			# Tilt slightly with hillside slope normal so tufts sit flush on slopes!
			var up := Vector3(-float(sl[0]) * 0.45, 1.0, float(sl[1]) * 0.45).normalized()
			var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
			var right := up.cross(fwd).normalized()
			fwd = right.cross(up).normalized()
			var basis := Basis(right * sc, up * sc, fwd * sc)
			mm.set_instance_transform(i, Transform3D(basis, Vector3(float(p[0]), float(p[1]), float(p[2]))))
			mm.set_instance_color(i, Color(float(tint[0]), float(tint[1]), float(tint[2]), 1.0))
			mm.set_instance_custom_data(i, Color(float(cell[0]), float(cell[1]), phase, 0.0))

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Flora_" + key
		mmi.multimesh = mm
		mmi.layers = layer_mask
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.visibility_range_end = 46.0
		parent.add_child(mmi)


func build(scene) -> void:
	_scene_ref = scene
	_init_materials()

	var vp_size := Vector2i(1280, 720)
	if scene.get_viewport():
		var s_sz := Vector2i(scene.get_viewport().size)
		if s_sz.x >= 320 and s_sz.y >= 180:
			vp_size = Vector2i(mini(s_sz.x, 1920), mini(s_sz.y, 1080))
	last_vp_size = vp_size
	last_near_size = Vector2i(maxi(320, int(vp_size.x * NEAR_RES_SCALE)), maxi(180, int(vp_size.y * NEAR_RES_SCALE)))
	last_far_size = Vector2i(maxi(320, int(vp_size.x * FAR_RES_SCALE)), maxi(180, int(vp_size.y * FAR_RES_SCALE)))

	# Soft painterly directional shadow atlas (1536 px keeps soft gouache shadow edges & cuts shadow fill-rate ~7x!)
	RenderingServer.directional_shadow_atlas_set_size(1536, false)

	# Far SubViewport owns the single unified World3D!
	far_vp = preload("res://scripts/scenery_view.gd").new()
	far_vp.name = "MidgroundFarVP"
	far_vp.world_3d = World3D.new()
	_configure_viewport(far_vp, last_far_size)
	add_child(far_vp)

	# Near SubViewport shares the EXACT SAME World3D (same DirectionalLight3D & shadows)!
	near_vp = preload("res://scripts/scenery_view.gd").new()
	near_vp.name = "MidgroundNearVP"
	near_vp.world_3d = far_vp.world_3d
	_configure_viewport(near_vp, last_near_size)
	add_child(near_vp)

	# World Environment: Linear tonemapping preserves exact sRGB storybook gouache pigments!
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	world_env = WorldEnvironment.new()
	world_env.environment = env
	far_vp.add_child(world_env)

	# Unified World Directional Sun Light (single orthographic shadow map covers the active view cleanly & fast!)
	sun_light = DirectionalLight3D.new()
	sun_light.name = "ActISunLight"
	sun_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	sun_light.light_color = Color.WHITE
	sun_light.light_energy = 1.0
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.05
	sun_light.shadow_normal_bias = 0.90
	sun_light.shadow_blur = 2.10
	sun_light.shadow_opacity = 0.88
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance = 56.0
	sun_light.layers = 3
	sun_light.light_cull_mask = 3
	far_vp.add_child(sun_light)

	far_cam = Camera3D.new()
	far_cam.name = "FarMidgroundCam"
	_configure_camera(far_cam, 2)  # Layer 2 only
	far_vp.add_child(far_cam)

	near_cam = Camera3D.new()
	near_cam.name = "NearMidgroundCam"
	_configure_camera(near_cam, 1)  # Layer 1 only
	near_vp.add_child(near_cam)

	world_root = Node3D.new()
	world_root.name = "MidgroundWorldRoot"
	far_vp.add_child(world_root)

	# Load 3D geometry chunks!
	var base := "res://opening/midground/assets/"
	var chunk_parents: Dictionary = {}

	# Near Bank Chunks (Layer 1 -> drawn at z_index = -34, IN FRONT of ford_backwater -36!)
	var near_specs := [
		["west",  12600.0, 19800.0],
		["woods", 16000.0, 22400.0],
		["east",  20200.0, 26500.0],
	]
	for sp in near_specs:
		var cname: String = sp[0]
		var znode := Node3D.new()
		znode.name = "Zone_Near_" + cname
		world_root.add_child(znode)
		_load_glb_mesh(znode, base + "forest_near_%s_terrain.glb" % cname, mat_terrain_near, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_load_glb_mesh(znode, base + "forest_near_%s_trunks.glb" % cname, mat_bark_near, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_load_glb_mesh(znode, base + "forest_near_%s_canopy.glb" % cname, mat_canopy_near, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_load_glb_mesh(znode, base + "forest_near_%s_shrubs.glb" % cname, mat_shrub_near, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		zone_nodes.append([znode, sp[1], sp[2]])
		chunk_parents[cname] = [znode, 1, mat_grass_near]

	# Far Woodland Chunk (Layer 2 -> behind ford_backwater, replaces ford2_downs western woods!)
	var far_woods := Node3D.new()
	far_woods.name = "Zone_Far_Woods"
	world_root.add_child(far_woods)
	_load_glb_mesh(far_woods, base + "forest_far_woods_terrain.glb", mat_terrain_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_load_glb_mesh(far_woods, base + "forest_far_woods_trunks.glb", mat_bark_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_load_glb_mesh(far_woods, base + "forest_far_woods_canopy.glb", mat_canopy_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_load_glb_mesh(far_woods, base + "forest_far_woods_shrubs.glb", mat_shrub_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	zone_nodes.append([far_woods, 12600.0, 21400.0])

	# Far River Valley + Grandma's Cottage & Three Old Oaks (Layer 2 -> behind ford_backwater!)
	var far_cottage := Node3D.new()
	far_cottage.name = "Zone_Far_Cottage"
	world_root.add_child(far_cottage)
	_load_glb_mesh(far_cottage, base + "cottage_far_terrain.glb", mat_terrain_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_load_glb_mesh(far_cottage, base + "cottage_far_house.glb", mat_cottage, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_load_glb_mesh(far_cottage, base + "cottage_far_trunks.glb", mat_bark_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_load_glb_mesh(far_cottage, base + "cottage_far_canopy.glb", mat_canopy_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_load_glb_mesh(far_cottage, base + "cottage_far_shrubs.glb", mat_shrub_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	zone_nodes.append([far_cottage, 17400.0, 26500.0])
	chunk_parents["cottage"] = [far_cottage, 2, mat_grass_far]

	# Early Act I Midground (Forest Entry, Wolf Encounter, Fork Overlook, Pasture Copses) - loaded if present!
	var early_near := Node3D.new()
	early_near.name = "Zone_Early_Near"
	world_root.add_child(early_near)
	if ResourceLoader.exists(base + "early_near_terrain.glb"):
		_load_glb_mesh(early_near, base + "early_near_terrain.glb", mat_terrain_near, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_load_glb_mesh(early_near, base + "early_near_trunks.glb", mat_bark_birch, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_load_glb_mesh(early_near, base + "early_near_canopy.glb", mat_canopy_birch, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_load_glb_mesh(early_near, base + "early_near_shrubs.glb", mat_shrub_near, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		zone_nodes.append([early_near, -1600.0, 15200.0])
		chunk_parents["early_near"] = [early_near, 1, mat_grass_near]

	var early_far := Node3D.new()
	early_far.name = "Zone_Early_Far"
	world_root.add_child(early_far)
	if ResourceLoader.exists(base + "early_far_terrain.glb"):
		_load_glb_mesh(early_far, base + "early_far_terrain.glb", mat_terrain_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_load_glb_mesh(early_far, base + "early_far_trunks.glb", mat_bark_birch, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_load_glb_mesh(early_far, base + "early_far_canopy.glb", mat_canopy_birch, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_load_glb_mesh(early_far, base + "early_far_shrubs.glb", mat_shrub_far, 2, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		zone_nodes.append([early_far, 4200.0, 15200.0])

	# Build 3D MultiMesh grass & wildflower tufts!
	var tuft_mesh := _extract_first_mesh(base + "grass_tuft_3d.glb")
	_build_flora_multimeshes(tuft_mesh, base + "forest_flora_scatter.json", chunk_parents)
	_build_flora_multimeshes(tuft_mesh, base + "cottage_flora_scatter.json", chunk_parents)
	_build_flora_multimeshes(tuft_mesh, base + "early_flora_scatter.json", chunk_parents)

	# Display Sprites anchored at exact z_index layers in dawn.gd's 2D world!
	far_sprite = Sprite2D.new()
	far_sprite.name = "MidgroundFarDisplay"
	far_sprite.centered = true
	far_sprite.texture = far_vp.get_texture()
	far_sprite.z_index = -58
	far_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	far_sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	scene.add_child(far_sprite)

	near_sprite = Sprite2D.new()
	near_sprite.name = "MidgroundNearDisplay"
	near_sprite.centered = true
	near_sprite.texture = near_vp.get_texture()
	near_sprite.z_index = -34
	near_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	near_sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near_sprite.material=ShaderMaterial.new()
	near_sprite.material.shader=preload("shaders/meadow_edge.gdshader")
	scene.add_child(near_sprite)


func set_enabled(on: bool) -> void:
	active = on
	if far_sprite:
		far_sprite.visible = on
	if near_sprite:
		near_sprite.visible = on
	if far_vp:
		far_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if near_vp:
		near_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func set_debug(mode: int, wireframe := false, yaw_deg := 0.0, pitch_deg := 0.0, pivot_depth := 6.5, combined := false) -> void:
	debug_mode = mode
	debug_wireframe = wireframe
	debug_yaw_deg = yaw_deg
	debug_pitch_deg = pitch_deg
	debug_pivot_depth = pivot_depth
	debug_combined_view = combined
	for m in all_materials:
		m.set_shader_parameter("debug_mode", debug_mode)
	var dd := Viewport.DEBUG_DRAW_WIREFRAME if wireframe else Viewport.DEBUG_DRAW_DISABLED
	if far_vp:
		far_vp.debug_draw = dd
	if near_vp:
		near_vp.debug_draw = dd
	if combined:
		near_cam.cull_mask = 3
		far_sprite.visible = false
	else:
		near_cam.cull_mask = 1
		far_cam.cull_mask = 2
		far_sprite.visible = active


func add_calibration_rig(world_x_m: float, ground_y_m: float, depth_m: float) -> void:
	## Optional geometric shadow-projection calibration pole + flat & sloped pads (Brief §05).
	if debug_calibration_node and is_instance_valid(debug_calibration_node):
		debug_calibration_node.queue_free()
	var root_n := Node3D.new()
	root_n.name = "ShadowCalibrationRig"
	root_n.position = Vector3(world_x_m, ground_y_m, -depth_m)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.09
	cyl.height = 3.0
	pole.mesh = cyl
	pole.position = Vector3(0.0, 1.5, 0.0)
	pole.layers = 1
	pole.material_override = mat_cottage
	root_n.add_child(pole)
	var pad := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(5.0, 0.08, 3.0)
	pad.mesh = box
	pad.position = Vector3(1.2, 0.04, 0.0)
	pad.layers = 1
	pad.material_override = mat_terrain_near
	root_n.add_child(pad)
	world_root.add_child(root_n)
	debug_calibration_node = root_n


func suspend() -> void:
	if far_vp:
		far_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if near_vp:
		near_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func sync(scene, dusk: float, late: float, draw_road := true) -> void:
	if not active or not far_vp or not near_vp:
		return

	# Sync SubViewport pixel resolution to active window (scaled cleanly for fast painterly 60 FPS!)
	var win_sz := Vector2i(scene.get_viewport().size)
	if win_sz.x >= 320 and win_sz.y >= 180:
		var target_sz := Vector2i(mini(win_sz.x, 1920), mini(win_sz.y, 1080))
		if target_sz != last_vp_size:
			last_vp_size = target_sz
			last_near_size = Vector2i(maxi(320, int(target_sz.x * NEAR_RES_SCALE)), maxi(180, int(target_sz.y * NEAR_RES_SCALE)))
			last_far_size = Vector2i(maxi(320, int(target_sz.x * FAR_RES_SCALE)), maxi(180, int(target_sz.y * FAR_RES_SCALE)))
			far_vp.size = last_far_size
			near_vp.size = last_near_size

	# Read exact camera state (aligned to Camera2D center & optical zoom!)
	var cam2d: Camera2D = scene.cam
	var cam_pos := cam2d.position
	var cam_zoom := cam2d.zoom
	var view_size: Vector2 = scene.get_viewport_rect().size
	var visible_world := view_size / cam_zoom
	# The valley copies interpolate these transforms on the way back up the
	# stairs. Keep them current even while neither texture is being sampled.
	far_sprite.position = cam_pos
	far_sprite.scale = visible_world / Vector2(last_far_size)
	near_sprite.position = cam_pos
	near_sprite.scale = visible_world / Vector2(last_near_size)
	if not draw_road:
		suspend()
		return

	# Match 3D Camera FOV optically to Camera2D.zoom so D_ROAD stays constant!
	# tan(fov / 2) = (visible_world.y * UNIT_SCALE * 0.5) / D_ROAD
	var half_h_m := visible_world.y * UNIT_SCALE * 0.5
	var fov_deg := clampf(rad_to_deg(2.0 * atan(half_h_m / D_ROAD)), 5.0, 60.0)

	var base_cam_pos := Vector3(cam_pos.x * UNIT_SCALE, -cam_pos.y * UNIT_SCALE, D_ROAD)
	var cam_xform := Transform3D(Basis.IDENTITY, base_cam_pos)

	if absf(debug_yaw_deg) > 0.01 or absf(debug_pitch_deg) > 0.01:
		var pivot := Vector3(cam_pos.x * UNIT_SCALE, -cam_pos.y * UNIT_SCALE, -debug_pivot_depth)
		var offset := base_cam_pos - pivot
		var rot := Basis(Vector3.UP, deg_to_rad(debug_yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(debug_pitch_deg))
		var orb_pos := pivot + rot * offset
		cam_xform = Transform3D().translated(orb_pos).looking_at(pivot, Vector3.UP)

	far_cam.fov = fov_deg
	near_cam.fov = fov_deg
	far_cam.global_transform = cam_xform
	near_cam.global_transform = cam_xform

	# Lock display sprites pixel-for-pixel to Camera2D!
	var show_far := (not debug_combined_view) and (cam_pos.x > 6400.0 or debug_mode != 0)
	var show_near := (cam_pos.x > 1200.0 or debug_mode != 0)
	# The last 3D treeline ends behind the painted hazel hedge.
	far_sprite.self_modulate.a = 1.0 - smoothstep(23800.0, 24900.0, cam_pos.x) if debug_mode == 0 else 1.0
	show_far = show_far and far_sprite.self_modulate.a > 0.0
	far_sprite.visible = show_far
	near_sprite.visible = show_near
	far_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_far else SubViewport.UPDATE_DISABLED
	near_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_near else SubViewport.UPDATE_DISABLED

	# Keep all zones enabled so hardware frustum culling handles them with ZERO mid-walk pipeline stalls!
	for entry in zone_nodes:
		var znode: Node3D = entry[0]
		if not znode.visible:
			znode.visible = true

	# Unified World Sun Direction & Gouache Palette Ramp (synced with daylight.gd!)
	var use_dusk := debug_sun_dusk if debug_sun_override else dusk
	var use_late := debug_sun_late if debug_sun_override else late
	# Use the uncompressed direction. Only the painted road flattens depth.
	var ray_travel: Vector3 = -scene.daylight.solar.view_to_sun
	if debug_sun_override:
		ray_travel = Vector3(debug_sun_cast.x, -1.0, debug_sun_cast.y * 2.25).normalized()
	# Parallel rays have no position. Avoid translating the light with the hero.
	if not sun_light.global_basis.z.is_equal_approx(-ray_travel):
		sun_light.global_basis = Basis.looking_at(ray_travel, Vector3.UP)
		if scene.travel.snap:
			sun_light.reset_physics_interpolation()

	# Luminous storybook gouache lighting tints (morning -> golden birch woods -> bridge sunset -> twilight)!
	# Rich saturated warm sunlit yellow-greens & ochres; cool olive-sage / dusty mauve shadows (never black or chalky!).
	var lit_morn := Color(1.06, 1.04, 0.88)
	var lit_dusk := Color(1.24, 0.94, 0.60)
	var lit_late := Color(1.12, 0.82, 0.60)
	var lit_col := lit_morn.lerp(lit_dusk, use_dusk).lerp(lit_late, use_late * 0.58)

	var shd_morn := Color(0.58, 0.70, 0.62)
	var shd_dusk := Color(0.76, 0.60, 0.52)
	var shd_late := Color(0.68, 0.52, 0.54)
	var shd_col := shd_morn.lerp(shd_dusk, use_dusk).lerp(shd_late, use_late * 0.52)

	var bounce_morn := Color(0.06, 0.09, 0.07)
	var bounce_dusk := Color(0.14, 0.09, 0.07)
	var bounce_late := Color(0.11, 0.07, 0.09)
	var bounce_col := bounce_morn.lerp(bounce_dusk, use_dusk).lerp(bounce_late, use_late * 0.50)

	var rim_morn := Color(1.08, 1.04, 0.70)
	var rim_dusk := Color(1.36, 0.90, 0.40)
	var rim_col := rim_morn.lerp(rim_dusk, use_dusk)
	if not debug_sun_override:
		# Keep warm golden twilight glow readable even at late sunset on the east bank!
		var sun_k := maxf(0.50, float(scene.daylight.solar.sunlight))
		lit_col = shd_col.lerp(lit_col, sun_k)
		rim_col *= sun_k

	var air_morn := Color(0.72, 0.82, 0.70)
	var air_dusk := Color(0.94, 0.72, 0.54)
	var air_late := Color(0.80, 0.58, 0.58)
	var air_col := air_morn.lerp(air_dusk, use_dusk).lerp(air_late, use_late * 0.62)

	var evening_w := clampf((use_dusk * 1.15 - use_late * 0.15) * (scene.daylight.strength if not debug_sun_override else 1.0), 0.0, 1.3)
	var t_sec: float = scene.time

	for m in all_materials:
		m.set_shader_parameter("seconds", t_sec)
		m.set_shader_parameter("sun_lit_tint", lit_col)
		m.set_shader_parameter("sky_shadow_tint", shd_col)
		m.set_shader_parameter("sky_bounce_lift", bounce_col)
		m.set_shader_parameter("rim_sun_color", rim_col)
		m.set_shader_parameter("evening_warmth", evening_w)
		m.set_shader_parameter("aerial_color", air_col)
