extends Node2D

## White flowers are committed HP. Only the silver hand follows the sky's
## provisional rewind, so an interrupted Q never spends a flower or a spring.
const ART = preload("life_dial.svg")
const PAPER = preload("res://opening/midground/textures/paper_grain.png")
const FACE := Rect2(0, 0, 128, 128)
const FLOWER := Rect2(128, 0, 32, 32)
const CALYX := Rect2(160, 0, 32, 32)
const HAND := Rect2(128, 32, 32, 64)
const PETAL := Rect2(160, 32, 32, 32)
const GLINT := Rect2(160, 64, 32, 32)
const GLOW := Rect2(192, 0, 64, 64)
const SPRING := Rect2(192, 64, 64, 64)
const CENTER := Vector2(99, 91)
const RADIUS := 41.0
const DAWN := 0.51
const WHITE := Color.WHITE

var game
var _hp := -1
var _max := 4
var _charge := -1
var _room := -1
var _idle := 0.0
var _change := 1.0
var _before := -1
var _click := 1.0
var _set_spring := -1
var _hand := DAWN
var _light := -1.0

func _ready():
	name = "LifeDial"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material = ShaderMaterial.new()
	material.shader = preload("life_dial.gdshader")
	material.set_shader_parameter("paper", PAPER)
	get_viewport().size_changed.connect(_place)
	_place()

func _place():
	var size := get_viewport_rect().size
	var k := minf(size.x / 1920.0, size.y / 1080.0)
	position = (size - Vector2(1920, 1080) * k) * 0.5 + CENTER * k
	scale = Vector2.ONE * k

# One extra socket per upgrade. Keep the last white flower at twelve even
# though the final playable light level always stays at 0.75.
static func hand_angle(loss: float, capacity: int) -> float:
	var pitch := TAU / capacity
	if loss >= 0.75:
		return lerpf(TAU - pitch, TAU, (loss - 0.75) * 4.0)
	var passed := loss * (capacity - 1) / 0.75
	return lerpf(DAWN, pitch, passed) if passed < 1.0 else pitch * passed

func _process(dt: float):
	var dying: bool = game.rewind.active
	if not get_parent().visible or game.map or (not game.ui.visible and not dying):
		visible = false
		return
	var age: float = game.rewind.real_age if dying else 0.0
	if dying and age >= game.rewind.BRIDGE_AT:
		visible = false
		return
	var hp: int = game.hp
	var capacity: int = game.max_hp()
	var charge: int = game.winding.charge
	var fresh: bool = _room != game.room or (_hp == 0 and hp > 0)
	var changed := fresh or hp != _hp or capacity != _max or charge != _charge
	if fresh:
		_room = game.room
		_change = 1.0
		_click = 1.0
	elif hp != _hp:
		_before = _hp
		_change = 0.0
	var cost: int = game.winding.COST
	if not fresh and charge / cost > _charge / cost:
		_set_spring = charge / cost - 1
		_click = 0.0
	_hp = hp
	_max = capacity
	_charge = charge
	var busy: bool = changed or hp < capacity or game.music.engaged or game.music.surge_timer > 0.0 \
			or game.winding.active or game.hero._is_attacking or (game.room == 34 and not game.wind)
	_idle = 0.0 if busy else _idle + dt
	var alpha := 1.0 - smoothstep(4.5, 5.5, _idle)
	if game.bench and game.bench.seated():
		alpha *= 1.0 - smoothstep(3.4, 4.0, game.bench.age)
	if dying:
		# The other HUD elements vanish on impact. The hand catches at XII
		# at the existing glass break, before the large rewind takes over.
		alpha *= 1.0 - smoothstep(game.rewind.FREEZE, game.rewind.BRIDGE_AT, age)
	visible = alpha > 0.001
	modulate.a = alpha
	var animate := _change < 1.0 or _click < 1.0
	_change = minf(1.0, _change + dt / 0.74)
	_click = minf(1.0, _click + dt / 0.48)
	if not visible: return
	var loss: float = game.daylight_loss
	if dying:
		loss = lerpf(maxf(0.75, loss), 1.0, smoothstep(0.0, game.rewind.FREEZE, age))
	if changed or animate or hp == 1 or loss != _light:
		_hand = hand_angle(loss, capacity)
		_light = loss
		queue_redraw()

# All regions share one mipmapped sheet and one paper shader.
func _stamp(src: Rect2, p: Vector2, turn := 0.0, s := 1.0, tint := WHITE):
	draw_set_transform(p, turn, Vector2.ONE * s)
	var pivot := Vector2(16, 42) if src == HAND else src.size * 0.5
	draw_texture_rect_region(ART, Rect2(-pivot, src.size), Rect2(src.position * 4.0, src.size * 4.0), tint)

func _spring(i: int):
	var amount := clampf(float(_charge) / game.winding.COST - i, 0.0, 1.0)
	var side := -1.0 if i == 0 else 1.0
	var flash := sin(PI * _click) if _set_spring == i else 0.0
	if amount > 0.0:
		var mid := Vector2(side * 35, 42)
		_stamp(GLOW, mid, 0, 0.69 + 0.24 * flash, Color(1, .74, .35, .29 * amount + .32 * flash))
	draw_set_transform(Vector2(side * 3, 4), 0, Vector2(side, 1))
	draw_texture_rect_region(ART, Rect2(Vector2.ZERO, SPRING.size), Rect2(SPRING.position * 4.0, SPRING.size * 4.0), Color(.16, .2, .28, .62))
	if amount <= 0.0: return
	# Clip along the brushstroke, growing away from the flower at six.
	var w := 64.0 if amount >= 1.0 else 50.0 * sin(lerpf(.2, 1.24, amount))
	var size := Vector2(w, 64)
	var colour := Color(1.15, 1.1, 1.0, .98) if amount >= 1.0 else Color(.98, .88, .78, .72)
	draw_texture_rect_region(ART, Rect2(Vector2.ZERO, size), Rect2(SPRING.position * 4.0, size * 4.0), colour)
	if flash > .01:
		_stamp(GLINT, Vector2(side * 51, 23), 0, .78 * flash, Color(WHITE, flash))

func _scatter(p: Vector2):
	var u := _change
	var fade := 1.0 - smoothstep(.24, .97, u)
	for j in 5:
		var a := 1.13 + j * 2.4
		var drift := Vector2.from_angle(a) * (11 + j * 2.7) * (1.0 - pow(1.0 - u, 3.0))
		drift += Vector2((6 + j) * u + 5 * sin(a + 6 * u) * u, (21 + 4 * j) * u * u)
		_stamp(PETAL, p + drift, a + sin(a) * 4 * u, (.52 - .26 * u) * (.8 + .2 * cos(9 * u + j)), Color(WHITE, fade))

func _draw():
	_stamp(FACE, Vector2.ZERO, 0, 1, Color(WHITE, .89))
	for i in 2: _spring(i)
	var tip := Vector2.UP.rotated(_hand)
	_stamp(GLOW, tip * 18, 0, .6, Color(.65, .9, 1.2, .21))
	_stamp(HAND, Vector2.ZERO, _hand)
	for n in _max:
		var a := TAU * n / _max
		var p := Vector2.UP.rotated(a) * RADIUS
		# Clockwise consumption starts on the right. XII is socket zero.
		var rank := 1 if n == 0 else _max - n + 1
		if rank > _hp:
			_stamp(CALYX, p, a, .93, Color(WHITE, .8))
			if _change < 1.0 and rank <= _before: _scatter(p)
			continue
		var bloom := 0.0
		if rank > _before and _change < 1.0:
			bloom = sin(PI * pow(_change, .55))
		var breath := .5 + .5 * sin(game.time * 1.92) if _hp == 1 else 0.0
		_stamp(GLOW, p, 0, .61 + .35 * breath + .32 * bloom, Color(1, .99, .9, .49 + .33 * breath + .15 * bloom))
		_stamp(FLOWER, p, .47 * n - .26 * bloom, 1.0 + .21 * bloom + .06 * breath)
		if bloom > .02:
			_stamp(GLINT, p + Vector2(-6, -10 * _change), 0, .73 * bloom, Color(WHITE, bloom))
