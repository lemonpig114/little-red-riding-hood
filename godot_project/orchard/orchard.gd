extends Node2D

const Art=preload("art.gd")
const Rig=preload("res://silver_stitch/hood.gd")
const FLOOR=[Rect2(-650,620,1550,107),Rect2(1450,490,1500,107),Rect2(1040,880,220,108),Rect2(-650,1180,3600,1100)]
const SPOOL=Vector2(1830,1080)
var rig=Rig.new()
var player=CharacterBody2D.new()
var image=Sprite2D.new()
var cam=Camera2D.new()
var hud=Label.new()
var layers=[]
var style=0
var time=0.
var face=1.
var air=0.
var grace=0.
var buffer=0.
var thread=false
var charged=false
var won=false
var loop=0.
var origin=Vector2.ZERO
var capture=false
var frame=0
var trail=[]
var start=Vector2(664,619)

func _ready():
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	DisplayServer.window_set_title("半个钟头   ·   苹果树下的断桥")
	capture=OS.get_cmdline_user_args().has("compare")
	for i in 3:
		var art=Art.new()
		art.layer=i
		art.ledges=FLOOR
		art.z_index=i-4
		add_child(art)
		layers.append(art)
	for r in FLOOR:
		var body=StaticBody2D.new()
		var shape=CollisionShape2D.new()
		shape.shape=RectangleShape2D.new()
		shape.shape.size=r.size
		shape.position=r.get_center()
		body.add_child(shape)
		add_child(body)
	var capsule=CollisionShape2D.new()
	capsule.shape=CapsuleShape2D.new()
	capsule.shape.height=182
	capsule.shape.radius=25
	capsule.position.y=-91
	player.add_child(capsule)
	add_child(player)
	add_child(rig)
	rig.visible=false
	add_child(image)
	image.texture=rig.port.get_texture()
	image.scale=Vector2.ONE*.21
	image.offset=Vector2(120,-450)
	cam.process_callback=Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(cam)
	var ui=CanvasLayer.new()
	add_child(ui)
	ui.add_child(hud)
	hud.position=Vector2(50,38)
	var font=SystemFont.new()
	font.font_names=["Microsoft YaHei","SimSun"]
	hud.add_theme_font_override("font",font)
	hud.add_theme_font_size_override("font_size",25)
	hud.add_theme_color_override("font_color",Color("fff0d3"))
	hud.add_theme_constant_override("outline_size",8)
	hud.add_theme_color_override("font_outline_color",Color("a61c1d29"))
	hud.visible=not capture
	reset()
	change(0)

func reset():
	player.position=start
	player.velocity=Vector2.ZERO
	cam.position=Vector2(883,466)
	face=1.
	air=0.
	grace=0.
	buffer=0.
	loop=0.
	thread=false
	charged=false
	won=false
	trail.clear()

func change(n):
	style=n
	for art in layers:
		art.style=n
		art.queue_redraw()


func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1,KEY_2,KEY_3:change(e.keycode-KEY_1)
			KEY_R:reset()
			KEY_H:hud.visible=not hud.visible
			KEY_ESCAPE:get_tree().quit()
	if e.is_action_pressed("jump"):buffer=.115

func _physics_process(dt):
	time+=dt
	loop=maxf(loop-dt,0)
	var dir=Input.get_axis("move_left","move_right")
	var v=player.velocity
	v.x=move_toward(v.x,dir*500,dt*(4300 if player.is_on_floor() else 2900))
	if absf(v.x)>5:face=signf(v.x)
	if player.is_on_floor():
		grace=.088
		charged=thread
	else:grace-=dt
	v.y=minf(v.y+2100*dt,1200)
	if buffer>0 and (grace>0 or charged):
		if grace<=0:
			charged=false
			origin=player.position
			loop=.56
		v.y=-850
		grace=0
		buffer=0
	buffer-=dt
	player.velocity=v
	player.move_and_slide()
	player.position.x=clampf(player.position.x,-340,2620)
	var p=player.position
	if player.is_on_floor():air=0.
	else:air+=dt
	if not thread and p.distance_to(SPOOL+Vector2(0,100))<100:
		thread=true
		charged=true
	if thread and p.y<495 and p.x>1780 and player.is_on_floor():won=true
	trail.push_front(p-Vector2(0,18))
	if trail.size()>25:trail.pop_back()

func _process(dt):
	var p=player.position
	var t=time
	if capture:
		frame+=1
		change(mini(2,(frame-1)/6))
		t=1.
		rig.stride=t
	rig.pose(t,player.velocity.x,0.,0.,0.,0.,face,fmod(t,4.9)>4.76,dt)
	if air>.035:
		var clip="jump_rise" if player.velocity.y<0 else "fall"
		rig.anim.play(clip)
		rig.anim.seek(minf(air,rig.anim.current_animation_length-.001),true)
		rig.cloak.rotation=-.10*player.velocity.y/850.
	image.position=p
	var target=Vector2(clampf(p.x+180,675,2060),clampf(466+(p.y-620)*.72+clampf(player.velocity.y*.19,0,210),367,945))
	if not capture:cam.position=cam.position.lerp(target,1-exp(-4*dt))
	layers[0].position=(cam.position-Vector2(883,466))*.71
	layers[1].position.x=(cam.position.x-883)*.055
	hud.text=["Ⅰ    苔色绘本","Ⅱ    月下尖拱","Ⅲ    折纸山谷"][style]+"     /     1  2  3   换景      A D   移动      空格   跳跃      H   隐藏      R   重来\n"
	if won:hud.text+="银线越过了断桥。"
	elif thread:hud.text+="银线已系好   ·   从小石台右边起跳，在最高处再按空格向左回树下，再向右越过断桥。"
	else:hud.text+="断桥下，一根银线还在等你。"
	queue_redraw()
	if capture and frame%6==0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/orchard_"+str(style+1)+".png"))
		if frame>=18:get_tree().quit()

func _draw():
	var p=player.position
	var t=1. if capture else time
	if player.is_on_floor():
		draw_set_transform(p,0,Vector2(1,.15))
		draw_circle(Vector2.ZERO,52,Color("65180f20"))
		draw_set_transform(Vector2.ZERO)
	for i in 88:
		var q=Vector2(fposmod(i*317+t*24,3600)-600,fposmod(i*419+t*28,1450)-180)
		draw_circle(q+Vector2(23*sin(i+t),0),1+i%3,Color(1,.94,.72,.4+.22*sin(t+i)))
	var silver=Color("fff5da")
	if not thread:
		var q=SPOOL+Vector2(0,sin(t*2)*9)
		for i in 20:draw_circle(q,12+4*i,Color(.84,.92,1,.035))
		for k in 3:
			draw_arc(q,27+k*5,t+k,t+k+5,44,silver,2,true)
		draw_line(q+Vector2(-9,18),q+Vector2(17,-27),silver,4,true)
		for i in 73:
			var x=900+13*i
			draw_line(Vector2(x,1161+7*sin(x*.02+t)),Vector2(x+7,1161+7*sin((x+7)*.02+t)),silver,2,true)
	elif trail.size()>2:
		draw_polyline(PackedVector2Array(trail),Color("acfff3d2"),1.8,true)
	if loop>0:
		draw_set_transform(origin,0,Vector2(1,.22))
		draw_arc(Vector2.ZERO,140-145*loop,0,TAU,64,Color(silver,loop*1.7),4,true)
		draw_set_transform(Vector2.ZERO)
	if won:
		for i in 31:
			var x=901+i*18
			draw_line(Vector2(x,620-130.0*i/31+60*sin(i*PI/31)),Vector2(x+11,618-130.0*i/31+60*sin(i*PI/31)),silver,3,true)



