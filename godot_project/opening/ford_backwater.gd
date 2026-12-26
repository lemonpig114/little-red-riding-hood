extends MeshInstance2D
## A single measured projection for both downstream banks. The upper rows
## take the far pasture's slower screen motion; below the deck it's world-locked.
const ORIGIN=Vector2(20000,-241)
const HEIGHT=589.
const WIDTH=3200.
const REGISTER=Vector2(21746.76,-139.03)
const PROOF_WATER=preload("art/ford2_backwater.png")
var surface
func build():
	var points=PackedVector2Array()
	var uv=PackedVector2Array()
	for i in 27:
		var lo=float(i)/27.
		var hi=float(i+1)/27.
		var a=Vector2(0.,lo)
		var b=Vector2(1.,lo)
		var c=Vector2(0.,hi)
		var d=Vector2(1.,hi)
		for q in [a,b,c,c,b,d]:
			uv.append(q)
			points.append(q*Vector2(WIDTH,HEIGHT))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	texture=PROOF_WATER
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Draw the actual channel aperture through the former painted bank.
	# Trees, rebuilt bed and all bridge geometry still occlude this layer.
	z_index=-36
	position=ORIGIN
	surface=ShaderMaterial.new()
	surface.shader=preload("ford_backwater.gdshader")
	surface.set_shader_parameter("gravel",preload("art/ford2_gravel.png"))
	material=surface

func view(camera,time,bank):
	# Include both ends of the vertex shader's bend in the CPU culling bounds.
	var offset=(camera-REGISTER)*Vector2(.31,.68)
	var bounds=Rect2(Vector2.ZERO,Vector2(WIDTH,HEIGHT))
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),true,bounds.merge(Rect2(offset,bounds.size)).grow(48.))
	surface.set_shader_parameter("far_offset",offset)
	surface.set_shader_parameter("bank_origin",(bank.position-ORIGIN)/bank.scale)
	surface.set_shader_parameter("bank_scale",bank.scale)
	surface.set_shader_parameter("bank",bank.texture)
	surface.set_shader_parameter("seconds",time)

