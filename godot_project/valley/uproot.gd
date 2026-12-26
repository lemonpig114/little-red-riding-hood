extends Node2D
# Open-air Root Crown (根盘口) terrain, playable mossy boulders, natural curved
# boughs / highland terraces, and living green climbing vine queries.
# Synced 1:1 with tools/root_crown_profile.py -> grove/uproot.json.
# Note: Vine climbing is temporarily unlocked by default in vine_climb.gd
# (`TEMP_CLIMB_UNLOCKED_BY_DEFAULT := true`); turn it off there when progression hooks up.

const DATA = preload("grove/uproot.json")

var spec: Dictionary = DATA.data
var bank: Array = spec.bank
var deck: Vector3
var east: Vector2
var hollow_landmark: Vector2
var giant_oak: Vector2
var vines: Array = []
var drop_bodies: Array = []
var surface_by_body: Dictionary = {}
var props3d: Dictionary = {}
var flight := false


func _init():
	deck = Vector3(spec.rabbit[0], spec.rabbit[1], spec.rabbit[2])
	east = _vec2("east")
	hollow_landmark = _vec2("hollow_landmark")
	giant_oak = _vec2("giant_oak")
	vines.clear()
	for v in spec.get("vines", []):
		var pts: Array[Vector2] = []
		var top_y := 1e9
		var bot_y := -1e9
		for p in v.points:
			var pt := Vector2(float(p[0]), float(p[1]))
			pts.append(pt)
			top_y = minf(top_y, pt.y)
			bot_y = maxf(bot_y, pt.y)
		var et = v.get("exit_top", [pts[pts.size() - 1].x, top_y])
		vines.append({
			"id": String(v.id),
			"label": String(v.get("label", "")),
			"points": pts,
			"top_y": top_y,
			"bot_y": bot_y,
			"exit_top": Vector2(float(et[0]), float(et[1])),
		})


func _vec2(key: String) -> Vector2:
	var a = spec.get(key, [0.0, 0.0])
	return Vector2(float(a[0]), float(a[1]))


func ground(x: float) -> float:
	if x <= bank[0][0]:
		return bank[0][1]
	for i in range(1, bank.size()):
		var b = bank[i]
		if x > b[0]:
			continue
		var a = bank[i - 1]
		var w: float = b[0] - a[0]
		var t: float = (x - a[0]) / w
		return lerpf(a[1], b[1], t * t * (3.0 - 2.0 * t)) + w * t * (1.0 - t) * (a[2] * (1.0 - t) - b[2] * t)
	return bank.back()[1]


func build(game, platforms: Array):
	drop_bodies.clear()
	surface_by_body.clear()
	# 1. Continuous naturally undulating mid-level main road (Hermite spline)
	for i in range(1, bank.size()):
		var x: float = bank[i - 1][0]
		while x < bank[i][0]:
			var nx := minf(bank[i][0], x + 46.0)
			game.surface(Vector2(x, ground(x)), Vector2(nx, ground(nx)))
			x = nx

	# 2. Playable mossy granite boulder obstacles & step-stones (1:1 synced with 3D boulder tops)
	for b in spec.get("boulders", []):
		var x0 := float(b.x0)
		var x1 := float(b.x1)
		var y := float(b.y)
		var body = game.log_at(x0, y, x1 - x0)
		platforms.append(body)
		drop_bodies.append(body)
		surface_by_body[body] = String(b.get("material", "stone"))

	# 3. Natural curved one-way tree boughs & upper highland exploration ridges
	#    (exact zero-lip one-way SegmentShape2D chains so curved branches & crests never snag boots!)
	for curve in spec.get("curves", []):
		var pts: Array = curve.points
		if pts.size() < 2:
			continue
		var body := StaticBody2D.new()
		body.collision_layer = 2
		for i in range(pts.size() - 1):
			var a := Vector2(float(pts[i][0]), float(pts[i][1]))
			var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
			var piece := CollisionShape2D.new()
			var seg := SegmentShape2D.new()
			seg.a = a
			seg.b = b
			piece.shape = seg
			piece.one_way_collision = true
			piece.one_way_collision_margin = 12.0
			body.add_child(piece)
		game.world.add_child(body)
		# Solid mountain summit terraces ("summit") do NOT allow S+Space drop-through into thin air!
		if String(curve.get("kind", "bough")) != "summit":
			platforms.append(body)
			drop_bodies.append(body)
		surface_by_body[body] = String(curve.get("material", "wood"))
	z_index = 3


func surface_for(collider: Object) -> String:
	if collider != null and surface_by_body.has(collider):
		return String(surface_by_body[collider])
	return ""


func find_vine_near(pos: Vector2, radius_x: float) -> Dictionary:
	var best: Dictionary = {}
	var best_dx := radius_x
	for v in vines:
		if pos.y < float(v["top_y"]) - 28.0 or pos.y > float(v["bot_y"]) + 42.0:
			continue
		var vx := sample_vine_x(v, pos.y)
		var dx := absf(pos.x - vx)
		if dx <= best_dx:
			best_dx = dx
			best = v
	return best


func sample_vine_x(v: Dictionary, y: float) -> float:
	var pts: Array = v["points"]
	if pts.is_empty():
		return 0.0
	# Points are ordered bottom (larger Godot Y) -> top (smaller Godot Y)
	if y >= pts[0].y:
		return pts[0].x
	if y <= pts[pts.size() - 1].y:
		return pts[pts.size() - 1].x
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if y <= a.y and y >= b.y:
			var span := maxf(1.0, a.y - b.y)
			return lerpf(a.x, b.x, (a.y - y) / span)
	return pts[0].x


func configure(game):
	# Exterior-only build: seamless west return to Whiteflower Pass (2) + east forest path (4).
	# The Second Hollow Ancient Tree is an exterior landmark for now (interior maze comes later).
	game.exits = {2: game.point(bank[0][0] - 180.0), 4: east}
	game.props = {}
	game.wind_x = -5000.0


func sync(_g):
	pass


func launch(_hero, _held) -> bool:
	flight = false
	return false


func mist(_dt, _game):
	pass
