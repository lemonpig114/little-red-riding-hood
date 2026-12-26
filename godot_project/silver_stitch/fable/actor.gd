extends "res://scripts/player.gd"
# The original player scene, with its real animation graph, physics and hand mounts.
# Suppress test-room widgets / global hotkeys. The director owns the camera and input.
const Cue=preload("res://silver_stitch/fable/guide.gd")
signal foley(kind:String,db:float,pitch:float)
var _rest_pose:Array[Transform2D]=[]
var _parts:Array[Bone2D]=[]
var first_contact:=false
var attack_count:=0
var holds_thread:=false
var last_attack_clip:=""

func _ready()->void:
	set_physics_process(false)
	set_process_input(false)
	set_process(false)
	_rig_base_scale=rig_root.scale.abs()
	_setup_portrait()
	_collect_wind_materials(rig_root)
	_setup_dagger_visual()
	_apply_weapon_mode()
	_apply_blink_frame(0)
	_blink_cooldown=1.64
	anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_cache_lower_body_tracks()
	anim_player.play("idle")
	anim_player.advance(0.)
	_parts=[bone_hip,bone_torso,bone_head,bone_arm1_upper,bone_arm1_lower,bone_hand1,
			bone_arm2_upper,bone_arm2_lower,bone_hand2,bone_cloak_front,bone_cloak_back,bone_thigh1,bone_thigh2,bone_shin1,bone_shin2,
			bone_foot1,bone_foot2]
	remember()
	floor_snap_length=13.
	floor_constant_speed=true
	floor_max_angle=.7
	collision_layer=1
	collision_mask=1
	move_speed=446.

func _play_sfx(sfx_name:String,volume_db:float=-4.,_pitch_jitter:float=.07,base_pitch:float=1.)->void:
	foley.emit(sfx_name,volume_db,base_pitch)

func remember()->void:
	_rest_pose.clear()
	for bone in _parts:_rest_pose.append(bone.transform)

func restore()->void:
	for i in _parts.size():_parts[i].transform=_rest_pose[i]

func perform(dt:float,axis:=0.,jump:=false,release:=false,dash:=false,attack:=false,held:=false)->void:
	restore()
	var prior_stage=_attack_hit_stage
	var prior_t=_attack_timer
	_drive_step(dt,axis,jump,release,dash,attack,held)
	if _is_attacking and (_attack_timer<prior_t or (attack and _attack_timer<=0.)):
		attack_count+=1
		last_attack_clip=anim_player.current_animation
	if prior_stage==0 and _attack_hit_stage>0 and _attack_kind=="slash_1":first_contact=true
	remember()

func local_point(p:Node2D)->Vector2:
	return to_local(p.global_position)

func hand_point(near:=true)->Vector2:
	return local_point(dagger_mount if near else dagger_mount_2)

func shoulder(near:=true)->Vector2:
	return local_point(bone_arm1_upper if near else bone_arm2_upper)

# Endpoint animation on top of the live pose. Solve two elastic links in the
# actual bone basis, including inherited turn, idle breathing and the hand offset.
func reach(target:Vector2,strength:float,near:=true,bend:float=1.,closed:=false)->void:
	if strength<.001:return
	var upper:Bone2D=bone_arm1_upper if near else bone_arm2_upper
	var fore:Bone2D=bone_arm1_lower if near else bone_arm2_lower
	var hand:Bone2D=bone_hand1 if near else bone_hand2
	var mount:Node2D=dagger_mount if near else dagger_mount_2
	var start=local_point(upper)
	var v=target-start
	var ab=local_point(fore)-start
	var bc=hand_point(near)-local_point(fore)
	var l1=ab.length()
	var l2=bc.length()
	var length=clampf(v.length(),absf(l1-l2)+.5,l1+l2-.24)
	var theta=acos(clampf((l1*l1+length*length-l2*l2)/(2.*l1*length),-1.,1.))
	var elbow=start+Vector2.from_angle(v.angle()+theta*bend)*l1
	var end=start+v.normalized()*length
	upper.rotation+=ab.angle_to(elbow-start)*strength
	var end_vector=to_local(mount.global_position)-local_point(fore)
	fore.rotation+=end_vector.angle_to(end-elbow)*strength
	if strength>.1:
		var z=34 if near else 27
		mount.z_index=z
		var fist=sprite_hand1_fist if near else sprite_hand2_fist
		var palm=sprite_hand1_open if near else sprite_hand2_open
		palm.z_index=z+1
		fist.z_index=z+1
		palm.visible=not closed
		fist.visible=closed
		if near:sprite_arm1_lower.z_index=z+2
		else:sprite_arm2_lower.z_index=z+2

func put_down(t:float)->void:
	var bend=Cue.gate(t,.08,.92,1.36,1.96)
	bone_torso.rotation+=bend*.48
	bone_head.rotation+=bend*.06
	bone_hip.position+=Vector2(-68,166)*bend
	var p=shoulder()
	var held=1.-smoothstep(1.14,1.76,t)
	reach(p+Vector2(-21,69).lerp(Vector2(-19,77),bend),held,true,1.,t<1.2)

func village_pose(t:float,wolf_time:float)->void:
	if t<0.:
		var secret=Cue.gate(wolf_time,.34,1.11,4.72,5.83)
		bone_head.rotation+=secret*.084
		if _facing>0:reach(Vector2(34,-226),secret,false,-1.)
		if _turn_front_timer<=0.:
			var h=Vector2(-16,69)
			if _facing<0:
				# During mirror the arm already follows the original running cycle.
				sprite_hand1_fist.visible=true
				sprite_hand1_open.visible=false
			else:reach(shoulder()+h,.91,true,1.,true)
		return
	put_down(t)
	var lean=Cue.gate(t,1.56,2.66,2.81,3.56)
	var catch_back=sin(PI*smoothstep(2.84,3.84,t))
	var inspect=Cue.gate(t,3.24,4.61,8.56,10.91)
	bone_torso.rotation+=lean*.28-catch_back*.19+inspect*.26
	bone_head.rotation+=inspect*.25+lean*.103
	bone_cloak_front.rotation-=catch_back*.19
	var reach_out=Cue.gate(t,1.8,2.77,2.83,3.55)
	reach(shoulder()+Vector2(72,-3),reach_out,true)
	var hand=Cue.gate(t,3.85,4.98,8.71,10.51)
	var lift=sin(PI*smoothstep(4.96,6.68,t))
	reach(shoulder()+Vector2(68-42*smoothstep(5.34,7.42,t),29+23*smoothstep(6.22,7.33,t)-54*lift),hand,true)

func child_pose(t:float)->void:
	var stride=smoothstep(Cue.CALL+1.14,Cue.CALL+3.21,t)
	var step=sin(stride*TAU*2.0)
	bone_thigh1.rotation+=step*.22
	bone_thigh2.rotation-=step*.22
	bone_shin1.rotation+=maxf(step,0.)*.25
	bone_shin2.rotation+=maxf(-step,0.)*.25
	bone_hip.position.y-=absf(step)*12.
	var age=1.095
	bone_head.scale=Vector2.ONE*age
	var peer=sin(PI*smoothstep(Cue.YARD+.33,Cue.YARD+2.8,t))
	bone_hip.position.y-=26.*peer
	bone_torso.rotation+=.13*peer
	var rise=smoothstep(Cue.UP,Cue.UP+1.59,t)
	var cut=smoothstep(Cue.CALL,Cue.CALL+.42,t)
	var lean=sin(PI*smoothstep(Cue.CALL-.23,Cue.CALL+1.03,t))
	var hug=Cue.gate(t,Cue.CALL+1.58,Cue.CALL+3.48,Cue.EMBRACE+.62,Cue.FOLD+.23)
	var observe=smoothstep(Cue.FOLD+.16,Cue.FOLD+2.38,t)
	bone_head.rotation+=-.19-.115*rise+.13*cut+.44*observe-.05*peer
	bone_torso.rotation+=.26*lean+.17*hug
	var hand=Vector2(51,35).lerp(Vector2(63,-34),rise).lerp(Vector2(71,10),cut)
	hand=hand.lerp(Vector2(65,-11),hug).lerp(Vector2(-22,69),observe)
	reach(shoulder()+hand,1.,true,1.,true)
	var need=maxf(hug,smoothstep(Cue.EMBRACE+.93,Cue.FOLD+.56,t))
	reach(shoulder(false)+Vector2(67,7+37.*observe),need,false,1.)

func draw_pose(v:float)->void:
	var up=smoothstep(.08,2.69,v)
	var swing=smoothstep(2.69,4.59,v)
	var weight=sin(PI*smoothstep(4.91,6.08,v))
	bone_head.rotation+=.36*(1.-up)-.1*swing+.21*weight
	bone_torso.rotation+=.13*(1.-up)+.064*weight
	var point=Vector2(31,48).lerp(Vector2(63,-33),up)+Vector2(8,18)*sin(PI*swing)+Vector2(0,13)*weight
	point.y+=14.-14.*swing
	point.y-=14.*smoothstep(-5.86,-3.8,v)
	reach(shoulder()+point,1.,true,1.,v>=-4.)
	var real=smoothstep(3.81,5.06,v)
	if v>=-3.76:
		holds_thread=true
		_sword_manifest=1.
		_sword_linger_timer=.28
		_sword_manifest_mat.set_shader_parameter("manifest",1.)
		_sword_manifest_mat.set_shader_parameter("is_dissolving",0.)
		var item=_dagger_sprites[0]
		item.visible=true
		item.scale.y=1.06*lerpf(.23,1.,smoothstep(-2.82,1.92,v))
		item.modulate=Color(.105,.055,.135,smoothstep(-3.76,-2.85,v)).lerp(Color.WHITE,real)
		dagger_mount.global_rotation=lerpf(2.97,.68,swing)+weight*.135+.027*sin(v*1.7)

func release_pose()->void:
	if holds_thread:
		holds_thread=false
		_dagger_sprites[0].modulate=Color.WHITE
		_dagger_sprites[0].scale.y=1.06
		_sword_linger_timer=.28

func _exit_tree()->void:
	# This player never enters the test-room slow-motion modes.
	pass
