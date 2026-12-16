extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var stage=preload("wolf_preview.tscn").instantiate()
	root.add_child(stage)
	stage.set_process(false)
	var w=stage.wolf
	var prev=INF
	var seen={}
	for f in 156:
		w.sample(f/24.,Vector2(902,768))
		assert(w.position.x<=prev+.001)
		assert(f<84 or absf(w.position.x-902)<.001)
		assert(w.material.shader!=null)
		seen[w.texture.resource_path]=true
		prev=w.position.x
	assert(seen.size()==54)
	var first=w.texture
	w.sample(155./24.+3.,Vector2(902,768))
	assert(first==w.texture)
	print("54 textures, 156 frames, approach and idle loop OK")
	quit()
