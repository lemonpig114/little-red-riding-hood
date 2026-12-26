extends SceneTree

# --path godot_project --fixed-fps 60 --write-movie ../exports/valley/hurt/take.avi
# --script ../tools/hurt_preview.gd -- survey movie --save-root=user://hurt_preview/
# Omit "movie" and --write-movie to draw only the selected review frames.
const DT:=1./60.
const JUMP:=288
const CAST:=JUMP+23
const SHOT=preload("res://valley/crow_shot.gd")
var options=OS.get_cmdline_user_args()
var lift:=0.

func _initialize():
	var isolated=false
	for arg in options:
		if arg.begins_with("--save-root=") and not arg.trim_prefix("--save-root=").strip_edges().is_empty():
			isolated=true
	if "survey" not in options or not isolated:
		push_error("Use -- survey [movie] --save-root=user://hurt_preview/")
		quit(2)
		return
	run.call_deferred()

func launch(v,steel:bool,drop:float):
	# Start outside the frame. The game's swept collision and local time
	# determine the hit frame, including the slowed shot during Q.
	var target=v.hero.position+Vector2.UP*153.
	var shot=SHOT.new()
	v.world.add_child(shot)
	shot.launch(v,target+Vector2(930.,-drop),target,steel)

func frame_hero(v):
	# Leave horizontal tracking and camera shake intact. Keep some deck
	# in view on landing and leave room over the airborne watch.
	var floor_y:float=v.Portal.DECK_Y
	lift=lerpf(lift,clampf(floor_y-v.hero.position.y,0.,365.),1.-exp(-14.*DT))
	v.camera.position.y=floor_y-222.-lift*.64
	v.camera.force_update_scroll()
	var center=v.camera.position+v.camera.offset
	var view=v.get_viewport_rect().size/v.camera.zoom
	v.paper.set_shader_parameter("sun_view",Vector4(center.x,center.y,view.x,view.y))

func run():
	var movie="movie" in options
	var out=ProjectSettings.globalize_path("res://../exports/valley/hurt/")
	DirAccess.make_dir_recursive_absolute(out)
	assert(not root.get_node("GameSettings").low_quality)
	var s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,0,-1,Vector2(2360,-3),1)
	s.curtain.hide()
	var v=s.spur.valley
	v.state.cleared.append(1)
	v.load_room(1,0)
	v.hero.position=Vector2(4910.,v.Portal.DECK_Y-2.)
	v.hero._set_facing(1)
	v.inv=0.
	v.show_time=0.
	v.hp=4
	v.winding.charge=100
	v._update_daylight(0.,true)
	v.camera.zoom=Vector2.ONE*1.42
	v.follow(1.)
	frame_hero(v)
	v.camera.reset_smoothing()
	for warm in 5:await physics_frame
	print("Hurt preview, high quality, ",root.size,", 60 Hz, ground feather, steel, air Q break")
	var hits:Array[int]=[]
	var last_hit:=-1000
	for i in 498:
		if i==24:launch(v,false,248.)
		if i==192:
			assert(v.hp==3 and v.inv<=0.)
			launch(v,true,312.)
		if i==CAST or i==CAST+1:
			var e=InputEventKey.new()
			e.keycode=KEY_Q
			e.physical_keycode=KEY_Q
			e.pressed=i==CAST
			s.spur.grove_input(e)
			assert(v.winding.active and v.winding.airborne and v.hp==2)
		if i==CAST+27:
			assert(v.winding.airborne and v.inv<=0.)
			launch(v,true,130.)
		var before:int=v.hp
		s.step(DT,0.,i==JUMP)
		frame_hero(v)
		if before!=v.hp:
			last_hit=i
			hits.append(i)
			print("Hit ",hits.size()," at step ",i,", t=",i*DT,", hp=",v.hp,", spring=",v.winding.charge,", position=",v.hero.position)
			assert(v.hp==4-hits.size() and v.winding.charge==100)
			if hits.size()==3:
				var elapsed=(i-CAST+1)*DT
				print("Air Q interrupted at ",elapsed," s, light=",v.daylight_loss)
				assert(elapsed>=.85 and elapsed<=1. and not v.winding.active and not v.mend.strike)
		var sample=i in [63,207,CAST+48,497] or i-last_hit in [0,2,5,8,12,17,23,31,44,66,96]
		if movie or sample:
			await physics_frame
			if not movie:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(out+"hurt_%03d.jpg"%i,.97)
	assert(hits.size()==3 and v.hp==1 and v.winding.charge==100)
	assert(not v.winding.active and v.hero.is_on_floor() and is_equal_approx(v.daylight_loss,.75))
	print("PASS feather, steel and air Q break at ",hits,", hp=",v.hp,", spring=",v.winding.charge)
	unload_current_scene()
	for i in 4:await process_frame
	quit()
