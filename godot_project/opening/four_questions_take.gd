extends SceneTree

# Movie Maker, 30 fps. Use the same interaction, movement and audio clocks as the game.
func _initialize(): go.call_deferred()

func _process(_delta):
	# Movie Maker can duplicate a frame when the recording window is occluded.
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false)
	return false

func go():
	change_scene_to_file("res://opening/dawn.tscn")
	await process_frame
	while not current_scene: await process_frame
	var s = current_scene
	s.travel.show()
	s.travel.choose(s.travel.STOPS.size()-1)
	while s.travel.loading: await process_frame
	var b = s.bedroom
	for i in 90: await process_frame
	if "flower" in OS.get_cmdline_user_args():
		s.fork.hill.gather=0
		s.fork.hill.touch(s,1.)
	b.interact()
	await process_frame
	while b.clock < 1.22: await process_frame
	Input.action_press("move_right")
	while b.x < 893.: await process_frame
	Input.action_release("move_right")
	for i in 24: await process_frame
	b.interact()
	while b.t < 37.26: await process_frame
	b.interact()
	while b.knocks == 0: await process_frame
	for i in 25: await process_frame
	b.interact()
	while not s.returned: await process_frame
	print("Four Questions ",s.returned," ",b.sound_log)
	for i in 66: await process_frame
	unload_current_scene()
	for i in 10:await process_frame
	quit()
