extends SceneTree

const OUTPUT="res://../exports/valley/bench/"
var plan=""
var s
var v
var fails=0
var rests=0

func _initialize():
	var a=OS.get_cmdline_user_args()
	if not "survey" in a or a.size()<2 or not a[1].is_valid_identifier():
		quit(2)
		return
	plan=a[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	go.call_deferred()

func snap(label):
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(OUTPUT+plan+"_"+label+".jpg"),.96)

func enter(first:bool,drawn:bool,x=723.,face=1):
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:await process_frame
	s=current_scene
	s.hero.scale=s.spur.carry_scale
	s.hero.rig_root.position=s.rig_home
	s.hero.modulate=Color.WHITE
	s.auto_test=false
	s.returned=not first
	s.fork.departed=true
	s.furthest=14980.
	s.time=70.
	s.morning.active=not first
	s.morning.running=not first
	s.morning.wake=7. if not first else 0.
	s.morning.drawn=drawn
	s.spur.cut=drawn
	s.spur.restore_grove(s,0,-1,Vector2(x,0),face)
	s.curtain.hide()
	v=s.spur.valley
	for i in 19:await physics_frame

func leave():
	unload_current_scene()
	for i in 6:await process_frame

func check(condition,message):
	if condition:return
	fails+=1
	push_error("BENCH FAIL "+message)

func recorded(kind,payload):
	if kind=="rest" and payload.get("bench",false):rests+=1

func press(key):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=key
	s._unhandled_key_input(e)

func report(label):
	var h=v.hero
	print(label," t=",snappedf(v.bench.age,.01)," phase=",v.bench.phase," pos=",h.position," hip=",h.local_point(h.bone_hip)," knee=",h.local_point(h.bone_shin1)," foot=",h.local_point(h.bone_foot1)," other=",h.local_point(h.bone_foot2)," shoulder=",h.shoulder()," reach=",h.hand_point()," basket=",h.to_local(s.basket.global_position)," scale=",s.basket.scale," hint=",v.prompt," | ",s.hint.text," hp=",v.hp)

func perform(first,drawn,label,x,face):
	await enter(first,drawn,x,face)
	v.inv=0.
	v.hp=1
	var h=v.hero
	var original=h.bone_skirt_root.get_child(1).polygon.duplicate()
	var zoom=v.camera.zoom
	check(v.bench.ready(v),"ready "+label)
	check("坐下" in (v.prompt if drawn else s.hint.text),"hint "+label)
	rests=0
	v.mainline_event.connect(recorded)
	report("ready")
	await snap(label+"0")
	press(KEY_E)
	for i in 650:
		await physics_frame
		if not v.bench.seated():check(v.hp==1 and rests==0,"premature rest")
		if v.bench.phase==v.bench.Phase.SIT and (i%15)==0:
			report("sit")
			await snap(label+"down"+str(i))
		if v.bench.seated() and v.bench.age<.0166:
			check(v.hp==v.max_hp() and rests==1,"rest event")
			report("contact")
			await snap(label+"1")
		if v.bench.seated() and v.bench.age>1.34 and v.bench.age<1.358:
			report("check")
			await snap(label+"2")
		if v.bench.seated() and v.bench.age>4.6 and v.bench.age<4.617:
			report("rest")
			await snap(label+"3")
		if v.bench.seated() and v.bench.age>7.5:
			report("sleep")
			await snap(label+"4")
			break
		if not v.bench.active():break
	check(v.bench.seated() and rests==1,"stable rest")
	check(s.basket.visible and h._blink_active_frame==3,"sleep with basket")
	check(h._facing==1 and h.local_point(h.bone_hip).distance_to(Vector2(-42.,-86.))<.05,"pelvis pinned")
	check(h.local_point(h.bone_foot1).distance_to(Vector2(-9.,-23.))<.1,"near boot")
	check(h.local_point(h.bone_foot2).distance_to(Vector2(34.,-23.))<.1,"far boot")
	check(absf(h.local_point(h.bone_shin1).y-h.local_point(h.bone_hip).y)<2.,"horizontal thigh")
	check(original!=h.bone_skirt_root.get_child(1).polygon,"fabric deformation")
	if drawn:
		press(KEY_M)
		check(v.map,"map opens at rest")
		press(KEY_E)
		press(KEY_ESCAPE)
		check(not v.map and v.bench.seated(),"map does not trigger rise")
		press(KEY_R)
		check(not v.falling,"reload lock")
	if first:Input.action_press("move_right")
	else:press(KEY_E)
	for i in 58:
		await physics_frame
		if first and i==4:Input.action_release("move_right")
		if i in [14,31,55]:
			report("rise")
			await snap(label+"up"+str(i))
	check(not v.bench.active() and h.is_on_floor() and not h._is_attacking,"stood up")
	check(v.camera.zoom.is_equal_approx(zoom),"camera reset")
	check(s.basket.visible!=drawn,"stow or carry")
	check(original==h.bone_skirt_root.get_child(1).polygon,"original fabric restored")
	h.position.x=v.bench.spot.x-226.
	press(KEY_E)
	check(not v.bench.active(),"out of reach")
	h.position=v.bench.spot
	Input.action_press("jump")
	for i in 6:await physics_frame
	Input.action_release("jump")
	press(KEY_E)
	check(not h.is_on_floor() and not v.bench.active(),"jump lock")
	if drawn:
		for i in 73:await physics_frame
		Input.action_press("attack")
		for i in 4:await physics_frame
		Input.action_release("attack")
		press(KEY_E)
		check(h._is_attacking and not v.bench.active(),"attack lock")
		for i in 69:await physics_frame
		press(KEY_R)
		for i in 51:await physics_frame
		check(v.room==0 and not v.bench.active() and v.hero.position.distance_to(v.bench.spot)<4.,"return to bench")
	await leave()
	print("checked ",label," failures ",fails)

func formal(load_only):
	var sm=SaveStore.get_inst()
	# Only enable a formal session in the test's own directory. A bare
	# invocation of this script cannot load or change a player's save.
	var dest=ProjectSettings.globalize_path(OUTPUT+"isolated").simplify_path()
	if sm.storage_root.simplify_path()!=dest:
		check(false,"provide isolated --save-root="+dest)
		return
	for slot in [1,2]:
		var first=slot==1
		var result=sm.load_journey(slot) if load_only else sm.start_new_journey(slot)
		if not result.ok:
			check(false,"isolated session "+str(result))
			return
		if not load_only:
			await enter(first,not first,730.,-1)
			v.hp=1
			press(KEY_E)
			for i in 56:await physics_frame
			check(v.hp==1 and not sm.active_data.rest.has_rest,"no rest record before contact")
			for i in 65:await physics_frame
			check(v.bench.seated() and "已存档" in v.notice,"saved once seated")
			var data=sm.inspect_slot(slot).data
			check(data.resume.get("seated_at_bench",false),"persist seated flag")
			check(data.rest.has_rest and data.rest.room_id==0 and data.rest.position[0]==723.,"persist point")
			check(data.world.time_of_day==("morning" if first else "dusk"),"time held "+str(data.world))
			if first:check(not "dusk" in data.world.unlocked_times,"no early dusk unlock")
			check(data.valley.hp==v.max_hp(),"persist health")
		else:
			change_scene_to_file("res://opening/dawn.tscn")
			while not current_scene:await process_frame
			s=current_scene
			v=s.spur.valley
			if not v:
				check(false,"restore room")
				await leave()
				continue
			check(v.bench.seated(),"seated on first visible frame")
			check(s.morning.active!=first and v.state.cut!=first,"story state")
			for i in 71:await physics_frame
			check(s.basket.visible and v.hero.is_on_floor(),"basket loaded")
			check(v.bench.seated() and v.camera.zoom.x>1.5,"rest held")
			await snap("restore"+str(slot))
			press(KEY_E)
			for i in 60:await physics_frame
			check(not v.bench.active(),"can rise after load")
			check(not s.save_bridge.build_snapshot(s).resume.seated_at_bench,"standing clears seated flag")
			var saved=FileAccess.get_file_as_string(sm.slot_path(slot))
			press(KEY_E)
			sm._force_write_fail_once=true
			for i in 107:await physics_frame
			check("存档失败" in v.notice and not "已存档" in v.notice,"failure feedback")
			check(saved==FileAccess.get_file_as_string(sm.slot_path(slot)),"prior save kept on failure")
			if not first:
				press(KEY_E)
				for i in 52:await physics_frame
				v.inv=0.
				v.hp=1
				v.hurt()
				for i in 48:await physics_frame
				check(v.room==0 and not v.bench.active() and v.hero.position.distance_to(v.bench.spot)<4.,"death respawn")
		await leave()
		print("formal ",plan," slot ",slot," failures ",fails)

func go():
	if plan in ["save","load"]:
		await formal(plan=="load")
	else:
		await perform(false,true,"sword",865.,-1)
		if not "quick" in OS.get_cmdline_user_args():
			await perform(true,false,"basket",565.,1)
			await perform(false,false,"early",723.,1)
	print("BENCH ",plan," PASS" if fails==0 else " FAILED "+str(fails))
	quit(1 if fails else 0)
