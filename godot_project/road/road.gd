extends Node2D
const Q=preload("res://silver_stitch/fable/guide.gd")
var path=preload("res://road/path.gd").new()
var room=preload("res://road/valley.gd").new()
var view=preload("res://silver_stitch/fable/cinema.gd").new()
var cast=preload("res://silver_stitch/fable/cast.gd").new()
var ui=preload("res://silver_stitch/fable/captions.gd").new()
var second=false
var clock=0.
var cut=-1.
var chase=-1.
var entering=-1.
var attack=false
var use=false
var linked=false
var overview=false
var cam=Vector3.ZERO
var blackout=ColorRect.new()

func _ready():
	DisplayServer.window_set_title("半个钟头 · 通往外婆家的路")
	add_child(path)
	add_child(view)
	view.build(room,Vector2i(1440,810))
	add_child(cast)
	cast.build(path)
	add_child(ui)
	add_child(blackout)
	blackout.size=Vector2(1920,1080)
	blackout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(fit)
	fit()
	reset(false)

func fit():
	var wh=get_viewport().get_visible_rect().size
	scale=Vector2.ONE*minf(wh.x/1920.,wh.y/1080.)
	position=(wh-Vector2(1920,1080)*scale)*.5

func reset(revisit):
	path.reset()
	cast.girl=path.girl
	second=revisit
	linked=false
	if second:path.girl.position=Vector2(-14,-5.1)/Q.UNIT
	path.track()
	chase=-1.
	clock=0.
	cut=-1.
	entering=-1.
	use=false
	attack=false
	cam=path.feet()+Vector3(1.6,1.55,14.)
	show_world(0.)

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:get_tree().quit()
			KEY_R:reset(second)
			KEY_1:reset(false)
			KEY_2:reset(true)
			KEY_M:overview=not overview
			KEY_E:use=true
	if e.is_action_pressed("attack"):attack=true

func at_house(p):
	return absf(p.x-15)<1.35 and absf(p.y-5.95)<.12

func hollow(p):
	if absf(p.x-15.85)<.93 and absf(p.y-2.6)<.08:return 1
	if linked and absf(p.x-12.65)<.78 and absf(p.y-5.95)<.08:return -1
	return 0

func near_gate(p):
	return p.x>=-1.93 and p.x<0 and p.y<.12 and path.girl.is_on_floor()

func _physics_process(dt):
	var down=Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	step(dt,Input.get_axis("move_left","move_right"),Input.is_action_just_pressed("jump"),Input.is_action_just_released("jump"),down)

func step(dt,axis,jump=false,release=false,down=false):
	clock+=dt
	var p=path.feet()
	if entering>=0.:
		entering+=dt
		if entering>1.55:
			reset(true)
			return
	elif use and at_house(p):entering=0.
	elif use and hollow(p)!=0:
		linked=true
		var dest=Vector2(12.65,-5.95) if hollow(p)==1 else Vector2(15.85,-2.6)
		path.girl.position=dest/Q.UNIT
		path.girl.velocity=Vector2.ZERO
		clock=0.
		p=path.feet()
	use=false
	if cut>=0.:cut+=dt
	if chase<0. and p.x>-12.3:chase=0.
	if chase>=0.:chase+=dt
	var strike=second and cut<0 and attack and near_gate(p) and path.girl._facing>0
	attack=false
	var freeze=entering>=0. or strike or (cut<0 and path.girl._is_attacking)
	path.step(dt,0. if freeze else axis,jump and not freeze,release,down,strike)
	if path.girl.first_contact and cut<0.:
		path.unlock()
		cut=0.
	if cut<0. and not path.girl._is_attacking:path.girl.village_pose(-1.,10.)
	show_world(dt)

func show_world(dt):
	var p=path.feet()
	var upper=smoothstep(4.76,5.1,p.y)
	var peek=Q.gate(chase,.24,1.43,2.42,4.) if second else 0.
	var target=Vector3(clampf(p.x+1.42,-19,14.45),p.y+1.33-1.54*peek,14.4+3.4*peek)
	if overview:target=Vector3(-2.5,4.25,49.)
	cam=target if dt==0 else cam.lerp(target,1.-exp(-dt*5.))
	view.aim(cam,1.)
	room.material.set_shader_parameter("wind_time",clock)
	room.gate(smoothstep(0.,1.,cut),0.)
	var dark=smoothstep(2.8,8.,p.x)*(1.-upper) if cut>=0 else 0.
	room.material.set_shader_parameter("dusk",dark)
	room.sky.set_shader_parameter("dusk",dark)
	room.wolf.visible=chase<3.85
	if room.wolf.visible:
		var w=maxf(0.,chase)
		room.wolf.play(4.92+w,clock)
		var fall=smoothstep(.65,1.79,w)
		room.wolf.position=Vector3(-8.65+8.91*smoothstep(.24,4.,w),5.1*(1.-fall)+.61*sin(PI*smoothstep(.36,1.53,w)),-.18)
		room.wolf.scale*=1.-smoothstep(3.28,3.86,w)
	room.feet.visible=path.girl.is_on_floor()
	room.feet.position=p+Vector3.UP*.015
	cast.road(view,p,-1.,clock)
	cast.player.modulate=Color("fff2db").lerp(Color("c3c5e4"),dark)
	cast.basket.visible=not path.girl._is_attacking
	if cut>=0. or path.girl._is_attacking:
		cast.basket.visible=true
		cast.basket.position=(view.frame(Vector3(-2.44,.24,.1))-cast.position)/cast.scale.x
		cast.basket.rotation=0.
	ui.clear()
	var msg=""
	if entering>=0.:msg="外婆家　·　第一幕剧情预留"
	elif hollow(p)==1:msg="E　穿过树洞，回到外婆家旁"
	elif hollow(p)==-1:msg="E　沿树洞下到林地"
	elif at_house(p):msg="E　走进外婆家　·　回到桥头"
	elif near_gate(p) and cut<0:
		msg="枝条缠得太紧了。"
		if second:msg="J　斩开荆棘" if path.girl._facing>0 else "D　面向荆棘"
	elif path.ledge() and path.girl.is_on_floor():msg="S ＋ 空格　落到下方"
	elif p.y<.15 and p.x< -3.8:msg="沿树根跳回桥面"
	elif p.y<3. and p.x>11.:msg="黄昏林地"
	elif clock<5.:msg="A / D　行走　　空格　跳跃　　M　全景　　1 / 2　切换幕次"
	elif p.y>4.95 and p.x>0. and p.x<9.:msg="沿大路去外婆家　→"
	if msg!="":ui.hint(msg,1.,0.)
	if clock<2.7 and not linked:ui.speak("","第二幕　·　重返桥头" if second else "第一幕　·　通往外婆家的路",clock,0.,2.7)
	blackout.color=Color(.07,.05,.09,maxf(smoothstep(.45,1.55,entering),1.-smoothstep(0.,.42,clock)))
