extends Node2D
const Wolf=preload("wolf_motion.gd")
var wolf=Wolf.new()
var hero
var elapsed=0.
var paused=false
var shadow
const END=6.5

func ellipse(x:float,r:float):
	var poly=Polygon2D.new()
	var points=PackedVector2Array()
	for i in 64:points.append(Vector2(r,14)*Vector2.from_angle(i*TAU/64))
	poly.polygon=points
	poly.color=Color(.19,.12,.17,.16)
	poly.position=Vector2(x,764)
	poly.z_index=-1
	add_child(poly)
	return poly

func _ready():
	DisplayServer.window_set_title("林间相遇  ·  空格暂停  R 重播")
	RenderingServer.set_default_clear_color(Color("e0d8ca"))
	hero=preload("res://scenes/player.tscn").instantiate()
	hero.set_script(preload("player.gd"))
	add_child(hero)
	hero.position=Vector2(304,772)
	hero.scale=Vector2.ONE*1.56
	ellipse(305,135)
	shadow=ellipse(0,351)
	add_child(wolf)
	wolf.scale=Vector2.ONE*1.28
	show_pose()

func show_pose():
	wolf.sample(elapsed,Vector2(902,768))
	shadow.position.x=wolf.position.x
	hero.anim_player.advance(get_process_delta_time())

func _process(dt):
	if paused:return
	show_pose()
	elapsed=fposmod(elapsed+dt,END)

func _unhandled_key_input(event):
	if not event.pressed or event.echo:return
	if event.keycode==KEY_SPACE:paused=not paused
	if event.keycode==KEY_R:
		elapsed=0.
		show_pose()
	if event.keycode==KEY_ESCAPE:get_tree().quit()

