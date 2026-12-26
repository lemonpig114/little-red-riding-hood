extends RefCounted

# Only the presentation reads the fractional tick. Pausing, hitstop and the
# map stop publishing samples, so an animal cannot advance on wall time.
var tick := -1
var previous := 0.
var current := 0.
var lane := ""
var loop := 0.

func record(clip:String, cursor:float, period:=0.) -> void:
	var now := Engine.get_physics_frames()
	previous = current if lane==clip and tick==now-1 else cursor
	current = cursor
	loop = period
	if loop>0.:previous = current + wrapf(previous-current,-loop*.5,loop*.5)
	lane = clip
	tick = now

func at(weight:float) -> float:
	var sample := lerpf(previous,current,weight)
	return fposmod(sample,loop) if loop>0. else sample

func fraction() -> float:
	if Engine.max_fps<=Engine.physics_ticks_per_second or tick!=Engine.get_physics_frames():return 1.
	return Engine.get_physics_interpolation_fraction()

static func bind_pair(mat:ShaderMaterial, travel, a:Texture2D, b:Texture2D, amount:float) -> void:
	if amount<.00001 or b==null or a==b:
		mat.set_shader_parameter("motion_phase",0.)
		return
	var first := a.resource_path.get_file().get_basename()
	var second := b.resource_path.get_file().get_basename()
	var key := first+">"+second
	var index:int = travel.INDEX.get(key,-1)
	var direction := 1.
	if index<0:
		index=travel.INDEX.get(second+">"+first,-1)
		direction=-1.
	if index<0:
		mat.set_shader_parameter("motion_phase",0.)
		return
	var span:Vector2 = Vector2.ONE/travel.SIZE
	var tile := Vector2(index%int(travel.SIZE.x),floori(index/travel.SIZE.x))*span
	mat.set_shader_parameter("motion_map",travel.MAP)
	mat.set_shader_parameter("motion_direction",direction)
	mat.set_shader_parameter("motion_tile",Vector4(tile.x,tile.y,span.x,span.y))
	mat.set_shader_parameter("motion_next",b)
	mat.set_shader_parameter("motion_phase",amount)

static func sync_shadow(src:ShaderMaterial, dst:ShaderMaterial) -> void:
	var phase = src.get_shader_parameter("motion_phase")
	dst.set_shader_parameter("motion_phase",phase if phase!=null else 0.)
	if phase!=null and phase>0.:
		for param in [&"motion_map",&"motion_tile",&"motion_next",&"motion_direction"]:
			dst.set_shader_parameter(param,src.get_shader_parameter(param))
