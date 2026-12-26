extends CanvasLayer
# Test navigation only. Keep this session's flowers and branch progress.
const STOPS=[
	["家门口",0],["晾衣架",1120],["风车牧场",4580],
	["森林入口",7360],["灰狼初遇",8120],["停步嗅篮",11240],
	["远眺外婆家",13060],["断栏入口",14220],["旧石阶",14780],
	["第一朵花",14750],["花坡",16985],["白桦林",18580],
	["初见河水",19240],["西桥头",20530],["桥中央",21550],
	["东桥头",22450],["东岸林道",23650],["篱笆上的鸟",24320],
	["外婆家院前",25980],["外婆家门口",26900]]
const STAIRS=8
var held=false
var duration=0.
var pending=-1
var snap=false
var buttons=[]
var note=Label.new()
var loading=false

func style(fill,border):
	var box=StyleBoxFlat.new()
	box.bg_color=Color(fill)
	box.border_color=Color(border)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	return box

func _ready():
	layer=90
	process_mode=Node.PROCESS_MODE_ALWAYS
	hide()
	var dim=ColorRect.new()
	dim.color=Color("100e19a8")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center=CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel=PanelContainer.new()
	center.add_child(panel)
	var paper=style("31241ffb","d3ac71")
	for side in 4:paper.set_content_margin(side,34.)
	panel.add_theme_stylebox_override("panel",paper)
	var column=VBoxContainer.new()
	column.add_theme_constant_override("separation",18)
	panel.add_child(column)
	var title=Label.new()
	title.text="第一幕   /   快速移动"
	title.add_theme_font_size_override("font_size",39)
	title.modulate=Color("ffe3ae")
	column.add_child(title)
	var grid=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",12)
	column.add_child(grid)
	for i in STOPS.size()+1:
		var b=Button.new()
		b.custom_minimum_size=Vector2(254,76)
		b.text=STOPS[i][0] if i<STOPS.size() else "取消   Esc"
		b.add_theme_font_size_override("font_size",29)
		b.add_theme_stylebox_override("normal",style("483830" if i<STOPS.size() else "31241f","765944"))
		for state in ["hover","pressed","focus"]:
			b.add_theme_stylebox_override(state,style("93432f" if state!="focus" else "00000000","f4cf87"))
		b.pressed.connect(choose.bind(i))
		grid.add_child(b)
		buttons.append(b)
	var tools=HBoxContainer.new()
	column.add_child(tools)
	for item in [["电影光影","enabled"],["林间光束","shafts"]]:
		var toggle=CheckButton.new()
		toggle.text=item[0]
		toggle.add_theme_font_size_override("font_size",25)
		toggle.custom_minimum_size.x=226
		toggle.button_pressed=true
		toggle.toggled.connect(func(value):get_parent().daylight.set(item[1],value))
		tools.add_child(toggle)
	var label=Label.new()
	label.text="强度"
	label.add_theme_font_size_override("font_size",24)
	tools.add_child(label)
	var slider=HSlider.new()
	slider.min_value=.25
	slider.max_value=1.4
	slider.step=.05
	slider.value=1.
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value):get_parent().daylight.strength=value)
	tools.add_child(slider)
	note.add_theme_font_size_override("font_size",22)
	note.modulate=Color("edce9d")
	column.add_child(note)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		held=false
		duration=0.

func _input(e):
	if not e is InputEventKey:return
	if e.keycode==KEY_T or e.physical_keycode==KEY_T:
		get_viewport().set_input_as_handled()
		if e.echo:return
		held=e.pressed and not visible and not get_tree().paused and not get_parent().watch_rewinding()
		duration=0.
	elif visible and e.pressed and e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		choose(STOPS.size())

func _process(dt):
	if not held:return
	duration+=dt
	if duration<1.:return
	held=false
	if get_tree().paused or get_parent().watch_rewinding():return
	get_tree().paused=true
	show()
	var s=get_parent()
	var x=s.hero.position.x
	var closest=STAIRS if s.spur.mode!=s.spur.ROAD else 0
	if s.spur.mode==s.spur.ROAD:
		for i in STOPS.size():
			if i!=STAIRS and absf(STOPS[i][1]-x)<absf(STOPS[closest][1]-x):closest=i
	var sun=s.daylight.solar
	var minutes=roundi(sun.hour*60.)
	var altitude=rad_to_deg(asin(sun.world_to_sun.y))
	var bearing=wrapf(rad_to_deg(atan2(sun.world_to_sun.x,-sun.world_to_sun.z)),0.,360.)
	note.text="太阳时 %02d:%02d   ·   高度 %.1f°   ·   方位 %.1f°   ·   传送同步天色，保留鲜花"%[floori(minutes/60.),minutes%60,altitude,bearing]
	buttons[closest].grab_focus()

func choose(i):
	if loading or not visible:return
	if i<STOPS.size():
		# Developer quick-teleport MUST stay isolated and never pollute a player's formal save slot.
		SaveStore.get_inst().detach_for_dev_test()
		loading=true
		note.text="正在准备「"+STOPS[i][0]+"」…"
		var s=get_parent()
		var w=s.stranger
		var x=STOPS[i][1]
		# The usual walk prefetches the forest and animation plates over many seconds.
		# Let its existing loader finish while paused, only for stops that need them.
		if x>=6500 and x<14200:
			s.furthest=maxf(s.furthest,x)
			var start=Time.get_ticks_msec()
			while not w.queue.is_empty() or not w.pending.is_empty():
				w.stream(s,true)
				if not w.pending.is_empty() or Time.get_ticks_msec()-start>=12:
					await get_tree().process_frame
					start=Time.get_ticks_msec()
		pending=i
		loading=false
	hide()
	get_tree().paused=false

func arrive(s):
	snap=false
	if pending<0:return false
	var stairs=pending==STAIRS
	var x=float(STOPS[pending][1])
	pending=-1
	return place(s,x,stairs)

func place(s,x,stairs):
	snap=true
	var h=s.hero
	var f=s.fork
	var w=s.stranger
	if s.spur.mode==s.spur.GROVE:s.spur.close_grove(s)
	s.spur.mode=s.spur.STAIRS_WALK if stairs else s.spur.ROAD
	if f.hill.gather>=0:f.hill.touch(s,1.)
	f.hill.near=-1
	f.want_pick=false
	f.point=0.
	f.start_out=0.
	f.released=-1.
	f.voice=-1.
	f.pickup_pending=false
	f.departed=x>=14060.
	f.passed=f.departed
	f.flight=12. if f.departed else -1.
	f.line=f.LAST if f.departed else -1
	if not f.departed:
		while f.line<f.LAST and f.STORY[f.line+1][0]<x:f.line+=1
	f.age=8.
	w.wolf.hide()
	w.shadow.hide()
	w.shadow.modulate.a=1.
	w.done=x>w.STOP
	w.reset_walk(x)
	w.previous_x=f.wolf_x(x) if w.done else w.WAIT_X
	w.meeting=false
	w.sniffed=w.done
	w.sniff=2. if w.done else 0.
	w.performance=w.ACT.new()
	w.breath.actor=w.performance
	s.cue=-1
	while s.cue+1<s.STORY.size() and s.STORY[s.cue+1][0]<=x:s.cue+=1
	s.cue_age=10.
	s.time=s.STORY[s.cue][1]+.3
	s.furthest=x
	s.crossing.clock_x=-1.
	s.captions.text=""
	s.hint.text=""
	h.rig_root.position=s.rig_home
	h.scale=s.spur.carry_scale if stairs else s.spur.native_scale
	h.collision_mask=s.spur.WALK_LAYER if stairs else 1
	h.position=Vector2(x,(s.spur.height(x) if stairs else s.floor_at(x))-.1)
	h.velocity=Vector2.ZERO
	h._jump_buffer_timer=0.
	h._set_facing(1)
	s.carry.started=false
	s.basket.previous_y=0.
	s.flowers.trail=Vector2.INF
	f.hill.trail=Vector2.INF
	if stairs:
		s.cam.position=h.position+Vector2(185,-234)
		s.cam.zoom=Vector2.ONE*.82
		s.crossing.light(s)
	return true
