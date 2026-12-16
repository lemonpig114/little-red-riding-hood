extends Node2D
# Projection matches tools/dawn_house.py (x right, height up, sill at -76).
const FRONT=preload("art/room_front.png")
const SIDE=preload("art/room_side.png")
var panes=[]
func aperture(x,y,w,h,side=false,glass=true):
	var pane=Polygon2D.new()
	var points=PackedVector2Array()
	var uv=PackedVector2Array()
	for corner in [Vector2(-1,0),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
		var u=x+corner.x*(w*.5+6.)
		var v=y-5.+corner.y*(h+10.)
		if side:
			points.append(Vector2(569.7+.32*u,-76.-v-.082*u))
			uv.append(Vector2(80.+u,430.-v))
		else:
			points.append(Vector2(u,-76.-v))
			uv.append(Vector2(720.+u,690.-v))
	pane.texture=SIDE if side else FRONT
	pane.polygon=points
	pane.uv=uv
	var surface=ShaderMaterial.new()
	surface.shader=preload("glass.gdshader")
	surface.set_shader_parameter("outside",preload("art/sky_air.png"))
	surface.set_shader_parameter("depth",.52 if side else 1.)
	surface.set_shader_parameter("glazed",glass)
	pane.material=surface
	panes.append(surface)
	add_child(pane)

func _ready():
	aperture(-370.,153.,146.,151.)
	aperture(362.,153.,144.,137.)
	aperture(0.,450.,90.,108.)
	aperture(150.,157.,112.,130.,true)
	aperture(410.,157.,112.,130.,true)
	aperture(0.,-6.,152.,269.,false,false)

func follow(cx):
	if cx>1840.:return
	var shift=clampf((104.-cx)*.037,-44.,14.)
	for surface in panes:surface.set_shader_parameter("drift",shift)
