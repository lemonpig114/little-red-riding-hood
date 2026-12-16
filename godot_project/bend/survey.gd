extends SceneTree
var s=preload("res://bend/crossing.tscn").instantiate()
var tick=0
const LIST=[-14,-6,0,8,15,19,0.,1.,2.,3.,4.5,7.8,11.,14.,17.,21.,24.,27.,31.,35.,39.,42.,44.,0.]
func _initialize():
	init.call_deferred()
func init():
	root.add_child(s)
	s.set_physics_process(false)
func _process(dt):
	if not s.is_inside_tree():return false
	var j=int(tick/4)
	if j>=LIST.size():quit();return false
	var t=LIST[j]
	var side=j>=6 and j<23
	s.overview=j==23
	s.clock=12
	s.chase=0. if j<2 else 6.
	s.cut=4. if j>=12 else -1.
	s.path.switch(side,t)
	s.path.girl.village_pose(-1.,10.)
	s.refresh(0.)
	tick+=1
	if tick%4==0:save(j)
	return false
func save(j):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/bend/%02d.png"%j))
