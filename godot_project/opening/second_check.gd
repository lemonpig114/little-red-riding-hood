extends SceneTree
func _initialize():go.call_deferred()
func go():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:await process_frame
	var s=current_scene
	s.travel.show()
	s.travel.choose(4)
	while s.travel.loading:await process_frame
	for i in 9:await physics_frame
	s.first_return()
	var m=s.morning
	var music=s.morning_music
	assert(music.phase==music.Phase.MEADOW and music.started)
	assert(absf(s.hero.position.x-4580.)<8.)
	var captures={}
	var top=0.
	var text_log=[]
	var entered=false
	var tapped=false
	var detour="detour" in OS.get_cmdline_user_args()
	var waited=false
	var back=false
	var walk_checked=false
	var offscreen=false
	var waited_at_rail=false
	var revealed=false
	var arc_seen=false
	var stopped=false
	var held=false
	for i in 9900:
		await physics_frame
		if m.encounter>1. and m.encounter<15.:
			assert(music.phase==music.Phase.VISIT and music.visit.stream==music.reunion)
			assert(not music.hill.playing)
		var speed=1.
		if m.chase>3. and m.chase<6. and s.stranger.previous_x-s.hero.position.x>1700.:
			offscreen=true
			assert(s.stranger.performance.last_request=="gallop")
		if s.stranger.planted and s.fork.flight<0.:
			waited_at_rail=true
			assert(absf(s.stranger.previous_x-s.fork.LAUNCH)<1.)
		if m.jumping:assert(m.spotted>=.83 and waited_at_rail and offscreen)
		if detour and m.chase>1. and m.chase<10.:
			speed=0.
			if m.chase>9.9:waited=s.stranger.planted and s.fork.flight<0.
		if detour and m.chase>=10. and m.chase<11.:
			speed=.48
			if m.chase>10.8 and absf(s.hero.velocity.x-297.*.48)<.1:walk_checked=true
		if detour and m.missed>1. and not entered:back=true
		if back and not entered:speed=-1.
		Input.action_release("move_left")
		Input.action_release("move_right")
		if speed!=0.:Input.action_press("move_right" if speed>0. else "move_left",absf(speed))
		var x=s.hero.position.x
		if s.captions.text!="" and not s.captions.text in text_log:
			text_log.append(s.captions.text)
			print(i," ",x," ",s.captions.text)
		if s.spur.mode==s.spur.ROAD:
			top=maxf(top,s.hero.velocity.x)
			if s.spur.can_enter(s) and x>14370. and (not detour or back):
				s.spur.press(s)
				entered=true
		var v=s.spur.valley
		if v and m.drawn:
			stopped=stopped or v.hero._hitstop_timer>0.
			for child in v.hero.get_parent().get_children():
				if child is SlashVFX:arc_seen=true
		if m.at_thorn and not tapped:
			assert(not v.state.cut and not m.drawn and v.hero.attack_count==0)
			var act=m.basket_act
			if act.elapsed<act.LENGTH and not held:
				Input.action_press("attack")
				held=true
			if act.elapsed>=act.LENGTH and held:
				held=false
				Input.action_release("attack")
			if act.elapsed>2.4 and act.elapsed<2.42:
				print("hand distance from basket ",v.hero.hand_point().distance_to(act.LIP))
			if act.elapsed>4. and act.elapsed<6. and act.blade.visible and act.blade.region_rect.position.y>0.:
				revealed=true
		if m.at_thorn and m.ready and not tapped:
			assert(revealed and not s.basket.visible and m.basket_act.blade.visible)
			assert(v.portal.briar.canes.size()==7)
			for stem in v.portal.briar.canes:
				assert(stem is MeshInstance3D and stem.mesh.get_aabb().size.z>25.)
			var sounds=[]
			v.hero.foley.connect(func(kind,_db,_pitch):sounds.append(kind))
			v.set_meta("heard",sounds)
			var live=v.hero._dagger_sprites[0].global_transform
			var shown=m.basket_act.blade.global_transform
			assert(is_equal_approx(live.y.length(),shown.y.length()) and is_equal_approx(live.x.length(),shown.x.length()))
			print("draw at ",v.hero.position," scale ",shown.y.length())
			Input.action_press("attack")
			tapped=true
		if tapped and m.drawn:Input.action_release("attack")
		if "shots" in OS.get_cmdline_user_args():
			for pair in [["wake",m.wake>1.49],["mouth",m.encounter>7.],["answer",m.encounter>16.36],["chase",m.chase>5.],["rail",s.fork.flight>.66],["silver",m.at_thorn and not m.drawn],["swing",m.drawn and v and v.hero._attack_timer>.09]]:
				if pair[1] and not captures.has(pair[0]):
					captures[pair[0]]=true
					RenderingServer.force_draw()
					root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/dawn/live/again_"+pair[0]+".png"))
		if v and v.state.cut and v.hero.position.x>1670.:
			print("CUT ",v.hero.attack_count," seconds ",i/60.," top speed ",top)
			if detour:assert(waited and back and walk_checked)
			assert(offscreen and waited_at_rail and m.jumping)
			assert(entered and m.drawn and v.hero.attack_count==1 and absf(top-356.4)<.1)
			assert(text_log.has(m.AGAIN[6][2]) and s.fork.passed)
			Input.action_release("move_right")
			assert(not s.basket.visible)
			for k in 45:await physics_frame
			assert(v.portal.briar.open and v.portal.briar.canes.is_empty())
			print("combat cues ",v.get_meta("heard"))
			assert("slash_1" in v.get_meta("heard") and "hit_kill" in v.get_meta("heard"))
			v.hero.position=v.props["歇脚存档"]
			for k in 12:await physics_frame
			v.hp=1
			var key=InputEventKey.new()
			key.keycode=KEY_E
			key.pressed=true
			assert(s.spur.grove_input(key))
			assert(v.bench.active() and v.hp==1)
			print("sfx channels ",v.hero._sfx._next_player," arc ",arc_seen," impact ",stopped)
			assert(v.hero._sfx._next_player>=2 and arc_seen and stopped)
			for k in 102:await physics_frame
			assert(v.bench.seated() and v.hp==v.max_hp() and v.basket_info>0.)
			assert(s.basket.visible and v.notice.contains("生命已恢复"))
			for k in 180:await physics_frame
			assert(s.basket.visible and s.spur.grove_input(key))
			for k in 54:await physics_frame
			assert(not v.bench.active() and not s.basket.visible)
			print("basket stowed on standing up")
			v.load_room(0)
			assert(v.portal.briar.open and v.portal.briar.canes.is_empty() and v.mobs.is_empty())
			print("reloaded cut room, roots only")
			unload_current_scene()
			for k in 6:await process_frame
			quit()
			return
	push_error("did not cut thorn")
	quit(1)
