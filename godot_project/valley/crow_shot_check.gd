extends SceneTree

const Shot = preload("crow_shot.gd")
const DT := 1. / 60.
var g


func _initialize():
	run.call_deferred()


func fire(a: Vector2, b: Vector2, steel: bool):
	var shot = Shot.new()
	g.world.add_child(shot)
	shot.launch(g,a,b,steel)
	assert(shot.is_in_group(&"crow_shots"))
	return shot


func run():
	g=preload("valley.gd").new()
	g.opening_traveller=true
	g.opening_blade=true
	g.opening_cut=true
	root.add_child(g)
	g.load_room(1,0)
	await physics_frame
	var h=g.hero
	var base=Vector2(4840.,g.Portal.DECK_Y)
	h.position=base
	g.follow(1.)
	g.camera.reset_smoothing()
	await physics_frame
	var aim=base+Vector2.UP*124.
	var launch=base+Vector2(555.,-335.)
	var hp=g.hp
	g.inv=0.
	var feather=fire(launch,aim,false)
	assert(Shot.ROLL.get_size()==Vector2(1280,1024))
	assert(feather.material==null and feather.wind.show_behind_parent)
	assert(feather.wind.material.shader==Shot.AIR)
	assert(feather.wind.transform.x.is_equal_approx(feather.velocity.normalized()))
	var tiles={}
	for i in Shot.ROLL_FRAMES:
		var area=feather.roll_cell(i*TAU/Shot.ROLL_FRAMES)
		assert(Rect2(Vector2.ZERO,Shot.ROLL.get_size()).encloses(area))
		tiles[area.position]=true
	assert(tiles.size()==32 and feather.roll_cell(TAU)==feather.roll_cell(0.))
	assert(feather.roll_cell(PI*.5).position==Vector2(0.,256.))
	assert(feather.roll_cell(PI).position==Vector2(0.,512.))
	for direction in [Vector2(-4.,3.),Vector2(4.,3.),Vector2(-3.,-1.),Vector2.DOWN]:
		var matrix=feather.flight_transform(direction.angle())
		assert(matrix.x.is_equal_approx(direction.normalized()) and matrix.y.y>=0.)
	assert(is_equal_approx(feather.velocity.length(),940.))
	var starting_spin=feather.spin
	var motion=feather.velocity
	var direction_at_launch=feather.flight_transform(feather._angle).x
	for i in 6:feather.step(DT)
	var spin_step=feather.spin-starting_spin
	assert(is_equal_approx(absf(spin_step),TAU*2.10*DT*6.))
	for i in 6:feather.step(DT)
	assert((feather.spin-starting_spin-spin_step)*spin_step>0.)
	assert(direction_at_launch.is_equal_approx(feather.flight_transform(feather._angle).x))
	assert(direction_at_launch.is_equal_approx(motion.normalized()))
	print("PASS 32 rolled views, cyclic atlas and constant flight axis")
	assert(feather.position.distance_to(launch+motion*DT*12.)<.02)
	for i in 53:feather.step(DT)
	assert(g.hp==hp-1 and feather.is_queued_for_deletion())
	g.inv=0.
	feather=fire(launch,aim,false)
	h.position=base+Vector2.UP*346.
	for i in 92:feather.step(DT)
	assert(g.hp==hp-1 and feather.is_queued_for_deletion())
	h.position=base
	h._is_dashing=true
	feather=fire(launch,aim,false)
	for i in 65:feather.step(DT)
	h._is_dashing=false
	assert(g.hp==hp-1)
	print("PASS feather speed, spin on fixed trajectory, strike, jump clear and dash")
	var pin=fire(launch,aim,true)
	assert(pin.material==null and pin.wind.show_behind_parent)
	assert(pin.wind.material.shader==Shot.AIR)
	assert(pin.wind.material.get_shader_parameter("needle_speed")==Shot.NEEDLE_SPEED)
	assert(is_equal_approx(pin.velocity.length(),2550.) and pin.velocity.length()>2.7*feather.velocity.length())
	assert(is_zero_approx(pin.spin))
	pin.step(.25)
	assert(g.hp==hp-2 and is_zero_approx(pin.spin))
	assert(pin.wind and pin.wind.transform.x.is_equal_approx(pin.velocity.normalized()))
	assert(pin.wind.material.get_shader_parameter("flight")==Vector2(0.,.25))
	for i in 90:pin.step(DT)
	assert(pin.wind==null)
	assert(g.hp==hp-2 and pin.stuck and absf(pin.position.y-base.y)<.1 and is_zero_approx(pin.spin))
	assert(h._shake_timer>0. and h._shake_strength>0. and h._shake_strength<3.)
	var point=pin.position
	pin.step(48.)
	assert(pin.position==point and not pin.is_queued_for_deletion())
	print("PASS swept steel hit, one-way deck, small shake and persistent shaft")
	var swing={"origin":point+Vector2.RIGHT*167., "facing":1, "reach":266., "center_y_off":-122., "half_h":122.}
	assert(not pin.sword(swing))
	swing.facing=-1
	assert(pin.sword(swing) and pin.broken and not pin.sword(swing))
	pin.step(.24)
	assert(pin.is_queued_for_deletion())
	var rock=fire(Vector2(7540.,-628.),Vector2(7540.,-300.),true)
	for i in 30:rock.step(DT)
	assert(rock.stuck and absf(rock.position.y+332.)<.1)
	var x=9055.
	var slope=fire(Vector2(x,g.floor_at(x)-500.),Vector2(x,g.floor_at(x)),true)
	for i in 30:slope.step(DT)
	assert(slope.stuck and absf(slope.position.y-g.floor_at(x))<6.)
	print("PASS directional sword cut, stone platform and slope")
	# The current turns with the shaft as it falls past a missed target.
	var missed=fire(base+Vector2(-380.,-420.),base+Vector2(-285.,-420.),true)
	for i in 8:missed.step(DT)
	assert(missed.velocity.y>0. and missed.wind.transform.x.is_equal_approx(missed.velocity.normalized()))
	var flow=missed.wind
	for i in 48:
		missed.step(DT)
		if missed.stuck:break
	assert(missed.stuck and missed.wind==null and not flow.visible and flow.is_queued_for_deletion())
	print("PASS steel wind follows drop and stops at impact")
	var hanging=fire(launch,aim,false)
	paused=true
	var tip=hanging.position
	await process_frame
	await process_frame
	assert(hanging.position==tip)
	paused=false
	g.load_room(2,1)
	await process_frame
	await process_frame
	assert(not is_instance_valid(slope) and not is_instance_valid(hanging))
	print("PASS pause and cleanup on room rebuild")
	g.queue_free()
	for i in 5:await process_frame
	quit()
