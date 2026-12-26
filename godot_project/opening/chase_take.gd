extends SceneTree
func _initialize():go.call_deferred()
func _process(_dt):
	if not DisplayServer.window_can_draw():RenderingServer.force_draw(false)
	return false

func go():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:await process_frame
	var s=current_scene
	s.travel.show()
	s.travel.choose(4)
	while s.travel.loading:await process_frame
	for i in 9:await physics_frame
	s.first_return()
	s.travel.place(s,7320.,false)
	s.morning.wake=12.
	s.reveal=0.
	s.cam.position=s.hero.position+Vector2(200.,-216.)
	s.cam.force_update_scroll()
	var m=s.morning
	var seen={}
	for i in 4100:
		await physics_frame
		for pair in [["hello",m.encounter>=0.],["run",m.chase>=.9],["away",m.chase>3.],["wait",m.spotted>.66],["leap",s.fork.flight>.6],["out",s.fork.departed]]:
			if pair[1] and not seen.has(pair[0]):
				seen[pair[0]]=true
				print(pair[0]," ",Engine.get_frames_drawn()/30.," ",s.hero.position.x," ",s.stranger.previous_x," ",s.stranger.performance.last_request," ",s.morning_music.answer_age)
		Input.action_release("move_right")
		if s.hero.position.x<14210.:Input.action_press("move_right")
		if s.morning_music.answer_age>4.0 and s.fork.departed:break
	for i in 105:await process_frame
	Input.action_release("move_right")
	unload_current_scene()
	for i in 8:await process_frame
	quit()
