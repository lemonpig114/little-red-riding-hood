extends SceneTree
const Story=preload("res://silver_stitch/fable/story.tscn")
const Q=preload("res://silver_stitch/fable/guide.gd")
var s=Story.instantiate()
var n=0
var struck=false
var checked=false

func _initialize():
	setup.call_deferred()

func setup():
	root.add_child(s)
	s.set_physics_process(false)

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	s._input(e)

func fail(reason):
	push_error(reason)
	quit(1)

func _physics_process(dt):
	if not s.is_inside_tree():return false
	n+=1
	if n>7000:
		fail("timeout in phase " + str(s.phase))
		return false
	if not checked and s.phase==s.Beat.RECALL and s.at>1.:
		var t=s.at
		key(KEY_P)
		s.tick(dt,1.)
		if s.at!=t:fail("pause")
		key(KEY_P)
		key(KEY_TAB)
		if s.at!=Q.YEARS:fail("skip")
		key(KEY_R)
		if s.phase!=s.Beat.WOLF:fail("restart")
		checked=true
		s.at=Q.WOLF_END
	if s.phase==s.Beat.WAIT and s.at>1.:
		if s.contact>=0 or not s.walk.girl.holds_thread:fail("unprompted attack or missing prop")
		s.tick(dt,0.)
		key(KEY_J)
		struck=true
	s.tick(dt,1.,false,false,false,not struck)
	if s.contact<0 and (s.walk.feet().x>Q.MARK+.005 or s.walk.stop_bar.collision_layer==0):fail("early unlock")
	if s.contact>=0 and (not struck or not s.walk.girl.first_contact):fail("wrong hit")
	if s.crossing>1.:
		print("Crossed ",s.walk.feet()," at ",s.elapsed," clip ",s.walk.girl.last_attack_clip)
		if s.walk.girl.last_attack_clip!="sword_slash_1" or s.walk.feet().x<2.:
			fail("strike or release")
			return false
		key(KEY_R)
		if s.walk.stop_bar.collision_layer==0 or s.contact>=0.:fail("restart left gate open")
		else:
			print("PASS pause / skip / restart / fresh attack / strike / crossing")
			quit()
	return false
