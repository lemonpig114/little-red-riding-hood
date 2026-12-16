extends Node3D
const T=preload("res://bend/trail.gd")
const Q=preload("res://silver_stitch/fable/guide.gd")
var world=preload("res://bend/grove.gd").new()
var path=T.new()
var camera=Camera3D.new()
var girl=Sprite3D.new()
var basket=Sprite3D.new()
var ui=preload("res://silver_stitch/fable/captions.gd").new()
var shade=ColorRect.new()
var light=0.
var second=false
var clock=0.
var cut=-1.
var chase=-1.
var entering=-1.
var turn=0
var overview=false
var yaw=0.
var focus=Vector3.ZERO
var distance=11.
var pitch=.24
var held=false
var use=false
var go=false
var attack=false
var back=false
var align_to=0
var sign_time=0.
var sign_label=""
var lead=1.

func _ready():
	DisplayServer.window_set_title("半个钟头    ·    三棵橡树下")
	add_child(path)
	add_child(world)
	add_child(camera)
	camera.current=true
	camera.fov=32.
	camera.far=165.
	add_child(girl)
	girl.texture=path.get_texture()
	girl.pixel_size=Q.UNIT/Q.RASTER
	girl.centered=false
	girl.offset=Vector2(-Q.ANCHOR.x,Q.ANCHOR.y-Q.PORT.y)
	girl.render_priority=3
	add_child(basket)
	basket.texture=preload("res://assets/silver_stitch/basket.png")
	basket.pixel_size=.054*Q.UNIT
	basket.render_priority=4
	for sprite in [girl,basket]:
		sprite.shaded=false
		sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var layer=CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	layer.add_child(shade)
	shade.size=Vector2(1920,1080)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(fit)
	fit()
	reset(false)

func fit():
	var wh=get_viewport().get_visible_rect().size
	ui.position=(wh-Vector2(1920,1080))*.5
	shade.size=wh

func reset(later):
	second=later
	align_to=0
	path.reset()
	if later:path.switch(false,-7.5)
	clock=0.
	turn=0
	chase=-1.
	cut=-1.
	entering=-1.
	lead=1.
	attack=false
	go=false
	use=false
	back=false
	refresh(0.)

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:get_tree().quit()
			KEY_R:reset(second)
			KEY_1:reset(false)
			KEY_2:reset(true)
			KEY_W,KEY_UP:go=true
			KEY_S,KEY_DOWN:back=true
			KEY_M:overview=not overview
			KEY_E:use=true
	if e.is_action_pressed("attack"):attack=true

func _physics_process(dt):
	step(dt,Input.get_axis("move_left","move_right"),Input.is_key_pressed(KEY_SPACE) and not held,not Input.is_key_pressed(KEY_SPACE) and held)
	held=Input.is_key_pressed(KEY_SPACE)

func step(dt,axis,jump=false,release=false):
	clock+=dt
	var t=path.feet().x
	var g=path.girl
	if chase<0 and not path.trail and t>=-5.7:chase=0.
	if chase>=0:chase+=dt
	if cut>=0:cut+=dt
	if entering>=0.:
		entering+=dt
		if entering>1.62:
			reset(true)
			return
	if not path.trail and g.is_on_floor() and entering<0.:
		if absf(t-19.)<1.22 and use:entering=0.
		if go and absf(t)<1.65:align_to=1
		if go and cut>=0 and absf(t-16)<1.2:align_to=-1
		if align_to!=0:
			var offset=(0. if align_to==1 else 16.)-t
			jump=false
			axis=signf(offset)
			if absf(offset)<.075:
				turn=align_to
				align_to=0
		if turn!=0:
			path.switch(true,.31 if turn==1 else T.END-.31)
			t=path.feet().x
	if path.trail and turn==0 and back and g.is_on_floor():
		if t<7.:turn=-1
		elif t>T.END-7.:turn=1
	var can_hit=path.trail and t>7.56 and t<8.6 and cut<0 and second and g.is_on_floor() and g._facing>0
	var hit=attack and can_hit
	attack=false
	go=false
	back=false
	use=false
	if turn!=0:
		axis=float(turn)
		jump=false
	if entering>=0. or hit:
		axis=0.
		jump=false
	g.perform(dt,axis,jump,release,false,hit,false)
	if cut<0 and g.first_contact:
		path.unlock()
		cut=0.
	if not g._is_attacking and cut<0:g.village_pose(-1.,10.)
	var u=path.feet().x
	if path.trail:
		if turn==1 and u>=4.3 and u<T.END*.5 or turn==-1 and u<=T.END-4.3 and u>T.END*.5:turn=0
		if (u<=.33 and axis<0 or u>T.END-.33 and axis>0) and g.is_on_floor():
			path.switch(false,0. if u<1. else 16.)
			turn=0
	if absf(axis)>.3:lead=lerpf(lead,axis,1.-exp(-dt*4.))
	path.track()
	refresh(dt)

func refresh(dt):
	var p=path.world()
	var t=path.feet().x
	var side=path.trail
	var y=T.height(t,side)
	var h=T.heading(t,side)
	var edge=minf(t,T.END-t)
	var swivel=smoothstep(0.,4.15,edge) if side else 1.
	var a=h*swivel if side else h*.64
	var peek=(1.-smoothstep(0.,4.,absf(t))) if not side else (1.-swivel)
	a+=peek*.17
	if side:a+=.21*Q.gate(t,4.,6.6,9.5,12.5)
	var near_fence=Q.gate(t,5.,8.,10.,13.) if side else 0.
	var range_now=11.85+peek*1.55-near_fence*1.36
	var tilt=.152+peek*.172+.092*smoothstep(.02,.69,absf(sin(2.*h)))
	var gaze=Vector3(p.x,y+1.13+.32*(p.y-y),p.z)
	var pan=Vector3.RIGHT.rotated(Vector3.UP,a)
	gaze+=pan*(.96*lead)
	var rate=1.-exp(-dt*6.) if dt>0 else 1.
	if overview:
		gaze=Vector3(3,0,-8)
		a=.04
		range_now=46.
		tilt=1.26
	focus=focus.lerp(gaze,rate)
	yaw=lerp_angle(yaw,a,rate)
	pitch=lerpf(pitch,tilt,rate)
	distance=lerpf(distance,range_now,rate)
	camera.position=focus+Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)*distance
	camera.look_at(focus)
	world.clouds.basis=Basis(Vector3.UP,yaw)
	world.clouds.position=Vector3(focus.x,0,focus.z)+Vector3.FORWARD.rotated(Vector3.UP,yaw)*47.
	world.material.set_shader_parameter("wind_time",clock)
	world.gate(smoothstep(.0,.86,cut),0.)
	light=Q.gate(t,11.,16.,28.,37.) if side and cut>=0 else 0.
	world.sky.set_shader_parameter("dusk",light)
	world.material.set_shader_parameter("map_view",smoothstep(15.,38.,distance))
	world.material.set_shader_parameter("dusk",light)
	world.creek.position.z=fmod(clock*.43,1.)
	girl.position=p+Vector3.UP*.025
	girl.basis=Basis(Vector3.UP,yaw)
	girl.modulate=Color("fff5e6").lerp(Color("e5d9fa"),light)
	var hand=path.girl.hand_point()
	basket.basis=girl.basis
	basket.position=p+girl.basis*Vector3(hand.x*Q.UNIT,-(hand.y+29)*Q.UNIT,.06)
	if cut>=0 or path.girl._is_attacking:basket.position=T.place(7.2,true)+Vector3.UP*.23
	world.shadow_foot.position=Vector3(p.x,y+.041,p.z)
	world.shadow_foot.rotation.y=h
	world.shadow_foot.scale=Vector3.ONE/(1.+maxf(0.,p.y-y))
	world.wolf.visible=chase<4.
	world.paw.visible=world.wolf.visible
	if world.wolf.visible:
		var w=maxf(chase,0.)
		var z=8.96*smoothstep(.58,4.4,w)
		world.wolf.play(4.36+maxf(w-.5,0.),clock)
		world.wolf.position=T.place(z,true)+Vector3(-.64*(1.-smoothstep(.2,1.75,w)),.045,-.36)
		world.wolf.rotation.y=1.54*smoothstep(.1,1.12,w)
		world.wolf.scale*=1.-smoothstep(3.35,4.,w)
		world.paw.rotation.y=world.wolf.rotation.y
		world.paw.position=world.wolf.position-Vector3.UP*.013
	caption(t,side)

func caption(t,side):
	ui.clear()
	var msg=""
	if overview:msg="M　返回路面"
	elif entering>=0:msg="外婆家　·　第一幕剧情预留"
	elif not side:
		if absf(t)<1.65:msg="W　走进林间　　　　D　沿大路过桥"
		elif absf(t-16.)<1.2 and cut>=0:msg="W　从溪岸返回"
		elif absf(t-19.)<1.22:msg="E　进入外婆家"
		elif clock<4.2:msg="A D　行走　　 空格　跳跃　　 M　俯瞰　　 1 / 2　切换幕次"
	elif turn==0:
		if t<7.:msg="A　回到大路　　　　D　深入树林"
		elif t>7.56 and t<8.6 and cut<0:
			msg="J　斩开荆棘" if second else "荆棘缠住了篱笆。"
		elif t>T.END-6.:msg="D　回到大路"
	if msg!=sign_label:
		sign_label=msg
		sign_time=clock
	if msg!="":ui.hint(msg,clock-sign_time+.05,0.)
	if clock<2.65:ui.speak("","第二幕　·　重返橡树下" if second else "第一幕　·　通往外婆家的路",clock,0.,2.65)
	shade.color=Color(.06,.05,.09,maxf(smoothstep(.54,1.55,entering),1.-smoothstep(0.,.47,clock)))
