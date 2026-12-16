extends SceneTree

func _initialize():
	if "survey" not in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func snap(label):
	await process_frame
	await RenderingServer.frame_post_draw
	var dir=ProjectSettings.globalize_path("res://").path_join("../exports/valley/")
	DirAccess.make_dir_recursive_absolute(dir)
	var err=root.get_texture().get_image().save_png(dir+label+".png")
	assert(err==OK)

func run():
	var stage=Node2D.new()
	root.add_child(stage)
	RenderingServer.set_default_clear_color(Color("e0d8ca"))
	var hero=preload("res://scenes/player.tscn").instantiate()
	hero.set_script(preload("player.gd"))
	stage.add_child(hero)
	hero.position=Vector2(450,878)
	hero.scale=Vector2.ONE*2.18
	var wolf=Sprite2D.new()
	wolf.texture=load("res://valley/wolf/turn11.png")
	wolf.position=Vector2(1215,518)
	wolf.scale=Vector2.ONE*1.78
	stage.add_child(wolf)
	for pair in [[460,184],[1215,509]]:
		var shadow=Polygon2D.new()
		var pts=PackedVector2Array()
		for i in 64:pts.append(Vector2(pair[0],866)+Vector2(pair[1],16)*Vector2.from_angle(i*TAU/64))
		shadow.polygon=pts
		shadow.color=Color(.18,.1,.15,.16)
		shadow.z_index=-1
		stage.add_child(shadow)
	await snap("wolf_before")
	wolf.material=preload("wolf.tres")
	await snap("wolf_after")
	stage.queue_free()
	await process_frame
	var game=preload("valley.tscn").instantiate()
	root.add_child(game)
	game.load_room(5)
	game.hero.position=Vector2(1830,0)
	game.camera.position=Vector2(2210,-317)
	game.camera.zoom=Vector2.ONE*1.04
	game.ui.visible=false
	game.shade=0.
	for i in 12:
		game.wolf.texture=game.frames[i]
		await process_frame
	await snap("wolf_forest")
	game.wolf.modulate.a=0.
	await RenderingServer.frame_post_draw
	var faded=root.get_texture().get_image()
	game.wolf.hide()
	await RenderingServer.frame_post_draw
	assert(faded.get_data()==root.get_texture().get_image().get_data())
	print("Fade OK")
	game.wolf.show()
	game.wolf.modulate.a=1.
	game.wolf.material=null
	await snap("wolf_forest_before")
	quit()
