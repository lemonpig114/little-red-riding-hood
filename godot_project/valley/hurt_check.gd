extends SceneTree

# Isolated valley physics. Run with --headless --fixed-fps 60 --script
# res://valley/hurt_check.gd -- survey --save-root=user://hurt_check/
const DT:=1./60.
var v

func _initialize():
	run.call_deferred()

func advance(n:int):
	for i in n:
		await physics_frame
		v.step(DT,0.,false,false,false,false,false,false)

func prepare():
	v.load_room(1,0)
	v.hero.position=Vector2(4910.,v.Portal.DECK_Y-2.)
	v.hp=3
	v.winding.charge=100
	v._update_daylight(0.,true)
	await advance(18)
	v.inv=0.
	assert(v.hero.is_on_floor() and not v.reaction.visible)

func run():
	v=preload("valley.gd").new()
	v.opening_traveller=true
	v.opening_blade=true
	root.add_child(v)
	v.state.cleared.append(1)
	var hit=v.reaction
	await prepare()
	var point=v.hero.position+Vector2(38,-160)
	v.hurt(-1,false,point)
	assert(not hit.heavy and hit.visible and not hit.glass.visible and v.hp==2)
	assert(hit.sparks.global_position.distance_to(v.world.to_global(point))<.1)
	assert(v.hero._hitstop_timer==0. and hit.impact.stream==hit.LIGHT)
	v.hurt(1,true)
	assert(not hit.heavy and v.hp==2)
	var start=v.hero.position
	await advance(4)
	assert(v.hero.position.distance_to(start)<.2 and v.hero.bone_torso.rotation<-.08)
	await advance(66)
	assert(not hit.visible and v.hero._blink_active_frame==0)
	print("PASS light flinch, no launch, one wound, contact fixed")
	for direction in [-1,1]:
		await prepare()
		var h=v.hero
		h._set_facing(-direction)
		start=h.position
		v.hurt(direction,true)
		assert(hit.heavy and not hit.broken and hit.impact.stream==hit.HEAVY)
		var origin=hit.sparks.global_position
		await advance(4)
		assert(h.position.distance_to(start)<.1)
		await advance(9)
		assert((h.position.x-start.x)*direction>80. and h.position.y<start.y-20.)
		assert(hit.sparks.global_position.distance_to(origin)<.1)
		assert(h.bone_torso.rotation<-.2 and h._blink_active_frame==3)
		await advance(31)
		assert(h.is_on_floor() and h.position.distance_to(start)<136.)
		assert(h._blink_active_frame==0 and h._hit_recoil_timer==0. and v.hp==2)
		print("PASS heavy freeze, launch and landing ",h.position-start)
	await prepare()
	v.winding.begin(v)
	await advance(54)
	var angles=v.mend.dial.angles()
	var center=v.mend.dial.global_position
	v.hurt(-1,true)
	assert(hit.broken and hit.glass.visible and hit.glass.needles.is_equal_approx(angles))
	assert(hit.glass.global_position.is_equal_approx(center))
	assert(not v.mend.visible and not v.mend.chime.playing and v.winding.charge==100)
	# Check the whole flight, including the low-gravity apex. The glass
	# stays in world space while the character moves along the bridge.
	var landing:=0
	for frame in range(1,70):
		await advance(1)
		if frame==12:assert(not v.hero.is_on_floor())
		if frame>12 and not landing:
			assert(hit.glass.visible and hit.glass.global_position.is_equal_approx(center))
			if v.hero.is_on_floor():landing=frame
	assert(landing>12 and landing<36)
	assert(not hit.visible and v.hp==2 and is_equal_approx(v.daylight_loss,.5))
	print("PASS interrupted Q, same dial, 100 retained, no chime, landing step ",landing)
	await prepare()
	v.winding.begin(v)
	await advance(72)
	v.hurt(-1,true)
	assert(not hit.broken and not hit.glass.visible and v.mend.strike)
	assert(v.winding.charge==0 and v.hp==3)
	await advance(68)
	assert(not hit.visible and not v.mend.visible)
	await prepare()
	v.winding.begin(v)
	await advance(4)
	v.hurt(1,true)
	assert(hit.broken and hit.glass.modulate.a==0. and v.winding.charge==100)
	await prepare()
	v.guard=true
	v.hurt(-1,true)
	assert(not hit.visible and v.hp==3 and v.hero._hitstop_timer==0.)
	v.inv=0.
	v.hp=1
	v.hurt(-1,true)
	assert(v.rewind.active and not hit.visible)
	print("PASS post-chime wound, shield and fatal bypass")
	v.queue_free()
	await process_frame
	quit()
