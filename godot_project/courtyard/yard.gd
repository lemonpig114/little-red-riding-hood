extends Node3D
# A side-on art study. No changes to the gameplay scene or global input actions.
const Rig=preload("res://silver_stitch/hood.gd")
const Stage=preload("res://courtyard/set.gd")
const ClothSound=preload("res://assets/audio/candidates/dash/02_cloth_light.wav")
const Wind=preload("res://assets/silver_stitch/wind.wav")
const START=-.96
const WALK=3.45
var set_piece=Stage.new()
var girl=Rig.new()
var echo=Rig.new()
var walker=CharacterBody3D.new()
var actor:MeshInstance3D
var camera=Camera3D.new()
var sound=AudioStreamPlayer.new()
var rustle=AudioStreamPlayer.new()
var mask=ColorRect.new()
var text=Label.new()
var shot:=1
var seconds:=0.
var face:=1.
var air:=0.
var grace:=0.
var buffered:=0.
var memory:=-1.
var gust:=.08
var rate:=0.
var msg:=""
var until:=0.
var info:=true
var reel:=false
var stills:=false
var ticker:=0
var tour:=false
var closing:=false
const SHOTS={1:"wide",2:"mid",3:"close"}
const GUIDE="A D  行走      空格  跳跃      1 2 3  镜头      J  影子      F  光色对照      H  隐藏提示      R  复位"

func _ready()->void:
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	DisplayServer.window_set_title("半个钟头   /   外婆的后院")
	var args=OS.get_cmdline_user_args()
	reel=args.has("reel")
	tour=args.has("survey")
	stills=args.has("stills") or tour
	info=not (reel or stills)
	get_viewport().msaa_3d=Viewport.MSAA_2X
	add_child(set_piece)
	for rig in [girl,echo]:
		add_child(rig)
		rig.visible=false
	set_piece.build(echo.port.get_texture())
	actor=set_piece.actor(girl.port.get_texture())
	var hull=CollisionShape3D.new()
	hull.shape=CapsuleShape3D.new()
	hull.shape.radius=.219
	hull.shape.height=1.76
	hull.position.y=.88
	walker.add_child(hull)
	walker.axis_lock_linear_z=true
	walker.floor_snap_length=.09
	add_child(walker)
	add_child(camera)
	camera.current=true
	camera.fov=30.
	var ui=CanvasLayer.new()
	add_child(ui)
	mask.material=ShaderMaterial.new()
	mask.material.shader=preload("res://courtyard/frame.gdshader")
	ui.add_child(mask)
	mask.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	text.offset_top=-82.
	text.offset_bottom=-22.
	text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var font=SystemFont.new()
	font.font_names=["Microsoft YaHei","SimSun"]
	text.add_theme_font_override("font",font)
	text.add_theme_font_size_override("font_size",24)
	text.add_theme_color_override("font_color",Color("ffefce"))
	text.add_theme_color_override("font_outline_color",Color(.08,.04,.05,.8))
	text.add_theme_constant_override("outline_size",7)
	text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(sound)
	sound.stream=Wind
	sound.volume_db=-9
	sound.finished.connect(sound.play.bind(0.))
	add_child(rustle)
	rustle.stream=ClothSound
	rustle.volume_db=-13.
	if not stills and DisplayServer.get_name()!="headless":sound.play()
	reset()
	if reel:walker.position=Vector3(-6.39,.912,0.)
	update_visual(0.,true)

func reset()->void:
	shot=1
	walker.position=Vector3(START,.002,0.)
	walker.velocity=Vector3.ZERO
	face=1.
	air=0.
	memory=-1.
	buffered=0.
	grace=0.
	until=0.
	set_piece.dressed=true

func notify_line(s:String)->void:
	msg=s
	until=seconds+2.4

func act()->void:
	if memory>=0.:return
	if absf(walker.position.x-START)>1.24 or not walker.is_on_floor():
		notify_line("走到白床单左侧，再按 J")
		return
	memory=0.
	face=1.
	if not stills and DisplayServer.get_name()!="headless":rustle.play()

func finish()->void:
	if closing:return
	closing=true
	sound.stop()
	rustle.stop()
	set_physics_process(false)
	set_process(false)
	await get_tree().create_timer(.65).timeout
	get_tree().quit()

func _input(event:InputEvent)->void:
	if closing:return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:finish()
			KEY_1,KEY_2,KEY_3:shot=1+event.keycode-KEY_1
			KEY_R:reset()
			KEY_H:info=not info
			KEY_F:
				set_piece.dressed=not set_piece.dressed
				notify_line("同场景  ·  环境光色与接触阴影" if set_piece.dressed else "同场景  ·  素材原色")
	if event.is_action_pressed("attack"):act()
	if event.is_action_pressed("jump"):buffered=.14

func _physics_process(dt:float)->void:
	var direction=Input.get_axis("move_left","move_right")
	if reel:
		direction=1. if (seconds>.84 and walker.position.x<START and seconds<3.6) or (seconds>12.7 and seconds<15.45) else 0.
		if seconds>13.50 and seconds<13.50+dt and walker.is_on_floor():buffered=.14
		if seconds>14.48 and seconds<14.48+dt:buffered=.14
		if seconds>2.88 and seconds<5.4:shot=2
		elif seconds>=5.4 and seconds<11.6:shot=3
		elif seconds>=11.6:shot=1
		if seconds>=6.48 and seconds<6.48+dt:act()
		if seconds>16.65:finish()
	seconds+=dt
	if memory>=0.:
		memory+=dt
		if memory>4.95 or absf(direction)>.1 or buffered>0.:memory=-1.
	var vel=walker.velocity
	vel.x=move_toward(vel.x,WALK*direction,dt*(32. if walker.is_on_floor() else 18.))
	if absf(vel.x)>.01:face=signf(vel.x)
	if walker.is_on_floor():grace=.10
	else:grace-=dt
	if buffered>0. and grace>0.:
		vel.y=7.34
		grace=0.
		buffered=0.
		if not stills and DisplayServer.get_name()!="headless":rustle.play()
	else:
		vel.y=maxf(-11.,vel.y-dt*18.2)
	buffered-=dt
	walker.velocity=vel
	walker.move_and_slide()
	walker.position.x=clampf(walker.position.x,-8.3,9.18)
	if walker.is_on_floor():air=0.
	else:air+=dt
	var target=.11+.10*sin(seconds*1.94)+.055*cos(seconds*3.4)
	if memory>=0.:target+=.64*smoothstep(.17,.49,memory)*(1.-smoothstep(.57,.86,memory))
	rate+=(35.*(target-gust)-6.3*rate)*dt
	gust+=rate*dt

func pose(rig,dt:float,lift:float)->void:
	rig.pose(seconds,walker.velocity.x,0.,0.,lift,lift,face,fmod(seconds,4.7)>4.57,dt)
	if air>.038:
		var clip="jump_rise" if walker.velocity.y>0. else "fall"
		if rig.anim.current_animation!=clip:rig.anim.play(clip)
		rig.anim.seek(minf(air,rig.anim.current_animation_length-.001),true)
		rig.cloak.rotation=.105*walker.velocity.y/7.
	rig.star.scale=Vector2(.53,.53)

func update_visual(dt:float,snap:=false)->void:
	var p=walker.position
	var rise=smoothstep(.44,1.86,memory)*(1.-smoothstep(3.78,4.84,memory))
	pose(girl,dt,0.)
	pose(echo,dt,rise)
	girl.head.rotation-=.28*rise
	actor.position=p+Vector3(.33,1.2375,0.)
	set_piece.light(seconds,p)
	set_piece.sheet.set_shader_parameter("gust",gust)
	set_piece.sheet.set_shader_parameter("pull",rise)
	var motif=echo.star.global_transform*Vector2(0,-222)
	set_piece.sheet.set_shader_parameter("stitch",motif/Vector2(1960,1520))
	set_piece.sheet.set_shader_parameter("origin",Vector2(p.x+1.45,p.y-.13))
	set_piece.sheet.set_shader_parameter("scale_shadow",1.12)
	mask.material.set_shader_parameter("amount",float(set_piece.dressed))
	var anchor=Vector3(p.x+.47,1.92+p.y*.70,12.7)
	if shot==2:anchor=Vector3(p.x+.83,1.46+p.y*.88,8.14)
	if shot==3:anchor=Vector3(p.x+1.15,1.47+p.y*.92,5.77)
	if shot>1:
		anchor.x-=smoothstep(1.,2.9,absf(p.x-START))*.82
		anchor.y+=clampf(walker.velocity.y*.054,-.30,.32)
	camera.position=anchor if snap else camera.position.lerp(anchor,1.-exp(-dt*3.35))
	text.visible=info and (seconds<8. or until>seconds or memory<0. and absf(p.x-START)<1.24)
	text.text=msg if seconds<until else (GUIDE if seconds<8. else "J   ·   看看自己的影子")

func _process(dt:float)->void:
	ticker+=1
	if stills:
		var group=(ticker-1)/4
		shot=1+group%3
		set_piece.dressed=group<3
		memory=2.61
		if tour:
			var x=[-7.3,-4.4,1.45,4.1,6.88,9.0][mini(5,group)]
			walker.position=Vector3(x,set_piece.floor_at(x),0)
			memory=-1.
			shot=1
			set_piece.dressed=true
		seconds=3.
		girl.stride=1.
		echo.stride=1.
		gust=.19
		update_visual(0.,true)
		if ticker%4==0:
			var tag=SHOTS[shot]+("" if set_piece.dressed else "_raw")
			if tour:tag="survey_"+str(group)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/yard_"+tag+".png"))
			if group>=5:get_tree().quit()
	else:
		update_visual(dt)
