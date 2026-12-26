extends Node2D

const Crossing=preload("crossing.gd")
const Watch=preload("bed_watch.gd")
var crossing=Crossing.new()
const PATH=preload("profile.gd").ROAD+preload("hollow_profile.gd").ROAD+preload("fork_profile.gd").ROAD+Crossing.ROAD+preload("threshold_profile.gd").ROAD
const Gate=preload("threshold.gd")
const END=Gate.END
var gate=Gate.new()
var bedroom=preload("bedside.gd").new()
var returned=false
var morning=preload("second_morning.gd").new()
var reveal=0.
var stranger=preload("stranger.gd").new()
var fork=preload("fork.gd").new()
var spur=preload("spur.gd").new()
const STORY=[
	[0,0.35,"从前，有一个可爱的小姑娘。"],
	[0,3.6,"凡是见过她的人，没有一个不喜欢她的。"],
	[0,7.1,"尤其是她的外婆。"],
	[700,9.8,"外婆曾经送给她一顶红丝绒的小帽子。"],
	[1200,13.1,"她戴着实在太好看了，便再也不肯戴别的。"],
	[2100,16.5,"于是，大家都叫她小红帽。"],
	[3400,19.3,"这一天，外婆生病了。"],
	[4050,21.9,"妈妈让小红帽带上一块蛋糕和一瓶葡萄酒，去看看她。"],
	[5500,25.9,"“记住，小红帽，要沿着大路走。”"],
	[6150,28.6,"“知道啦！”"],
	[8020,30.8,"走着走着，她遇见了一只狼。"],
	[8310,33.1,"狼　“早上好，小红帽。”"],
	[8580,35.4,"小红帽　“早上好，狼先生！”"],
	[9100,38.4,"小红帽还不知道，狼是多么危险的家伙。"],
	[9670,41.7,"狼　“这么早就出门，要到哪儿去呀？”"],
	[10200,45.0,"小红帽　“去看外婆。她生病了。”"],
	[10750,48.3,"狼　“哦，那可真叫人担心。”"],
	[11418,51.1,"狼　“让我猜猜……黄油蛋糕？”"],
	[11418,54.1,"小红帽　“还有葡萄酒！你的鼻子真灵。”"],
	[11418,57.1,"狼　“总得有一样拿手的本事。”"]]
var hero
var rig_home:Vector2
var basket
var carry=preload("carry.gd").new()
var shade
var cam=Camera2D.new()
var sky=preload("horizon.gd").new()
var room=preload("cottage.gd").new()
var flowers=preload("field.gd").new()
var captions=Label.new()
var hint=Label.new()
var curtain=ColorRect.new()
var time=0.
var cue=-1
var cue_age=0.
var furthest=0.
var trees=[]
var paint=ShaderMaterial.new()
var village_linen
var yard_materials=[]
var birds
var foot=AudioStreamPlayer.new()
var morning_music=preload("morning_music.gd").new()
var stride=0.
var auto_test=false
var travel=preload("test_travel.gd").new()
var daylight=preload("daylight.gd").new()
var hood_light=preload("hood_light.gd").new()
var midground=preload("res://opening/midground/midground_3d.gd").new()
var save_bridge=preload("res://save/dawn_save_bridge.gd").new()
var pause_menu=preload("res://title/pause_menu.gd").new()
enum EntryPhase { LIVE, STAGED_BUILD, GPU_WARMUP, EXTRA_DELAY, AMBIENCE_LEAD, VISUAL_REVEAL }
const TREE_BATCH_1=[["apple",-635,1.12],["apple",956,.96],["birch",1810,1.03],["apple",2245,.89],["twin",2850,.86],["birch",3180,1.06],["twin",3790,.85]]
const TREE_BATCH_2=[["pasture_birch",4630,.75],["pasture_birch",6200,.87],["twin",6740,1.04],["birch",7060,.79],["birch",7660,1.07],["pasture_birch",7910,.83],["twin",8910,.96]]
const TREE_BATCH_3=[["twin",9460,1.04],["birch",10060,.98],["apple",10630,1.1],["birch",10930,.85],["twin",11890,.94],["birch",12470,1.09],["apple",12930,1.2]]
const ENTRY_AMBIENCE_LEAD_DUR:=0.30
const ENTRY_VISUAL_REVEAL_DUR:=1.50
var _entry_phase:int=EntryPhase.LIVE
var _entry_curtain_handled:bool=false
var _build_stage_idx:int=0
var _gpu_warmup_left:int=0
var _extra_delay_left:float=0.0
var _ambience_lead_t:float=0.0
var _ambience_target_birds_db:float=-12.0
var _ambience_use_porch_wind:bool=false
var _reveal_t:float=0.0
var _pending_staged_save:Dictionary={}
var _entry_fade:float=-1.0
var _entry_fade_duration:float=1.50
var _save_notice:String=""
var _save_notice_timer:float=0.0
var _prof_slices_ms:Array=[]
var _prof_gpu_frames_ms:Array=[]
var _prof_reveal_frames_ms:Array=[]
var _prof_stage_start_usec:int=0
var _prof_last_frame_usec:int=0
var _prof_restore_ms:float=0.0
var _prof_printed:bool=false

func floor_at(x):
	for i in range(1,PATH.size()):
		var a=PATH[i-1]
		var b=PATH[i]
		if x<=b[0]:return remap(x,a[0],b[0],a[1],b[1])
	return PATH[-1][1]

func art(key,x,y,z,k=1.):
	var s=Sprite2D.new()
	s.texture=load("res://opening/art/"+key+".png")
	if key in ["rail","wall"] or key.begins_with("tree_"):
		s.material=paint
	s.centered=false
	s.position=Vector2(x,y)
	s.z_index=z
	s.scale=Vector2.ONE*k
	add_child(s)
	return s

func tree(key,x,k,z=-18):
	var h=874 if key=="apple" else 1510
	var trunk=art("tree_"+key,x,floor_at(x)-42,z,k)
	trunk.offset=Vector2(-512,-h)
	var crown=preload("wind_grid.gd").new()
	var tex=load("res://opening/art/tree_"+key+"_leaf.png")
	crown.setup(tex,trunk.offset,Rect2(Vector2.ZERO,tex.get_size()),44,preload("bough.gdshader"))
	trunk.add_child(crown)
	var leaves=preload("canopy.gd").new()
	crown.add_child(leaves)
	leaves.build(key)
	trees.append(leaves)

func segment(a,b,one_way=false):
	var body=StaticBody2D.new()
	var hit=CollisionShape2D.new()
	if one_way:
		hit.shape=RectangleShape2D.new()
		hit.shape.size=Vector2(a.distance_to(b),10)
		hit.one_way_collision=true
		hit.position=(a+b)*.5+Vector2(0,5)
	else:
		hit.shape=SegmentShape2D.new()
		hit.shape.a=a
		hit.shape.b=b
	body.add_child(hit)
	add_child(body)

func fence(x,count):
	for i in count:
		var a=x+i*320
		var b=a+320
		var s=art("rail",a,floor_at(a)-212,-15)
		s.transform=Transform2D(Vector2(1.,(floor_at(b)-floor_at(a))/320.),Vector2.DOWN,s.position)

func linen():
	var line=preload("laundry.gd").new()
	village_linen=line
	line.z_index=-9
	add_child(line)
	line.build(floor_at(1750),floor_at(888))
	yard_materials.append_array(line.materials)

func _ready():
	_build_ui_and_audio_shell()
	var sm:=SaveStore.get_inst()
	if sm.save_failed.is_connected(_on_save_failed):
		sm.save_failed.disconnect(_on_save_failed)
	sm.save_failed.connect(_on_save_failed)
	_pending_staged_save=sm.consume_pending_load()
	var use_staged:bool=sm.consume_staged_entry_requested()
	if use_staged:
		_entry_curtain_handled=true
		_entry_phase=EntryPhase.STAGED_BUILD
		_build_stage_idx=0
		_prof_slices_ms.clear()
		_prof_gpu_frames_ms.clear()
		_prof_reveal_frames_ms.clear()
		_prof_stage_start_usec=Time.get_ticks_usec()
		_prof_last_frame_usec=_prof_stage_start_usec
		curtain.color=Color(0.0196,0.0157,0.0627,1.0)
		birds.volume_db=-80.0
		_entry_fade=1.0
		if not _pending_staged_save.is_empty():
			get_tree().set_auto_accept_quit(false)
		return
	# Direct / standalone / headless test boot: build everything synchronously exactly as before!
	for idx in 13:
		_run_build_stage(idx)
	if not _pending_staged_save.is_empty():
		get_tree().set_auto_accept_quit(false)
		curtain.color=Color(0.0196,0.0157,0.0627,1.0)
		_entry_fade=1.0
		_entry_curtain_handled=true
		birds.volume_db=-80.0
		save_bridge.restore_into_dawn(self,_pending_staged_save)
		_pending_staged_save={}
		birds.play()
	else:
		birds.play()
	queue_redraw()


func is_entry_ready()->bool:
	return _entry_phase in [EntryPhase.AMBIENCE_LEAD, EntryPhase.VISUAL_REVEAL, EntryPhase.LIVE]


func _build_ui_and_audio_shell():
	var ui=CanvasLayer.new()
	ui.layer=3
	add_child(ui)
	for l in [captions,hint]:
		ui.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
		l.add_theme_font_size_override("font_size",35 if l==captions else 24)
		l.add_theme_color_override("font_color",Color("fff4d8"))
		l.add_theme_color_override("font_outline_color",Color("241a18dc"))
		l.add_theme_constant_override("outline_size",7)
		l.offset_bottom=-88 if l==captions else -27
	ui.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.color=Color("161617")
	curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	birds=AudioStreamPlayer.new()
	birds.bus=&"Ambience" if AudioServer.get_bus_index(&"Ambience")>=0 else &"Master"
	# Loop in the mixer; restarting on finished leaves one silent tick at
	# the seam, particularly audible on the unaccompanied flower slope.
	var song=preload("finch.wav").duplicate()
	song.loop_end=roundi(song.get_length()*song.mix_rate)
	song.loop_mode=AudioStreamWAV.LOOP_FORWARD
	birds.stream=song
	add_child(birds)
	birds.volume_db=-12
	foot.stream=preload("res://assets/audio/candidates/footstep/01_stone_l1.wav")
	foot.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
	foot.volume_db=-20
	add_child(foot)
	add_child(pause_menu)
	pause_menu.save_requested.connect(_on_pause_save)
	pause_menu.return_to_title_requested.connect(_on_pause_return_title)
	pause_menu.quit_requested.connect(_on_pause_quit)


func _run_build_stage(idx:int)->void:
	match idx:
		0:
			paint.shader=preload("painted.gdshader")
			add_child(sky)
			sky.z_index=-100
			sky.build()
			add_child(stranger)
		1:
			fork.build(self)
		2:
			crossing.build(self)
		3:
			add_child(gate)
			gate.build(self)
		4:
			spur.build(self)
		5:
			art("cottage_shoulder",-1200,-280,-21)
			art("cottage_back_terrace",560,-300,-20)
			art("porch_lane",-1200,-280,-4)
			for i in range(1,6):art("bank"+str(i),-1200+1900*i,-280,-4)
			# The hill layers are visual only. Keep the original walkable profile.
			art("cottage_slope_front",-1200,-280,-3)
			for i in range(1,PATH.size()):
				var a=PATH[i-1]
				var b=PATH[i]
				if a[0]==b[0]:continue
				segment(Vector2(a[0],a[1]),Vector2(b[0],b[1]))
			room.z_index=-14
			add_child(room)
			fence(784,3)
			fence(2400,3)
			fence(3980,2)
			fence(5750,2)
			linen()
			for pair in [[1780,-117],[3610,-207]]:
				var x=pair[0]
				var y=pair[1]
				art("wall",x-16,y-47,-6)
				segment(Vector2(x,y),Vector2(x+672,y),true)
			var log_sprite=art("washout",4870,-95,-3,2./3.)
			log_sprite.material=paint
			segment(Vector2(4910,55),Vector2(5630,55),true)
			var ledge=art("watchstone",8080,stranger.ridge(stranger.WAIT_X)-150,-29,2./3.)
			var earth=ShaderMaterial.new()
			earth.shader=preload("earthbound.gdshader")
			ledge.material=earth
			var flare=art("birch_flare",6790-192,floor_at(6790)-137,-3,.32)
			flare.material=earth.duplicate()
			flare.material.set_shader_parameter("root",true)
		6:
			for a in TREE_BATCH_1:tree(a[0],a[1],a[2])
		7:
			for a in TREE_BATCH_2:tree(a[0],a[1],a[2])
		8:
			for a in TREE_BATCH_3:tree(a[0],a[1],a[2])
			flowers.plant(self)
			flowers.z_index=-2
			add_child(flowers)
		9:
			hero=preload("res://scenes/player.tscn").instantiate()
			# Keep the shared rig and locomotion clips. Carry is applied after perform().
			hero.set_script(preload("res://silver_stitch/fable/actor.gd"))
			hero.scale=Vector2.ONE*.71
			hero.position=Vector2(0,-1)
			add_child(hero)
			rig_home=hero.rig_root.position
			hero.move_speed=297.
			hero.jump_velocity=-1080
			basket=preload("picnic.gd").new()
			basket.scale=hero.scale*.054
			# In front of the swinging cape (30), under the knuckles (32 and 35).
			basket.z_index=31
			add_child(basket)
			shade=preload("shoe_contact.gd").new()
			shade.hero=hero
			shade.z_index=-1
			add_child(shade)
			cam.process_callback=Camera2D.CAMERA2D_PROCESS_PHYSICS
			add_child(cam)
			cam.position=Vector2(91,-388)
			add_child(bedroom)
			bedroom.s=self
			add_child(travel)
			add_child(morning_music)
		10:
			add_child(daylight)
			daylight.build(self)
			add_child(hood_light)
		11:
			add_child(midground)
			midground.build(self)
			crossing.river.build(self)
		12:
			queue_redraw()


func _finish_staged_restore()->void:
	var sm:=SaveStore.get_inst()
	var t_r:=Time.get_ticks_usec()
	if not _pending_staged_save.is_empty():
		save_bridge.restore_into_dawn(self,_pending_staged_save)
		_pending_staged_save={}
	else:
		crossing.clock_x=-1.0
		crossing.light(self)
	# Ensure sky, camera, and world visuals are locked cleanly BEFORE first GPU warm-up frame!
	sky.position=cam.position
	sky.update_view(cam.position.x,cam.position.y,0.0)
	cam.force_update_scroll()
	reset_physics_interpolation()
	captions.text=""
	captions.modulate.a=0.0
	hint.text=""
	curtain.color=Color(0.0196,0.0157,0.0627,1.0)
	_prof_restore_ms=float(Time.get_ticks_usec()-t_r)/1000.0
	sm.clear_prewarm_cache()

	# Capture destination ambience target level BEFORE muting for the 0.30s dark ambience lead-in
	if spur.mode==spur.GROVE:
		_ambience_target_birds_db=-20.0
	else:
		crossing.light(self)
		_ambience_target_birds_db=birds.volume_db
	_ambience_use_porch_wind=(spur.mode==spur.ROAD and hero.position.x>=25400.0)
	birds.volume_db=-80.0
	if _ambience_use_porch_wind and is_instance_valid(gate.wind):
		gate.wind.volume_db=-80.0

	_gpu_warmup_left=3
	_extra_delay_left=sm.simulated_extra_load_sec
	_entry_phase=EntryPhase.GPU_WARMUP
	_prof_last_frame_usec=Time.get_ticks_usec()


func _process(dt):
	if _entry_phase==EntryPhase.LIVE:
		return
	var now_usec:=Time.get_ticks_usec()
	var frame_ms:=float(now_usec-_prof_last_frame_usec)/1000.0
	_prof_last_frame_usec=now_usec
	var step_dt:=clampf(dt,0.0,0.05)

	match _entry_phase:
		EntryPhase.STAGED_BUILD:
			var t0:=Time.get_ticks_usec()
			_run_build_stage(_build_stage_idx)
			var slice_ms:=float(Time.get_ticks_usec()-t0)/1000.0
			_prof_slices_ms.append(snappedf(slice_ms,0.1))
			_build_stage_idx+=1
			if _build_stage_idx>=13:
				_finish_staged_restore()
		EntryPhase.GPU_WARMUP:
			# Let Vulkan compile shaders & upload textures while still 100% behind the dark curtain!
			_prof_gpu_frames_ms.append(snappedf(frame_ms,0.1))
			_gpu_warmup_left-=1
			if _gpu_warmup_left<=0:
				if _extra_delay_left>0.0:
					_entry_phase=EntryPhase.EXTRA_DELAY
				else:
					_begin_ambience_lead()
		EntryPhase.EXTRA_DELAY:
			# Simulated extra load wait (e.g. --simulate-load-delay=3.0): theme continues smoothly, wind does NOT loop!
			_extra_delay_left-=step_dt
			if _extra_delay_left<=0.0:
				_begin_ambience_lead()
		EntryPhase.AMBIENCE_LEAD:
			# 0.30s local ambience lead-in in total darkness BEFORE screen gently illuminates!
			_ambience_lead_t+=step_dt
			var ap:=clampf(_ambience_lead_t/ENTRY_AMBIENCE_LEAD_DUR,0.0,1.0)
			var again:=smoothstep(0.0,1.0,ap)
			if _ambience_target_birds_db>-75.0:
				birds.volume_db=_ambience_target_birds_db+linear_to_db(maxf(0.002,again))
			if _ambience_use_porch_wind and is_instance_valid(gate.wind):
				gate.wind.volume_db=-25.0+linear_to_db(maxf(0.002,again))
			curtain.color=Color(0.0196,0.0157,0.0627,1.0)
			if ap>=1.0:
				_reveal_t=0.0
				_entry_fade=1.0
				_entry_phase=EntryPhase.VISUAL_REVEAL
		EntryPhase.VISUAL_REVEAL:
			_prof_reveal_frames_ms.append(snappedf(frame_ms,0.1))
			_reveal_t+=step_dt
			var rp:=clampf(_reveal_t/ENTRY_VISUAL_REVEAL_DUR,0.0,1.0)
			var fade_a:=1.0-smoothstep(0.0,1.0,rp)
			_entry_fade=fade_a
			curtain.color=Color(0.0196,0.0157,0.0627,fade_a)
			if rp>=1.0:
				_entry_fade=-1.0
				curtain.color.a=0.0
				_entry_phase=EntryPhase.LIVE
				_record_transition_profile()


func _begin_ambience_lead()->void:
	_ambience_lead_t=0.0
	_entry_phase=EntryPhase.AMBIENCE_LEAD
	# Target scene is now 100% initialized, restored, and GPU-warmed -> start theme's smooth 1.55s fade-out!
	var bridge:=TitleAudioBridge.peek_inst()
	if bridge!=null:
		bridge.notify_gameplay_ready(1.55)
	if not birds.playing:
		birds.volume_db=-60.0
		birds.play()
	if _ambience_use_porch_wind and is_instance_valid(gate.wind) and not gate.wind.playing:
		gate.wind.volume_db=-60.0
		gate.wind.play()


func _record_transition_profile()->void:
	if _prof_printed:
		return
	_prof_printed=true
	var sm:=SaveStore.get_inst()
	var total_slices:=0.0
	var max_slice:=0.0
	for v in _prof_slices_ms:
		total_slices+=float(v)
		max_slice=maxf(max_slice,float(v))
	var max_rev:=0.0
	var sum_rev:=0.0
	for v in _prof_reveal_frames_ms:
		max_rev=maxf(max_rev,float(v))
		sum_rev+=float(v)
	var avg_rev:=sum_rev/maxf(1.0,float(_prof_reveal_frames_ms.size()))
	sm.transition_profile["staged_init_total_ms"]=snappedf(total_slices,0.1)
	sm.transition_profile["staged_init_max_slice_ms"]=snappedf(max_slice,0.1)
	sm.transition_profile["staged_slices_ms"]=_prof_slices_ms.duplicate()
	sm.transition_profile["restore_ms"]=snappedf(_prof_restore_ms,0.1)
	sm.transition_profile["gpu_warmup_frames_ms"]=_prof_gpu_frames_ms.duplicate()
	sm.transition_profile["reveal_avg_frame_ms"]=snappedf(avg_rev,0.1)
	sm.transition_profile["reveal_max_frame_ms"]=snappedf(max_rev,0.1)
	if "--profile-transition" in OS.get_cmdline_user_args():
		print("TRANSITION_PROFILE=",JSON.stringify(sm.transition_profile))

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		var sm:=SaveStore.get_inst()
		if not auto_test and sm.is_formal_session():
			save_bridge.save_current(self,"window_close")
		get_tree().set_auto_accept_quit(true)
		get_tree().quit()

func _exit_tree():
	get_tree().set_auto_accept_quit(true)
	var sm:=SaveStore.get_inst()
	sm.set_playtime_running(false)
	if sm.save_failed.is_connected(_on_save_failed):
		sm.save_failed.disconnect(_on_save_failed)

func _on_save_failed(_slot_id:int,msg:String):
	_save_notice="存档写入失败（原档已保留）："+msg
	_save_notice_timer=4.0
	if pause_menu.visible:pause_menu.set_status(_save_notice)

func _on_pause_save():
	if not SaveStore.get_inst().is_formal_session():
		pause_menu.set_status("调试模式不写入正式存档")
		return
	var res:=save_bridge.save_current(self,"manual")
	if res.ok:pause_menu.set_status("进度已保存")
	else:pause_menu.set_status("保存失败："+str(res.get("error","")))

func _on_pause_return_title():
	var sm:=SaveStore.get_inst()
	if sm.is_formal_session():
		save_bridge.save_current(self,"return_to_title")
	pause_menu.visible=false
	get_tree().paused=false
	get_tree().set_auto_accept_quit(true)
	sm.clear_session()
	get_tree().change_scene_to_file("res://title/title_screen.tscn")

func _on_pause_quit():
	if SaveStore.get_inst().is_formal_session():
		save_bridge.save_current(self,"quit")
	pause_menu.visible=false
	get_tree().paused=false
	get_tree().set_auto_accept_quit(true)
	get_tree().quit()

func on_valley_mainline_event(kind:String,payload:Dictionary):
	if kind=="rest" and morning.active and morning.drawn and not payload.get("bench",false):
		morning.basket_act.rest_age=0.
	var sm:=SaveStore.get_inst()
	if not sm.is_formal_session() or sm.is_restoring:
		return
	match kind:
		"rest":
			var r_id:int=int(payload.get("room",0))
			var r_pos:Vector2=payload.get("pos",Vector2.ZERO)
			var r_face:int=int(payload.get("facing",1))
			var v=spur.valley
			var loc:String="白花幽林 · "+str(v.A.ROOMS[r_id][2]) if is_instance_valid(v) else "白花幽林"
			var at_bench=payload.get("bench",false)
			if at_bench:save_bridge.prepare_seated_save(self)
			else:save_bridge.save_current(self,"pre_rest")
			var result=sm.rest_at_candle(r_id,loc,r_pos,r_face,"grove","res://opening/dawn.tscn",at_bench and not v.state.cut)
			if at_bench:
				v.notice="生命已恢复　·　已存档" if result.get("ok",false) else "生命已恢复　·　存档失败"
		"room_entered":
			var r_id:int=int(payload.get("room",0))
			var v=spur.valley
			if is_instance_valid(v):
				if r_id==34 and not v.wind:
					sm.enter_boss_challenge("blooming_deer",34,"白花幽林 · 鹿眠谷",payload.get("entry",Vector2(238,0)),int(payload.get("facing",1)),"res://opening/dawn.tscn")
				elif bool(sm.active_data.get("boss_retry",{}).get("active",false)) and r_id!=34:
					sm.leave_boss_challenge()
			save_bridge.save_current(self,"valley_room")
		"briar_cut":
			spur.cut=true
			if str(sm.active_data["world"].get("time_of_day","morning"))=="morning":
				sm.active_data["world"]["time_of_day"]="dusk"
				if "dusk" not in sm.active_data["world"]["unlocked_times"]:
					sm.active_data["world"]["unlocked_times"].append("dusk")
			save_bridge.save_current(self,"briar_cut")
		"boss_defeated":
			save_bridge.save_current(self,"pre_boss_defeat")
			sm.mark_boss_defeated(str(payload.get("boss_id","blooming_deer")))
		"progress":
			save_bridge.save_current(self,str(payload.get("reason","valley_progress")))

func _physics_process(dt):
	if auto_test:return
	# Strictly block simulation, story captions, door opening, and input while pitch-black staged init / ambience lead runs!
	if _entry_phase in [EntryPhase.STAGED_BUILD, EntryPhase.GPU_WARMUP, EntryPhase.EXTRA_DELAY, EntryPhase.AMBIENCE_LEAD]:
		return
	if travel.pending>=0:
		bedroom.close()
		if morning.active:
			morning.stop(self)
			returned=false
	if travel.arrive(self):
		morning_music.reset_for_travel(fork.departed)
		step(dt,0.,false)
		cam.force_update_scroll()
		reset_physics_interpolation()
		return
	# Prevent accidental residual key pass-through during early dark portion of visual reveal
	var allow_ctrl:bool=(_entry_phase==EntryPhase.LIVE or _reveal_t>=ENTRY_VISUAL_REVEAL_DUR*0.30)
	var axis:=Input.get_axis("move_left","move_right") if allow_ctrl else 0.0
	if allow_ctrl and Input.is_key_pressed(KEY_SHIFT):axis*=.48
	var want_jump:bool=allow_ctrl and Input.is_action_just_pressed("jump")
	step(dt,axis,want_jump)
	# Legacy non-staged fade fallback (only if launched formally without staged entry)
	if _entry_phase==EntryPhase.LIVE and _entry_fade>=0.0:
		_entry_fade=maxf(0.0,_entry_fade-dt/_entry_fade_duration)
		var fade_a:=smoothstep(0.0,1.0,_entry_fade)
		curtain.color=Color(0.0196,0.0157,0.0627,fade_a)
		if spur.mode==spur.ROAD:
			birds.volume_db=birds.volume_db+linear_to_db(maxf(0.0001,1.0-fade_a))
		if _entry_fade<=0.0:
			_entry_fade=-1.0
			curtain.color.a=0.0
	if _save_notice_timer>0.0:
		_save_notice_timer=maxf(0.0,_save_notice_timer-dt)
		if _save_notice_timer>0.0 and hint.text=="":
			hint.text=_save_notice
	if _entry_phase==EntryPhase.LIVE:
		save_bridge.tick_autosave(self)

func _unhandled_key_input(e):
	if _entry_phase in [EntryPhase.STAGED_BUILD, EntryPhase.GPU_WARMUP, EntryPhase.EXTRA_DELAY, EntryPhase.AMBIENCE_LEAD]:
		if e.pressed:
			get_viewport().set_input_as_handled()
		return
	if _entry_phase==EntryPhase.VISUAL_REVEAL and _reveal_t<ENTRY_VISUAL_REVEAL_DUR*0.30:
		if e.pressed:
			get_viewport().set_input_as_handled()
		return
	if e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		if not auto_test and not travel.visible and not pause_menu.visible:
			var in_valley_map:bool=(spur.mode==spur.GROVE and is_instance_valid(spur.valley) and spur.valley.map)
			var in_watch_reel:bool=watch_rewinding()
			if not in_valley_map and not in_watch_reel:
				get_viewport().set_input_as_handled()
				pause_menu.open_menu()
				return
	if spur.grove_input(e):return
	if e.pressed and not e.echo and e.keycode==KEY_E:
		if spur.mode==spur.ROAD and bedroom.interact():return
		if not spur.press(self):fork.want_pick=true

func watch_rewinding()->bool:
	return (bedroom.active and bedroom.reeling>=0.) or (spur.mode==spur.GROVE and is_instance_valid(spur.valley) and spur.valley.rewind.active)

func first_return():
	if morning.active:morning.stop(self)
	morning=preload("second_morning.gd").new()
	returned=true
	fork.hill.restore_blooms()
	travel.place(self,4580.,false)
	morning.start(self)
	morning_music.reset_for_travel(false)
	stranger.gait=0.
	stranger.brake_from=0.
	fork.last_mark=11420.
	fork.gait=0.
	reveal=Watch.REVEAL
	step(1./60.,0.,false)
	travel.snap=false
	cam.force_update_scroll()
	reset_physics_interpolation()
	var sm:=SaveStore.get_inst()
	if sm.is_formal_session():
		sm.record_first_watch_rewind()
		save_bridge.sync_trackers(self)
		save_bridge.save_current(self,"first_return")

func step(dt,axis,jump):
	if bedroom.active:
		morning_music.indoors(dt)
		bedroom.tick(dt,axis)
		return
	time+=dt
	var audio_bridge:=TitleAudioBridge.peek_inst()
	var valley_owns_bgm: bool = spur.mode==spur.GROVE and is_instance_valid(spur.valley) and spur.valley.valley_music_active()
	if valley_owns_bgm:
		morning_music.yield_to_valley(dt)
	elif audio_bridge==null or not audio_bridge.should_hold_gameplay_bgm():
		morning_music.advance(dt,time,furthest,fork.departed,morning)
	var music_presence: float = morning_music.presence()
	if valley_owns_bgm and spur.valley.music!=null:
		music_presence=maxf(music_presence,spur.valley.music.presence())
	foot.volume_db=-20.0-4.0*music_presence
	if spur.mode!=spur.GROVE and hero.position.x>12800.:
		spur.terrain.herbs.stir(time,hero.position,dt)
	if spur.mode!=spur.ROAD:
		if morning.active and absf(axis)<=.48:axis/=1.2
		spur.step(self,dt,axis,jump)
		return
	if morning.active:
		stranger.stream(self)
		axis=morning.steer(self,dt,axis)
	else:
		axis=stranger.pace(self,axis,dt)
		axis=fork.pace(self,axis,dt)
	var exit=smoothstep(1.1,2.17,time)
	room.swing(clampf((time-.55)/1.1,0.,1.)*(1.-clampf((time-2.4)/1.25,0.,1.)))
	if (hero.position.x>=END and axis>0) or (hero.position.x<=-150 and axis<0):
		axis=0.
		hero.velocity.x=0.
	var block_jump=(morning.locked() or fork.hill.gather>=0) if morning.active else fork.locked(self)
	hero.perform(dt,axis if time>=2.3 else (.36 if time>1.38 else 0.),jump and time>=2.3 and not block_jump)
	hero.position.x=clampf(hero.position.x,-150,END)
	var x=hero.position.x
	furthest=maxf(x,furthest)
	hero.modulate=Color("584439").lerp(Color.WHITE,exit)
	hero.modulate.a=smoothstep(1.08,1.44,time)
	for item in hero._dagger_sprites:item.hide()
	if time<=2.17+dt:
		hero.rig_root.position=rig_home-Vector2(0,65.*(1.-exit)/hero.scale.y)
	var alert=smoothstep(7990.,8310.,x)*(1.-smoothstep(8500.,8880.,x))
	carry.caution=lerpf(carry.caution,alert,1.-exp(-dt*6.))
	if morning.active:morning.gesture(self,dt)
	else:
		carry.pose(hero,basket,dt,time)
		if stranger.done:fork.gesture(self,dt)
	basket.move_contents(hero,dt,carry.phase)
	shade.position=hero.position-Vector2(0,65.*(1.-exit))
	shade.visible=hero.is_on_floor() and time>1.35
	if hero.is_on_floor():
		stride+=absf(hero.velocity.x)*dt
		if stride>94:
			stride=0.
			foot.pitch_scale=randf_range(.84,1.13)
			if fork.flight<0. or x<14300. or x>18630.:foot.play()
	var wide=smoothstep(3020,4670,x)*(1.-smoothstep(6110,7510,x))
	cam.zoom=Vector2.ONE*lerpf(.93,lerpf(1.26,.93,wide),smoothstep(1.5,4.8,time))
	var cottage_view=1.-smoothstep(1350.,2460.,x)
	cam.zoom*=1.-cottage_view*.10
	var woods=smoothstep(7120.,8080.,x)
	var close=smoothstep(10880.,11400.,x)*(1.-smoothstep(11440.,12060.,x))
	var lead=lerpf(185.+wide*88.,-95.,smoothstep(8050.,9010.,x))+220.*smoothstep(11440.,12060.,x)
	var target=Vector2(x+lead,floor_at(x)-224.+cottage_view*76.-wide*44.+minf(0.,hero.position.y-floor_at(x))*.24-woods*45.+close*81.)
	cam.zoom=Vector2.ONE*(cam.zoom.x+close*.47)
	if morning.active:
		cam.zoom=Vector2.ONE*.93
		target=morning.frame(self,target)
	elif x>12000.:target=fork.frame(self,target)
	target=crossing.frame(self,target)
	cam.position=cam.position.lerp(Vector2(91,-388).lerp(target,smoothstep(1.35,3.95,time)),1. if travel.snap else 1.-exp(-dt*4.))
	sky.position=cam.position
	sky.update_view(cam.position.x,cam.position.y,dt)
	stranger.update(self,dt)
	fork.hill.wind(self,dt)
	room.follow(cam.position.x)
	if cam.position.x<2100.:room.garden.material.set_shader_parameter("seconds",time)
	for mat in yard_materials:mat.set_shader_parameter("seconds",time)
	for leaves in trees:
		var crown=leaves.get_parent()
		if absf(crown.global_position.x-cam.position.x)>1700.:continue
		crown.material.set_shader_parameter("seconds",time)
		leaves.wind(time)
	flowers.stir(time,hero.position,dt)
	if not _entry_curtain_handled and _entry_fade<0.0:
		curtain.color.a=1.-smoothstep(.08,1.22,time)
	if morning.active:morning.captions(self,dt)
	else:
		cue_age+=dt
		if cue+1<STORY.size():
			var next=STORY[cue+1]
			var reached=(furthest if cue<9 else x)>=next[0]
			if cue==16:reached=reached and stranger.sniff>=1.
			if time>=next[1] and reached and (cue<0 or cue_age>=STORY[cue+1][1]-STORY[cue][1]):
				cue+=1
				cue_age=0.
				captions.text=next[2]
		var duration=STORY[cue+1][1]-STORY[cue][1] if cue>=0 and cue+1<STORY.size() else 2.8
		captions.modulate.a=smoothstep(0.,.23,cue_age)*(1.-smoothstep(duration-.32,duration,cue_age))
		hint.text="A / D  移动     Shift  慢走     空格  跳跃" if time>3.8 and x<460 else ""
		if stranger.done:fork.captions(self,dt)
		spur.display(self)
	crossing.light(self)
	gate.advance(self,dt)
	if hero.position.x>=END-44. and hero.is_on_floor():hint.text="E  推门"
	if reveal>0.:
		reveal=maxf(0.,reveal-dt)
		curtain.color=Watch.dawn_color(reveal)
		if reveal<=0.:curtain.color=Color(Color("161617"),0.)

