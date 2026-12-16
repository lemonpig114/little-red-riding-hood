extends Node2D
const Portal=preload("portal.gd")
const Ledge=preload("ledge_grab.gd")
var portal
var ledge
var first=false
# Host-controlled approach from Dawn. This uses the real room 0 and its
# existing thorn actor and wall. Standalone launch flags and saves stay local.
var opening_traveller=false
var opening_blade=false
var opening_cut=false
var opening_speed=283.
var opening_jump=-1080.
var opening_ramp=PackedVector2Array()
var opening_entry=Vector2.INF
const A=preload("atlas.gd")
const Paint=preload("paint.gd")
const Beast=preload("beast.gd")
const Hero=preload("res://scenes/player.tscn")
const Puppet=preload("player.gd")
const Hud=preload("hud.gd")
const SAVE="user://whiteflowers_v1.json"
const CELL=580.
var hero
var room=0
var world
var camera=Camera2D.new()
var ui=Hud.new()
var hills=[]
var pads=[]
var exits={}
var width=0.
var props={}
var parallax=[]
var mobs=[]
var hp=4
var guard=false
var inv=0.
var time=0.
var prompt=""
var notice=""
var show_time=0.
var map=false
var jump_to=-1
var shade=0.
var falling=false
var trial=false
var pin=""
var save_data={}
var base_time=0.
var wind_x=-5000.
var water=false
var cave=false
var entry=Vector2.ZERO
var last_safe=Vector2.ZERO
var wind_active=false
var drop_left=0.
var pool
var stones=[]
var petals=[]
var visit_demo=false
var splash=0.
var thorn_stagger=0.
var wolf
var frames=[]
var look=-1.
var motes=[]
var dry:bool:
	get:return save_data.dry
var wind:bool:
	get:return save_data.wind
var state:
	get:return save_data

func _ready():
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not opening_traveller:DisplayServer.window_set_title("半个钟头   ·   白花幽林")
	trial="survey" in OS.get_cmdline_user_args() or "test" in OS.get_cmdline_user_args()
	blank()
	for i in 12:frames.append(load("res://valley/wolf/turn%02d.png"%i))
	if not opening_traveller and not trial and FileAccess.file_exists(SAVE):
		var s=JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if s is Dictionary and s.get("version")==1 and s.has_all(save_data.keys()):
			save_data=s
			for k in ["open","seen","taken","cleared"]:
				save_data[k]=save_data[k].map(func(i):return int(i))
			pin=s.pin
	hp=max_hp()
	add_child(camera)
	camera.zoom=Vector2.ONE*(.82 if opening_traveller else .69)
	var layer=CanvasLayer.new()
	add_child(layer)
	var finish=ColorRect.new()
	finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finish.mouse_filter=Control.MOUSE_FILTER_IGNORE
	finish.material=ShaderMaterial.new()
	finish.material.shader=preload("paper.gdshader")
	layer.add_child(finish)
	ui.game=self
	layer.add_child(ui)
	if opening_traveller:layer.hide()
	visit_demo="preview" in OS.get_cmdline_user_args()
	first="first" in OS.get_cmdline_user_args()
	if first:
		blank()
		hp=max_hp()
	if visit_demo:
		blank()
		hp=max_hp()
		state.rest=5
		state.cut=true
	if opening_traveller:
		first=false
		visit_demo=false
		blank()
		state.cut=opening_cut and opening_blade
	load_room(5 if visit_demo else int(state.at),4 if visit_demo else int(state.via))
	shade=1.
	say("斩开荆棘，跟上那串脚印。" if room==0 and not state.cut else "白花幽林　·　续行",3.)

func blank():
	save_data={version=1,at=0,via=-1,rest=0,seen=[],taken=[],cleared=[],open=[],cut=false,dry=false,wind=false,pin=""}
	pin=""

func save():
	if opening_traveller or trial or visit_demo or first:return
	var f=FileAccess.open(SAVE,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
		f.close()
	else:say("无法写入本地进度")

func count(t):
	var n=0
	for i in state.taken:
		if A.PRIZE.get(i)==t:n+=1
	return n

func max_hp():
	return 4+floori(count("红扣")/3.)

func power():
	return 10+2*floori(count("银线")/2.)

func say(s,dur=2.4):
	notice=s
	show_time=dur

func floor_at(x):
	if opening_traveller and room==0 and x<0. and not opening_ramp.is_empty():
		for i in range(1,opening_ramp.size()):
			var a=opening_ramp[i-1]
			var b=opening_ramp[i]
			if x<=b.x:return lerpf(a.y,b.y,clampf((x-a.x)/(b.x-a.x),0.,1.))
	var j=clampi(floori(x/CELL),0,hills.size()-2)
	return lerpf(hills[j],hills[j+1],clampf(x/CELL-j,0,1))

func point(x):
	return Vector2(x,floor_at(x))

func surface(a,b,thin=false):
	var block=StaticBody2D.new()
	var shape=CollisionShape2D.new()
	if thin:
		block.collision_layer=2
		shape.shape=RectangleShape2D.new()
		shape.shape.size=Vector2(b.x-a.x,24)
		shape.position=(a+b)/2+Vector2(0,12)
		shape.one_way_collision=true
		shape.one_way_collision_margin=8.
	else:
		shape.shape=SegmentShape2D.new()
		shape.shape.a=a
		shape.shape.b=b
	block.add_child(shape)
	world.add_child(block)
	return block

func log_at(x,y,w):
	pads.append(Vector3(x,y,w))
	return surface(Vector2(x,y),Vector2(x+w,y),true)

func shape_room():
	if room in [0,1]:
		cave=false
		water=false
		hills=[0,0,0,0,0,290,290,290,290,290,290,290,290]
		width=CELL*(hills.size()-1)
		pads=[]
		for j in 6:surface(point(j*CELL),point((j+1)*CELL))
		if opening_traveller and room==0:
			for i in range(1,opening_ramp.size()):
				surface(opening_ramp[i-1],opening_ramp[i])
		portal=Portal.new()
		world.add_child(portal)
		portal.build(self)
		portal_exits()
		return
	cave=room in [21,25,30,31,32,40,44,45,46,48,49,57,58,59]
	water=room in [6,20,23,24,25,26,27,28,29,30,31,34,41,42,43,47,57]
	hills=[]
	pads=[]
	var n=10 if A.ROOMS[room].size()>4 else 8
	if room in A.ELITE:n=12
	for j in n+1:hills.append(round(140*sin((room+2)*.76+j*1.27)+65*cos(j*.83)))
	match room:
		0:hills=[0,0,-36,-122,-130,13,40,-50,-50]
		1:hills=[0,0,-86,-86,-86,-86,-86,0,0]
		4,12,35,36:hills=[0,0,84,138,240,159,65,-80,-158,-158]
		5:hills=[0,0,190,468,740,920,920,756,480,200,0,0]
		34:hills=[-120,0,0,0,0,0,-120]
		41,28:hills=[-240,-240,30,205,460,480,624,780,780,880]
		16,37,52:hills=[0,0,306,603,815,852,664,389,88,0,0]
		26:hills=[0,63,180,220,230,238,190,90,10,0]
	width=CELL*(hills.size()-1)
	for j in hills.size()-1:surface(point(j*CELL),point((j+1)*CELL))
	if room==5:
		log_at(596,0,1790)
		log_at(2700,104,670)
		log_at(3640,-10,700)
		log_at(4550,0,1230)
		log_at(2340,470,550)
		log_at(2820,280,350)
	elif room in [16,37,52]:
		for j in 7:log_at(664+j*663,55+135*sin(j*.5),480)
	elif room in [4,12,35,36]:
		for j in 6:log_at(1170+j*402,0-j*188,420)
	elif room==41:
		log_at(500,-385,420)
		log_at(1120,-510,518)
		log_at(3450,90,493)
		log_at(4140,34,440)
		log_at(4720,206,430)
	elif room==26:
		log_at(526,-135,420)
		log_at(1130,-270,490)
		log_at(3060,10,356)
		log_at(3660,-102,490)
		log_at(4300,-230,310)
	elif room!=34 and room!=0:
		for j in range(1,hills.size()-2,2):
			var x=j*CELL+86
			log_at(x,min(floor_at(x),floor_at(x+415))-188,418)
		if room in [2,7,13,22,38,42,45,53]:
			log_at(1080,floor_at(750)-388,465)
			log_at(1580,floor_at(750)-494,490)
	wind_x=width*.55 if room in [6,14,34,39,51,52,53] else -5000.
	exits={}
	var links=A.neighbors(room)
	for j in links.size():
		var target=links[j]
		var x=lerpf(255.,width-255.,float(j)/max(1,links.size()-1))
		exits[target]=point(x)
	if room==0:exits[1]=point(width-260);exits[51]=Vector2(1090,-395);exits[23]=point(730);log_at(920,-395,420)
	if room==5:exits={4:point(250),41:point(width*.5),35:point(width-250)}
	if room==41:exits={5:point(240),21:point(2050),26:point(width-250)}
	if room==26:exits={41:point(245),31:point(1400),34:point(2570),42:point(3750),28:point(width-230)}
	if room==26:exits[42]=Vector2(3910,-102)
	if room in [4,12,35,36]:
		var high={4:40,12:36,35:12,36:15}[room]
		exits[high]=Vector2(3370,-940)
		if room==4:exits[5]=point(width-250)
	if room==34:
		log_at(wind_x+130,-610,700)
		exits={26:point(238),27:point(width-235),6:Vector2(wind_x+490,-610)}
	if room in [6,14,39,51,52,53]:
		log_at(wind_x+130,-542,647)
		exits[links.back()]=Vector2(wind_x+467,-542)
	props={}
	if room==41 and 41 not in state.taken:props["白花蜜"]=Vector2(4910,206)
	if room in [17,29] and not dry:props["开闸退水"]=point(width*.64)
	if room in A.GATES and room not in state.open:props[A.GATES[room][1]]=point(width*.31)
	if room in A.CAMP:props["歇脚存档"]=point(width*.37)
	if room in A.PRIZE and room not in state.taken and room!=34:
		var p=pads[pads.size()-1] if not pads.is_empty() else Vector3(width*.79,floor_at(width*.79),0)
		props[A.PRIZE[room]]=Vector2(p.x+p.z*.5,p.y)
	if room in [10,19]:props["眺望远方"]=point(width-280)

func portal_exits():
	exits={1:Vector2(4080,-208),51:Vector2(3360,Portal.LIMB_Y),23:point(2900)} if room==0 else {0:Vector2(3650,-45),2:Vector2(width-210,-208)}
	props={"歇脚存档":point(723)} if room==0 else {}

func load_room(id,via=-1):
	if ledge:ledge.reset()
	ledge=null
	portal=null
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	room=id
	world=Node2D.new()
	petals=[]
	stones=[]
	pool=null
	add_child(world)
	world.y_sort_enabled=false
	shape_room()
	if room==41:
		for i in 3:
			var b=AnimatableBody2D.new()
			b.collision_layer=2
			b.position=Vector2(1950+i*570,-417+i*129)
			var hit=CollisionShape2D.new()
			hit.shape=RectangleShape2D.new()
			hit.shape.size=Vector2(384,48)
			hit.position.y=24
			hit.one_way_collision=true
			b.add_child(hit)
			world.add_child(b)
			stones.append([b,b.position,0.])
	if room in [5,26,41,34]:
		pool=ColorRect.new()
		pool.size=Vector2(width+3500,800)
		pool.position=Vector2(-1750,{5:845,41:831,26:175 if not dry else 214,34:18}[room])
		pool.z_index=52
		pool.material=ShaderMaterial.new()
		pool.material.shader=preload("pool.gdshader")
		world.add_child(pool)
	look=-1.
	if room==5:
		wolf=Sprite2D.new()
		wolf.texture=frames[0]
		wolf.material=preload("wolf.tres")
		wolf.position=Vector2(2740,-440)
		wolf.scale=Vector2.ONE*.93
		wolf.modulate=Color(.79,.72,.78)
		wolf.z_index=-6
		world.add_child(wolf)
	if id not in state.seen:state.seen.append(id)
	state.at=id
	state.via=via
	parallax=[]
	for i in (0 if portal else 4):
		var art=Paint.new()
		art.layer=i
		art.game=self
		art.z_index=[-20,-15,-8,65][i]
		world.add_child(art)
		parallax.append(art)
	hero=Hero.instantiate()
	hero.set_script(Puppet)
	entry=exits.get(via,point(320))
	if opening_traveller and room==0 and via<0 and opening_entry.is_finite():entry=opening_entry+Vector2(0,3)
	if room==1 and via!=2:entry=Vector2(4110,-208)
	hero.position=entry-Vector2(0,3)
	world.add_child(hero)
	hero.move_speed=opening_speed if opening_traveller else 570.
	if opening_traveller:hero.jump_velocity=opening_jump
	hero.collision_mask=3
	drop_left=0.
	thorn_stagger=0.
	hero.dash_cooldown=.18 if pin=="燕尾针" else .28
	if entry.x>width*.55:hero._set_facing(-1)
	ledge=Ledge.new()
	ledge.bind(self)
	last_safe=entry
	inv=1.2
	guard=pin=="邮差针"
	mobs=[]
	if room==0 and not state.cut:
		var x=Portal.THORN
		spawn("荆棘",point(x))
		mobs[0].wall=surface(Vector2(x,-1760),Vector2(x,780))
		# This entrance has no combat pushback to keep her basket outside
		# the plant. Align its existing wall to the outward sweep of thorns.
		if opening_traveller and not opening_blade:mobs[0].wall.position.x=-125.
	if room not in state.cleared and A.ROOMS[room].size()>4 and not (room==34 and wind):
		var kinds=[]
		for v in A.ROOMS[room][4].split("　"):
			var parts=v.split("×")
			for k in int(parts[1]):kinds.append(parts[0])
		for j in kinds.size():
			var x=width*(.48+.29*(j*.5))
			var pos=point(x)
			if room==5:pos=Vector2(3990,-10)
			if room==34:pos=point(width*.62)
			spawn(kinds[j],pos)
	camera.position=hero.position-Vector2(0,275)
	follow(1.)
	camera.reset_smoothing()
	base_time=time
	prompt=""
	save()

func spawn(kind,pos):
	var b=Beast.new()
	b.game=self
	b.kind=kind
	b.position=pos
	world.add_child(b)
	mobs.append(b)

func follow(dt):
	var half=get_viewport_rect().size/camera.zoom/2.
	var target=hero.position+Vector2(hero._facing*168,-296)
	if portal:target.y=maxf(target.y,-1680.+half.y)
	var near_entry=1.-smoothstep(460.,1430.,hero.position.x) if opening_traveller and room==0 else 0.
	target.x=lerpf(clampf(target.x,min(half.x,width/2),max(width-half.x,width/2)),hero.position.x+191.,near_entry)
	target.y+=near_entry*57.
	var a=1.-exp(-5.2*dt)
	camera.position.x=lerpf(camera.position.x,target.x,a)
	if not hero.is_on_floor() and absf(target.y-camera.position.y)<270:a*=.24
	camera.position.y=lerpf(camera.position.y,target.y,a)
	if portal:
		portal.follow(camera.position,dt)
		return
	parallax[0].position=camera.position
	parallax[1].position=camera.position*Vector2(.55,.52)
	parallax[3].position=Vector2(camera.position.x*-.13,0)

func defeated(b):
	if b.kind=="荆棘":
		state.cut=true
		say("篱笆之后　·　白花幽林")
	elif mobs.all(func(m):return not m.is_alive()):
		if room not in state.cleared:state.cleared.append(room)
		if room==34:
			state.wind=true
			state.taken.append(34)
			hp=max_hp()
			say("借风　·　在花瓣升起的地方按住空格，向右滑翔",6.)
		elif room in A.ELITE:say("精英消散　·　银线已可拾取")
	save()

func brush_thorns(side:int):
	# Environmental warning only. Keep health, invulnerability and pin intact.
	if hero._is_dashing:hero._end_dash()
	hero._dash_attack_window=0.
	hero._trigger_hit_recoil(-side*hero._facing*765.,.16)
	hero.velocity=Vector2(side*765.,-345.)
	hero._trigger_blink(1.4,false)
	hero._apply_vertical_impulse(1.4)
	thorn_stagger=.16
	splash=maxf(splash,.14)

func hurt():
	if inv>0 or hero._is_dashing:return
	if ledge:ledge.cancel_on_hurt()
	inv=1.6
	if guard:
		guard=false
		say("邮差针替你挡了一次")
	else:
		hp-=1
		splash=.26
		if hp<=0:
			say("钟针倒走了……")
			travel(int(state.rest),true)

func travel(id,revive=false):
	if falling:return
	if ledge:ledge.reset()
	jump_to=id
	falling=true
	if revive:
		hp=max_hp()
		jump_to=-id-2

func action(use):
	prompt=""
	var best=214.
	var choice=null
	for bag in [exits,props]:
		for k in bag:
			if portal and k in [0,1]:continue
			var diff=abs(hero.position.y-bag[k].y)
			var dist=hero.position.distance_to(bag[k])
			if dist<best and diff<98:
				choice=k
				best=dist
	if choice==null:return
	if choice is int:
		var lock=A.lock(room,choice,state)
		if room==0 and not state.cut and choice==1:lock="J　斩开荆棘"
		prompt=("E　" if lock=="" else lock+"　·　")+A.ROOMS[choice][2]
		if use and lock=="":travel(choice)
		return
	prompt="E　"+choice
	if room in A.ELITE and choice=="银线" and room not in state.cleared:
		prompt="先击退守卫"
		return
	if not use:return
	if choice=="歇脚存档":
		state.rest=room
		hp=max_hp()
		say("灯火记住了这里　·　生命已恢复")
	elif choice=="眺望远方":say("白花幽林的边界　·　"+("暮钟村" if room==19 else "荆棘庄园")+" 尚未开放")
	else:
		props.erase(choice)
		if choice=="白花蜜":
			state.taken.append(41)
			hp=max_hp()
			say("白花蜜　·　生命已回满")
		elif choice=="开闸退水":
			state.dry=true
			say("水声低了下来。浅滩和水帘背后露出了鹿眠谷。",5.)
		elif A.PRIZE.get(room)==choice:
			var before=max_hp()
			state.taken.append(room)
			hp+=max_hp()-before
			if choice.ends_with("针"):
				pin=choice
				state.pin=choice
				guard=pin=="邮差针"
				hero.dash_cooldown=.18 if pin=="燕尾针" else .28
			say("拾得　"+choice+"　·　M 查看披风")
		else:
			state.open.append(room)
			say("捷径开启　·　"+A.ROOMS[A.GATES[room][0]][2])
	save()

func _unhandled_key_input(event):
	if opening_traveller:return
	if not event.pressed or event.echo or falling:return
	if event.keycode==KEY_M or (map and event.keycode==KEY_ESCAPE):
		map=not map
		ui.queue_redraw()
		return
	if map:
		if event.keycode==KEY_N:
			var pins=[""]
			for i in state.taken:
				if A.PRIZE.get(i,"").ends_with("针"):pins.append(A.PRIZE[i])
			pin=pins[(pins.find(pin)+1)%pins.size()]
			hero.dash_cooldown=.18 if pin=="燕尾针" else .28
			state.pin=pin
			save()
		if event.keycode==KEY_R and event.shift_pressed:
			blank()
			hp=max_hp()
			map=false
			travel(0)
		ui.queue_redraw()
		return
	if event.keycode==KEY_R:travel(int(state.rest),true)
	if event.keycode==KEY_E and hero.is_on_floor():action(true)

func step(dt,axis,jump,release,dash,attack,held,glide,down=false):
	if map:return
	if opening_traveller and not opening_blade:
		dash=false
		attack=false
		held=false
		glide=false
		down=false
	time+=dt
	if pool:pool.material.set_shader_parameter("seconds",time)
	for rock in stones:
		var b=rock[0]
		var on_top=hero.is_on_floor() and absf(hero.position.x-b.position.x)<196 and absf(hero.position.y-b.position.y)<18
		rock[2]=clampf(rock[2]+dt*(1. if on_top else -.45),0,1)
		b.position=rock[1]+Vector2(0,178*smoothstep(.14,1.,rock[2]))
	for f in petals:
		f[0]+=f[1]*dt
		f[1].y+=447*dt
		f[2]-=dt
	while not petals.is_empty() and petals[0][2]<0:petals.pop_front()
	if hero.is_on_floor() and absf(hero.velocity.x)>220 and Engine.get_physics_frames()%3==0:
		petals.append([hero.position,Vector2(randf_range(-107,107),randf_range(-245,-112)),.78])
	if room==5:
		if look<0 and hero.position.x>1630:look=0.
		if look>=0:
			look+=dt
			wolf.texture=frames[clampi(int((look-.18)*14),0,11)]
			wolf.modulate.a=1.-smoothstep(1.9,2.7,look)
	inv=maxf(0,inv-dt)
	show_time-=dt
	splash=maxf(0,splash-dt)
	if falling:
		shade+=dt*3.7
		if shade>=1:
			falling=false
			shade=1.
			if jump_to< -1:load_room(-jump_to-2)
			else:load_room(jump_to,room if jump_to!=0 or not state.seen.is_empty() else -1)
		ui.queue_redraw()
		return
	shade=maxf(0,shade-dt*2.6)
	if thorn_stagger>0.:
		thorn_stagger=maxf(0.,thorn_stagger-dt)
		axis=0.
		dash=false
		jump=false
	var climbing=ledge!=null and ledge.is_active()
	wind_active=not climbing and wind and glide and not hero.is_on_floor()
	if wind_active:
		if absf(hero.position.x-wind_x)<215 and hero.position.y>-900:
			hero.velocity.y=-786
		elif hero.velocity.y>0:
			hero.velocity.y=minf(hero.velocity.y,75 if pin=="风绒针" else 184)
	if not climbing and down and jump and hero.is_on_floor() and floor_at(hero.position.x)-hero.position.y>36 and (not portal or portal.support(hero) in [portal.branch,portal.buttress]):
		jump=false
		hero.position.y+=14
		hero.velocity.y=220
		drop_left=.18
	drop_left-=dt
	hero.collision_mask=1 if drop_left>0 else 3
	if portal and not climbing:portal.prepare_wood(hero)
	if climbing:
		ledge.step(dt,axis,jump,release,dash,attack,held,glide,down)
		if portal:portal.flex(hero,dt,ledge.is_active())
	else:
		if ledge:ledge.pre_step()
		hero.perform(dt,axis,jump,release,dash,attack,held)
		if portal:portal.flex(hero,dt,false)
		if ledge:ledge.post_step(dt,axis,glide,down)
	var west:float=opening_ramp[0].x+32. if opening_traveller and room==0 and not opening_ramp.is_empty() else 60.
	hero.position.x=clampf(hero.position.x,west,width-60)
	if portal and ((room==0 and hero.position.x>Portal.EDGE+32) or (room==1 and hero.position.x<Portal.EDGE-32)):
		state.via=room
		room=1-room
		state.at=room
		if room not in state.seen:state.seen.append(room)
		portal_exits()
		save()
	if hero.is_on_floor() and (not ledge or not ledge.is_active()):last_safe=hero.position
	if hero.position.y>1800:
		hero.position=last_safe-Vector2(0,5)
		hero.velocity=Vector2.ZERO
	hero.modulate.a=.54 if inv>.05 and int(inv*12)%2 else 1.
	if thorn_stagger>0.:hero.modulate.a=.72
	for mob in mobs:mob.tick(dt)
	action(false)
	follow(dt)
	ui.queue_redraw()
	queue_redraw()

func _physics_process(dt):
	if not trial and not opening_traveller:step(dt,Input.get_axis("move_left","move_right"),Input.is_action_just_pressed("jump"),Input.is_action_just_released("jump"),Input.is_action_just_pressed("dash"),Input.is_action_just_pressed("attack"),Input.is_action_pressed("attack"),Input.is_action_pressed("jump"),Input.is_key_pressed(KEY_S))

func _draw():
	if not is_instance_valid(hero):return
	for f in petals:draw_line(f[0],f[0]+Vector2.from_angle(time*5+f[1].x)*11,Color(1,.94,.74,f[2]),6,true)
	for rock in stones:
		var p=rock[0].position
		draw_colored_polygon(PackedVector2Array([p+Vector2(-191,0),p+Vector2(191,0),p+Vector2(146,76),p+Vector2(-63,132),p+Vector2(-162,66)]),Color("172333"))
		for i in 27:
			var a=p+Vector2(i*13-169,3+5*sin(i*23.))
			draw_circle(a,7+6*cos(i*14.),Color("496760"))
			draw_line(a,a+Vector2(8*sin(i),-11-10*cos(i*5.)),Color("88aa95"),3,true)
		draw_line(p-Vector2(192,0),p+Vector2(192,0),Color("adc2ab").lerp(Color("ffc381"),rock[2]),5,true)
		for j in 3:
			var a=p+Vector2(112*(j-1),0)
			draw_line(a,a+Vector2(23,61),Color("497475"),4,true)
			draw_line(a+Vector2(22,58),a+Vector2(0,83),Color("497475"),3,true)
			for i in 7:
				var q=a+Vector2(34+7*sin(i+j),27+i*15)
				draw_circle(q,10-i,Color("203838"))
				draw_circle(q+Vector2(8,6),7-i,Color("38585a"))
	for i in 104:
		var at=Vector2(fposmod(i*137.1+time*30,width),fposmod(i*771.8-time*19,2200)-1200)
		at.x+=38*sin(time+i)
		draw_circle(at,2+i%4,Color(1,.92,.62,.36+.28*sin(i+time)))
	if wind_x>0:
		for j in 48:
			var p=Vector2(wind_x+155*sin(j*1.61+time*1.3),400-fposmod(time*(205+j)+j*122.3,1370))
			draw_line(p,p+Vector2(6,13),Color(1,.98,.75,.74),5,true)
	for i in exits:
		if portal and i in [0,1,23]:continue
		if portal and i==51:
			var windmark=exits[i]
			for j in 7:
				var t=fposmod(j*.143+time*.32,1.)
				var q=windmark+Vector2(69*sin(t*6.+j),-188*t-10)
				draw_line(q,q+Vector2(6,12),Color(1,.97,.79,sin(t*PI)),6,true)
			continue
		var p=exits[i]
		var shut=A.lock(room,i,state)!=""
		var col=Color("a8c2c0") if shut else Color("ffe7a2")
		draw_line(p,p-Vector2(0,153),Color("2d2020"),11)
		var signx=1 if A.spot(i).x>A.spot(room).x else -1
		var q=p-Vector2(0,145)
		var v=Vector2(signx,0)
		draw_colored_polygon(PackedVector2Array([q-v*63+Vector2(0,-25),q+v*30+Vector2(0,-30),q+v*72,q+v*30+Vector2(0,31),q-v*63+Vector2(0,26)]),Color("493432"))
		draw_line(q-v*42,q+v*42,col,9,true)
		for a in [-1,1]:draw_line(q+v*42,q+v*16+Vector2(0,a*19),col,8,true)
		if shut:draw_arc(p-Vector2(0,90),15,0,TAU,22,col,4)
		else:draw_circle(p-Vector2(0,90),9,col)
	for name in props:
		var p=props[name]-Vector2(0,99+8*sin(time*2.3))
		var col=Color("ffae69") if name=="歇脚存档" else Color("fff3b0")
		for j in range(1,10):draw_circle(p,j*10,Color(col,.04))
		for j in 4:draw_line(p,p+Vector2.from_angle(j*PI*.5)*32,col,6,true)
		draw_arc(p,20,0,TAU,30,col,3)
