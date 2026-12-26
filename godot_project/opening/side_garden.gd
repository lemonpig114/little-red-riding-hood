extends Node3D
# Geometry helpers for the current yard. No narrative or player state.
func panel(label,at,w,h,mat,grid):
	var quad=QuadMesh.new()
	quad.size=Vector2(w,h)
	quad.subdivide_width=grid
	quad.subdivide_depth=grid
	var face=MeshInstance3D.new()
	face.name=label
	face.mesh=quad
	face.material_override=mat
	face.position=at+Vector3.UP*h*.5
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)

func trim(at,w,h,region):
	var paint=ShaderMaterial.new()
	paint.shader=preload("garden_border.gdshader") if region.y<.4 else preload("res://courtyard/paint.gdshader")
	paint.set_shader_parameter("art",preload("res://assets/courtyard/kit.png"))
	paint.set_shader_parameter("type_id",2)
	paint.set_shader_parameter("tint",Vector3(1.1,.98,.81))
	paint.set_shader_parameter("region",region)
	panel("Garden",at,w,h,paint,12 if region.y<.4 else 0)

func pole(a,b,r,t,dye):
	var cyl=CylinderMesh.new()
	cyl.height=(b-a).length()
	cyl.top_radius=t
	cyl.bottom_radius=r
	cyl.radial_segments=10
	var post=MeshInstance3D.new()
	post.mesh=cyl
	post.material_override=ShaderMaterial.new()
	post.material_override.shader=preload("res://courtyard/object.gdshader")
	post.material_override.set_shader_parameter("dye",dye)
	post.position=(a+b)*.5
	post.basis=Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	add_child(post)
