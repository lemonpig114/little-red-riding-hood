extends Sprite3D
# Inked 2D rig on a live transparent stage; leave the main player controller untouched.
const BODY=preload("res://scenes/player.tscn")
var body:Node2D
var anim:AnimationPlayer
var torso:Bone2D
var head:Bone2D
var hand:Bone2D
var shoulder:Bone2D
var elbow:Bone2D
var cloak:Bone2D
var hair:Bone2D
var star:Sprite2D
var fabric:Array[Polygon2D]=[]
var port=SubViewport.new()
var stride:=0.0

func _ready()->void:
	port.size=Vector2i(1960,1520)
	port.transparent_bg=true
	port.disable_3d=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(port)
	body=BODY.instantiate()
	body.set_script(null)
	body.position=Vector2(860,1210)
	body.scale=Vector2(2.55,2.55)
	port.add_child(body)
	anim=body.get_node("AnimationPlayer")
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	torso=body.find_child("Torso",true,false)
	head=body.find_child("Head",true,false)
	hand=body.find_child("Hand1",true,false)
	shoulder=body.find_child("Arm1Upper",true,false)
	elbow=body.find_child("Arm1Lower",true,false)
	cloak=body.find_child("CloakBack",true,false)
	hair=body.find_child("HairBack",true,false)
	for poly in body.find_children("*","Polygon2D",true,false):
		poly.material=poly.material.duplicate()
		fabric.append(poly)
	for part_name in ["大臂1","小臂1","手1","握拳1"]:
		var part=body.find_child(part_name,true,false)
		part.z_index=32+part.z_index-19
	star=Sprite2D.new()
	star.texture=preload("res://assets/silver_stitch/star.png")
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://silver_stitch/metal.gdshader")
	star.material=mat
	star.z_as_relative=false
	star.z_index=33
	star.scale=Vector2(.63,.63)
	star.offset=Vector2(0,-533)
	hand.add_child(star)
	texture=port.get_texture()
	pixel_size=.00275
	offset=Vector2(120,450)
	texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	shaded=false
	double_sided=true
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func halt(t:float,x:float)->void:
	# The front boot lands before the shoulders recoil. Follow through on the back foot.
	var front=body.find_child("Thigh2",true,false)
	var back=body.find_child("Thigh1",true,false)
	var knee=body.find_child("Shin2",true,false)
	var lift=sin(PI*smoothstep(0.,.34,t))
	front.rotation+=(x+1.385+.25*(1.-smoothstep(.0,.34,t)))/.81-.29*lift
	knee.rotation+=.54*lift
	back.rotation+=(x+1.55-.165*smoothstep(.31,.7,t))/.83
	body.position.y=1210.-8.*lift+6.*sin(PI*smoothstep(.25,.7,t))

func pose(t:float,walking:float,look:float,snag:float,lift:float,showing:float,turn:float,eyes:bool,dt:float)->void:
	stride+=dt
	var clip="run" if absf(walking)>.01 else "idle"
	if anim.current_animation!=clip: anim.play(clip)
	anim.seek(fmod(stride*(.78 if clip=="run" else 1.),anim.current_animation_length),true)
	body.scale.x=turn*2.55
	# Keep the foot pivot fixed on the world plane when changing direction.
	body.position=Vector2(860.,1210.)
	# Turn during the blink. Reset the basis before mirroring so a held pose is stable.
	var glancing=look>.065
	head.transform=Transform2D(head.rotation-look*.47-.17*lift,head.position)
	if glancing:head.transform.x=-head.transform.x
	torso.rotation+=snag*.12-.06*lift
	# These bones have no rotation tracks. Always start from rest, even on a long hold.
	cloak.rotation=cloak.rest.get_rotation()+snag*.115+.035*sin(t*3.8)
	hair.rotation=hair.rest.get_rotation()+.055*sin(t*3.6)+.09*snag
	var reach=look*(1.-lift)
	shoulder.rotation=lerp_angle(shoulder.rotation,.29,reach)
	elbow.rotation=lerp_angle(elbow.rotation,.55,reach)
	shoulder.rotation=lerp_angle(shoulder.rotation,-1.32,lift)
	elbow.rotation=lerp_angle(elbow.rotation,-1.22,lift)
	hand.rotation=lerp_angle(hand.rotation,.19,lift)
	star.position=Vector2(14,35)
	star.global_rotation=.68+.06*sin(t*2.)+(1.-lift)*.43
	star.visible=showing>.001
	star.material.set_shader_parameter("visible_part",showing)
	body.find_child("手1",true,false).visible=showing<.05
	body.find_child("握拳1",true,false).visible=showing>=.05
	body.find_child("手2",true,false).visible=true
	body.find_child("握拳2",true,false).visible=false
	body.find_child("闭眼脸1",true,false).visible=eyes
	for poly in fabric:
		poly.material.set_shader_parameter("wind_phase",t*2.3)
		if "披风" in poly.name:
			poly.material.set_shader_parameter("drag_offset",Vector2(-96*snag,-46*snag))
