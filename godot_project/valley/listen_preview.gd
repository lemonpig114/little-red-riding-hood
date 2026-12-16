extends "res://valley/wolf_preview.gd"
var camera=Camera2D.new()
var close="closeup" in OS.get_cmdline_user_args()

func _ready():
	wolf.free()
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	wolf=preload("wolf_listen.gd").new()
	add_child(camera)
	super()
	DisplayServer.window_set_title("林间相遇 · 狼开口了  ·  按住左键引导视线   C 近景   空格暂停   R 重播")

func show_pose():
	var dt=get_process_delta_time()
	hero.anim_player.advance(dt)
	var manual=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var target=hero.bone_head.global_position+Vector2(20,-34)
	if manual:target=get_global_mouse_position()
	wolf.perform(elapsed,Vector2(902,768),target,dt)
	shadow.position.x=wolf.position.x
	var push=smoothstep(.35,3.5,elapsed)
	if close:
		camera.zoom=Vector2.ONE*2.75
		camera.position=Vector2(wolf.position.x-410,406)
	else:
		camera.zoom=Vector2.ONE*lerpf(.8,1.29,push)
		camera.position=Vector2(1050,540).lerp(Vector2(762,528),push)
	camera.force_update_scroll()

func _process(dt):
	if paused:return
	show_pose()
	elapsed=fposmod(elapsed+dt,7.5)

func _unhandled_key_input(event):
	super(event)
	if event.pressed and not event.echo and event.keycode==KEY_C:
		close=not close
		if paused:show_pose()


