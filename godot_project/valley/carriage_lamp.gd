extends Node2D
## The parent remains the gameplay pivot. The camera follows the middle of
## the mesh, so the texture stays small even at full deflection.
var view := preload("res://scripts/scenery_view.gd").new()
var camera := Camera3D.new()
var hinge := Node3D.new()
var body := Node3D.new()
var picture := Sprite2D.new()
var metal := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var flame := ShaderMaterial.new()
var batch := SurfaceTool.new()
const IRON = Color("372934")
const COPPER = Color("814830")
const GOLD = Color("cc934d")

func build(canopy: Texture2D):
	view.size = Vector2i(384,384)
	view.world_3d = World3D.new()
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 256.
	camera.near = 10.
	camera.far = 800.
	camera.rotation.x = .105
	view.add_child(camera)
	view.add_child(hinge)
	hinge.add_child(body)
	picture.texture = view.get_texture()
	picture.position.y = 98.
	picture.scale = Vector2.ONE * (256./384.)
	add_child(picture)
	metal.shader = preload("lamp_metal.gdshader")
	metal.set_shader_parameter("canopy", canopy)
	metal.set_shader_parameter("grain", preload("res://opening/midground/textures/terrain_forest_meadow.png"))
	glass.shader = preload("lamp_glass.gdshader")
	flame.shader = preload("lamp_flame.gdshader")
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_forge()
	_mount(batch.commit(), metal)
	batch.clear()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shell(65.,51.,151.,39.,6,Color.WHITE)
	_mount(batch.commit(), glass)
	batch.clear()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_profile([[85,0.2],[104,7],[115,12],[122,10],[129,3]],12,Color.WHITE)
	_mount(batch.commit(), flame)
	batch.clear()
	sync(0.,0.,.72)

func _mount(mesh: Mesh, mat: Material):
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	body.add_child(part)

func sync(clock: float, loss: float, power: float):
	# Cancel Sprite2D roll. Apply it once in 3D, before lighting.
	picture.rotation = -rotation
	hinge.rotation.z = -rotation
	body.rotation.y = .17 + .20 * rotation + .038 * sin(clock * 1.7)
	camera.position = hinge.basis * Vector3(0,-98,0) + camera.basis.z * 400.
	metal.set_shader_parameter("origin", Vector3(position.x,-position.y,0.)*.01)
	metal.set_shader_parameter("day_loss",loss)
	metal.set_shader_parameter("sun",Basis.from_euler(preload("sky_direction.gd").angles(loss)*PI/180.).z)
	for mat in [metal,glass,flame]:
		mat.set_shader_parameter("power",power)
	flame.set_shader_parameter("clock",clock)
	flame.set_shader_parameter("lean",rotation)

func _point(y: float, r: float, a: float) -> Vector3:
	return Vector3(sin(a)*r,-y,cos(a)*r)

func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color):
	batch.set_color(color)
	batch.set_normal((c-a).cross(b-a).normalized())
	batch.add_vertex(a)
	batch.add_vertex(b)
	batch.add_vertex(c)

func _shell(y: float, r: float, bottom: float, foot: float, sides: int, color: Color):
	for i in sides:
		var u := TAU*(i-.5)/sides
		var v := TAU*(i+.5)/sides
		var a := _point(y,r,u)
		var b := _point(y,r,v)
		var c := _point(bottom,foot,v)
		var d := _point(bottom,foot,u)
		_triangle(a,b,c,color)
		_triangle(c,d,a,color)

func _profile(rings: Array, sides: int, color: Color):
	for i in range(1,rings.size()):
		var a = rings[i-1]
		var b = rings[i]
		_shell(a[0],a[1],b[0],b[1],sides,color)

func _rod(a: Vector3, b: Vector3, radius: float, color: Color):
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z)<.9 else Vector3.RIGHT).normalized()*radius
	var v := axis.cross(u)
	for i in 8:
		var angle := TAU*i/8.
		var p := u*cos(angle)+v*sin(angle)
		var q := u*cos(angle+PI/4.)+v*sin(angle+PI/4.)
		_triangle(a+p,b+p,b+q,color)
		_triangle(b+q,a+q,a+p,color)
		_triangle(b,b+q,b+p,color)
		_triangle(a,a+p,a+q,color)

func _forge():
	# Forged suspension eye, chimney and slotted air vents.
	for i in 24:
		var a := TAU*i/24.
		var b := TAU*(i+1)/24.
		_rod(Vector3(cos(a)*11,sin(a)*11-6,0),Vector3(cos(b)*11,sin(b)*11-6,0),2.8,IRON)
	_rod(Vector3(0,0,-7),Vector3(0,0,7),3.5,GOLD)
	_profile([[15,.1],[16,17],[19,20],[22,15],[31,18],[34,23]],18,COPPER)
	_profile([[18,20],[20,20],[21,16]],18,GOLD)
	for i in 12:
		var angle := TAU*i/12.
		_rod(_point(22,16,angle),_point(30,18,angle),2.4,IRON)
	# Flared roof with rolled hems and ribs.
	var roof := [[31,19],[36,24],[47,34],[55,48],[59,63]]
	_profile(roof,6,COPPER)
	_profile([[31,18],[31,24],[34,24],[35,22]],12,GOLD)
	_profile([[59,63],[62,64],[65,60],[66,.1]],6,IRON)
	_shell(58,63,61,65,6,GOLD)
	for i in 6:
		var angle := TAU*(i-.5)/6.
		for j in range(1,roof.size()):
			var a = roof[j-1]
			var b = roof[j]
			_rod(_point(a[0],a[1],angle),_point(b[0],b[1],angle),1.4,GOLD)
		_rod(_point(63,53,angle),_point(153,41,angle),3.4,IRON)
		_rod(_point(65,56,angle),_point(150,44,angle),1.15,GOLD)
		for y in [70.,145.]:
			var radius: float = 53.-(y-65.)*.14
			_rod(_point(y,radius-2.,angle),_point(y,radius+4.,angle),4.5,COPPER)
			_rod(_point(y,radius+4.,angle),_point(y,radius+6.,angle),2.4,GOLD)
		for side in [-1.,1.]:
			var corner := _point(66,52,angle)
			var along := (_point(66,52,angle+side*PI/3.)-corner).normalized()
			var prev := corner+along*15.
			for j in range(1,7):
				var t := PI*.5*j/6.
				var next := corner+along*(15.-14.*sin(t))+Vector3.DOWN*(14.-14.*cos(t))
				_rod(prev,next,1.45,COPPER)
				prev = next
	# Spun oil reservoir, wick, lower gallery and turned drop.
	_profile([[126,.1],[127,6],[134,7],[136,18],[143,23],[151,23]],18,COPPER)
	_profile([[133,7],[135,17],[137,18]],18,GOLD)
	_profile([[149,.1],[149,44],[155,46],[158,40],[171,22],[174,18]],6,IRON)
	_profile([[148,40],[149,46],[152,46],[153,44]],6,GOLD)
	_profile([[157,41],[160,39],[166,28],[170,23]],6,COPPER)
	_profile([[169,21],[172,24],[175,19],[176,7],[182,10],[188,6],[194,.2]],12,GOLD)
