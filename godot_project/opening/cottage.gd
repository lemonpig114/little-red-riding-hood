extends Node2D

# Same projection as cottage_volume.py: 100 px/m, 18 degrees right, 8 above.
const WIDTH=1800
const HEIGHT=1200
const PIVOT=Vector2(-900,-1022)
var frames:Array[Texture2D]=[]
var panel=Sprite2D.new()
var gleam=ShaderMaterial.new()
var garden=preload("wind_grid.gd").new()

func projected(point:Vector3)->Vector2:
	var a=deg_to_rad(18.)
	var b=deg_to_rad(8.)
	var right=Vector3(cos(a),sin(a),0.)
	var up=Vector3(-sin(a)*sin(b),cos(a)*sin(b),cos(b))
	var d=point-Vector3(0,0,3.5)
	return PIVOT+Vector2(WIDTH,HEIGHT)*.5+Vector2(right.dot(d),-up.dot(d))*100.

func glazing(anchor:Vector3,span:Vector3,width:float):
	# Split the reflection at the physical mullions, leave the sill in shadow.
	for side in [-1.,1.]:
		for band in [Vector2(1.57,2.375),Vector2(2.465,2.96)]:
			var glass=Polygon2D.new()
			var points=PackedVector2Array()
			for p in [Vector2(.055,band.x),Vector2(width*.5-.15,band.x),Vector2(width*.5-.15,band.y),Vector2(.055,band.y)]:
				points.append(projected(anchor+span*p.x*side+Vector3(0,0,p.y)))
			glass.polygon=points
			glass.uv=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
			glass.material=gleam
			add_child(glass)

func _ready():
	var facade=Sprite2D.new()
	facade.texture=preload("art/cottage.png")
	facade.position=PIVOT
	facade.centered=false
	add_child(facade)
	# The changing strip includes the hinge, the interior and their cast shadows.
	for i in range(1,17):
		frames.append(load("res://opening/art/swing%02d.png"%i))
	panel.centered=false
	panel.position=PIVOT+Vector2(780,640)
	panel.hide()
	add_child(panel)
	gleam.shader=preload("casement.gdshader")
	for side in [-1.,1.]:
		glazing(Vector3(side*3.65,.11,0),Vector3.RIGHT,1.58)
	# Clip the oblique highlight to the visible aperture at the outer reveal.
	glazing(Vector3(6.01,2.8,0),Vector3(0,1,0),1.40)
	garden.setup(preload("art/house_greens.png"),PIVOT,Rect2(300,580,1410,460),12,preload("garden.gdshader"))
	add_child(garden)

func swing(amount:float):
	var frame=roundi(clampf(amount,0.,1.)*frames.size())
	panel.visible=frame>0
	if frame>0:panel.texture=frames[frame-1]

func follow(cx:float):
	if cx<1930.:gleam.set_shader_parameter("camera_x",cx)

