extends SceneTree

var demo = preload("res://indoor_demo/demo.tscn").instantiate()
const Room = preload("res://indoor_demo/interior.gd")

func _initialize():
	run.call_deferred()

func key(code, echo=false):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	event.echo = false
	root.push_input(event)

func run():
	root.add_child(demo)
	demo.set_physics_process(false)
	for attempt in 3:
		if attempt:
			demo.path.girl.position = Vector2(15, -5.95) / demo.Q.UNIT
			demo.path.track()
		assert(demo.at_house(demo.path.feet()))
		key(KEY_E)
		for frame in 100:
			demo._physics_process(1./60.)
		var r = demo.inside
		assert(r != null and r.state == Room.State.MOVE)
		r.set_process(false)
		var right = InputEventKey.new()
		right.keycode = KEY_D
		right.pressed = true
		Input.parse_input_event(right)
		Input.flush_buffered_events()
		for frame in 180:
			r._process(1./60.)
		right = right.duplicate()
		right.pressed = false
		Input.parse_input_event(right)
		Input.flush_buffered_events()
		key(KEY_E)
		assert(r.state == Room.State.QA)
		if attempt == 0:
			key(KEY_R)
			assert(demo.inside == null and not demo.second)
			await process_frame
			continue
		for i in 4:
			assert(r.qa_idx == i)
			key(KEY_E)
			r._process(3.7)
		key(KEY_E)
		r._process(3.)
		key(KEY_E, true)
		assert(r.state == Room.State.KNOCK_WAIT and r.knock_count == 0)
		key(KEY_E)
		r._process(60.)
		key(KEY_E, true)
		assert(r.knock_count == 1)
		key(KEY_E)
		key(KEY_E)
		assert(r.knock_count == 2)
		r._process(1.5)
		r._process(2.2)
		assert(demo.inside == null and demo.second and absf(demo.path.feet().x + 14.) < .1)
		await process_frame
	demo.queue_free()
	await process_frame
	await process_frame
	print("PASS: reset, both visits, dialogue, echoes, delayed knocks, rewind, bridge")
	quit()

