extends "res://silver_stitch/fable/walkway.gd"
# Metres, y up. The model and physics share these edges.
const UPPER=[Vector2(-24,4.4),Vector2(-18,4.4),Vector2(-15,5.1),Vector2(-10,5.1)]
const EAST=[Vector2(5,5.1),Vector2(8,5.1),Vector2(12,5.95),Vector2(19,5.95)]
const LOW=[Vector2(-10,0),Vector2(3,0),Vector2(6,-.85),Vector2(10,-.85),Vector2(12,-.25),Vector2(19,-.25)]
# x start, x end, surface, collision bit. A ladder of roots below the west span.
const SHELVES=[[-10.,-5.,5.1,2],[-9.8,-7.25,3.4,4],[-7.4,-4.2,1.7,8],
	[-16.,-13.6,6.6,16],[-13.2,-10.5,8.,32],[-21.,-16.4,7.5,64],
	[6.4,8.8,6.75,128],[9.,11.7,8.18,256],[10.4,13.6,1.2,512],[14.,17.,2.6,1024]]
const MASK=2047
var ignored=0
var release_y=0.

func _ready():
	size=Cue.PORT
	world_2d=World2D.new()
	transparent_bg=true
	disable_3d=true
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(actors)
	for row in [UPPER,EAST,LOW]:
		for j in range(1,row.size()):segment(row[j-1],row[j])
	segment(Vector2(-5,5.1),Vector2(5,5.1))
	for a in SHELVES:
		var body=StaticBody2D.new()
		var shape=CollisionShape2D.new()
		shape.shape=RectangleShape2D.new()
		shape.shape.size=Vector2(a[1]-a[0],.12)/Cue.UNIT
		shape.position=Vector2((a[0]+a[1])*.5,.06-a[2])/Cue.UNIT
		shape.one_way_collision=true
		body.collision_layer=a[3]
		body.add_child(shape)
		add_child(body)
	for w in [[-22,4,14],[17,-1,14],[-10,-1,4.98]]:
		segment(Vector2(w[0],w[1]),Vector2(w[0],w[2]))
	stop_bar=segment(Vector2(STOP_X,0),Vector2(STOP_X,4.96))
	reset()

func reset():
	super()
	girl.position=Vector2(-20,-4.4)/Cue.UNIT
	girl.collision_mask=MASK
	ignored=0
	track()

func ledge():
	var p=feet()
	for a in SHELVES:
		if p.x>a[0]+.07 and p.x<a[1]-.07 and absf(p.y-a[2])<.05:return a[3]
	return 0

func step(dt,axis,jump,release,down,strike):
	var bit=ledge()
	if down and jump and bit and girl.is_on_floor():
		ignored=bit
		release_y=feet().y-.21
		girl.collision_mask=MASK ^ bit
		girl.position.y+=8
		girl.velocity.y=94
		jump=false
	if ignored and (feet().y<release_y or girl.is_on_floor() and feet().y>release_y+.25):
		girl.collision_mask=MASK
		ignored=0
	girl.perform(dt,axis,jump,release,false,strike,false)
	track()
