extends SceneTree

const SCENE = preload("res://silver_stitch/silver_stitch.tscn")
var stage = SCENE.instantiate()
var errors := 0

func _initialize() -> void:
	check.call_deferred()

func verify(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		errors += 1

func advance(frames: int) -> void:
	for i in frames:
		stage._process(1.0 / 24.0)

func press(key: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	stage._input(event)

func check() -> void:
	root.add_child(stage)
	stage.set_process(false)
	stage.stills = false
	advance(60)
	verify(stage.insert.veil.visible, "Memory missing from extended cut")
	press(KEY_J)
	press(KEY_SPACE)
	advance(10)
	verify(stage.phase == 1 and not stage.insert.veil.visible, "Skip or early input bypassed wait")
	press(KEY_J, true)
	advance(24)
	verify(stage.phase == 1 and not stage.hint.visible, "Held key or premature hint")
	advance(240)
	verify(stage.phase == 1 and stage.hint.visible, "Wait did not persist")
	verify(absf(stage.hood.cloak.rotation) < .2 and absf(stage.hood.hair.rotation) < .2, "Hair or cloak drift")
	press(KEY_J)
	advance(30)
	verify(stage.phase == 2 and stage.hood.star.visible, "Fresh attack did not reveal silver")
	press(KEY_J)
	advance(78)
	verify(stage.phase == 3 and not stage.hood.star.visible, "Repeated attack restarted sequence")
	Input.action_press("move_right")
	advance(32)
	Input.action_release("move_right")
	verify(stage.x > 0 and stage.garden.butterfly.visible, "Cannot cross threshold")
	Input.action_press("move_left")
	advance(40)
	Input.action_release("move_left")
	verify(stage.phase == 3 and stage.x < 0, "Turning back replayed scene")
	press(KEY_R)
	advance(1)
	verify(stage.phase == 0 and stage.x < -1.5 and not stage.garden.butterfly.visible, "Replay didn't reset")
	press(KEY_TAB)
	advance(71)
	verify(stage.brief and stage.phase == 0 and not stage.insert.veil.visible, "Short cut timing")
	advance(1)
	verify(stage.phase == 1, "Wait after frame 71")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	stage._input(mouse)
	advance(108)
	verify(stage.phase == 3, "Mouse input or 180-frame duration")
	stage.stop_audio()
	await create_timer(.55).timeout
	stage.queue_free()
	await process_frame
	print("silver_stitch_check: ", errors, " failure(s)")
	quit(1 if errors else 0)
