extends MeshInstance3D
# The door pivot is the survey origin. Reuse this facade for other times of day.
var petals=ShaderMaterial.new()
var pigment=ShaderMaterial.new()

func build():
	name="Cottage"
	mesh=preload("cottage_mesh.res")
	pigment.shader=preload("granny_live.gdshader")
	pigment.set_shader_parameter("pigments",preload("art/granny_dusk.png"))
	petals=pigment.duplicate()
	petals.set_shader_parameter("foliage",true)
	for i in mesh.get_surface_count():
		set_surface_override_material(i,petals if mesh.surface_get_name(i)=="Foliage" else pigment)
	position=Vector3(0.,.64,0.)
	rotation.y=-.146

func set_power(power):
	pigment.set_shader_parameter("power",power)
	petals.set_shader_parameter("power",power)
