extends SceneTree
const Cue=preload("res://silver_stitch/fable/guide.gd")
const Walkway=preload("res://silver_stitch/fable/walkway.gd")
var stage=Walkway.new()
var failure=0
var clips={}
var i=0
var contact=-1
var apex=0.

func _initialize()->void:
	setup.call_deferred()

func setup()->void:
	root.add_child(stage)
	print("Start ",stage.feet())

func expect(ok:bool,why:String)->void:
	if not ok:
		push_error(why)
		failure+=1

func _physics_process(dt:float)->bool:
	if not stage.is_inside_tree():return false
	var girl=stage.girl
	i+=1
	var xdir=1. if (i<198 or i>=298) else 0.
	girl.perform(dt,xdir,i==86,false,false,i==228,false)
	stage.track()
	clips[girl.anim_player.current_animation]=true
	if girl.first_contact and contact<0:contact=i
	apex=maxf(stage.feet().y,apex)
	if i<270:expect(stage.feet().x<Cue.MARK+.005,"wall bypass")
	if i==204:
		print("At gate ",stage.feet()," forearm ",girl.hand_point()," other ",girl.hand_point(false))
		expect(absf(stage.feet().x-Cue.MARK)<.009,"stop at gate")
	if i==270:
		print("clips ",clips," apex ",apex," contact ",contact)
		expect(contact>228 and contact<246,"first contact")
		expect(clips.has("run") and clips.has("fall") and clips.has("jump_rise") and clips.has("sword_slash_1"),"native animation clips")
		stage.unlock()
	if i==472:
		print("exit ",stage.feet()," total failures ",failure)
		expect(stage.feet().x>4.0 and stage.feet().y>.34,"path beyond gate")
		stage.queue_free()
		quit(int(failure>0))
	return false
