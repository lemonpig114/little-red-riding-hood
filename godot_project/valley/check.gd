extends SceneTree
var s=preload("valley.tscn").instantiate()
var errors=[]
func _initialize():
	if "test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func verify(ok,label):
	print(label," ",ok," ",s.hero.position)
	if not ok:errors.append(label)

func tick(axis=0,jump=false,down=false,attack=false):
	await physics_frame
	s.step(1./60,axis,jump,false,false,attack,attack,false,down)

func walk(x):
	for i in 800:
		if s.hero.position.x>=x:break
		await tick(1)
	for i in 30:await tick()

func enter(id):
	s.action(true)
	for i in 40:await tick()
	verify(s.room==id,"enter "+str(id))

func run():
	root.add_child(s)
	for id in 60:
		s.load_room(id)
		if s.exits.size()!=s.A.neighbors(id).size():errors.append(id)
		await tick()
	s.load_room(0)
	s.hero.position=s.point(s.Portal.THORN-165)
	for i in 65:await tick(0,false,false,i==10)
	verify(s.state.cut,"cut")
	s.load_room(5,4)
	await walk(1880)
	verify(abs(s.hero.position.y)<5,"log")
	await tick(1,true,true)
	await walk(3175)
	verify(s.hero.position.y>900,"drop")
	await enter(41)
	await walk(4950)
	await enter(26)
	await walk(2540)
	verify(s.A.lock(26,34,s.state)!="","locked")
	for id in [17,29]:
		s.state.dry=false
		s.load_room(id)
		s.hero.position=s.props["开闸退水"]
		s.action(true)
		verify(s.A.lock(26,34,s.state)=="","gate "+str(id))
	s.load_room(5,4)
	for x in [2300,3290,4260]:
		while s.hero.position.x<x and s.time<85:await tick(1)
		await tick(1,true)
		for i in 52:await tick(1)
		verify(s.hero.position.y<120,"upper "+str(x))
	s.load_room(41,5)
	for x in [402,853,1540]:
		while s.hero.position.x<x and s.time<100:await tick(1)
		await tick(1,true)
		for i in 40:await tick(1)
		print("at ",s.hero.position)
	await walk(1930)
	for i in 32:await tick()
	print(s.stones[0])
	verify(s.hero.position.y>-410 and s.hero.position.y<-245,"sinking")
	print("errors ",errors)
	quit(int(not errors.is_empty()))
