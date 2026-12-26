extends MeshInstance2D

# The three populations share a draw call. Their final positions are evenly
# spaced in projected area, with independent spin, scale and release time.
const INK=preload("ink_bloom.gdshader")
const TURN=2.39996322973
const CORNERS=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
const FACES=[0,1,2,0,2,3]
enum {WOUND, BLOOM, ASH}
static var fields:Dictionary={}
var age:=0.
var life:float
var kind:int
var counts:Vector3i

static func field(sizes:Vector3i)->ArrayMesh:
	if fields.has(sizes):return fields[sizes]
	var xy=PackedVector2Array()
	var uv=PackedVector2Array()
	var params=PackedColorArray()
	var indices=PackedInt32Array()
	var rng=RandomNumberGenerator.new()
	rng.seed=73851
	for layer in 3:
		var count=sizes[layer]
		for i in count:
			var base=xy.size()
			var r=sqrt((float(i)+.54)/count)
			var theta=TURN*i+layer*1.81+rng.randf_range(-.031,.031)
			# Soft broken outlines radiate away from a denser middle.
			var edge=.94+.075*sin(theta*7.+r*1.6)+.06*cos(theta*11.-r*3.)
			var p=Vector2.from_angle(theta)*r*edge
			var data=Color(rng.randf(),rng.randf(),.5*layer)
			for corner in CORNERS:
				xy.append(p*240.+corner-.5*Vector2.ONE)
				uv.append(corner)
				params.append(data)
			for j in FACES:indices.append(base+j)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xy
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=params
	arrays[Mesh.ARRAY_INDEX]=indices
	var batch=ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	batch.custom_aabb=AABB(Vector3(-620,-620,-1),Vector3(1240,1240,2))
	fields[sizes]=batch
	return batch

func setup(mode:int,facing:int,angle:float,heavy:bool,floor_offset:float,phase:float):
	kind=mode
	life=[.39,.91,.70][mode]
	counts=[Vector3i(6,18,38),Vector3i(29,115,238),Vector3i(11,48,120)][mode]
	mesh=field(counts)
	z_index=45
	material=ShaderMaterial.new()
	material.shader=INK
	material.set_shader_parameter("mode",mode)
	material.set_shader_parameter("push",Vector2(facing,sin(deg_to_rad(angle))))
	material.set_shader_parameter("phase",phase)
	material.set_shader_parameter("radius",[83.,215.,139.][mode]*(1.14 if heavy else 1.))
	material.set_shader_parameter("floor_offset",floor_offset)

func advance(dt:float)->bool:
	age+=dt
	material.set_shader_parameter("clock",age)
	if age<life:return false
	queue_free()
	return true
