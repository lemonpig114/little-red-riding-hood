extends SceneTree

const DT:=1./60.
const Shed=preload("crow_shed.gd")
var g

func _initialize():
	run.call_deferred()

func step():
	g.step(DT,0.,false,false,false,false,false,false)

func run():
	g=preload("valley.gd").new()
	g.opening_traveller=true
	g.opening_blade=true
	g.opening_cut=true
	root.add_child(g)
	g.load_room(2,1)
	await physics_frame
	g.hero.position=g.point(g.CROW_HOME-430.)
	g.follow(1.)
	step()
	for height in [0.,322.,625.]:
		for side in [-1,1]:
			g.refresh_hold=1.
			g._process(0.)
			var b=g.mobs[0]
			var c=b.crow
			var heavy=side<0
			var angle=-30. if heavy else 28.
			var contacts=[]
			c.touch_down.connect(func(p,f,h):contacts.append([p,f,h]))
			b.dir=-side
			b.position=b.home-Vector2(0.,height)
			b.take_hit(10,side,angle,heavy,0,b.get_hit_center())
			assert(c.state==c.STUN and c.ground_age<0.)
			for i in 19:
				await physics_frame
				step()
			assert(c.state==c.STUN and c.display_clip=="fly")
			await physics_frame
			step()
			assert(c.state==c.HOVER and contacts.is_empty())
			b.position=b.home-Vector2(0.,height)
			b.take_hit(100,side,angle,heavy,0,b.get_hit_center())
			assert(c.state==c.FALL and c.image.material.get_shader_parameter("flash")==1.)
			assert(is_equal_approx(c.cut_angle,deg_to_rad(angle)))
			var paint=g.world.get_node("SlopeBlood")
			assert(paint.slope and paint.blooms.back().kind==paint.Ink.BLOOM and paint.landings.is_empty())
			var marks=g.world.get_children().filter(func(n):return n is Shed)
			assert(marks.size()>=2 and marks.back().vanes.size()>marks.front().vanes.size())
			g.map=true
			await physics_frame
			step()
			assert(c.age==0. and marks.back().age==0.)
			g.map=false
			var arrival=0
			for i in 130:
				await physics_frame
				step()
				if contacts.is_empty():
					assert(b.visible and c.image.modulate.a==1.)
				elif arrival==0:
					arrival=i+1
					assert(b.visible and c.ground_age==0.)
					assert(contacts[0]==[b.position,side,heavy])
					assert(is_equal_approx(b.position.y,g.floor_at(b.position.x)))
					assert(paint.landings.size()==1)
			assert(arrival>0 and contacts.size()==1 and not b.visible)
			assert(not g.world.get_children().any(func(n):return n is Shed))
			print("PASS crow height ",height," side ",side," contact at ",arrival)
	g.queue_free()
	for i in 6:await process_frame
	quit()
