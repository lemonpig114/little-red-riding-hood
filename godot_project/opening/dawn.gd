extends Node2D

const PATH=preload("profile.gd").ROAD+preload("hollow_profile.gd").ROAD+preload("fork_profile.gd").ROAD
const END=19490.
var stranger=preload("stranger.gd").new()
var fork=preload("fork.gd").new()
var spur=preload("spur.gd").new()
const STORY=[
	[0,0.35,"从前，有一个可爱的小姑娘。"],
	[0,3.6,"凡是见过她的人，没有一个不喜欢她的。"],
	[0,7.35,"尤其是她的外婆。"],
	[700,10.2,"外婆曾经送给她一顶红丝绒的小帽子。"],
	[1200,13.7,"她戴着实在太好看了，便再也不肯戴别的。"],
	[2100,17.3,"于是，大家都叫她小红帽。"],
	[3400,20.3,"这一天，外婆生病了。"],
	[4050,23.1,"妈妈让小红帽带上一块蛋糕和一瓶葡萄酒，去看看她。"],
	[5500,27.5,"“记住，小红帽，要沿着大路走。”"],
	[6150,30.4,"“知道啦！”"],
	[8640,33.1,"走着走着，她遇见了一只狼。"],
	[8930,35.7,"狼　“早上好，小红帽。”"],
	[9200,38.0,"小红帽　“早上好，狼先生！”"],
	[9780,40.2,"小红帽还不知道，狼是多么危险的家伙。"],
	[10200,43.2,"狼　“这么早就出门，要到哪儿去呀？”"],
	[10580,45.9,"小红帽　“去看外婆。她生病了。”"],
	[10960,48.5,"狼　“哦，那可真叫人担心。”"],
	[11418,51.1,"狼　“让我猜猜……黄油蛋糕？”"],
	[11418,54.1,"小红帽　“还有葡萄酒！你的鼻子真灵。”"],
	[11418,57.1,"狼　“总得有一样拿手的本事。”"]]
var hero
var rig_home:Vector2
var basket
var carry=preload("carry.gd").new()
var shade
var cam=Camera2D.new()
var sky=preload("horizon.gd").new()
var room=preload("cottage.gd").new()
var flowers=preload("field.gd").new()
var captions=Label.new()
var hint=Label.new()
var curtain=ColorRect.new()
var time=0.
var cue=-1
var cue_age=0.
var furthest=0.
var trees=[]
var paint=ShaderMaterial.new()
var yard_materials=[]
var birds
var foot=AudioStreamPlayer.new()
var stride=0.
var auto_test=false

func floor_at(x):
	for i in range(1,PATH.size()):
		var a=PATH[i-1]
		var b=PATH[i]
		if x<=b[0]:return remap(x,a[0],b[0],a[1],b[1])
	return PATH[-1][1]

func art(key,x,y,z,k=1.):
	var s=Sprite2D.new()
	s.texture=load("res://opening/art/"+key+".png")
	if key in ["rail","wall"] or key.begins_with("tree_"):
		s.material=paint
	s.centered=false
	s.position=Vector2(x,y)
	s.z_index=z
	s.scale=Vector2.ONE*k
	add_child(s)
	return s

func tree(key,x,k,z=-18):
	var h=874 if key=="apple" else 1510
	var trunk=art("tree_"+key,x,floor_at(x)-42,z,k)
	trunk.offset=Vector2(-512,-h)
	var crown=preload("wind_grid.gd").new()
	var tex=load("res://opening/art/tree_"+key+"_leaf.png")
	crown.setup(tex,trunk.offset,Rect2(Vector2.ZERO,tex.get_size()),44,preload("bough.gdshader"))
	trunk.add_child(crown)
	var leaves=preload("canopy.gd").new()
	crown.add_child(leaves)
	leaves.build(key)
	trees.append(leaves)

func segment(a,b,one_way=false):
	var body=StaticBody2D.new()
	var hit=CollisionShape2D.new()
	if one_way:
		hit.shape=RectangleShape2D.new()
		hit.shape.size=Vector2(a.distance_to(b),10)
		hit.one_way_collision=true
		hit.position=(a+b)*.5+Vector2(0,5)
	else:
		hit.shape=SegmentShape2D.new()
		hit.shape.a=a
		hit.shape.b=b
	body.add_child(hit)
	add_child(body)

func fence(x,count):
	for i in count:
		var a=x+i*320
		var b=a+320
		var s=art("rail",a,floor_at(a)-212,-15)
		s.rotation=atan2(floor_at(b)-floor_at(a),320)
		s.scale.x=1.002/cos(s.rotation)

func linen():
	var line=preload("laundry.gd").new()
	line.z_index=-9
	add_child(line)
	line.build(floor_at(1750),floor_at(888))
	yard_materials.append_array(line.materials)

func _ready():
	paint.shader=preload("painted.gdshader")
	add_child(sky)
	sky.z_index=-100
	sky.build()
	add_child(stranger)
	fork.build(self)
	spur.build(self)
	art("cottage_shoulder",-1200,-280,-21)
	art("cottage_back_terrace",560,-300,-20)
	art("porch_lane",-1200,-280,-4)
	for i in range(1,6):art("bank"+str(i),-1200+1900*i,-280,-4)
	# The hill layers are visual only. Keep the original walkable profile.
	art("cottage_slope_front",-1200,-280,-3)
	for i in range(1,PATH.size()):
		var a=PATH[i-1]
		var b=PATH[i]
		if a[0]==b[0]:continue
		segment(Vector2(a[0],a[1]),Vector2(b[0],b[1]))
	for a in [["apple",-635,1.12],["apple",956,.96],["birch",1810,1.03],["apple",2245,.89],["twin",2850,.86],["birch",3180,1.06],["twin",3790,.85],["pasture_birch",4630,.75],["birch",7120,1.06],["twin",7530,.96],["apple",8250,1.1],["birch",8860,1.13]]:
		tree(a[0],a[1],a[2])
	room.z_index=-14
	for a in [["twin",9460,1.04],["birch",10060,.98],["apple",10630,1.1],["birch",10930,.85],["twin",11890,.94],["birch",12470,1.09],["apple",12930,1.2]]:
		tree(a[0],a[1],a[2])
	add_child(room)
	fence(784,3)
	fence(2400,3)
	fence(3980,2)
	fence(6780,5)
	# Keep the cottage yard open; the optional vegetable assets remain in the project.
	linen()
	for pair in [[1780,-117],[3610,-207],[7140,-58]]:
		var x=pair[0]
		var y=pair[1]
		art("wall",x-16,y-47,-6)
		segment(Vector2(x,y),Vector2(x+672,y),true)
	segment(Vector2(4910,55),Vector2(5630,55),true)
	flowers.plant(self)
	flowers.z_index=-2
	add_child(flowers)
	hero=preload("res://scenes/player.tscn").instantiate()
	# Keep the shared rig and locomotion clips. Carry is applied after perform().
	hero.set_script(preload("res://silver_stitch/fable/actor.gd"))
	hero.scale=Vector2.ONE*.71
	hero.position=Vector2(0,-1)
	add_child(hero)
	rig_home=hero.rig_root.position
	hero.move_speed=283.
	hero.jump_velocity=-1080
	basket=preload("picnic.gd").new()
	basket.scale=hero.scale*.054
	# In front of the swinging cape (30), under the knuckles (32 and 35).
	basket.z_index=31
	add_child(basket)
	shade=Polygon2D.new()
	var oval=PackedVector2Array()
	for i in 32:oval.append(Vector2.from_angle(TAU*i/32.)*Vector2(52,7))
	shade.polygon=oval
	shade.color=Color("38221e75")
	shade.z_index=-1
	add_child(shade)
	cam.process_callback=Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(cam)
	cam.position=Vector2(91,-388)
	var ui=CanvasLayer.new()
	ui.layer=3
	add_child(ui)
	for l in [captions,hint]:
		ui.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
		l.add_theme_font_size_override("font_size",35 if l==captions else 24)
		l.add_theme_color_override("font_color",Color("fff4d8"))
		l.add_theme_color_override("font_outline_color",Color("241a18dc"))
		l.add_theme_constant_override("outline_size",7)
		l.offset_bottom=-88 if l==captions else -27
	ui.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.color=Color("161617")
	birds=AudioStreamPlayer.new()
	# Loop in the mixer; restarting on finished leaves one silent tick at
	# the seam, particularly audible on the unaccompanied flower slope.
	var song=preload("finch.wav").duplicate()
	song.loop_end=roundi(song.get_length()*song.mix_rate)
	song.loop_mode=AudioStreamWAV.LOOP_FORWARD
	birds.stream=song
	add_child(birds)
	birds.volume_db=-12
	birds.play()
	foot.stream=preload("res://assets/audio/candidates/footstep/01_stone_l1.wav")
	foot.volume_db=-20
	add_child(foot)
	queue_redraw()

func _draw():
	# Low plank crossing with wooden piles reaching the dry ditch.
	for x in [4960,5130,5410,5580]:
		draw_rect(Rect2(x,63,22,floor_at(x)-60),Color("533b2a"))
		draw_rect(Rect2(x,63,5,floor_at(x)-60),Color("956c3e"))
		draw_line(Vector2(x,107),Vector2(x+49,61),Color("64402a"),11)
	draw_rect(Rect2(4910,56,720,23),Color("503225"))
	for i in 24:
		draw_rect(Rect2(4910+i*30,54,29,14),Color("ad7951").darkened(.08*(i%3)))
		draw_line(Vector2(4910+i*30,54),Vector2(4938+i*30,54),Color("ebc085"),3)

func _physics_process(dt):
	if auto_test:return
	var axis=Input.get_axis("move_left","move_right")
	if Input.is_key_pressed(KEY_SHIFT):axis*=.48
	step(dt,axis,Input.is_action_just_pressed("jump"))

func _unhandled_key_input(e):
	if e.pressed and not e.echo and e.keycode==KEY_E:
		if not spur.press(self):fork.want_pick=true
	if e.pressed and not e.echo and e.keycode==KEY_R:get_tree().reload_current_scene()

func step(dt,axis,jump):
	time+=dt
	if spur.mode!=spur.ROAD:
		spur.step(self,dt,axis,jump)
		return
	axis=stranger.pace(self,axis,dt)
	axis=fork.pace(self,axis,dt)
	var exit=smoothstep(1.1,2.17,time)
	room.swing(clampf((time-.55)/1.1,0.,1.)*(1.-clampf((time-2.4)/1.25,0.,1.)))
	if (hero.position.x>=END and axis>0) or (hero.position.x<=-150 and axis<0):
		axis=0.
		hero.velocity.x=0.
	hero.perform(dt,axis if time>=2.3 else (.36 if time>1.38 else 0.),jump and time>=2.3 and not fork.locked(self))
	hero.position.x=clampf(hero.position.x,-150,END)
	var x=hero.position.x
	furthest=maxf(x,furthest)
	hero.modulate=Color("584439").lerp(Color.WHITE,exit)
	hero.modulate.a=smoothstep(1.08,1.44,time)
	for item in hero._dagger_sprites:item.hide()
	if time<=2.17+dt:
		hero.rig_root.position=rig_home-Vector2(0,65.*(1.-exit)/hero.scale.y)
	var alert=smoothstep(8610.,8930.,x)*(1.-smoothstep(9120.,9500.,x))
	carry.caution=lerpf(carry.caution,alert,1.-exp(-dt*6.))
	carry.pose(hero,basket,dt,time)
	if stranger.done:fork.gesture(self,dt)
	basket.move_contents(hero,dt,carry.phase)
	shade.position=hero.position-Vector2(0,65.*(1.-exit))
	shade.visible=hero.is_on_floor() and time>1.35
	if hero.is_on_floor():
		stride+=absf(hero.velocity.x)*dt
		if stride>94:
			stride=0.
			foot.pitch_scale=randf_range(.84,1.13)
			if fork.flight<0. or x<14300. or x>18630.:foot.play()
	var wide=smoothstep(3020,4670,x)*(1.-smoothstep(6650,8030,x))
	cam.zoom=Vector2.ONE*lerpf(.93,lerpf(1.26,.93,wide),smoothstep(1.5,4.8,time))
	var cottage_view=1.-smoothstep(1350.,2460.,x)
	cam.zoom*=1.-cottage_view*.10
	var woods=smoothstep(7740.,8700.,x)
	var close=smoothstep(10880.,11400.,x)*(1.-smoothstep(11440.,12060.,x))
	var lead=lerpf(185.+wide*88.,-95.,smoothstep(8670.,9630.,x))+220.*smoothstep(11440.,12060.,x)
	var target=Vector2(x+lead,floor_at(x)-224.+cottage_view*76.-wide*44.+minf(0.,hero.position.y-floor_at(x))*.24-woods*45.+close*81.)
	cam.zoom=Vector2.ONE*(cam.zoom.x+close*.47)
	if x>12000.:target=fork.frame(self,target)
	cam.position=cam.position.lerp(Vector2(91,-388).lerp(target,smoothstep(1.35,3.95,time)),1.-exp(-dt*4.))
	sky.position=cam.position
	sky.update_view(cam.position.x,cam.position.y,dt)
	stranger.update(self,dt)
	fork.hill.wind(self,dt)
	room.follow(cam.position.x)
	if cam.position.x<2100.:room.garden.material.set_shader_parameter("seconds",time)
	for mat in yard_materials:mat.set_shader_parameter("seconds",time)
	for leaves in trees:
		var crown=leaves.get_parent()
		if absf(crown.global_position.x-cam.position.x)>1700.:continue
		crown.material.set_shader_parameter("seconds",time)
		leaves.wind(time)
	flowers.stir(time,hero.position,dt)
	curtain.color.a=1.-smoothstep(.08,1.22,time)
	cue_age+=dt
	if cue+1<STORY.size():
		var next=STORY[cue+1]
		var reached=(furthest if cue<9 else x)>=next[0]
		if cue==16:reached=reached and stranger.sniff>=1.
		if time>=next[1] and reached and (cue<0 or cue_age>=STORY[cue+1][1]-STORY[cue][1]):
			cue+=1
			cue_age=0.
			captions.text=next[2]
	var duration=STORY[cue+1][1]-STORY[cue][1] if cue>=0 and cue+1<STORY.size() else 2.8
	captions.modulate.a=smoothstep(0.,.23,cue_age)*(1.-smoothstep(duration-.32,duration,cue_age))
	hint.text="A / D  移动     Shift  慢走     空格  跳跃" if time>3.8 and x<460 else ""
	if stranger.done:fork.captions(self,dt)
	spur.display(self)

