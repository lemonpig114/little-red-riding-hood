extends RefCounted

const P=preload("spur_profile.gd")
const VALLEY=preload("res://valley/valley.tscn")
const WALK_LAYER=16
const JOIN_X=P.JOIN
const PASS_X=P.SEAM
const HIDDEN_X=15283.
enum {ROAD,ENTER,STAIRS_WALK,GROVE,EXIT}
var mode=ROAD
var tween_clock=0.
var walk_start=Vector2.ZERO
var walk_end=Vector2.ZERO
var walk_zoom=1.
var view
var picture
var valley
var visits=0
var cut=false
var test_blade="dawn-spur-blade" in OS.get_cmdline_user_args()
var release_before_attack=false
var native_scale=Vector2.ONE*.71
var carry_scale=Vector2.ONE*.595
var terrain
var copies=[]
var wolf_copy
var shade_copy
var seams=[]
var outer_view:Vector2
var branch_trunks

func build(s):
	terrain=paint(s,Vector2.ZERO,-23)
	branch_trunks=trees(s,Vector2.ZERO)
	var body=StaticBody2D.new()
	body.collision_layer=WALK_LAYER
	body.collision_mask=0
	for i in range(1,P.PROFILE.size()):
		var a:Vector2=P.PROFILE[i-1]
		var b:Vector2=P.PROFILE[i]
		if b.x<JOIN_X:continue
		var hit=CollisionShape2D.new()
		hit.shape=SegmentShape2D.new()
		hit.shape.a=a
		hit.shape.b=b
		body.add_child(hit)
	s.add_child(body)

func paint(parent,offset,z):
	var path="res://opening/spur_terrain.gd"
	var scenery:Node2D
	if ResourceLoader.exists(path):
		scenery=load(path).new()
		scenery.configure(PackedVector2Array(P.PROFILE),{"grounded":offset!=Vector2.ZERO})
	else:
		# Physics smoke test while the terrain artist is assembling the finish.
		# This is a filled ground section, never a substitute portal.
		scenery=Polygon2D.new()
		var points=PackedVector2Array(P.PROFILE)
		points.append(P.PROFILE.back()+Vector2(0,420))
		points.append(P.PROFILE.front()+Vector2(0,420))
		scenery.polygon=points
		scenery.color=Color("667650")
	scenery.position=offset
	scenery.z_index=z
	parent.add_child(scenery)
	return scenery

func trees(parent,offset):
	# A small stand of actual rooted trees masks the short bend. No vertical
	# pasted wall: the feet of all trunks end at points on the shared slope.
	var group=Node2D.new()
	group.position=offset
	group.z_index=-11
	parent.add_child(group)
	for a in [[14905.,.49,"birch"],[15068.,.55,"twin"],[15218.,.62,"birch"],[15300.,.56,"twin"]]:
		var base=Vector2(a[0],height(a[0])+17.)
		var key="res://opening/art/tree_"+a[2]
		for suffix in ["","_leaf"]:
			var sp=Sprite2D.new()
			sp.texture=load(key+suffix+".png")
			sp.centered=false
			sp.offset=Vector2(-512,-1510)
			sp.scale=Vector2.ONE*a[1]
			sp.position=base
			sp.modulate=Color("d4d1aa").lerp(Color("a3b39d"),smoothstep(14905.,15300.,a[0]))
			group.add_child(sp)
	return group

func height(x):
	return P.height(x)

func can_enter(s):
	var h=s.hero
	return mode==ROAD and s.fork.flight>=0. and h.is_on_floor() and h.position.x>=14060. and h.position.x<=14510.

func display(s):
	if can_enter(s) and s.fork.hill.near<0:s.hint.text="E　越过断栏"

func press(s):
	if mode!=ROAD:return true
	if not can_enter(s):return false
	var h=s.hero
	walk_start=h.position
	walk_end=Vector2(JOIN_X,height(JOIN_X)-1.)
	tween_clock=0.
	walk_zoom=s.cam.zoom.x
	mode=ENTER
	h._jump_buffer_timer=0.
	s.captions.text=""
	s.hint.text=""
	return true

func approach(s,dt,enter):
	var h=s.hero
	var start=walk_start
	var end=walk_end
	var duration=maxf(.83,start.distance_to(end)/(h.move_speed*.73))
	tween_clock+=dt/duration
	var u=smoothstep(0.,1.,minf(tween_clock,1.))
	var prev=h.position
	h.position=start.lerp(end,u)
	# Only the depth choice at the actual broken fence is staged. From the
	# stair crest onwards there is no forced travel or auto descent at all.
	h.position.x+=sin(PI*u)*40. if enter else -sin(PI*u)*37.
	if absf(h.position.x-prev.x)>1.25:h._set_facing(1 if h.position.x>prev.x else -1)
	h.restore()
	h.velocity=(h.position-prev)/dt
	if tween_clock>.92:h.velocity=Vector2.ZERO
	h._update_pose(dt,true,clampf(h.velocity.x/h.move_speed,-1.,1.))
	h.remember()
	h.scale=native_scale.lerp(carry_scale,u if enter else 1.-u)
	if tween_clock>=1.:
		h.position=end
		h.velocity=Vector2.ZERO
		h.collision_mask=WALK_LAYER if enter else 1
		h.apply_floor_snap()
		mode=STAIRS_WALK if enter else ROAD
		h.reset_physics_interpolation()

func paint_person(s,h,dt):
	var carrying=not h._is_attacking
	s.basket.visible=carrying
	if carrying:
		for item in h._dagger_sprites:item.hide()
		s.carry.pose(h,s.basket,dt,s.time)
		s.basket.move_contents(h,dt,s.carry.phase)
	s.shade.global_position=h.global_position
	s.shade.visible=h.is_on_floor() or mode in [ENTER,EXIT]
	if h.is_on_floor() or mode in [ENTER,EXIT]:
		s.stride+=absf(h.velocity.x)*dt
		if s.stride>87.:
			s.stride=0.
			s.foot.pitch_scale=randf_range(.80,1.03)
			s.foot.play()

func outer_camera(s,dt):
	var h=s.hero
	var t=smoothstep(.03,1.,tween_clock)
	var p=h.position+Vector2(185,-234.+minf(0.,h.position.y-height(h.position.x))*.20)
	var zoom=.82
	if mode==ENTER:zoom=lerpf(walk_zoom,.82,t)
	if mode==EXIT:
		p=p.lerp(Vector2(h.position.x+219,s.floor_at(h.position.x)-305.),t)
		zoom=lerpf(.82,.78,t)
	var a=1.-exp(-dt*3.65)
	s.cam.position=s.cam.position.lerp(p,a)
	s.cam.zoom=s.cam.zoom.lerp(Vector2.ONE*zoom,a)
	s.sky.position=s.cam.position
	s.sky.update_view(s.cam.position.x,s.cam.position.y,dt)
	s.stranger.update(s,dt)
	s.fork.hill.wind(s,dt)
	for leaves in s.trees:
		var crown=leaves.get_parent()
		if absf(crown.global_position.x-s.cam.position.x)>1700.:continue
		crown.material.set_shader_parameter("seconds",s.time)
		leaves.wind(s.time)

func walk(s,dt,axis,jump):
	var h=s.hero
	h.perform(dt,axis,jump)
	# Both zones have an overlap; do not hand over in mid-air. Its right
	# boundary still has collision, even during an unusually long jump.
	if h.position.x>PASS_X+285.:
		h.position.x=PASS_X+285.
		h.velocity.x=0.
	if h.position.x<=JOIN_X+4. and axis<0.:
		walk_start=h.position
		walk_end=Vector2(P.RETURN,s.floor_at(P.RETURN)-1.)
		tween_clock=0.
		mode=EXIT
	elif h.position.x>=PASS_X and axis>0. and h.is_on_floor():
		outer_camera(s,dt)
		new_grove(s)

func copy_sprite(src,parent,z):
	var dst=Sprite2D.new()
	dst.texture=src.texture
	dst.centered=src.centered
	dst.offset=src.offset
	dst.region_enabled=src.region_enabled
	dst.region_rect=src.region_rect
	dst.position=src.global_position-P.ORIGIN
	dst.scale=src.global_scale
	dst.rotation=src.global_rotation
	dst.z_index=z
	dst.modulate=src.modulate
	dst.material=src.material
	dst.visible=src.visible
	parent.add_child(dst)
	return dst

func copy_mesh(src,parent,whole_world):
	var dst=MeshInstance2D.new()
	dst.mesh=src.mesh
	dst.texture=src.texture
	dst.material=src.material
	dst.transform=src.global_transform if whole_world else src.transform
	if whole_world:dst.position-=P.ORIGIN
	dst.modulate=src.modulate
	dst.z_index=src.z_index
	parent.add_child(dst)
	return dst

func copy_vista(s,parent):
	copies=[]
	for a in s.fork.hill.backdrop:
		var src=a[0]
		copies.append([src,copy_sprite(src,parent,src.z_index),false])
	copies.append([s.sky.air,copy_sprite(s.sky.air,parent,-96),false])
	for n in s.get_children():
		if not n is Sprite2D or n.texture==null:continue
		var key=n.texture.resource_path.get_file()
		if key in ["fork_lane0.png","fork_lane1.png","fork_rail.png","fork_copse.png"]:
			copies.append([n,copy_sprite(n,parent,n.z_index),true])
	var hill=s.fork.hill
	copies.append([hill,copy_mesh(hill,parent,true),true])
	for stem in hill.sprigs:
		if stem.position.x>16250.:continue
		var detached=stem.duplicate(0)
		detached.position=stem.global_position-P.ORIGIN
		parent.add_child(detached)
		copies.append([stem,detached,true])
	for leaves in s.trees:
		var crown=leaves.get_parent()
		var trunk=crown.get_parent()
		if trunk.position.x<14000. or trunk.position.x>16695.:continue
		var t=copy_sprite(trunk,parent,trunk.z_index)
		var c=copy_mesh(crown,t,false)
		var tips=Node2D.new()
		tips.transform=leaves.transform
		c.add_child(tips)
		for mesh_piece in leaves.get_children():
			copy_mesh(mesh_piece,tips,false)
		copies.append([trunk,t,true])
	# Same physical grove, interpreted as trunk/crown silhouettes in both
	# worlds rather than a giant screen-facing exit texture.
	trees(parent,-P.ORIGIN)
	wolf_copy=copy_sprite(s.stranger.wolf,parent,-19)
	wolf_copy.material=s.stranger.wolf.material
	shade_copy=Polygon2D.new()
	shade_copy.polygon=s.stranger.shadow.polygon
	shade_copy.color=s.stranger.shadow.color
	shade_copy.z_index=-21
	parent.add_child(shade_copy)

func new_grove(s):
	# Frame-to-frame transform at the same point in a continuous decline:
	# translate the feet AND camera by exactly the room origin. Standalone
	# valley still starts at the original room coordinates, with no ramp.
	var h=s.hero
	var old_position=h.position
	var old_velocity=h.velocity
	var old_cam=s.cam.position
	var old_zoom=s.cam.zoom
	var old_facing=h._facing
	picture=CanvasLayer.new()
	picture.layer=2
	s.add_child(picture)
	var fill=SubViewportContainer.new()
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.stretch=true
	fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.add_child(fill)
	view=SubViewport.new()
	view.world_2d=World2D.new()
	view.handle_input_locally=false
	view.gui_disable_input=true
	view.size=Vector2i(s.get_viewport_rect().size)
	fill.add_child(view)
	valley=VALLEY.instantiate()
	valley.opening_traveller=true
	valley.opening_blade=test_blade
	valley.opening_cut=cut
	valley.opening_speed=h.move_speed
	valley.opening_jump=h.jump_velocity
	valley.opening_ramp=P.local_profile()
	valley.opening_entry=old_position-P.ORIGIN
	view.add_child(valley)
	paint(valley.world,-P.ORIGIN,-7)
	copy_vista(s,valley.world)
	if not test_blade:
		# Same skeletal actor, basket, locomotion phase and cloth state.
		valley.hero.hide()
		valley.hero.queue_free()
		h.reparent(valley.world,false)
		valley.hero=h
		# Natural walking can reach the thorn, not the later climb tree.
		valley.ledge=null
	else:
		h.hide()
		valley.hero.scale=carry_scale
		var clip=h.anim_player.current_animation
		if clip!="":
			valley.hero.anim_player.play(clip)
			valley.hero.anim_player.seek(h.anim_player.current_animation_position,true)
	valley.hero.position=old_position-P.ORIGIN
	valley.hero.velocity=old_velocity
	valley.hero.collision_mask=3
	valley.hero._set_facing(old_facing)
	valley.hero.reset_physics_interpolation()
	valley.camera.position=old_cam-P.ORIGIN
	valley.camera.zoom=old_zoom
	valley.camera.reset_smoothing()
	s.basket.reparent(valley,false)
	s.shade.reparent(valley,false)
	mode=GROVE
	update_connection_view(s,0.)
	paint_person(s,valley.hero,1./60.)
	visits+=1
	release_before_attack=false
	seams.append([old_position,valley.hero.position+P.ORIGIN,old_cam,valley.camera.position+P.ORIGIN])

func close_grove(s):
	var h=valley.hero
	var at=h.position+P.ORIGIN
	var vc=h.velocity
	var face=h._facing
	var old_cam=valley.camera.position+P.ORIGIN
	var old_zoom=valley.camera.zoom
	cut=valley.state.cut
	if h==s.hero:s.hero.reparent(s,false)
	s.hero.show()
	s.basket.reparent(s,false)
	s.shade.reparent(s,false)
	s.basket.visible=true
	s.hero.position=at
	s.hero.velocity=vc
	s.hero.collision_mask=WALK_LAYER
	s.hero._set_facing(face)
	s.hero.reset_physics_interpolation()
	s.cam.position=old_cam
	s.cam.zoom=old_zoom
	s.cam.reset_smoothing()
	seams.append([at,s.hero.position,old_cam,s.cam.position])
	picture.hide()
	picture.queue_free()
	copies.clear()
	valley=null
	view=null
	picture=null
	wolf_copy=null
	shade_copy=null
	mode=STAIRS_WALK
	s.birds.volume_db=-12.

func update_connection_view(s,dt):
	var v=valley
	var x=v.hero.position.x
	var lower=smoothstep(-1180.,-270.,x) if v.room==0 else 1.
	var leave_road=smoothstep(-1280.,-1030.,x) if v.room==0 else 1.
	if v.portal:v.portal.modulate.a=lower
	s.cam.position=v.camera.position+P.ORIGIN
	s.sky.position=s.cam.position
	s.sky.update_view(s.cam.position.x,s.cam.position.y,dt)
	for a in copies:
		var src=a[0]
		var dst=a[1]
		if not is_instance_valid(dst) or not is_instance_valid(src):continue
		var blend=1.-(leave_road if a[2] else lower)
		dst.position=src.global_position-P.ORIGIN
		dst.modulate=src.modulate
		dst.modulate.a*=blend
		dst.visible=blend>.005 and src.visible
	if is_instance_valid(wolf_copy):
		var w=s.stranger
		wolf_copy.visible=w.wolf.visible and not s.fork.departed
		wolf_copy.texture=w.wolf.texture
		wolf_copy.position=w.wolf.position-P.ORIGIN
		wolf_copy.scale=w.wolf.scale
		wolf_copy.rotation=w.wolf.rotation
		wolf_copy.modulate=w.wolf.modulate
		shade_copy.visible=wolf_copy.visible
		shade_copy.position=w.shadow.position-P.ORIGIN
		shade_copy.scale=w.shadow.scale
		shade_copy.rotation=w.shadow.rotation
	s.birds.volume_db=lerpf(-12.,-20.,lower)

func grove_step(s,dt,axis,jump):
	var v=valley
	var pressed=Input.is_action_pressed("attack")
	var blade=test_blade and release_before_attack
	if not pressed:release_before_attack=true
	if test_blade:
		v.hero.scale=carry_scale.lerp(Vector2.ONE,smoothstep(-38.,680.,v.hero.position.x))
	v.step(dt,axis,jump,Input.is_action_just_released("jump"),
		blade and Input.is_action_just_pressed("dash"),
		blade and Input.is_action_just_pressed("attack"),blade and pressed,
		blade and Input.is_action_pressed("jump"),blade and Input.is_key_pressed(KEY_S))
	if v.room==0 and v.hero.position.x+P.ORIGIN.x<=PASS_X-26. and axis<0. and v.hero.is_on_floor():
		close_grove(s)
		return
	update_connection_view(s,dt)
	paint_person(s,v.hero,dt)
	var x=v.hero.position.x
	if v.room==0 and not v.state.cut and x>1010.:
		s.hint.text="荆棘挡住了路　·　A 原路返回" if not test_blade else "开发验证　·　J 斩棘"
	elif v.room==0 and x<100.:
		s.hint.text="沿坡下行　·　向左可原路上坡"
	elif test_blade:s.hint.text="开发验证　·　鹿眠谷 / "+v.A.ROOMS[v.room][2]

func step(s,dt,axis,jump):
	s.captions.text=""
	s.hint.text=""
	if s.fork.flight>=0. and not s.fork.departed:s.fork.flight+=dt
	if mode==GROVE and not s.fork.departed:s.stranger.update(s,dt)
	match mode:
		ENTER:approach(s,dt,true)
		STAIRS_WALK:walk(s,dt,axis,jump)
		GROVE:grove_step(s,dt,axis,jump)
		EXIT:approach(s,dt,false)
	if not valley:
		paint_person(s,s.hero,dt)
		outer_camera(s,dt)
		if mode==STAIRS_WALK:s.hint.text="沿石阶往下走　·　A 原路返回"
		if mode==ROAD:display(s)
	s.curtain.color.a=0.

