extends Sprite2D
# Playable side view at z=0. 100 canvas units = one metre.
const DISTANCE=23.
const GROUND=preload("res://opening/midground/textures/terrain_forest_meadow.png")
const SCARS_ATLAS=preload("vfx/scars_atlas.png")
const MAX_SCARS_3D=12
const TEXTURES={
	"Spring":GROUND, "Range":GROUND, "Cliff":GROUND, "Moss":GROUND,
	"Earth":GROUND, "Stone":GROUND, "Water":GROUND, "Track":GROUND,
	"Shoot":preload("res://opening/midground/textures/bark_oak.png"),
	"Buds":preload("res://opening/midground/textures/foliage_cluster_oak.png"),
	"Oak":preload("res://opening/midground/textures/bark_oak.png"),
	"Birch":preload("res://opening/midground/textures/bark_birch_mid.png"),
	"Crown":preload("res://opening/midground/textures/foliage_cluster_oak.png"),
	"Hazel":preload("res://opening/midground/textures/foliage_cluster_shrub.png"),
	"Fern":preload("res://opening/midground/textures/foliage_cluster_shrub.png"),
	"VineLeaf":preload("res://opening/midground/textures/foliage_cluster_shrub.png"),
	"Flower":GROUND,
	"Hollow":preload("res://opening/midground/textures/bark_oak.png"),
}
var view=preload("res://scripts/scenery_view.gd").new()
var lens=Camera3D.new()
var fg_view=preload("res://scripts/scenery_view.gd").new()
var fg_lens=Camera3D.new()
var fg_sprite=Sprite2D.new()
var camera:Camera2D
var shoots:Array[ShaderMaterial]=[]
var flora_mats:Array[ShaderMaterial]=[]
var interact_props:Dictionary={}
var world_scars:Array[Dictionary]=[]
var world_scar_mats:Array[ShaderMaterial]=[]
var cut_image:Image
var cut_tex:ImageTexture
var _cut_dirty:=false
var materials={}
var canopy:ImageTexture
var sun=DirectionalLight3D.new()
var lantern=OmniLight3D.new()
var last_loss:=0.
var play_depth:=0.

# Direction *towards* the sun, expressed in the sprites' Y-down frame.
func canvas_sun()->Vector3:
	var d=sun.transform.basis.z.normalized()
	return Vector3(d.x,-d.y,d.z)

func set_lantern(wick:Vector2,energy:float):
	lantern.position=Vector3(wick.x*.01,-wick.y*.01,.35)
	lantern.visible=absf(camera.position.x-wick.x)<2100. and energy>.001
	lantern.light_energy=energy*3.8

func set_day_loss(loss:float):
	if loss==last_loss:return
	last_loss=loss
	sun.rotation_degrees=preload("sky_direction.gd").angles(loss)
	for mat in materials.values():
		mat.set_shader_parameter("day_loss",loss)
	for st in interact_props.values():
		st["mat"].set_shader_parameter("day_loss",loss)

func _bind_materials(root_node:Node, layer_mask:int):
	for part in root_node.find_children("*","MeshInstance3D",true,false):
		part.layers=layer_mask
		var p_name=String(part.name)
		var key=p_name.get_slice("_",0)
		var is_prop=p_name.contains("_Prop")
		if not TEXTURES.has(key):key="Earth"
		if key in ["Spring","Range","Cliff","Moss","Water","Earth","Hazel","Buds","Shoot","Stone","Flower","Fern","Track","VineLeaf","Hollow"]:
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat_key=key+("_fg" if layer_mask==2 else "")
		var mat:ShaderMaterial
		if materials.has(mat_key):
			mat=materials[mat_key]
		else:
			mat=ShaderMaterial.new()
			mat.shader=preload("riverwood.gdshader")
			if key=="Range":
				mat.shader=preload("root_range.gdshader")
				mat.set_shader_parameter("grain",GROUND)
				mat.set_shader_parameter("clouds",canopy)
				mat.set_shader_parameter("day_loss",last_loss)
				materials[mat_key]=mat
				part.material_override=mat
				continue
			mat.set_shader_parameter("grain",GROUND)
			mat.set_shader_parameter("canopy",canopy)
			mat.set_shader_parameter("surface_tex",TEXTURES[key])
			var is_leaves=key in ["Crown","Hazel","Buds","Fern","VineLeaf"]
			var is_flower=key=="Flower"
			mat.set_shader_parameter("leaves",is_leaves)
			mat.set_shader_parameter("vine",key=="VineLeaf")
			mat.set_shader_parameter("wood",key in ["Oak","Birch","Shoot"])
			if key in ["Shoot","Buds"]:
				shoots.append(mat)
				mat.set_shader_parameter("attached",true)
			mat.set_shader_parameter("stone",key=="Stone")
			mat.set_shader_parameter("water",key in ["Water","Spring"])
			mat.set_shader_parameter("spring",key=="Spring")
			mat.set_shader_parameter("cliff",key=="Cliff")
			mat.set_shader_parameter("moss",key=="Moss")
			mat.set_shader_parameter("flower",is_flower)
			mat.set_shader_parameter("track",key=="Track")
			mat.set_shader_parameter("hollow",key=="Hollow")
			mat.set_shader_parameter("bank",key=="Earth" and layer_mask==2)
			if (is_leaves or is_flower) and not (key in ["Shoot","Buds","VineLeaf"]):
				flora_mats.append(mat)
				if cut_tex!=null and (key=="Flower" or key=="Fern"):
					mat.set_shader_parameter("cut_mask",cut_tex)
					mat.set_shader_parameter("has_cut_mask",true)
			if layer_mask==1 and key in ["Stone","Oak","Earth","Track"]:
				mat.set_shader_parameter("scars_atlas",SCARS_ATLAS)
				mat.set_shader_parameter("has_scars",true)
				mat.set_shader_parameter("scar_is_local",false)
				world_scar_mats.append(mat)
			materials[mat_key]=mat
		if is_prop:
			var pmat:ShaderMaterial=mat.duplicate()
			pmat.set_shader_parameter("scars_atlas",SCARS_ATLAS)
			pmat.set_shader_parameter("has_scars",true)
			pmat.set_shader_parameter("scar_is_local",true)
			pmat.set_shader_parameter("scar_count",0)
			part.material_override=pmat
			interact_props[p_name]={"node":part,"mat":pmat,"base_rot":part.rotation,"ang":0.,"vel":0.,"scars":[]}
		else:
			part.material_override=mat

func _ensure_cut_mask():
	if cut_image!=null:return
	cut_image=Image.create(512,1,false,Image.FORMAT_R8)
	cut_image.fill(Color(0.,0.,0.,1.))
	cut_tex=ImageTexture.create_from_image(cut_image)

func mark_flora_cut(slot:int)->void:
	if cut_image==null or slot<=0 or slot>=512:return
	cut_image.set_pixel(slot,0,Color(1.,0.,0.,1.))
	_cut_dirty=true

func flush_flora_cuts()->void:
	if _cut_dirty and cut_tex!=null:
		cut_tex.update(cut_image)
		_cut_dirty=false

func reset_flora_cuts()->void:
	if cut_image==null:return
	cut_image.fill(Color(0.,0.,0.,1.))
	if cut_tex!=null:cut_tex.update(cut_image)
	_cut_dirty=false

func rock_prop(prop_id:String,dir_x:float,strength:float=1.)->void:
	if not interact_props.has(prop_id):return
	var st:Dictionary=interact_props[prop_id]
	st["vel"]-=signf(dir_x if absf(dir_x)>0.01 else 1.)*2.65*strength

func _upload_scars(mat:ShaderMaterial,list:Array)->void:
	var n:int=mini(list.size(),MAX_SCARS_3D)
	var p_arr:=PackedVector4Array()
	var r_arr:=PackedVector4Array()
	var i_arr:=PackedVector4Array()
	p_arr.resize(MAX_SCARS_3D)
	r_arr.resize(MAX_SCARS_3D)
	i_arr.resize(MAX_SCARS_3D)
	for k in n:
		var s:Dictionary=list[k]
		p_arr[k]=s["pos"]
		r_arr[k]=s["rot"]
		i_arr[k]=s["info"]
	mat.set_shader_parameter("scar_count",n)
	mat.set_shader_parameter("scar_pos",p_arr)
	mat.set_shader_parameter("scar_rot",r_arr)
	mat.set_shader_parameter("scar_info",i_arr)

func add_prop_scar(prop_id:String,world_pos_2d:Vector2,angle_2d:float,length_px:float,width_px:float,tile_col:int,mat_kind:String,intensity:float=1.0)->bool:
	if not interact_props.has(prop_id):return false
	var st:Dictionary=interact_props[prop_id]
	var node:Node3D=st["node"]
	if not is_instance_valid(node):return false
	# Convert 2D screen point to this 3D prop's local mesh coordinates (strictly clipped to mesh triangles!)
	var lx:float=world_pos_2d.x*.01-node.position.x
	var ly:float=-world_pos_2d.y*.01-node.position.y
	var a3:float=-angle_2d
	var tile_row:float=0. if mat_kind=="stone" else 1.
	var mat_code:float=0. if mat_kind=="stone" else (1. if mat_kind=="wood" else 2.)
	var entry:Dictionary={
		"pos":Vector4(lx,ly,0.,2.5),
		"rot":Vector4(cos(a3),sin(a3),maxf(.06,length_px*.005),maxf(.06,width_px*.005)),
		"info":Vector4(float(tile_col),tile_row,mat_code,intensity),
	}
	var sc_list:Array=st["scars"]
	if sc_list.size()>=MAX_SCARS_3D:sc_list.pop_front()
	sc_list.append(entry)
	_upload_scars(st["mat"],sc_list)
	return true

func add_world_scar(world_pos_2d:Vector2,depth_m:float,z_band:float,angle_2d:float,length_px:float,width_px:float,tile_col:int,mat_kind:String,is_ground:bool=false,intensity:float=1.0)->void:
	var wx:float=world_pos_2d.x*.01
	var wy:float=-world_pos_2d.y*.01
	var wz:float=-depth_m
	var a3:float=-angle_2d
	var tile_row:float=0. if mat_kind=="stone" else 1.
	var mat_code:float=0. if mat_kind=="stone" else (1. if mat_kind=="wood" else 2.)
	var entry:Dictionary={
		"pos":Vector4(wx,wy,wz,-absf(z_band) if is_ground else absf(z_band)),
		"rot":Vector4(cos(a3),sin(a3),maxf(.08,length_px*.005),maxf(.08,width_px*.005)),
		"info":Vector4(float(tile_col),tile_row,mat_code,intensity),
	}
	if world_scars.size()>=MAX_SCARS_3D:world_scars.pop_front()
	world_scars.append(entry)
	for m in world_scar_mats:
		_upload_scars(m,world_scars)

func sync_interaction(hero_pos_2d:Vector2,hero_vel_2d:Vector2,gusts_3d:Array,dt:float)->void:
	flush_flora_cuts()
	var h3:=Vector3(hero_pos_2d.x*.01,-hero_pos_2d.y*.01,-play_depth)
	var v2:=Vector2(hero_vel_2d.x*.01,-hero_vel_2d.y*.01)
	var g0:Vector4=gusts_3d[0] if gusts_3d.size()>0 else Vector4(-999.,0.,0.,9.)
	var g1:Vector4=gusts_3d[1] if gusts_3d.size()>1 else Vector4(-999.,0.,0.,9.)
	var g2:Vector4=gusts_3d[2] if gusts_3d.size()>2 else Vector4(-999.,0.,0.,9.)
	var g3:Vector4=gusts_3d[3] if gusts_3d.size()>3 else Vector4(-999.,0.,0.,9.)
	for mat in flora_mats:
		mat.set_shader_parameter("hero_pos",h3)
		mat.set_shader_parameter("hero_vel",v2)
		mat.set_shader_parameter("gust0",g0)
		mat.set_shader_parameter("gust1",g1)
		mat.set_shader_parameter("gust2",g2)
		mat.set_shader_parameter("gust3",g3)
	for st in interact_props.values():
		var ang:float=st["ang"]
		var vel:float=st["vel"]
		if absf(ang)<0.0005 and absf(vel)<0.001:continue
		vel+=(-155.*ang-14.5*vel)*dt
		ang=clampf(ang+vel*dt,-.26,.26)
		if absf(ang)<0.0004 and absf(vel)<0.002:
			ang=0.
			vel=0.
		st["ang"]=ang
		st["vel"]=vel
		var node:Node3D=st["node"]
		if is_instance_valid(node):
			var br:Vector3=st["base_rot"]
			node.rotation=Vector3(br.x,br.y,br.z+ang)

func build(cam, roots=null):
	_ensure_cut_mask()
	if not canopy:
		var noise=FastNoiseLite.new()
		noise.seed=517
		noise.frequency=.045
		noise.fractal_octaves=3
		var mask=noise.get_seamless_image(256,256)
		mask.generate_mipmaps()
		canopy=ImageTexture.create_from_image(mask)
	camera=cam
	var shared_world=World3D.new()
	view.world_3d=shared_world
	view.transparent_bg=true
	view.gui_disable_input=true
	view.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	texture=view.get_texture()
	lens.far=180.
	lens.near=1.
	lens.cull_mask=1
	view.add_child(lens)
	lens.physics_interpolation_mode=camera.get_parent().physics_interpolation_mode
	fg_view.world_3d=shared_world
	fg_view.transparent_bg=true
	fg_view.gui_disable_input=true
	fg_view.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	fg_view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	add_child(fg_view)
	fg_sprite.texture=fg_view.get_texture()
	fg_lens.far=180.
	fg_lens.near=1.
	fg_lens.cull_mask=2
	fg_view.add_child(fg_lens)
	fg_lens.physics_interpolation_mode=lens.physics_interpolation_mode
	sun.rotation_degrees=preload("sky_direction.gd").angles(0.)
	sun.layers=3
	sun.light_cull_mask=3
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=68.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	view.add_child(sun)
	lantern.layers=3
	lantern.light_cull_mask=3
	lantern.omni_range=6.4
	lantern.light_color=Color("ffb256")
	lantern.visible=false
	view.add_child(lantern)
	var grove=preload("grove/post_forest.glb").instantiate()
	view.add_child(grove)
	var river=MeshInstance3D.new()
	river.name="Water"
	river.mesh=PlaneMesh.new()
	river.mesh.size=Vector2(165,86)
	river.position=Vector3(62,-2.73,-17)
	grove.add_child(river)
	_bind_materials(grove,1)
	if ResourceLoader.exists("res://valley/grove/whiteflower_pass_bg.glb"):
		var pass_bg=load("res://valley/grove/whiteflower_pass_bg.glb").instantiate()
		view.add_child(pass_bg)
		_bind_materials(pass_bg,1)
	if ResourceLoader.exists("res://valley/grove/whiteflower_pass_fg.glb"):
		var pass_fg=load("res://valley/grove/whiteflower_pass_fg.glb").instantiate()
		view.add_child(pass_fg)
		_bind_materials(pass_fg,2)
	if ResourceLoader.exists("res://valley/grove/uproot_bg.glb"):
		var root_bg=load("res://valley/grove/uproot_bg.glb").instantiate()
		view.add_child(root_bg)
		_bind_materials(root_bg,1)
	if ResourceLoader.exists("res://valley/grove/uproot_fg.glb"):
		var root_fg=load("res://valley/grove/uproot_fg.glb").instantiate()
		fg_view.add_child(root_fg)
		_bind_materials(root_fg,2)

func align(c,bend,depth_m:float=0.):
	play_depth=depth_m
	for mat in shoots:mat.set_shader_parameter("bend",bend*.01)
	var rect=get_viewport_rect().size
	var span=rect/camera.zoom
	var resolution=Vector2i(rect*minf(.82,1536./rect.x))
	if view.size!=resolution:view.size=resolution
	if fg_view.size!=resolution:fg_view.size=resolution
	position=c
	scale=span/Vector2(view.size)
	lens.position=Vector3(c.x*.01,-c.y*.01,DISTANCE-depth_m)
	lens.fov=rad_to_deg(2.*atan(span.y*.005/DISTANCE))
	fg_sprite.position=c
	fg_sprite.scale=scale
	fg_lens.position=lens.position
	fg_lens.fov=lens.fov
	fg_view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if fg_sprite.visible else SubViewport.UPDATE_DISABLED
