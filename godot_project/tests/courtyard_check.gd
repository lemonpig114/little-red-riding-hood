extends SceneTree

var yard=preload("res://courtyard/yard.tscn").instantiate()
var errors:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,detail:String)->void:
	if not ok:
		errors+=1
		push_error(detail)

func key(code:Key)->void:
	var e=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	e.keycode=code
	yard._input(e)

func frames(count:int)->void:
	for i in count:await physics_frame

func run()->void:
	root.add_child(yard)
	await frames(8)
	check(yard.walker.is_on_floor(),"Spawn on path")
	key(KEY_J)
	await frames(128)
	check(yard.echo.star.visible and not yard.girl.star.visible,"Independent shadow pose")
	key(KEY_3)
	await frames(65)
	check(yard.camera.position.z<6.2,"Dolly in")
	key(KEY_F)
	check(not yard.set_piece.dressed,"Pigment comparison")
	key(KEY_R)
	check(yard.memory<0 and yard.set_piece.dressed and yard.shot==1,"Reset")
	Input.action_press("move_right")
	await frames(105)
	check(yard.walker.position.x<3.55 and yard.walker.position.x>3.15,"First wall must stop walking")
	for h in [.77,1.54,2.22]:
		key(KEY_SPACE)
		await frames(59)
		check(absf(yard.walker.position.y-h)<.04 and yard.walker.is_on_floor(),"Jump to "+str(h))
	Input.action_release("move_right")
	key(KEY_J)
	check(yard.memory<0,"Trigger limited to laundry area")
	Input.action_press("move_left")
	await frames(274)
	Input.action_release("move_left")
	check(yard.walker.is_on_floor() and yard.walker.position.y<.1,"Return to path")
	print("courtyard_check: ",errors," failure(s)")
	yard.queue_free()
	await process_frame
	quit(1 if errors else 0)
