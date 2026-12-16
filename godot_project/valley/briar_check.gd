extends SceneTree

var s=preload("valley.tscn").instantiate()
var failed=false
func _initialize():
	if "test" not in OS.get_cmdline_user_args():quit(1);return
	run.call_deferred()

func snap(label):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../exports/valley/briar_"+label+".png"))

func run():
	root.add_child(s)
	for dash in [false,true]:
		s.state.cut=false
		s.load_room(0)
		s.guard=true
		var health=s.hp
		var touch=-1
		var push=0.
		var strike=-1
		var last_x=0.
		var hurt=false
		var wall=s.mobs[0].wall
		for frame in 320:
			await physics_frame
			var x=s.hero.position.x
			var charge=dash and x>1210 and touch<0 and not s.hero._is_dashing
			var hit=touch>=0 and frame>touch+16 and x>1320 and strike<0
			if hit:strike=frame
			s.step(1./60,0 if hit else 1,false,false,charge,hit,false,false)
			if s.hp!=health or not s.guard:failed=true
			if not s.state.cut and s.hero.position.x>=s.Portal.THORN:failed=true
			if not dash and x>1070 and last_x<=1070:await snap("approach")
			last_x=x
			if touch<0 and s.thorn_stagger>0.:
				touch=frame
				hurt=s.splash>0. and s.hero.velocity.x<0. and s.hero.velocity.y<0.
				push=x
			if touch>=0 and frame==touch+10:
				push-=s.hero.position.x
				if not dash:await snap("bounce")
			if s.state.cut and s.hero.position.x>1900:
				if not dash:await snap("clear")
				break
		print("dash=",dash," touch=",touch," knockback=",push," strike=",strike," cut=",s.state.cut," hp=",s.hp," guard=",s.guard," x=",s.hero.position.x)
		if not hurt or push<40 or strike<0 or not s.state.cut or wall.collision_layer!=0 or s.hero.position.x<1900:failed=true
	s.state.cut=false
	s.load_room(0)
	var staggered=false
	var swung=false
	for frame in 210:
		await physics_frame
		var slash=not swung and s.hero.position.x>1340.
		if slash:swung=true
		s.step(1./60,1,false,false,false,slash,false,false)
		if s.thorn_stagger>0.:staggered=true
		if s.hero.position.x>1900:break
	print("Approach slash cut=",s.state.cut," stagger=",staggered," x=",s.hero.position.x)
	if not s.state.cut or staggered or s.hero.position.x<1900:failed=true
	quit(int(failed))
