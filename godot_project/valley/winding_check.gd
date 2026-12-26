extends SceneTree

const DT:=1./60.
const MID:=roundi(.60/DT)
const GATHER:=roundi(.95/DT)
const SLOWEST:=roundi(1.10/DT)
const CHIME:=roundi(1.20/DT)
var ground_curve:={}

func _initialize():
	run.call_deferred()

func key(v,code,pressed=true,echo=false):
	var event=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	event.echo=echo
	v.handle_key(event)

func advance(v,frames,controls=false):
	for i in frames:
		await physics_frame
		v.step(DT,1. if controls else 0.,controls,controls,controls,controls,controls,controls,controls,controls,controls)

func check_curve(v,frame:int,origin:float,clock:float,air:bool):
	if frame not in [MID,GATHER,SLOWEST,CHIME]:return
	# Express the visible change as a fraction of one health step.
	var rewound:float=(origin-v.daylight_loss)*(v.max_hp()-1)/.75
	var rate:float=(v.time-clock)/DT
	match frame:
		MID:
			assert(rewound>=.10 and rewound<=.23)
			assert(absf(rate-.76)<.05)
		GATHER:assert(rewound>=.24 and rewound<=.42)
		SLOWEST:assert(rate>=.45 and rate<=.67)
		CHIME:assert(is_equal_approx(rewound,1.))
	if air:assert(absf(ground_curve[frame]-rewound)<.015)
	else:ground_curve[frame]=rewound

func projectile(v,steel):
	var shot=preload("crow_shot.gd").new()
	v.world.add_child(shot)
	var aim=v.hero.position+Vector2.UP*122.
	shot.launch(v,aim+Vector2.RIGHT*130.,aim,steel)
	shot.step(.15)
	shot.queue_free()

func air_case(v,interrupt,middle,commit,finish):
	var h=v.hero
	var floor_y:float=h.position.y
	var gravity:float=h.gravity_scale
	var before:int=v.hp
	v.inv=0.
	v.winding.charge=100
	assert(h.is_on_floor() and before>1 and before<v.max_hp())
	# Spend the actual air dash after jumping from the cleared bridge.
	await physics_frame
	v.step(DT,0.,true,false,false,false,false,false)
	await advance(v,10)
	await physics_frame
	v.step(DT,1.,false,false,true,false,false,false)
	assert(h._is_dashing and not h._air_dash_available)
	await advance(v,ceili(h.dash_duration/DT)+1)
	assert(not h._is_dashing and not h.is_on_floor() and h.velocity.y>0.)
	# Isolate this cast from the preceding room change or wound.
	v._update_daylight(0.,true)
	var origin:float=v.daylight_loss
	key(v,KEY_Q)
	key(v,KEY_Q,false)
	assert(v.winding.active)
	var top:=INF
	var bottom:=-INF
	for frame in range(1,finish+1):
		var clock:float=v.time
		await advance(v,1,frame<=middle)
		check_curve(v,frame,origin,clock,true)
		assert(h.gravity_scale==gravity)
		if not h.is_on_floor():assert(not h._air_dash_available)
		if frame<commit:
			assert(v.winding.active and not h.is_on_floor() and not h._is_dashing and not h._is_attacking)
			assert(v.hp==before and v.winding.charge==100)
		if frame>middle-10 and frame<=middle+10:
			top=minf(top,h.position.y)
			bottom=maxf(bottom,h.position.y)
		if interrupt and frame==middle+10:
			var partial:float=v.daylight_loss
			projectile(v,true)
			assert(is_equal_approx(v.daylight_loss,partial))
			assert(not v.winding.active and not v.mend.strike)
			assert(v.hp==before-1 and v.winding.charge==100)
			break
		if frame==commit:assert(v.hp==before+1 and v.winding.charge==0)
	assert(bottom-top<10. and bottom<floor_y-30.)
	assert(not v.winding.active)
	# Let recovery release her naturally, including a landing during the tail.
	for i in 60:
		if h.is_on_floor():break
		assert(not h._air_dash_available and h.gravity_scale==gravity)
		await advance(v,1)
	assert(h.is_on_floor() and absf(h.position.y-floor_y)<1.)
	await advance(v,2)
	assert(h._air_dash_available and h.gravity_scale==gravity)
	assert(v.hp==before+(-1 if interrupt else 1) and v.winding.charge==(100 if interrupt else 0))
	print("PASS air Q, steel interruption ",interrupt,", 20-frame vertical range ",bottom-top,", dash restored only on landing")

func run():
	var v=preload("valley.gd").new()
	v.opening_traveller=true
	v.opening_blade=true
	root.add_child(v)
	var spring=v.winding
	var commit:=roundi(spring.COMMIT/DT)
	var finish:=roundi(spring.DURATION/DT)
	var middle:=roundi(commit*.5)
	var early:=roundi(commit*.10)
	assert(commit==CHIME and finish==roundi(1.55/DT))
	assert(v.mobs[0].thorn)
	v.mobs[0].take_hit(1,1,0,false,0,null)
	assert(spring.charge==0)
	v.load_room(1,0)
	await physics_frame
	v.hp=2
	for n in 2:
		if n==1:v.spawn("缝合兔",v.mobs[0].home)
		var b=v.mobs.back()
		b.take_hit(0,1,0,false,0,null)
		assert(spring.charge==n*50)
		for i in 3:b.take_hit(20,1,0,false,0,b.position)
		b.take_hit(20,1,0,false,0,b.position)
		assert(spring.charge==(n+1)*50 and v.hp==2)
	assert(v.notice.contains("Q"))
	v.spawn("缝合兔",v.mobs[0].home)
	var rabbit=v.mobs.back()
	rabbit.take_hit(45,1,0,true,0,rabbit.position)
	assert(spring.charge==120)
	rabbit.take_hit(20,1,0,false,0,rabbit.position)
	assert(spring.charge==150)
	v.spawn("开花的鹿",v.hero.position+Vector2(2200,0))
	for i in 6:v.mobs.back().take_hit(10,1,0,false,0,null)
	assert(spring.charge==spring.CAPACITY and v.hp==2)
	print("PASS no charge from thorns or zero damage, two three-hit kills = 100, heavy +20, capped on boss hits")
	v.load_room(1,0)
	await advance(v,20)
	assert(v.hero.is_on_floor())
	# The prior hits were applied without advancing the scene clock.
	v._update_daylight(0.,true)
	assert(is_equal_approx(v.daylight_loss,.5))
	var origin:float=v.daylight_loss
	var start=v.hero.position
	key(v,KEY_F)
	key(v,KEY_Q,true,true)
	assert(not spring.active)
	v.hero._attack_buffer_timer=.10
	v.hero._dash_buffer_timer=.10
	v.hero._jump_buffer_timer=.10
	key(v,KEY_Q)
	assert(spring.active)
	for code in [KEY_M,KEY_R,KEY_P,KEY_E,KEY_Q]:key(v,code)
	assert(not v.map and not v.falling and v.refresh_hold<0.)
	await advance(v,early,true)
	var first_light:float=v.daylight_loss
	assert(first_light<.5 and first_light>.25 and v.hp==2)
	await advance(v,middle-early-1,true)
	var clock:float=v.time
	await advance(v,1,true)
	var rate:float=(v.time-clock)/DT
	check_curve(v,middle,origin,clock,false)
	assert(is_equal_approx(spring.elapsed,middle*DT))
	assert(v.daylight_loss<first_light and v.daylight_loss>.25)
	assert(is_equal_approx(v.paper.get_shader_parameter("day_loss"),v.daylight_loss))
	assert(spring.active and v.hp==2 and spring.charge==200)
	assert(v.mend.visible and v.mend.dial.visible and not v.mend.strike)
	assert(v.hero._blink_active_frame==3 and v.hero.hand_point().distance_to(v.hero.hand_point(false))<10.)
	assert(v.hero.position.distance_to(start)<.1 and v.hero.is_on_floor())
	assert(not v.hero._is_attacking and not v.hero._is_dashing and not v.hero._charge_ready)
	var mid_energy:float=v.paper.get_shader_parameter("mend_energy").x
	var low_energy:=mid_energy
	for frame in range(middle+1,commit):
		clock=v.time
		await advance(v,1,true)
		check_curve(v,frame,origin,clock,false)
		if frame>=SLOWEST:low_energy=minf(low_energy,v.paper.get_shader_parameter("mend_energy").x)
	assert(low_energy<mid_energy)
	assert(spring.active and not v.mend.strike and v.hp==2 and spring.charge==200)
	clock=v.time
	await advance(v,1,true)
	check_curve(v,commit,origin,clock,false)
	assert(spring.elapsed==spring.COMMIT and v.hp==3 and spring.charge==100)
	assert(is_equal_approx(v.daylight_loss,.25))
	assert(v.mend.strike and not v.mend.clock.playing)
	await advance(v,finish-commit-1,true)
	assert(spring.active and v.hero.position.distance_to(start)<.1)
	await advance(v,1,true)
	assert(not spring.active and is_equal_approx(v.daylight_loss,.25))
	key(v,KEY_Q,true,true)
	clock=v.time
	await advance(v,1)
	assert(is_equal_approx((v.time-clock)/DT,1.))
	await advance(v,finish+1)
	assert(v.hp==3 and spring.charge==100 and not spring.active)
	assert(not v.mend.visible and v.paper.get_shader_parameter("mend_energy")==Vector2.ZERO)
	key(v,KEY_Q,false)
	v.hero._set_facing(-1)
	await advance(v,18)
	key(v,KEY_Q)
	key(v,KEY_Q,false)
	await advance(v,middle)
	assert(v.hero.hand_point().x<0. and v.hero.hand_point().distance_to(v.hero.hand_point(false))<10.)
	assert(v.mend.focus.x<0. and v.hero._blink_active_frame==3)
	await advance(v,finish-middle)
	assert(v.hp==4 and spring.charge==0 and not spring.active)
	assert(is_zero_approx(v.daylight_loss))
	print("PASS movement lock, daylight fractions by frame ",ground_curve,", mid-cast world rate ",rate,", release at ",finish,", no held repeat, second tap")
	spring.charge=200
	key(v,KEY_Q)
	assert(not spring.active and spring.charge==200)
	v.hp=3
	v._update_daylight(0.,true)
	spring.charge=99
	key(v,KEY_Q)
	assert(not spring.active and spring.charge==99)
	spring.charge=200
	v.inv=0.
	key(v,KEY_Q)
	await advance(v,middle)
	projectile(v,false)
	assert(v.hp==2 and spring.active and spring.charge==200)
	await advance(v,finish-middle)
	assert(v.hp==3 and not spring.active and spring.charge==100)
	await advance(v,finish)
	assert(is_equal_approx(v.daylight_loss,.25))
	v.inv=0.
	key(v,KEY_Q)
	await advance(v,middle)
	var partial:float=v.daylight_loss
	assert(partial>0. and partial<.25 and v.hp==3 and spring.charge==100)
	projectile(v,true)
	assert(v.hp==2 and not spring.active and spring.charge==100)
	assert(not v.mend.strike and not v.mend.clock.playing)
	# The interrupted preview and the wound form one continuous forward sweep.
	assert(is_equal_approx(v.daylight_loss,partial))
	var last:=partial
	for i in finish:
		await advance(v,1)
		assert(v.daylight_loss>=last and v.daylight_loss<=.50001)
		if i==early:assert(v.daylight_loss>partial and v.daylight_loss<.25)
		last=v.daylight_loss
	assert(is_equal_approx(v.daylight_loss,.5))
	clock=v.time
	await advance(v,1)
	assert(is_equal_approx((v.time-clock)/DT,1.))
	assert(v.hp==2 and spring.charge==100 and not v.mend.visible)
	print("PASS full HP, insufficient charge, feather damage continues, steel interrupts from ",partial," to 0.5 at restored speed")
	v.inv=0.
	key(v,KEY_Q)
	await advance(v,commit-1)
	projectile(v,true)
	assert(v.hp==1 and not spring.active and spring.charge==100)
	await advance(v,finish-commit+1)
	assert(v.hp==1 and spring.charge==100 and not v.mend.visible)
	v.hp=2
	v._update_daylight(0.,true)
	v.inv=0.
	v.guard=true
	key(v,KEY_Q)
	v.hurt(1,true)
	assert(spring.active and v.hp==2 and not v.guard)
	await advance(v,commit)
	assert(v.hp==3 and spring.charge==0)
	v.inv=0.
	v.hurt(-1,true)
	assert(v.hp==2 and spring.charge==0 and not spring.active)
	spring.charge=100
	key(v,KEY_Q)
	await advance(v,early)
	v.load_room(1,0)
	assert(not spring.active and spring.charge==100)
	await advance(v,20)
	await air_case(v,false,middle,commit,finish)
	await air_case(v,true,middle,commit,finish)
	v.hp=1
	v._update_daylight(0.,true)
	v.inv=0.
	key(v,KEY_Q)
	await advance(v,middle)
	v.hurt()
	assert(v.hp==0 and v.rewind.active and not spring.active and spring.charge==100)
	assert(not v.mend.visible and not v.mend.chime.playing)
	print("PASS shield, post-chime hit, room change and fatal light hit")
	v.queue_free()
	await process_frame
	quit()
