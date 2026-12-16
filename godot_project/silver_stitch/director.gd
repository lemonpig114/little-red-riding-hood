extends Node3D

const Garden=preload("res://silver_stitch/garden.gd")
const Hood=preload("res://silver_stitch/hood.gd")
const Insert=preload("res://silver_stitch/insert.gd")
const Air=preload("res://silver_stitch/atmosphere.gd")
const SNAG=preload("res://assets/audio/candidates/dash/02_cloth_light.wav")
const SWISH=preload("res://assets/audio/candidates/whoosh/10_silk_arc.wav")
const CHIME=preload("res://assets/silver_stitch/stitch.wav")
const BELL=preload("res://assets/silver_stitch/evening.wav")
const WIND=preload("res://assets/silver_stitch/wind.wav")
var garden
var cam=Camera3D.new()
var hood=Hood.new()
var insert
var dust=Air.new()
var layers=Node2D.new()
var hint=Label.new()
var shade:MeshInstance3D
var ambience=AudioStreamPlayer.new()
var brief:=false
var auto_play:=false
var stills:=false
var seconds:=0.
var at:=0.
var phase:=0 # approach, await input, release, explore
var x:=-1.42
var turn:=1.
var speed:=0.
var wait_time:=0.
var shot_index:=0
var closing:=false
const STILLS=[.21,.91,1.39,2.95,3.47,3.72,4.18,5.06,7.46]

func _ready()->void:
	if garden==null:garden=Garden.new()
	if insert==null:insert=Insert.new()
	var args=OS.get_cmdline_user_args()
	brief=args.has("brief") or args.has("stills")
	auto_play=args.has("movie") or args.has("stills")
	stills=args.has("stills")
	DisplayServer.window_set_title("半个钟头   /   银绣与篱笆")
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().auto_accept_quit=false
	add_child(garden)
	add_child(cam)
	cam.fov=28
	cam.current=true
	get_viewport().msaa_3d=Viewport.MSAA_2X
	add_child(hood)
	var basket=Sprite3D.new()
	basket.name="Basket"
	basket.texture=preload("res://assets/silver_stitch/basket.png")
	basket.position=Vector3(-2.48,.217,.32)
	basket.pixel_size=.00037
	basket.shaded=false
	basket.modulate=Color(.91,.84,.77)
	add_child(basket)
	shadow(-2.48,.28,.34).name="BasketShadow"
	shade=shadow(x,.03,.49)
	var ui=CanvasLayer.new()
	add_child(ui)
	ui.add_child(dust)
	ui.add_child(layers)
	layers.add_child(insert)
	var vig=ColorRect.new()
	vig.material=ShaderMaterial.new()
	vig.material.shader=preload("res://silver_stitch/vignette.gdshader")
	vig.mouse_filter=Control.MOUSE_FILTER_IGNORE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(vig)
	var font=SystemFont.new()
	font.font_names=["SimSun","Noto Serif CJK SC","Microsoft YaHei"]
	hint.add_theme_font_override("font",font)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",28)
	hint.add_theme_color_override("font_color",Color("fff3d2"))
	hint.add_theme_color_override("font_shadow_color",Color(.035,.014,.02,.94))
	hint.add_theme_constant_override("shadow_offset_y",2)
	hint.add_theme_constant_override("shadow_outline_size",5)
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hint.size=Vector2(1920,62)
	hint.position=Vector2(0,972)
	layers.add_child(hint)
	dust.camera=cam
	add_child(ambience)
	ambience.stream=WIND
	ambience.volume_db=-4
	ambience.finished.connect(ambience.play.bind(0.0))
	ambience.play()
	update_stage(0.,0.)

func shadow(xpos:float,z:float,w:float)->MeshInstance3D:
	var a=MeshInstance3D.new()
	var ell=SphereMesh.new()
	ell.radius=.5
	ell.height=1.
	a.mesh=ell
	a.scale=Vector3(w*2.,.009,w*.62)
	a.position=Vector3(xpos,.008,z)
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=Color(.09,.05,.11,.49)
	a.material_override=m
	add_child(a)
	return a

func sound(stream:AudioStream,db:float,pitch:=1.)->void:
	if stills or closing:return
	var p=AudioStreamPlayer.new()
	add_child(p)
	p.stream=stream
	p.volume_db=db
	p.pitch_scale=pitch
	p.finished.connect(p.queue_free)
	p.play()

func stop_audio()->void:
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
			if player!=ambience:player.queue_free()

func finish()->void:
	if closing:return
	closing=true
	set_process(false)
	set_process_input(false)
	stop_audio()
	# Let the mixer retire the final buffered voices before Godot shuts down.
	await get_tree().create_timer(.65).timeout
	get_tree().quit()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:finish()

func _exit_tree()->void:
	get_tree().auto_accept_quit=true

func restart()->void:
	phase=0
	at=0.
	seconds=0.
	speed=0.
	x=-1.55
	turn=1.
	wait_time=0.
	hood.stride=0.
	stop_audio()
	ambience.play()

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: finish()
			KEY_R: restart()
			KEY_TAB:
				brief=not brief
				restart()
			KEY_SPACE:
				if phase==0:at=maxf(at,2.72 if brief else 5.47)
	if phase==1 and event.is_action_pressed("attack"):
		phase=2
		at=0.

func _process(delta:float)->void:
	var dt=minf(delta,.05)
	seconds+=dt
	var memory_interval=0. if brief else 2.75
	var old_time=at
	at+=dt
	var timeline:=0.
	var memory:=0.
	var memory_alpha:=0.
	match phase:
		0:
			if old_time<.42 and at>=.42:sound(SNAG,-6,.88)
			var held=clampf(at-1.73,0.,memory_interval)
			timeline=at-held
			if memory_interval>0.:
				memory=held/memory_interval
				memory_alpha=smoothstep(1.37,1.74,at)*(1.-smoothstep(2.48,2.75,held))
			if timeline>=3.-.00001:
				phase=2 if auto_play else 1
				at=maxf(timeline-3.,0.)
				timeline=3.
		1:
			timeline=3.
			wait_time+=dt
		2:
			timeline=3.+at
			if old_time<.50 and at>=.50:sound(CHIME,-4)
			if old_time<.75 and at>=.75:sound(SWISH,-7,.87)
			if old_time<1.85 and at>=1.85:sound(BELL,-5)
			if at>=4.5-.00001:
				phase=3
				at=0.
		3:
			timeline=7.5
			var direction=Input.get_axis("move_left","move_right")
			if auto_play:direction=1. if at>.43 and at<1.52 else 0.
			speed=move_toward(speed,direction*2.38,dt*17.)
			if absf(speed)>.01:turn=signf(speed)
			x=clampf(x+dt*speed,-3.74,3.74)
			if auto_play and at>2.4:
				finish()
				return
	insert.show_memory(memory_alpha,memory)
	update_stage(timeline,dt)
	if stills and shot_index<STILLS.size() and timeline>=STILLS[shot_index]:
		var id=shot_index
		shot_index+=1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/stitch_%d.png"%id))

func update_stage(t:float,dt:float)->void:
	var size=get_viewport().get_visible_rect().size
	var fit=maxf(size.x/1920.,size.y/1080.)
	layers.scale=Vector2.ONE*fit
	layers.position=size*.5-Vector2(960,540)*fit
	dust.scale=Vector2.ONE
	var reveal=smoothstep(4.4,6.5,t)
	var pulled=smoothstep(.24,.6,t)*(1.-smoothstep(1.25,1.95,t))
	var look=smoothstep(.48,1.32,t)*(1.-smoothstep(2.75,3.65,t))
	var lift=smoothstep(3.43,4.06,t)*(1.-smoothstep(5.18,5.93,t))
	var silver=smoothstep(3.44,3.91,t)*(1.-smoothstep(5.0,5.67,t))
	if phase!=3:
		x=-1.55+.26*smoothstep(0.,.46,t)-.095*smoothstep(.44,.70,t)
	hood.position=Vector3(x,0.,0.)
	shade.position.x=x
	hood.pose(seconds,speed,look,pulled,lift,silver,turn,(t>.54 and t<.64) or fmod(seconds,4.3)>4.18,dt)
	if t<.74:hood.halt(t,x)
	hood.modulate=Color.WHITE.lerp(Color("c3cbef"),smoothstep(-.44,.84,x))
	garden.material.set_shader_parameter("wind_time",seconds)
	garden.land(t,seconds)
	garden.briar.rotation.z=smoothstep(3.87,4.50,t)*2.1
	garden.briar.position.y=-.41*smoothstep(4.,4.63,t)
	garden.snag.rotation.z=-.10*smoothstep(.27,.46,t)+1.44*smoothstep(1.40,1.85,t)
	garden.snag.position.y=.01-.48*smoothstep(1.47,1.91,t)
	var approach=smoothstep(.45,1.97,t)
	var back=smoothstep(2.8,3.83,t)
	var cam_x=-1.84+.42*smoothstep(.0,.78,t)-.34*approach+1.07*back+1.16*reveal
	if phase==3:cam_x+=.64*(x+1.385)
	cam.position=Vector3(cam_x,1.06+.10*approach+.49*reveal,5.8-2.42*approach+3.51*back+3.86*reveal)
	var insert_alpha=smoothstep(1.43,1.72,t)*(1.-smoothstep(3.76,3.85,t))
	if not brief and t<1.73:insert_alpha=0.
	insert.closeup(t-2.12,seconds,maxf(t-3.,0.),insert_alpha)
	dust.visible=insert_alpha<.04 and not insert.veil.visible
	dust.t=seconds
	dust.queue_redraw()
	hint.visible=false
	if not auto_play:
		if phase==1 and wait_time>2.:
			hint.visible=true
			hint.text="轻轻勾起银线     ·     J   /   鼠标左键"
			hint.modulate.a=smoothstep(2.,2.5,wait_time)
		elif phase==3:
			hint.visible=at<6.
			hint.modulate.a=smoothstep(.1,.5,at)*(1.-smoothstep(4.75,6.,at))
			hint.text="A  D    行走          R    重看          Tab    切换试片          Esc    退出"
