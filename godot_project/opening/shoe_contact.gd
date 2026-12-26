extends Node2D
# Each boot leaves a narrow contact on its own side of the stance.
var hero
func _process(_dt):
	if is_visible_in_tree():queue_redraw()

func _draw():
	if not is_instance_valid(hero) or not hero.is_visible_in_tree():return
	var facing=hero._facing
	var width=hero.scale.x/.71
	for foot in [hero.bone_foot1,hero.bone_foot2]:
		var p=to_local(foot.global_position)
		var contact=1.-smoothstep(9.*width,22.*width,-p.y)
		if contact<=0.:continue
		var a=Vector2(p.x-facing*4.*width,0.)
		var b=Vector2(p.x+facing*14.*width,0.)
		draw_line(a,b,Color(.17,.11,.14,.17*contact),5.*width,true)
		draw_line(a,b,Color(.11,.08,.12,.46*contact),2.3*width,true)
