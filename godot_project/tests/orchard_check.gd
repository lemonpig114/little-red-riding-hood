extends SceneTree
var scene=preload("res://orchard/orchard.tscn").instantiate()
var failures=0

func _initialize():
	run.call_deferred()

func step(n):
	for i in n:await physics_frame

func walk(d):
	for k in ["move_left","move_right"]:Input.action_release(k)
	if d!=0:Input.action_press("move_left" if d<0 else "move_right")

func jump():
	scene.buffer=.115

func check(ok,label):
	print(label," ",scene.player.position," ",ok)
	if not ok:failures+=1

func run():
	root.add_child(scene)
	scene.hud.visible=false
	for i in [2,1,0]:
		scene.change(i)
		await step(65)
	await step(10)
	check(scene.player.is_on_floor(),"spawn")
	walk(1)
	await step(26)
	jump()
	await step(85)
	check(scene.player.position.y>1000,"short jump drops")
	await step(31)
	walk(0)
	await step(15)
	check(scene.thread,"silver")
	for i in [1,2,0]:
		scene.change(i)
		await step(43)
	check(scene.thread,"preserve")
	walk(-1)
	await step(52)
	walk(0)
	await step(12)
	check(scene.player.position.x>1290 and scene.player.position.x<1420,"launch")
	jump()
	await step(24)
	jump()
	await step(6)
	walk(-1)
	await step(24)
	walk(0)
	await step(28)
	check(abs(scene.player.position.y-880)<2,"island")
	jump()
	await step(24)
	jump()
	walk(-1)
	await step(46)
	walk(0)
	await step(19)
	check(abs(scene.player.position.y-620)<2,"return")
	walk(1)
	await step(14)
	jump()
	await step(24)
	jump()
	await step(98)
	check(scene.won,"cross")
	await step(75)
	scene.reset()
	check(not scene.thread and not scene.won,"reset")
	quit(1 if failures else 0)

