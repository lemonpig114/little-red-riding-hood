extends Node2D
# One 3D set and lens, with focus applied before the live character layer.
var port=SubViewport.new()
var camera=Camera3D.new()
var picture=Sprite2D.new()
var grade=ShaderMaterial.new()
var set_piece
const MID=Vector2(960,540)

func build(room:Node3D,actual:Vector2i)->void:
	set_piece=room
	port.world_3d=World3D.new()
	port.size=actual
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	port.msaa_3d=Viewport.MSAA_2X
	port.handle_input_locally=false
	add_child(port)
	port.add_child(room)
	port.add_child(camera)
	camera.current=true
	camera.fov=28.
	grade.shader=preload("res://silver_stitch/fable/focus.gdshader")
	picture.material=grade
	picture.texture=port.get_texture()
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	picture.position=MID
	add_child(picture)
	resize(actual)

func resize(actual:Vector2i)->void:
	port.size=actual
	picture.scale=Vector2(1920,1080)/Vector2(actual)

func aim(pos:Vector3,strength:float,blur:float=0.,warmth:float=0.)->void:
	visible=strength>.001
	var need=SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if port.render_target_update_mode!=need:port.render_target_update_mode=need
	if not visible:return
	camera.position=pos
	grade.set_shader_parameter("opacity",strength)
	grade.set_shader_parameter("blur",blur)
	grade.set_shader_parameter("summer",warmth)

func ppm(z:=0.)->float:
	return 540./(tan(deg_to_rad(camera.fov*.5))*(camera.position.z-z))

func frame(pt:Vector3)->Vector2:
	return MID+Vector2(pt.x-camera.position.x,camera.position.y-pt.y)*ppm(pt.z)
