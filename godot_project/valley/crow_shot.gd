extends Node2D

# The steel tip and the feather's spinning center are the physics origins.
# The valley drives step(), sharing the hero's map, hitstop and rewind clock.
const FEATHER_SPEED := 940.
const ROLL=preload("crow_fx/feather_roll.png")
const AIR=preload("feather_air.gdshader")
const ROLL_COLUMNS := 4
const ROLL_FRAMES := 32
const CELL := Vector2(320.,128.)
const VANE_RECT := Rect2(-71.,-28.4,142.,56.8)
const SPINE=preload("crow_fx/steel_spine.png")
const SPIN_RATE := TAU*2.10
const NEEDLE_SPEED := 2550.
const SHAFT := 146.
const EXPOSED := 111.
const HURT_BOX := Rect2(-44., -218., 88., 218.)
const SHATTER_TIME := .21

var game
var steel := false
var stuck := false
var broken := false
var exposed := EXPOSED
var velocity := Vector2.ZERO
var age := 0.
var spin := 0.
var wind: Node2D
var _struck := false
var _previous_hero := Vector2.ZERO
var _drop_after := 0.
var _angle := 0.
var _cut := Vector2.ZERO
var _side := 1.
var _ray := PhysicsRayQueryParameters2D.new()

func _init():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

func flight_transform(angle:float) -> Transform2D:
	# Mirror only the local lighting across the shaft, never the trajectory.
	var axis=Vector2.from_angle(angle)
	var up=axis.orthogonal()
	if up.y<0.:up=-up
	return Transform2D(axis,up,Vector2.ZERO)


func launch(valley, origin: Vector2, target: Vector2, is_steel: bool) -> void:
	game = valley
	steel = is_steel
	add_to_group(&"crow_shots")
	z_index = 38
	position = origin
	reset_physics_interpolation()
	var aim := origin.direction_to(target)
	if aim.is_zero_approx():aim = Vector2.DOWN
	velocity = aim * (NEEDLE_SPEED if steel else FEATHER_SPEED)
	_angle = velocity.angle()
	# The air travels behind the projectile. Neither sprite is tinted by it.
	wind=Node2D.new()
	wind.show_behind_parent=true
	wind.transform=flight_transform(_angle)
	wind.material=ShaderMaterial.new()
	wind.material.shader=AIR
	if steel:wind.material.set_shader_parameter("needle_speed",NEEDLE_SPEED)
	wind.draw.connect(draw_air)
	add_child(wind)
	_previous_hero = game.hero.position
	_ray.exclude = [game.hero.get_rid()]
	_drop_after = origin.distance_to(target) / NEEDLE_SPEED
	queue_redraw()


# Swept tip against a moving body prevents fast steel skipping the target.
# Return the entry fraction; INF means that the segment missed the rectangle.
static func _entry(a: Vector2, b: Vector2, box: Rect2) -> float:
	var delta := b - a
	var first := 0.
	var last := 1.
	for axis in 2:
		if absf(delta[axis]) < .00001:
			if a[axis] < box.position[axis] or a[axis] > box.end[axis]:return INF
			continue
		var u := (box.position[axis] - a[axis]) / delta[axis]
		var v := (box.end[axis] - a[axis]) / delta[axis]
		first = maxf(first, minf(u, v))
		last = minf(last, maxf(u, v))
		if last < first:return INF
	return first


func step(dt: float) -> void:
	if is_queued_for_deletion() or dt <= 0.:return
	age += dt
	if broken:
		if age >= SHATTER_TIME:queue_free()
		else:queue_redraw()
		return
	if stuck:
		# The base stays planted while the free end vibrates, then goes still.
		if age - dt <= .38:queue_redraw()
		return
	if age > 5.:
		queue_free()
		return
	if not steel:
		spin+=dt*SPIN_RATE*(-1. if velocity.x<0. else 1.)
	# Fire at a fixed point. Gravity takes over past that point so even a
	# missed, nearly horizontal needle can stick into terrain.
	if steel and age > _drop_after:
		velocity.y += 3700. * minf(dt, age - _drop_after)
	_angle = velocity.angle()
	if steel:
		wind.transform=flight_transform(_angle)
		wind.material.set_shader_parameter("flight",Vector2(0.,age))
	var next := position + velocity * dt
	_ray.from = game.world.to_global(position)
	_ray.to = game.world.to_global(next)
	# Rising shots pass up through thin branches, as the hero does.
	_ray.collision_mask = 15 if velocity.y > 0. else 1
	var hit := get_world_2d().direct_space_state.intersect_ray(_ray)
	var end: Vector2 = next if hit.is_empty() else game.world.to_local(hit.position)
	var travel := position.distance_to(end) / maxf(.0001, position.distance_to(next))
	var hero: Vector2 = game.hero.position
	if not _struck:
		var entry := _entry(position - _previous_hero, end - _previous_hero.lerp(hero, travel), HURT_BOX)
		if entry != INF:
			_struck = true
			game.hurt(signi(int(velocity.x)),steel,position.lerp(end,entry))
			if not steel:
				queue_free()
				return
	_previous_hero = hero
	position = end
	if not hit.is_empty():
		if not steel:
			queue_free()
			return
		_embed()
	queue_redraw()


func _embed() -> void:
	stuck = true
	age = 0.
	velocity = Vector2.ZERO
	wind.hide()
	wind.queue_free()
	wind=null
	# Screen kick and sound are local; a long miss far off-screen stays quiet.
	if not get_viewport_rect().grow(24.).has_point(get_global_transform_with_canvas().origin):return
	if game.hero._shake_timer <= 0.:
		game.hero._trigger_camera_shake(4.6, .095, Vector2.from_angle(_angle))
	if is_instance_valid(game.interact):
		game.interact._spawn_sparks(position, -1 if cos(_angle) > 0. else 1, 8, Color("fff6dd"), Color("f4b868"))
		game.interact._play_bank("hit_stone", -9., .04, 1.18)


func sword(swing: Dictionary) -> bool:
	if not stuck or broken or is_queued_for_deletion():return false
	var origin: Vector2 = swing.origin
	var reach: float = swing.reach
	var half_h: float = swing.half_h
	var left := -16. if swing.facing > 0 else -reach
	var box := Rect2(origin + Vector2(left, swing.center_y_off - half_h), Vector2(reach + 16., half_h * 2.)).grow(4.)
	var butt := position - Vector2.from_angle(_angle) * exposed
	var fraction := _entry(butt, position, box)
	if fraction == INF:return false
	broken = true
	age = 0.
	_side = swing.facing
	_cut = butt.lerp(position, maxf(.5, fraction))
	if is_instance_valid(game.interact):
		game.interact._spawn_sparks(_cut, int(_side), 12, Color("fffbe9"), Color("ffc978"))
		game.interact._play_bank("hit_iron", -8., .04, 1.32)
	queue_redraw()
	return true


func _draw() -> void:
	if broken:
		var t := age / SHATTER_TIME
		for i in 4:
			var dir := Vector2(_side * (30. + i * 12.), -92. + 15. * i)
			var p := _cut - position + dir * t + Vector2(0., 76. * t * t)
			draw_set_transform(p, _angle + (i - 1.5) * t * 5.)
			draw_texture_rect_region(SPINE,Rect2(-11,-6,22,12),Rect2(25+i*80,0,66,54),Color(1.,.95,.88,1.-t))
		return
	var twilight=smoothstep(.28,.75,game.daylight_loss)
	var tint=Color.WHITE.lerp(Color(.78,.84,1.),twilight)
	if steel:
		var wobble := .06*sin(108.*age)*pow(1.-minf(age/.38,1.),2.) if stuck else 0.
		draw_set_transform_matrix(flight_transform(_angle+wobble))
		draw_spine(tint)
	else:
		draw_set_transform_matrix(flight_transform(_angle))
		draw_feather(tint)


func draw_spine(tint:Color):
	# Hide the buried end below the surface. Use the same fluted metal for
	# the loose quill, shot and embedded shaft, including its root.
	var length=exposed if stuck else minf(SHAFT,age*NEEDLE_SPEED)
	if length<.1:return
	var u=0. if stuck else SHAFT-length
	draw_texture_rect_region(SPINE,Rect2(-length,-9,length,18),Rect2(6+3*u,0,3*length,54),tint)
	# Restrained travelling glimmer along the cutting edge.
	var shine=1.-smoothstep(.04,.28,age)
	if shine>.01:
		var center=Vector2(-length*(.82-.5*minf(1.,age/.22)),-1.4)
		for j in 4:draw_circle(center,2.+2.*j,Color(.99,.86,.64,shine*.096))
		draw_line(center-Vector2(10,0),center+Vector2(9,0),Color(1.,.93,.81,shine*.94),1.6,true)


func roll_cell(phase:float)->Rect2:
	var frame=posmod(roundi(phase*ROLL_FRAMES/TAU),ROLL_FRAMES)
	var tile=Vector2(frame%ROLL_COLUMNS,floori(float(frame)/ROLL_COLUMNS))
	return Rect2(tile*CELL,CELL)


func draw_air():
	if wind:
		wind.draw_rect(Rect2(-422.,-22.,424.,44.) if steel else Rect2(-162.,-48.,240.,96.),Color.WHITE)


func draw_feather(tint:Color):
	# Local X stays parallel to travel. The Blender poses contain the entire
	# roll, including the thin edge, curved shaft and opposite side of the vane.
	var phase=absf(spin)
	wind.material.set_shader_parameter("flight",Vector2(phase,age))
	draw_texture_rect_region(ROLL,VANE_RECT,roll_cell(phase),tint)
