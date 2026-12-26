extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var out=ProjectSettings.globalize_path("res://../exports/dawn/")
	# Establish the run on the existing meadow. The camera and controls are
	# left entirely to the game for the recorded crossing.
	s.time=24.
	s.cue=7
	s.cue_age=2.
	s.captions.text=s.STORY[7][2]
	s.hero.position=Vector2(6220,s.floor_at(6220)-2.)
	s.cam.position=Vector2(6480,-306)
	s.furthest=6220.
	var targets=[6760.,7810.,8060.,8390.,8740.,9220.,9610.,9980.,10200.,10600.,11100.,11410.,11880.,12165.]
	var shots=0
	var waiting="waiting" in OS.get_cmdline_user_args()
	var pause=0
	if waiting:targets=[7810.,8030.,8410.,8600.,8880.,9130.,9480.]
	var portrait=false
	var end_time=0.
	for i in 2840:
		await physics_frame
		var still=waiting and s.hero.position.x>=8190. and pause<240
		if still:pause+=1
		s.step(1./60.,0. if still else 1.,false)
		var snap=""
		if still and pause in [20,90,170,230]:snap="wait_idle%d"%pause
		if shots<targets.size() and s.hero.position.x>targets[shots]:
			snap=("wait%d" if waiting else "forest%d")%int(targets[shots])
			shots+=1
			if waiting:print(snap," t=",i/60.)
		if not portrait and s.stranger.sniff>=.99:
			portrait=true
			snap="forest_sniff"
		if snap!="":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+snap+".png")
		if waiting and s.hero.position.x>10200.:break
		if s.hero.position.x>=12179.:
			end_time+=1./60.
			if end_time>1.:break
	print("Forest frames ",shots," sniff ",portrait," cue ",s.cue," elapsed ",s.time)
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	for i in 5:await process_frame
	quit()
