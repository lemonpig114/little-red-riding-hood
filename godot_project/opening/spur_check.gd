extends SceneTree
# Drive the original scene via movement actions and physical E/J. Game QA
# remains unarmed unless the explicit dawn-spur-blade developer flag is set.
var args=OS.get_cmdline_user_args()
var scene
var phase=0
var age=0.
var number=0
var proof={}
var errors=[]
var out=ProjectSettings.globalize_path("res://../exports/dawn/spur/")
var shot_names=["10_before","11_landing","12_sloped_turn","13_stairs","14_first_thorn","15_same_rail","16_room0_beyond","17_downslope","18_slope_return","19_seam_before","20_seam_after","21_low_slope"]
var movie=false
var qa=false
var master
var max_wolf_step=0.

func _initialize():
	run.call_deferred()

func check(x,msg):
	if not x and not msg in errors:
		errors.append(msg)
		push_error(msg)

func key(code,down):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func tap(code):
	key(code,true)
	await physics_frame
	key(code,false)

func walk(dir):
	if not dir>0:Input.action_release("move_right")
	elif not Input.is_action_pressed("move_right"):Input.action_press("move_right")
	if not dir<0:Input.action_release("move_left")
	elif not Input.is_action_pressed("move_left"):Input.action_press("move_left")

func still(id):
	if proof.has(id):return
	proof[id]=true
	if DisplayServer.get_name()=="headless":return
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(out+shot_names[id]+".jpg",.94)

func record():
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(out+("qa_descent/" if qa else "descent_polished/")+"%04d.jpg"%number,.87)
	number+=1

func advance():
	phase+=1
	age=0.

func run():
	qa="dawn-spur-blade" in args
	movie="film" in args and DisplayServer.get_name()!="headless"
	if movie:DirAccess.make_dir_recursive_absolute(out+("qa_descent/" if qa else "descent_polished/"))
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:await process_frame
	scene=current_scene
	master=scene.hero
	var route=scene.spur
	var story=scene.fork
	var wol=scene.stranger
	var px=0.
	var max_x=0.
	var same_caption=-1
	var return_x=0.
	var saw_land=false
	var saw_disappear=false
	var collision_frames=0
	var last_approach=0.
	var picked_at=0.
	var same_thorn=null
	var first_drop_low=-99999.
	var return_drop_high=99999.
	var foot_error=0.
	var error_at=Vector2.ZERO
	var grounded_descent=0
	for i in 15800:
		await physics_frame
		age+=1./60.
		var x=master.position.x
		var v=route.valley
		var h=v.hero if v else master
		var foot=h.position+route.P.ORIGIN if v else h.position
		if route.mode in [route.STAIRS_WALK,route.GROVE] and foot.x>14950. and foot.x<16265. and h.is_on_floor():
			var deviation=absf(foot.y-route.height(foot.x))
			if deviation>foot_error:foot_error=deviation;error_at=foot
			if phase<=2:first_drop_low=maxf(first_drop_low,foot.y);grounded_descent+=1
			if phase==3 and not qa:return_drop_high=minf(return_drop_high,foot.y)
		if story.flight>=0. and not story.departed:
			if px>0.:max_wolf_step=maxf(max_wolf_step,absf(wol.shadow.position.x-px))
			px=wol.shadow.position.x
		if story.flight>=0. and story.flight<.12:still(0)
		if story.flight>.8 and story.flight<1.25:
			saw_land=saw_land or absf(wol.shadow.position.y-route.height(story.LAND))<4.
			if story.flight>1.04:still(1)
		if story.flight>3.1 and story.flight<3.6:still(2)
		if story.departed:saw_disappear=not wol.wolf.visible and px>route.PASS_X-80.
		var roof_establishing=story.line==3 and story.age>=1.0 and story.age<2.65
		var uncut_leap_and_walk=story.line==story.LAST and story.age>=2.0 and (phase<=3 or (phase==4 and age<.32))
		if movie and i%2==0 and ((not qa and (roof_establishing or uncut_leap_and_walk)) or (qa and phase==3 and age>=.16)):
			record()
		match phase:
			0:
				walk(1 if x<14410. else 0)
				if story.departed:
					check(route.can_enter(scene),"the departure ends within reach of the actual broken rail")
					walk(0)
					same_caption=story.line
					tap(KEY_E)
					advance()
			1:
				walk(1)
				if not v and foot.x>14978.:still(9)
				if v and foot.x<15084.:still(10)
				if route.mode==route.STAIRS_WALK and x>14690.:
					check(master.is_on_floor() and absf(master.position.y-route.height(x))<6.,"real stair collision follows painted profile")
					still(3)
				if v and v.hero.position.x>-1150.:
					check(v.room==0 and v.get_script()==load("res://valley/valley.gd") and not v.state.cut,"real valley room zero with unopened thorn")
					check(absf(v.hero.move_speed-master.move_speed)<.01,"same travel speed")
					same_thorn=v.mobs[0]
					check(same_thorn.kind=="荆棘" and same_thorn.wall.collision_layer!=0,"existing actor and collision wall")
					advance()
			2:
				if v.hero.position.x>-654.:still(7)
				if foot.x>16032.:still(11)
				if qa:
					if v.hero.position.x>1060.:advance()
				else:
					max_x=maxf(max_x,v.hero.position.x)
					if age>3.4 and i%37==0:
						tap(KEY_J)
						tap(KEY_K)
						if age<5.:tap(KEY_SPACE)
					if v.hero.position.x>1100. and absf(v.hero.position.x-last_approach)<.12:
						collision_frames+=1
					last_approach=v.hero.position.x
					if collision_frames>82:
						check(not v.state.cut and same_thorn.hp==1 and v.hero.attack_count==0,"cannot cut through in normal Dawn")
						check(max_x<v.Portal.THORN and not v.hero._is_dashing,"collision blocks jumps and no first-visit dash")
						still(4)
						advance()
			3:
				if qa:
					x=v.hero.position.x
					if i%34==0 and not v.state.cut:tap(KEY_J)
					if v.state.cut and x>2180.:
						still(6)
						check(v.room==0 and v.portal!=null and v.exits.has(1) and v.hero.attack_count>0,"actual J removes same wall, existing valley room and bridge connection")
						print("QA reached valley side x=",x," room exits=",v.exits.keys()," sword=",v.hero.attack_count)
						break
				else:
					walk(-1)
					if v and v.hero.position.x< -650.:still(8)
					if route.mode==route.ROAD:
						walk(0)
						return_x=master.position.x
						check(absf(return_x-14278.)<32. and master.collision_mask==1,"return to same split and road layer")
						check(scene.fork.line==same_caption and scene.fork.departed and scene.hero==master,"no caption, wolf or actor reset")
						still(5)
						advance()
			4:
				walk(0)
				if age>.39 and route.can_enter(scene):
					if movie:print("End of published take, ",number," frames")
					tap(KEY_E)
					advance()
			5:
				walk(1)
				if v and route.visits==2 and v.hero.position.x>-850.:
					check(story.line==same_caption and story.departed and not v.state.cut,"repeat trip still locked, no replay")
					advance()
			6:
				walk(-1 if route.mode!=route.ROAD else 0)
				if route.mode==route.ROAD:
					advance()
			7:
				walk(1)
				if story.hill.near==0 and x>14707. and picked_at==0.:
					picked_at=x
					tap(KEY_E)
				if x>=scene.END-1.:
					check(story.hill.picked==1 and picked_at>14650. and story.voice>=0.,"return retains both the normal main road and E to pick")
					break
		if phase>0 and mode_invalid():check(false,"entire route stays in one Dawn scene")
	walk(0)
	check(saw_land and saw_disappear and max_wolf_step<13.5,"wolf moved all the way to actual passage without a positional snap")
	check(phase>=3 and route.visits>0,"followed through the actual route")
	if not qa:check(phase==7 and route.visits==2 and scene.hero.position.x>=scene.END-1.,"walk, wall, return, repeat, flower and road end")
	check(first_drop_low>315. and grounded_descent>120 and foot_error<8.,"walked the real descent at least 470 units below the visible stair crest")
	if not qa:check(return_drop_high<5. and route.seams.size()==4,"walked back up the same continuous slope twice")
	for seam in route.seams:
		check(seam[0].distance_to(seam[1])<.03 and seam[2].distance_to(seam[3])<.03,"viewport handover preserves world foot and camera")
	print("Slope y=",first_drop_low," back y=",return_drop_high," grounded frames=",grounded_descent," contact error=",foot_error," at=",error_at," seams=",route.seams)
	print("Result ",args," phase=",phase," visits=",route.visits," road=",scene.hero.position," first stop x=",max_x,
		" return=",return_x," wolf landed=",saw_land," disappeared behind root=",saw_disappear,
		" peak step=",max_wolf_step," frames=",number," errors=",errors)
	scene.birds.stop()
	scene.foot.stop()
	unload_current_scene()
	for j in 3:await process_frame
	quit(0 if errors.is_empty() else 1)

func mode_invalid():
	return scene!=current_scene
