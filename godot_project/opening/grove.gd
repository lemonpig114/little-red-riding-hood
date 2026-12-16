extends Node2D
# Register the three painted planes to the old meadow at the same camera pivot.
const SPEED = [Vector2(.42,.11),Vector2(.68,.22),Vector2(.86,.39)]
var planes:Array[Sprite2D]=[]

func _ready():
	for i in 3:
		var plane=Sprite2D.new()
		plane.centered=false
		plane.texture=load("res://opening/art/grove%d.png"%i)
		plane.scale=Vector2.ONE*2.
		add_child(plane)
		planes.append(plane)
	update_view(0.,-240.)

func update_view(cx:float,cy:float):
	visible=cx>6320.
	if not visible:return
	modulate.a=smoothstep(6320.,7550.,cx)
	for i in planes.size():
		planes[i].position=Vector2(6610,-1310)+Vector2((1.-SPEED[i].x)*(cx-8200.),(1.-SPEED[i].y)*(cy+240.))

