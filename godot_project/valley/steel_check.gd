extends SceneTree
const DT=1./60.
const DIR="res://../exports/valley/hedgehog_studies/"
var g
var h
var b
var a
var bird

func _initialize():
	run.call_deferred()

func sim(j=false,jump=false,axis=0.):
	g.step(DT,axis,jump,false,false,j,false,jump)

func place(distance):
	h.position=g.point(b.position.x-distance)-Vector2(0,1)
	h.velocity=Vector2.ZERO
	h._set_facing(1)
	g.follow(1.)
	g.camera.reset_smoothing()

func shot(tag):
	g.follow(1.)
	g.camera.reset_smoothing()
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(DIR+tag+".png"))

func run():
	g=preload("valley.gd").new()
	g.opening_traveller=true
	g.opening_blade=true
	g.opening_cut=true
	root.add_child(g)
	g.load_room(2,1)
	h=g.hero
	h.jump_velocity=-1320.
	h.move_speed=570.
	await physics_frame
	h.position=g.point(g.CROW_HOME-300.)
	g.follow(1.)
	sim()
	assert(g.mobs.size()==2)
	bird=g.mobs[0]
	b=g.mobs[1]
	a=b.hedgehog
	assert(a and b.full==156 and b.hp==156 and a.is_in_group("crow_quills"))
	g.inv=60.
	place(397.)
	if DisplayServer.get_name()!="headless":
		RenderingServer.global_shader_parameter_set(&"low_quality",false)
		for i in 95:
			await physics_frame
			sim()
		await shot("slope")
		# Capture the actual crown pickup at the bottom of the peck.
		var crow=bird.crow
		a.change(a.GUARD)
		a.present()
		assert(crow.find_source())
		crow.duration=.52
		crow.change(crow.SEEK)
		for i in 45:
			await physics_frame
			sim()
		await shot("pluck")
		for i in 18:
			await physics_frame
			sim()
		assert(crow.loaded and not a.loaded)
		print("PASS pluck")

		g.camera.zoom=Vector2.ONE*1.18
		place(348.)
		for pose in [[a.REST,0.,"natural"],[a.BITE,.46,"lunge"],[a.GUARD,.3,"defend"],[a.COUNTER,.52,"burst"],[a.WIND,.5,"round"],[a.SPIKE,.61,"needles"]]:
			a.change(pose[0])
			a.age=pose[1]
			a.present()
			await shot(pose[2])
		print("PASS Forward+ captures")
	else:
		assert(bird.crow.find_source() and bird.crow.source==a)
		assert(a.pluck() and not a.pluck() and not a.pin.visible)
		bird.take_hit(500,1,0,false,0,bird.position)
		assert(2 not in g.state.cleared)
		# Autonomous close-range cycle must actually reach a stationary player.
		place(320.)
		var landed={}
		for i in 700:
			a.step(DT)
			if a.hit:landed[a.state]=true
		print("Close actions ",landed)
		assert(landed.has(a.BITE) and landed.has(a.SPIKE) and landed.has(a.COUNTER))
		b.position=b.home
		b.dir=-1
		place(255.)
		var initial=b.position
		a.change(a.GUARD)
		for i in 24:
			await physics_frame
			sim(i==2)
			if b.hp<b.full:break
		await process_frame
		print("J guard ",b.hp," recoil ",h._hit_recoil_vel_x)
		assert(b.hp<b.full and b.hp>=b.full-6 and h._hit_recoil_vel_x< -240.)
		assert(initial==b.position)
		var loss=b.full-b.hp
		a.change(a.RECOVER)
		b.take_hit(20,1,0,false,0,b.position)
		assert(b.full-b.hp-loss>=4*loss)
		a.change(a.GUARD)
		a.change(a.OPEN)
		a.present()
		assert(a.cel==72)
		for kind in [a.BITE,a.SPIKE,a.COUNTER]:
			a.change(kind)
			place(166.)
			for i in 39:a.step(DT)
			assert(a.hit and b.position==initial)
		a.change(a.GUARD)
		place(204.)
		for i in 35:a.step(DT)
		assert(a.state==a.COUNTER)
		place(712.)
		a.change(a.GUARD)
		for i in 86:a.step(DT)
		assert(a.state==a.ROLL)
		var v=a.speed
		for i in 12:a.step(DT)
		assert(a.speed>v)
		place(402.)
		g.inv=0.
		var life=g.hp
		var peak=0.
		for i in 65:
			await physics_frame
			sim(false,i==0,1.)
			peak=maxf(peak,b.position.y-h.position.y)
		print("Jump ",peak," health ",g.hp," start ",life," gap ",h.position.x-b.position.x)
		assert(peak>250. and g.hp==life and h.position.x>b.position.x)
		place(186.)
		a.change(a.BITE)
		b.dir=-1
		for i in 39:a.step(DT)
		assert(g.hp==life-1)
		b.take_hit(2000,1,0,false,0,b.position)
		assert(2 in g.state.cleared)
		for i in 50:a.step(DT)
		assert(not b.visible)
		g.refresh_hold=1.
		g._process(0.)
		assert(g.mobs.size()==2 and g.mobs[1].hp==156 and g.mobs[1].hedgehog.loaded)
		g.state.cleared.erase(2)
		g.mobs[1].take_hit(2000,1,0,false,0,g.mobs[1].position)
		assert(2 not in g.state.cleared)
		g.mobs[0].take_hit(2000,1,0,false,0,g.mobs[0].position)
		assert(2 in g.state.cleared)
		for i in 120:
			await physics_frame
			g.inv=5.
			sim()
		print("PASS guard, bites, spikes, acceleration, jump, damage, refresh, both clear orders")
	g.queue_free()
	for i in 5:await process_frame
	quit()

