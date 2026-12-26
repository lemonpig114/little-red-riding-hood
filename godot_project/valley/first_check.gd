extends SceneTree
func _initialize():
	if "test" not in OS.get_cmdline_user_args():quit(1);return
	run.call_deferred()
var s=preload("valley.tscn").instantiate()
func run():
	root.add_child(s)
	var original=s.hero
	var failed=false
	for tree in [s.portal.OAK,s.portal.ELM]:
		var pixels=tree.get_image()
		var bounds=pixels.get_used_rect()
		if bounds.position.x<2 or bounds.end.x>pixels.get_width()-2:
			push_error("Cropped tree silhouette: "+tree.resource_path)
			failed=true
	for route in [[1750,2110,3500],[2820,3330,3760]]:
		s.load_room(0)
		s.hp=s.max_hp()
		original=s.hero
		var shots=[830,1560,2090,2180,2410,2650,2840,3200,3490,3690,4290,5540]
		var landings=[s.portal.buttress,s.portal.branch] if route[0]==1750 else [133,-45]
		var peak=0.
		var jump=0
		var back=false
		var cross=false
		for i in 1500:
			await physics_frame
			var x=s.hero.position.x
			peak=maxf(peak,s.portal.bend)
			if s.portal.weighted and s.hero.is_on_floor() and absf(s.hero.position.y-s.portal.height_at(s.portal.Profile.LIMB,x,s.portal.bend))>3:
				push_error("Hero separated from loaded branch")
				failed=true
			if not back and s.hero.is_on_floor() and not landings.is_empty():
				if (s.portal.support(s.hero)==landings.front() if route[0]==1750 else absf(s.hero.position.y-landings.front())<3):
					landings.pop_front()
			var attack=not s.state.cut and x>1340
			var leap=not back and jump<3 and x>=route[jump] and s.hero.is_on_floor()
			if leap:jump+=1
			s.step(1./60,-1 if back else (0 if attack else 1),leap,false,false,attack,false,false)
			if leap:print(route," jumped ",s.hero.position)
			if s.room==1:cross=true
			if x>6100:back=true
			if back and x<3760:break
			if not shots.is_empty() and x>shots.front() and DisplayServer.get_name()!="headless":
				var file=str(route[0])+"_"+str(shots.pop_front())
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../exports/valley/"+file+".png"))
		print(route," ",s.hero.position," crossed ",cross," returned ",back and s.room==0)
		print("Branch travel ",peak," residual ",s.portal.bend)
		if (route[0]==1750 and peak<8.) or peak>24. or absf(s.portal.bend)>.1:failed=true
		if not landings.is_empty():
			push_error("Missed ledges: "+str(landings))
			failed=true
		if not cross or not back or s.room!=0 or original!=s.hero:failed=true
	if not await check_wood():failed=true
	quit(int(failed))

func check_wood():
	s.load_room(0)
	var tree=s.portal
	var h=s.hero
	h.position=Vector2(3350,-600)
	for i in 95:
		await physics_frame
		s.step(1./60,0,false,false,false,false,false,false)
	if tree.support(h)!=tree.branch or tree.bend<9.:
		push_error("Could not rest on tip "+str(h.position))
		return false
	for i in 160:
		await physics_frame
		s.step(1./60,-1,false,false,false,false,false,false)
		if not h.is_on_floor():
			push_error("Lost contact on return "+str(h.position))
			return false
		if h.position.x<2230:break
	if h.position.x>=2230:return false
	for i in 70:
		await physics_frame
		s.step(1./60,0,false,false,false,false,false,false)
	print("Left fork rest ",h.position)
	if tree.support(h)!=tree.branch:return false
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../exports/valley/left_fork.png"))
	for i in 40:
		await physics_frame
		s.step(1./60,0,i==0,false,false,false,false,false,true)
	print("Intentional drop ",h.position)
	return tree.support(h)==tree.buttress

