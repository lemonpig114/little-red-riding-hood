extends Node2D

# One indexed mesh per species. Each tree reuses it with a different world
# position, so the gust crosses the grove without per-leaf scene updates.
const SOURCES={
	"birch":preload("art/tree_birch_canopy.gd"),
	"pasture_birch":preload("art/tree_pasture_birch_canopy.gd"),
	"twin":preload("art/tree_twin_canopy.gd"),
	"apple":preload("art/tree_apple_canopy.gd")
}
static var meshes={}
const BLADE=[
	Vector3(0,0,.74),Vector3(.17,.67,.89),Vector3(.39,1,1.16),Vector3(.71,.7,1.09),
	Vector3(1,.11,1.02),Vector3(.7,-.47,.82),Vector3(.43,-.91,.71),
	Vector3(.18,-.61,.67),Vector3(.4,.07,1.14)]
var surface=ShaderMaterial.new()

func build(key:String)->void:
	if not meshes.has(key):
		var data=Marshalls.base64_to_raw(SOURCES[key].DATA).to_float32_array()
		meshes[key]=make_mesh(data)
	var layer=MeshInstance2D.new()
	layer.mesh=meshes[key]
	surface.shader=preload("canopy.gdshader")
	layer.material=surface
	add_child(layer)

func wind(seconds:float)->void:
	surface.set_shader_parameter("seconds",seconds)

static func make_mesh(data:PackedFloat32Array)->ArrayMesh:
	var points=PackedVector2Array()
	var pivots=PackedVector2Array()
	var colors=PackedColorArray()
	var indices=PackedInt32Array()
	for i in range(0,data.size(),8):
		var root=Vector2(data[i],data[i+1])
		var tip=Vector2(data[i+2],data[i+3])
		var width=Vector2(tip.y,-tip.x).normalized()*data[i+4]
		var ink=Color(data[i+5],data[i+6],data[i+7])
		var base=points.size()
		for point in BLADE:
			points.append(root+tip*point.x+width*point.y)
			pivots.append(root)
			var c=ink*point.z
			# Alpha records normalized distance along the vein, consumed by the vertex shader.
			c.a=point.x
			colors.append(c)
		for n in 8:
			indices.append(base+n)
			indices.append(base+(n+1)%8)
			indices.append(base+8)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=pivots
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
