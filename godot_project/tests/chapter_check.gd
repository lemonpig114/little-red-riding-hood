extends SceneTree
var s=preload("res://silver_stitch/chapter.tscn").instantiate()
var failures=0

func _initialize():
	run.call_deferred()

func check(ok:bool,msg:String):
	if not ok:
		push_error(msg)
		failures+=1

func press(code:Key,echo=false):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	e.echo=echo
	s._input(e)

func tick(n:int):
	for i in n:s.advance(1./30.)
	s.render(.0333)

func run():
	root.add_child(s)
	s.set_process(false)
	tick(90)
	check(s.wolf.visible and s.wolf.head.rotation.y>2.6,"wolf turn")
	tick(180)
	check(s.phase==s.Beat.WALK,"walk")
	Input.action_press("move_right")
	tick(54)
	press(KEY_SPACE)
	tick(18)
	check(s.x<=s.MARK and s.y>0. and s.phase==s.Beat.WALK,"jump blocking")
	tick(20)
	Input.action_release("move_right")
	check(s.phase==s.Beat.THREAD,"contact")
	press(KEY_J)
	tick(477)
	check(s.yard.visible and not s.garden.visible and s.twig.visible,"yard")
	tick(100)
	check(s.echo.star.visible and not s.hood.star.visible,"independent shadow")
	tick(300)
	check(s.insert.cut.visible and s.insert.needle.modulate.a>.4,"sewing")
	tick(630)
	check(s.phase==s.Beat.READY and s.hood.star.visible,"wait for player")
	press(KEY_J,true)
	tick(270)
	check(s.phase==s.Beat.READY and s.garden.sky_light.get_shader_parameter("dusk")==0.,"held attack")
	press(KEY_H)
	tick(1)
	check(not s.hint.visible,"hide text")
	press(KEY_H)
	press(KEY_J)
	tick(11)
	check(s.arc.visible and s.phase==s.Beat.SWING,"first swing")
	tick(170)
	check(s.phase==s.Beat.ROAD and s.garden.sky_light.get_shader_parameter("dusk")==1.,"reveal")
	Input.action_press("move_right")
	tick(70)
	Input.action_release("move_right")
	check(s.crossed>0. and s.y>.3,"crossing")
	Input.action_press("move_left")
	tick(108)
	Input.action_release("move_left")
	check((s.phase==s.Beat.ROAD and s.x<s.MARK and is_equal_approx(s.basket.position.x,-2.48)),"return")
	press(KEY_R)
	tick(280)
	Input.action_press("move_right")
	tick(100)
	Input.action_release("move_right")
	press(KEY_TAB)
	tick(500)
	check(s.phase==s.Beat.READY and s.crossed<0.,"restart and skip")
	print("Chapter checks: ",failures," failures")
	s.free()
	quit(int(failures>0))
