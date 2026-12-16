extends SubViewport

const Cue=preload("res://silver_stitch/fable/guide.gd")
const Player=preload("res://scenes/player.tscn")
const Performer=preload("res://silver_stitch/fable/actor.gd")
const START=-6.98
const STOP_X=Cue.MARK+34.*Cue.UNIT
var girl:Performer
var stop_bar:StaticBody2D
var actors=Node2D.new()

func _ready()->void:
	size=Cue.PORT
	world_2d=World2D.new()
	transparent_bg=true
	disable_3d=true
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(actors)
	for i in range(1,Cue.PROFILE.size()):
		var a:Vector2=Cue.PROFILE[i-1]
		var b:Vector2=Cue.PROFILE[i]
		segment(a,b)
	segment(Vector2(-7.63,6),Vector2(-7.63,.41))
	segment(Vector2(6.17,.46),Vector2(6.17,6))
	stop_bar=segment(Vector2(STOP_X,0),Vector2(STOP_X,6))
	reset()

func segment(a:Vector2,b:Vector2)->StaticBody2D:
	var block=StaticBody2D.new()
	var shape=CollisionShape2D.new()
	shape.shape=SegmentShape2D.new()
	shape.shape.a=a*Vector2(1,-1)/Cue.UNIT
	shape.shape.b=b*Vector2(1,-1)/Cue.UNIT
	block.add_child(shape)
	add_child(block)
	return block

func reset()->void:
	for obj in actors.get_children():
		actors.remove_child(obj)
		obj.queue_free()
	stop_bar.collision_layer=1
	girl=create_performer()
	girl.position=Vector2(START,-Cue.ground(START))/Cue.UNIT
	actors.add_child(girl)
	track()

func create_performer()->Performer:
	var body=Player.instantiate()
	body.set_script(Performer)
	return body

func track()->void:
	canvas_transform=Transform2D(Vector2.RIGHT*Cue.RASTER,Vector2.DOWN*Cue.RASTER,
			Cue.ANCHOR-girl.position*Cue.RASTER)

func feet()->Vector3:
	return Vector3(girl.position.x,-girl.position.y,0)*Cue.UNIT

func unlock()->void:
	stop_bar.collision_layer=0
