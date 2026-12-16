extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var stage=preload("listen_preview.tscn").instantiate()
	root.add_child(stage)
	stage.set_process(false)
	var wolf=stage.wolf
	var landing=Vector2(902,768)
	var seen={}
	for f in 180:
		stage.elapsed=maxf(0.,f/24.-.00000001)
		stage.show_pose()
		if f<84:
			var clip="stride%02d.png"%(f%24) if f<72 else "brake%02d.png"%(f-72)
			assert(wolf.texture.resource_path.ends_with(clip))
			continue
		var i=f-84
		assert(wolf.texture.resource_path.ends_with("talk%02d.png"%i))
		seen[i]=true
		assert(wolf.position.is_equal_approx(landing-Vector2(0,190.*1.28)))
		if i in [14,15,16,53,54]:
			assert(wolf.material.get_shader_parameter("gaze_shift")==Vector2.ZERO)
		else:
			var pixel:Vector2=wolf.material.get_shader_parameter("iris_center")
			assert(wolf.texture.get_image().get_pixelv(Vector2i(pixel)).a>.95)
	assert(seen.size()==96)
	for side in [-1,1]:
		wolf.perform(3.5,landing,Vector2(530+side*500,357),1.)
		assert(wolf.eyes.x*side>1.)
	assert(wolf.material!=preload("wolf.tres"))
	assert(preload("wolf.tres").get_shader_parameter("gaze_shift") in [null,Vector2.ZERO])
	print("OK 96 poses, blink masking, gaze in both directions, material isolation")
	quit()


