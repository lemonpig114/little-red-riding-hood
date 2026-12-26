extends RefCounted
# World X=216+u, Y=h, Z=-d. Depth d follows the stream downstream.
const DATA=preload("river_survey.gd")
const PLATES=preload("ford2_plates.gd")
const RIGHT=Vector3(.99213218,.02413941,.12284557)
const UP=Vector3(0.,.98123518,-.19281473)
var survey=SubViewport.new()
var channel=Node3D.new()
var waves=ShaderMaterial.new()
var reach=ShaderMaterial.new()

func build(s):
	var mid=s.midground
	channel.name="LowerReach"
	mid.world_root.add_child(channel)
	reach.shader=preload("river_reach.gdshader")
	reach.set_shader_parameter("woodland",mid.far_vp.get_texture())
	reach.set_shader_parameter("gravel",preload("art/ford2_gravel.png"))
	var earth=ShaderMaterial.new()
	earth.shader=preload("river_bed.gdshader")
	earth.set_shader_parameter("shore",preload("art/ford2_backwater.png"))
	earth.set_shader_parameter("soil",mid.TEX_TERRAIN)
	earth.render_priority=-3
	reach.render_priority=-2
	make_strip(earth,false)
	make_strip(reach,true)
	# Match the live arch's survey axes on a separate visibility layer.
	survey.name="ArchSurface"
	survey.world_3d=mid.far_vp.world_3d
	survey.size=Vector2i(PLATES.WATER_SIZE)
	survey.transparent_bg=true
	survey.gui_disable_input=true
	survey.render_target_update_mode=SubViewport.UPDATE_DISABLED
	survey.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.add_child(survey)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=PLATES.WATER_SIZE.y*.01
	cam.cull_mask=4
	var center=(PLATES.WATER_ORIGIN+PLATES.WATER_SIZE*.5-Vector2(1600,434))*.01
	var axes=Basis(RIGHT,UP,RIGHT.cross(UP)).orthonormalized()
	cam.transform=Transform3D(axes,Vector3(216.,0.,0.)+axes*Vector3(center.x,-center.y,45.))
	survey.add_child(cam)
	var sheet=MeshInstance3D.new()
	var grid=PlaneMesh.new()
	grid.size=Vector2(18.,35.)
	grid.subdivide_width=149
	grid.subdivide_depth=291
	sheet.mesh=grid
	sheet.position=Vector3(216.,DATA.LEVEL,5.)
	sheet.layers=4
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	waves.shader=preload("river_survey_pass.gdshader")
	sheet.material_override=waves
	survey.add_child(sheet)
	s.crossing.current.set_shader_parameter("surface_data",survey.get_texture())

func make_strip(paint,is_water):
	var pos=PackedVector3Array()
	var uv=PackedVector2Array()
	var idx=PackedInt32Array()
	var cols=int((DATA.ROWS[0].size()-3)/2)
	for row in DATA.ROWS:
		for j in cols:
			var u=row[3+2*j]*.001
			var h=row[4+2*j]*.001
			var n=pos.size()
			pos.append(Vector3(216.+u,DATA.LEVEL if is_water else h,-row[0]*.001))
			uv.append(Vector2(DATA.LEVEL-h,minf(u-row[1]*.001,row[2]*.001-u)))
			if n>=cols and j>0:
				idx.append_array([n-cols-1,n-cols,n,n-cols-1,n,n-1])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=idx
	var part=MeshInstance3D.new()
	part.name="Flow" if is_water else "Streambed"
	part.mesh=ArrayMesh.new()
	part.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	part.material_override=paint
	part.extra_cull_margin=15.
	part.layers=1
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	channel.add_child(part)

func sync(s,near_visible):
	survey.render_target_update_mode=SubViewport.UPDATE_ALWAYS if near_visible else SubViewport.UPDATE_DISABLED
	if near_visible:waves.set_shader_parameter("seconds",s.time)
	channel.visible=s.cam.position.x>14500. and s.midground.active
	if not channel.visible:return
	reach.set_shader_parameter("seconds",s.time)
	reach.set_shader_parameter("source",s.daylight.solar.view_to_sun)
	reach.set_shader_parameter("light",s.daylight.solar.sunlight)
