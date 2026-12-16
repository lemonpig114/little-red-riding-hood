extends "res://silver_stitch/director.gd"
enum Beat {WOLF, WALK, THREAD, READY, SWING, ROAD}
const MARK=-1.385
const END=46.5
const FRAMES=[2.6,5.7,7.6,11.6,15.7,20.,24.,30.,36.,40.,43.,48.,52.,56.,60.,61.,64.,71.]
var yard=preload("res://courtyard/set.gd").new()
var wolf=preload("res://silver_stitch/traveller.gd").new()
var echo=Hood.new()
var child:MeshInstance3D
var basket:Sprite3D
var paw:MeshInstance3D
var basket_shade:MeshInstance3D
var wipe=ColorRect.new()
var title:Label
var subtitles=true
var y=.38
var vy=0.
var buffer=0.
var crossed=-1.
var show_frames=false
var twig=Line2D.new()
var twig_echo=Line2D.new()
var arc=Line2D.new()
var replay_attack=1.
var moving_cam=Vector3.ZERO
var manual_pause=false

func _ready()->void:
	garden=preload("res://silver_stitch/road.gd").new()
	insert=preload("res://silver_stitch/stitching.gd").new()
	super()
	DisplayServer.window_set_title("半个钟头    /    银绣与篱笆    ·    导演版")
	var args=OS.get_cmdline_user_args()
	show_frames=args.has("frames")
	auto_play=args.has("reel") or show_frames
	stills=show_frames or DisplayServer.get_name()=="headless"
	if stills:ambience.stop()
	basket=get_node("Basket")
	basket_shade=get_node("BasketShadow")
	add_child(wolf)
	wolf.build(garden)
	paw=shadow(-3.,-.19,.85)
	add_child(echo)
	echo.hide()
	add_child(yard)
	yard.build(echo.port.get_texture())
	child=yard.actor(hood.port.get_texture())
	for pair in [[hood,twig],[echo,twig_echo]]:
		var stick=pair[1]
		pair[0].hand.add_child(stick)
		stick.z_as_relative=false
		stick.z_index=33
		stick.default_color=Color("694631")
		stick.width=11.
		stick.points=PackedVector2Array([Vector2(3,64),Vector2.ZERO,Vector2(1,-156),Vector2(20,-216),Vector2(11,-312)])
		var fork=Line2D.new()
		stick.add_child(fork)
		fork.width=6.
		fork.default_color=stick.default_color
		fork.points=PackedVector2Array([Vector2(8,-168),Vector2(-29,-242)])
	hood.port.add_child(arc)
	arc.width=11.
	arc.antialiased=true
	arc.z_index=60
	arc.width_curve=Curve.new()
	arc.width_curve.add_point(Vector2(0,0))
	arc.width_curve.add_point(Vector2(.72,1))
	arc.width_curve.add_point(Vector2(1,0))
	layers.add_child(wipe)
	wipe.size=Vector2(1920,1080)
	wipe.material=ShaderMaterial.new()
	wipe.material.shader=preload("res://silver_stitch/billow.gdshader")
	wipe.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layers.move_child(hint,-1)
	var face=SystemFont.new()
	face.font_names=["Microsoft YaHei","Noto Sans CJK SC"]
	hint.add_theme_font_override("font",face)
	hint.add_theme_font_size_override("font_size",38)
	hint.add_theme_constant_override("shadow_outline_size",0)
	hint.add_theme_constant_override("outline_size",8)
	hint.add_theme_color_override("font_outline_color",Color(.09,.052,.062,.82))
	hint.position.y=936
	title=hint.duplicate()
	layers.add_child(title)
	title.add_theme_font_size_override("font_size",65)
	title.position.y=214
	title.text="半  个  钟  头"
	restart()
	render(0.)

func restart()->void:
	phase=Beat.WOLF
	x=-6.89
	y=.38
	speed=0.
	vy=0.
	turn=1.
	buffer=0.
	at=0.
	seconds=0.
	crossed=-1.
	manual_pause=false
	replay_attack=1.
	hood.stride=0.
	echo.stride=0.
	moving_cam=Vector3(-4.57,1.45,8.31)
	stop_audio()
	if not stills:ambience.play()

func go(next:int)->void:
	phase=next
	at=0.
	speed=0.
	buffer=0.
	turn=1.

func _input(e:InputEvent)->void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:finish()
			KEY_R:restart()
			KEY_H:subtitles=not subtitles
			KEY_P:manual_pause=not manual_pause
			KEY_TAB:
				if phase==Beat.THREAD and at<32.:at=32.
	if manual_pause:return
	if e.is_action_pressed("jump"):buffer=.15
	if e.is_action_pressed("attack") and not (e is InputEventKey and e.echo):
		if phase==Beat.READY:go(Beat.SWING)
		elif phase==Beat.ROAD and replay_attack>.68:replay_attack=0.

func ground(pos:float)->float:
	for step in garden.STEPS:
		if pos>=step[0] and pos<step[1]:return step[2]
	return 0.

func walk(dt:float)->void:
	var approach=phase==Beat.WALK
	var axis=Input.get_axis("move_left","move_right")
	if auto_play:axis=1. if at>.84 and (approach or x<4.07) else 0.
	speed=move_toward(speed,axis*2.51,dt*18.)
	if absf(speed)>.01:turn=signf(speed)
	if buffer>0. and y<=ground(x)+.001:
		vy=6.33
		buffer=0.
	buffer-=dt
	var old=ground(x)
	x=clampf(x+speed*dt,-7.42,MARK if approach else 5.78)
	var floor_y=ground(x)
	if y==old and vy<=0.:y=floor_y
	vy-=dt*15.
	y=maxf(floor_y,y+dt*vy)
	if y<=floor_y:vy=0.
	if approach and x>=MARK and y==0.:
		go(Beat.THREAD)
		sound(SNAG,-8)
	elif not approach and x>.71 and crossed<0.:crossed=0.

func advance(dt:float)->void:
	seconds+=dt
	var prev=at
	at+=dt
	replay_attack+=dt
	if crossed>=0.:crossed+=dt
	match phase:
		Beat.WOLF:
			if at>=8.66:go(Beat.WALK)
		Beat.WALK,Beat.ROAD:walk(dt)
		Beat.THREAD:
			if prev<5.8 and at>=5.8:sound(SNAG,-10,.76)
			if prev<39.6 and at>=39.6:sound(CHIME,-8)
			if at>=END:go(Beat.READY)
		Beat.READY:
			if auto_play and at>=2.82:go(Beat.SWING)
		Beat.SWING:
			if prev<.21 and at>=.21:sound(SWISH,-5,.86)
			if prev<2.07 and at>=2.07:sound(BELL,-6)
			if at>=5.62:go(Beat.ROAD)

func _process(dt:float)->void:
	if closing or manual_pause:return
	advance(minf(dt,.0667))
	render(dt)
	if show_frames and shot_index<FRAMES.size() and seconds>=FRAMES[shot_index]:
		var id=shot_index
		shot_index+=1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/dir%02d.png"%id))
	if auto_play and crossed>12.:finish()

func say(line:String,time:float,start:float,end:float)->void:
	if not subtitles or time<start or time>end:return
	hint.text=line
	hint.visible=true
	hint.modulate.a=smoothstep(start,start+.37,time)*(1.-smoothstep(end-.42,end,time))

func captions()->void:
	hint.visible=false
	title.visible=false
	hint.position.y=925
	match phase:
		Beat.WOLF:
			say("狼　　别担心。三棵大橡树底下。",at,.49,3.97)
			say("狼　　我记得。",at,4.15,7.35)
		Beat.WALK:
			if not auto_play:say("A   D　行走　　　　空格　跳跃",at,.15,100000.)
		Beat.THREAD:
			say("外婆　　后来呀，骑士一直没有来。",at,12.2,16.73)
			say("外婆　　于是，公主就自己拿起了剑。",at,16.86,20.86)
			say("小红帽　　可是……她的裙子没有口袋呀。",at,21.,25.24)
			say("外婆　　那就藏在这里好了。",at,27.1,31.94)
		Beat.READY:
			say("J   /   鼠标左键　　 挥剑",at,1.56,100000.)
		Beat.ROAD:
			if crossed<0. and not auto_play:say("D　　穿过篱笆",at,2.,100000.)
			say("小红帽从来没有走过这条路。",crossed,.19,3.86)
			say("她也从来不知道，篱笆的另一边，已经这么晚了。",crossed,4.15,9.01)
			title.visible=subtitles and crossed>8.
			title.modulate.a=smoothstep(8.1,10.,crossed)*(1.-smoothstep(11.,13.,crossed))
			if not auto_play:say("R　重看　　　Esc　退出",crossed,13.,19.)

func render(dt:float)->void:
	var size=get_viewport().get_visible_rect().size
	var fit=maxf(size.x/1920.,size.y/1080.)
	layers.scale=Vector2.ONE*fit
	layers.position=size*.5-Vector2(960,540)*fit
	var t=at if phase==Beat.THREAD else (END if phase>Beat.THREAD else -1.)
	var swing=at if phase==Beat.SWING else (6. if phase==Beat.ROAD else -1.)
	var memory=t>=6.65 and t<25.82
	var open=smoothstep(.73,3.81,swing)
	var wt=at if phase==Beat.WOLF else 10.
	wolf.visible=wt<8.54
	wolf.play(wt,seconds)
	paw.visible=wt<6.95
	paw.position.x=wolf.position.x
	garden.visible=not memory
	garden.snag.visible=phase>=Beat.THREAD
	garden.material.set_shader_parameter("wind_time",seconds)
	garden.light_gate(open,smoothstep(5.97,6.88,wt)*(1.-smoothstep(7.74,8.56,wt)))
	garden.snag.rotation.z=-.16*smoothstep(0.,.51,t)+1.51*smoothstep(1.86,2.82,t)
	garden.snag.position.y=.01-.51*smoothstep(1.93,3.1,t)
	garden.land(4.+3.6*open,seconds)
	var drop=smoothstep(43.36,45.82,t)
	basket.position=Vector3(x-.225*turn,y+.79+.024*sin(11.*seconds)*absf(speed),.31).lerp(Vector3(-2.48,.217,.32),drop)
	basket_shade.visible=drop>.9
	basket.visible=not memory
	yard.visible=memory
	hood.visible=not memory
	shade.visible=not memory
	shade.position=Vector3(x,ground(x)+.009,.03)
	twig.visible=memory
	arc.visible=false
	if memory:backyard(t-6.65,dt)
	else:road_pose(t,swing,open,dt)
	insert.sew(t,seconds)
	wipe.visible=t>5.37 and t<7.93
	wipe.material.set_shader_parameter("travel",smoothstep(5.37,7.93,t))
	dust.visible=not memory and not insert.cut.visible and open>.1
	dust.t=seconds
	dust.queue_redraw()
	captions()

func backyard(t:float,dt:float)->void:
	var rise=smoothstep(2.43,4.34,t)
	var reach=rise*(1.-smoothstep(5.74,7.42,t))
	var change=smoothstep(9.72,11.88,t)
	var watch=smoothstep(7.74,9.18,t)
	var p=Vector3(-.96,0,0)
	for rig in [hood,echo]:
		var real=rig==hood
		var lift=reach if real else rise
		rig.pose(seconds,0.,0.,0.,lift,0. if real else change,1.,fmod(t,4.41)>4.28,dt)
		rig.body.scale=Vector2.ONE*2.25
		rig.star.scale=Vector2.ONE*.53
		var stick=twig if real else twig_echo
		stick.position=Vector2(14,35)
		stick.global_rotation=1.92-1.24*lift
		stick.visible=real or change<.56
		rig.head.rotation-=.28*watch
	child.position=p+Vector3(.33,1.2375,0)
	yard.light(seconds,p)
	yard.sheet.set_shader_parameter("origin",Vector2(.49,-.13))
	yard.sheet.set_shader_parameter("gust",.11+.08*sin(seconds*2.)+.43*(1.-smoothstep(0.,2.,t)))
	yard.sheet.set_shader_parameter("pull",change)
	yard.sheet.set_shader_parameter("scale_shadow",1.16)
	yard.sheet.set_shader_parameter("stitch",(echo.star.global_transform*Vector2(0,-222))/Vector2(1960,1520))
	cam.position=Vector3(-.49,1.87,12.65).lerp(Vector3(.12,1.48,6.98),smoothstep(.61,10.76,t)).lerp(Vector3(.15,1.51,6.34),smoothstep(11.,19.,t))

func road_pose(t:float,swing:float,open:float,dt:float)->void:
	var look=smoothstep(.54,1.37,t)*(1.-smoothstep(34.,39.,t))
	var caught=sin(PI*smoothstep(0.,2.85,t))
	var draw=smoothstep(38.93,42.,t)
	var dip=sin(PI*smoothstep(41.23,43.1,t))
	var lift=draw*(1.-.26*dip-.28*smoothstep(43.25,45.26,t))
	var action=replay_attack if phase==Beat.ROAD else swing
	var stroke=smoothstep(.14,.46,action)*(1.-smoothstep(.58,1.13,action))
	var prep=sin(PI*smoothstep(.0,.31,action))
	hood.position=Vector3(x-.084*caught,y,0)
	hood.body.scale.y=2.55
	hood.pose(seconds,speed,look,caught,lift+.21*prep-.37*stroke,draw,turn,fmod(seconds,4.4)>4.28,dt)
	hood.modulate=Color.WHITE.lerp(Color("c3cbef"),smoothstep(-.44,.84,x)*open)
	hood.head.rotation+=.21*dip+.14*smoothstep(42.,43.2,t)*(1.-smoothstep(44.,45.,t))
	hood.torso.rotation+=.18*stroke
	if vy!=0.:
		var clip="jump_rise" if vy>0. else "fall"
		hood.anim.play(clip)
		hood.anim.seek(.12,true)
	hood.star.global_rotation=(.88+.36*dip-.77*prep+1.22*stroke+.024*sin(seconds*2.))*turn
	if action>.12 and action<.62:
		arc.visible=true
		arc.default_color=Color(1.,.95,.81,.84*(1.-smoothstep(.37,.62,action)))
		arc.clear_points()
		for j in 32:
			var angle=lerpf(.09,2.1,smoothstep(.12,.47,action)*j/31.)
			arc.add_point(hood.star.global_position+Vector2(turn*sin(angle),-cos(angle))*420.)
	var pos=Vector3(-4.57,1.45,8.31)
	match phase:
		Beat.WOLF:
			pos=pos.lerp(Vector3(-1.98,1.26,7.73),smoothstep(4.21,6.78,at))
			pos=pos.lerp(Vector3(-5.15,1.52,9.12),smoothstep(7.48,9.25,at))
		Beat.WALK:
			pos=Vector3(x+1.19,1.42+y*.44,8.86)
		Beat.THREAD,Beat.READY,Beat.SWING:
			pos=Vector3(-1.32,1.17,6.63).lerp(Vector3(-1.74,1.21,3.66),smoothstep(.13,3.27,t))
			pos=pos.lerp(Vector3(-1.01,1.31,5.71),smoothstep(34.,39.,t))
			pos=pos.lerp(Vector3(-.84,1.3,7.47),smoothstep(41.84,46.,t))
			pos=pos.lerp(Vector3(.55,1.64,10.94),smoothstep(.72,5.48,swing))
		Beat.ROAD:
			pos=Vector3(x+.8,1.62+y*.46,10.7)
	moving_cam=moving_cam.lerp(pos,1.-exp(-dt*3.5))
	cam.position=moving_cam

