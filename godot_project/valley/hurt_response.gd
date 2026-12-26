extends Node2D

# Local to the valley. Only an actual, nonfatal loss of life starts this.
const LIGHT=preload("sfx/hurt_light.wav")
const HEAVY=preload("sfx/hurt_heavy.wav")
const BREAK=preload("sfx/hurt_break.wav")
const Motion=preload("mend_pose.gd")
const STOP:=4./60.
var sparks=preload("hurt_sparks.gd").new()
var glass=preload("hurt_dial.gd").new()
var impact=AudioStreamPlayer.new()
var fracture=AudioStreamPlayer.new()
var age:=-1.
var heavy:=false
var broken:=false
var direction:=1
var entry:={}
var posing:=false

func _ready():
	sparks.z_index=62
	glass.z_index=-1
	add_child(glass)
	add_child(sparks)
	for player in [impact,fracture]:
		player.bus=&"SFX"
		add_child(player)
	fracture.stream=BREAK
	fracture.volume_db=-3.
	hide()

func clear():
	if age<0.:return
	var h=get_parent().hero
	if is_instance_valid(h):h.modulate=Color.WHITE
	age=-1.
	heavy=false
	broken=false
	posing=false
	entry.clear()
	impact.stop()
	fracture.stop()
	hide()

func stopping()->bool:
	return heavy and age>=0. and age<=STOP+.0001

func pushed()->bool:
	return heavy and age>=0. and age<STOP+.151

func begin(v,side:int,strong:bool,contact:Vector2):
	clear()
	var h=v.hero
	direction=side if side else -h._facing
	heavy=strong
	broken=heavy and v.winding.active and not v.mend.strike
	age=0.
	posing=true
	show()
	global_position=h.global_position
	var point=Vector2(-direction*32.,-156.)
	if contact.is_finite():point=to_local(v.world.to_global(contact))
	sparks.start(point,direction,heavy,broken)
	glass.visible=broken
	if broken:
		glass.capture(v.mend.dial,point,direction)
		fracture.play()
	reset_physics_interpolation()
	impact.stream=HEAVY if heavy else LIGHT
	impact.volume_db=-1.7 if heavy else -1.2
	impact.play()
	if heavy:
		# Keep the incoming pose through the freeze, including clasped
		# hands or bent knees on an interrupted airborne cast.
		for b in h._parts:entry[b]=b.rotation
		h._hitstop_timer=maxf(h._hitstop_timer,STOP)
		h._air_stall_timer=0.
		h._trigger_hit_recoil(-direction*h._facing*957.,.222,true)
		h.velocity.y=-432. if h.is_on_floor() else -239.
		h.apply_ledge_impulse(direction*h._facing*286.,-1.28)
	else:
		h.apply_ledge_impulse(direction*h._facing*99.,-.37)
		h._trigger_camera_shake(2.8,.083,Vector2(direction,-.15))
	if not v.winding.active or heavy:h._apply_blink_frame(3)
	tint(h)

func tint(h):
	# The bright silhouette precedes the separate invulnerability blink.
	var strength=(1.08 if heavy else .62)*(1.-smoothstep(.018,.128 if heavy else .077,age))
	h.modulate=Color(1.+strength,1.+.84*strength,1.+.62*strength,1.)

func advance(v,dt:float):
	if age<0.:return
	var frozen=stopping()
	age+=dt
	if age>=1.04:
		clear()
		return
	if age<.16:tint(v.hero)
	if frozen and not stopping():
		v.hero._trigger_camera_shake(10.6,.134,Vector2(direction,-.24))
	sparks.sample(age)
	if broken:glass.sample(age)

func pose(v,free:bool):
	if age<0. or not posing:return
	var h=v.hero
	if not free or h._is_dashing or (heavy and v.winding.active):
		if not v.winding.active:h._apply_blink_frame(0)
		posing=false
		return
	var t=maxf(0.,age-(STOP if heavy else 0.))
	if t>=(.49 if heavy else .298):
		posing=false
		return
	var side=direction*h._facing
	# A light hit never overrides the Q arm solve or a sword contact.
	if not heavy:
		var flinch=Motion.arc(t,0.,.052,.06,.205)
		var settle=Motion.arc(t,.095,.193,.193,.298)
		var lean=side*(.151*flinch-.047*settle)
		h.bone_torso.rotation+=lean*(.25 if h._is_attacking or v.winding.active else 1.)
		h.bone_head.rotation+=side*(.10*Motion.arc(t,.012,.076,.077,.216)-.041*settle)
		h.bone_cloak_back.rotation-=.145*flinch*side
		if not v.winding.active and not h._is_attacking and not h._charge_ready:
			h.bone_arm1_upper.rotation+=side*.27*flinch
			h.bone_arm1_lower.rotation-=.79*Motion.arc(t,.017,.089,.113,.25)
			h.bone_arm2_upper.rotation-=side*.22*flinch
		if not v.winding.active:h._apply_blink_frame(roundi(3.*(1.-smoothstep(.085,.183,t))))
		return

	# Shoulder leads, then the head and wrists catch up. On touchdown
	# the normal landing animation drives the knees under the upper body.
	var push=Motion.arc(t,0.,.096,.123,.31)
	var trail=Motion.arc(t,.019,.135,.152,.34)
	var catch=Motion.arc(t,.195,.321,.333,.49)
	var weight=push-.53*catch
	var power=.33 if h._is_attacking or h._charge_ready else 1.
	h.bone_torso.rotation+=side*.39*weight*power
	h.bone_head.rotation+=side*(.166*trail-.131*catch)
	h.bone_cloak_back.rotation-=side*.38*weight
	h.bone_cloak_front.rotation-=side*.14*weight
	h.bone_hair_back.rotation-=side*.31*trail
	h.bone_hair_side_front.rotation-=side*.158*trail
	if not h._is_attacking and not h._charge_ready:
		var brace=Motion.arc(t,.108,.25,.335,.49)
		h.bone_arm1_upper.rotation+=side*.38*push+.39*brace
		h.bone_arm1_lower.rotation-=.61*trail+1.56*brace
		h.bone_hand1.rotation-=.26*brace
		h.bone_arm2_upper.rotation-=side*.78*trail
		h.bone_arm2_lower.rotation-=.51*push
		if not h.is_on_floor():
			# The trailing boot lifts first, then the other leg reaches
			# underneath her. Reuse the locomotion solver in rig space.
			var lift=Motion.arc(t,.01,.112,.163,.296)
			var near=Vector2(-27.-31.*side,-33.-7.*push)
			var far=Vector2(23.-38.*side,-44.-23.*trail)
			h._pose_leg(h.bone_thigh1,h.bone_shin1,h.bone_foot1,0.,near,push,1.)
			h._pose_leg(h.bone_thigh2,h.bone_shin2,h.bone_foot2,0.,far,lift,1.)
		var blend=1.-smoothstep(0.,.097,t)
		if blend>0.:
			for b in entry:b.rotation=lerp_angle(b.rotation,entry[b],blend)
		if broken and t<.12:h.set_ledge_hand_visuals(false,false,true)
	h._apply_blink_frame(roundi(3.*(1.-smoothstep(.17,.279,t))))
