extends "res://silver_stitch/fable/actor.gd"

var stride_weight:=0.
var rush_weight:=0.
var rush_progress:=0.
const CUT_LIGHT=preload("stitch/soft_cut.wav")
const CUT_LIGHT_ALT=preload("stitch/soft_cut_b.wav")
const CUT_HEAVY=preload("stitch/deep_cut.wav")
const CUT_LIGHTS=[CUT_LIGHT,CUT_LIGHT_ALT]
var soft_target=false
var steel_block=false
var cut_sound:AudioStreamPlayer
var cut_light_step:=0
var cut_play_count:=0
var interact=null

func _on_hk_sword_swing(did_hit:bool,kind:String,reach:float,center_y_off:float,half_h:float,angle_deg:float,heavy:bool)->void:
	for shot in get_tree().get_nodes_in_group("crow_shots"):
		if shot.get_parent()==get_parent():
			shot.sword({"origin":position,"facing":_facing,"reach":reach,"center_y_off":center_y_off,"half_h":half_h})
	if is_instance_valid(interact):
		interact.on_sword_swing({
			"did_hit_enemy":did_hit,
			"kind":kind,
			"facing":_facing,
			"origin":global_position,
			"reach":reach,
			"center_y_off":center_y_off,
			"half_h":half_h,
			"angle_deg":angle_deg,
			"heavy":heavy,
		})

func _on_hk_heavy_slam()->void:
	if is_instance_valid(interact):
		interact.on_heavy_slam(global_position,_facing)

func _deliver_hit(enemy,damage,angle,heavy_feedback,index,point,wound)->bool:
	var beast=enemy.get("hedgehog")
	if beast!=null:
		if beast.armored():steel_block=true
		else:soft_target=true
	soft_target=soft_target or (enemy.get("rabbit")!=null or enemy.get("crow")!=null)
	return super._deliver_hit(enemy,damage,angle,heavy_feedback,index,point,wound)

func _confirm_hit(contact:Vector2,direction:Vector2,heavy:bool,killed:bool,stop:float,power:float)->void:
	if steel_block:
		steel_block=false
		if not killed:
			soft_target=false
			_frame_contact(contact,heavy,false)
			_trigger_hitstop(.075)
			_trigger_camera_shake(7.,.093,direction)
			if is_instance_valid(interact):
				interact._play_bank("hit_iron",-2.,.04,.84)
				interact._spawn_sparks(contact,-_facing,18,Color("fffbe6"),Color("ffd05b"))
				interact._spawn_impact_flash(contact,Color("ffebb3"),53.)
			# The normal attack path sets its own recoil after confirmation.
			_trigger_hit_recoil.call_deferred(475.,.145,true)
			return
		soft_target=true
	if not soft_target:
		super._confirm_hit(contact,direction,heavy,killed,stop,power)
		return
	soft_target=false
	var force=Impact.force_for(_attack_kind)
	var strong=force>=Impact.Force.HEAVY
	_frame_contact(contact,strong,killed)
	rig_root.reset_physics_interpolation()
	var pause=[0.,.041,.084,.136][force]
	var kick=[0.,6.,12.,16.][force]
	_trigger_hitstop(pause+(.018 if killed else 0.))
	_trigger_camera_shake(kick,.15 if strong else .085,direction,1.22 if killed else 1.)
	# One flesh sound per confirmed swing, independent of the selected metal hit.
	if not is_instance_valid(cut_sound):
		cut_sound=AudioStreamPlayer.new()
		cut_sound.bus=&"SFX"
		add_child(cut_sound)
	if strong:
		cut_sound.stream=CUT_HEAVY
	else:
		cut_sound.stream=CUT_LIGHTS[cut_light_step%CUT_LIGHTS.size()]
		cut_light_step+=1
	cut_sound.volume_db=-1.6 if strong else -2.2
	cut_sound.pitch_scale=randf_range(.965,1.035)*(.89 if killed else 1.)*(.86 if force==3 else 1.)
	cut_sound.play()
	cut_play_count+=1

func _trigger_blink(speed_mult:float=1.,allow_double:bool=true)->void:
	if not _is_dashing:super._trigger_blink(speed_mult,allow_double)

# Keep the shared controller's timing and input. Only pose the valley puppet.
func _update_pose(dt:float,on_floor:bool,move_dir:float)->void:
	var running:=on_floor and not _is_attacking and not _is_dashing and absf(velocity.x)>36.
	stride_weight=move_toward(stride_weight,clampf(absf(velocity.x)/move_speed,0.,1.) if running else 0.,dt*10.)
	if _is_dashing:
		rush_progress=clampf(1.-_dash_timer/dash_duration,0.,1.)
		rush_weight=smoothstep(0.,.29,rush_progress)*(1.-.26*smoothstep(.68,1.,rush_progress))
	else:
		rush_weight=move_toward(rush_weight,0.,dt*7.)
	if _is_attacking:
		rush_weight=0.
		stride_weight=0.
	super._update_pose(dt,on_floor,move_dir)

func _apply_locomotion_pose(on_floor:bool)->void:
	super._apply_locomotion_pose(on_floor)
	if _is_attacking:return
	var run:=stride_weight if on_floor and anim_player.current_animation=="run" else 0.
	var dash:=rush_weight
	if run+dash<=0.:return
	var phase:=fposmod(anim_player.current_animation_position/maxf(.01,anim_player.current_animation_length)+.08,1.)
	var swing:=cos(TAU*(phase-.03))
	var dip:=sin(TAU*(phase-.005)*2.)
	var carry:=1.-smoothstep(.38,.94,rush_progress)
	var weight:=maxf(run,dash)
	# A small double bounce, then a low driving step and an extended landing.
	bone_hip.position.y=lerpf(bone_hip.position.y,lerpf(-532.+dip*20.,-436.-36.*(1.-carry),dash),weight)
	bone_hip.rotation=lerp_angle(bone_hip.rotation,.025+.075*dash,weight)
	bone_torso.rotation=lerp_angle(bone_torso.rotation,.105+.023*dip+.31*dash,weight)
	bone_head.rotation=lerp_angle(bone_head.rotation,-.09-.28*dash,weight)
	bone_arm1_upper.rotation=lerp_angle(bone_arm1_upper.rotation,lerpf(.17+.47*swing,.82,dash),weight)
	bone_arm2_upper.rotation=lerp_angle(bone_arm2_upper.rotation,lerpf(.16-.41*swing,-.25-.20*carry,dash),weight)
	bone_arm1_lower.rotation=lerp_angle(bone_arm1_lower.rotation,lerpf(-.67+.22*swing,-.38,dash),weight)
	bone_arm2_lower.rotation=lerp_angle(bone_arm2_lower.rotation,lerpf(-.77-.21*swing,-1.44,dash),weight)
	_pose_leg(bone_thigh1,bone_shin1,bone_foot1,phase,Vector2(66.-40.*carry,-22.-12.*carry),weight,dash)
	_pose_leg(bone_thigh2,bone_shin2,bone_foot2,fposmod(phase+.5,1.),Vector2(-61.-22.*carry,-76.+27.*carry),weight,dash)

func _pose_leg(thigh:Bone2D,shin:Bone2D,boot:Bone2D,p:float,drive:Vector2,w:float,dash:float)->void:
	# Trace the support foot backwards at ground speed. The free foot first
	# folds at the knee, then reaches for the next contact.
	var u:=clampf((p-.32)/.68,0.,1.)
	var travel:=move_speed*.48*.32
	var ankle:=Vector2(43.-travel*minf(p/.32,1.),-22.)
	if p>.32:
		ankle.x=lerpf(43.-travel,43.,smoothstep(.14,.87,u))-17.*sin(TAU*u)
		ankle.y-=pow(sin(PI*u),2.)*(39.+18.*cos(PI*u))
	ankle=ankle.lerp(drive,dash)
	var target:Vector2=thigh.get_parent().to_local(global_position+Vector2(ankle.x*_facing,ankle.y))-thigh.position
	var a:=shin.position.length()
	var b:=boot.position.length()
	var dist:=clampf(target.length(),absf(a-b)+.01,a+b-.01)
	var knee:=acos(clampf((dist*dist-a*a-b*b)/(2.*a*b),-1.,1.))
	var upper:=target.angle()-atan2(b*sin(knee),a+b*cos(knee))
	thigh.rotation=lerp_angle(thigh.rotation,upper-shin.position.angle(),w)
	shin.rotation=lerp_angle(shin.rotation,knee+shin.position.angle()-boot.position.angle(),w)
	var pitch:=lerpf(.78*sin(PI*u)*(1.-u),.64 if boot==bone_foot2 else -.08,dash)
	boot.rotation=lerp_angle(boot.rotation,pitch-shin.rotation-thigh.rotation-bone_hip.rotation-rig_root.rotation*_facing,w)

func _play_sfx(kind:String,db:float=-4.,jitter:float=.07,pitch:float=1.)->void:
	super._play_sfx(kind,db,jitter,pitch)
	if is_instance_valid(_sfx) and kind!="footstep" and not (kind=="land" and is_instance_valid(interact)):
		_sfx.play(kind,db,jitter,pitch)

func _trigger_hitstop(duration:float,_scale:float=0.02)->void:
	# Freeze the local encounter only. The story clock and sound must continue.
	_hitstop_timer=maxf(_hitstop_timer,duration)
	_dagger_glow=1.0

func step_ledge_secondary(dt:float,visual_vel:Vector2,near_fist:bool,far_fist:bool,raise_near:bool)->void:
	var saved_vel:=velocity
	velocity=visual_vel
	_update_ground_shadow(false)
	_update_blink(dt)
	_update_sword_manifest(dt)
	_update_dagger_glow(dt)
	_update_secondary_physics(dt)
	# Re-apply hand sprite selection AFTER _update_sword_manifest so fist/open hand isn't overwritten.
	set_ledge_hand_visuals(near_fist,far_fist,raise_near)
	_prev_velocity=visual_vel
	velocity=saved_vel

func apply_ledge_impulse(back_drag:float,vert_impulse:float)->void:
	_drag_vel.x-=back_drag*0.48
	_cloak_drag_vel.x-=back_drag*1.05
	_drag_vel.y+=vert_impulse*22.
	_cloak_drag_vel.y+=vert_impulse*32.
	_spr_cloak_front.y+=back_drag*0.0024-vert_impulse*0.18
	_spr_cloak_back.y+=back_drag*0.0028-vert_impulse*0.22
	_spr_hair_back.y+=back_drag*0.0020-vert_impulse*0.24
	_spr_hair_side_back.y+=back_drag*0.0022-vert_impulse*0.26
	_apply_skirt_impulse(clampf(back_drag/480.,-0.45,0.65),vert_impulse*0.20)

func set_ledge_hand_visuals(near_fist:bool,far_fist:bool,raise_near:bool)->void:
	var near_z:=33 if raise_near else 20
	if dagger_mount:dagger_mount.z_index=near_z
	if sprite_hand1_fist:
		sprite_hand1_fist.z_index=near_z+1
		sprite_hand1_fist.visible=near_fist
	if sprite_hand1_open:
		sprite_hand1_open.z_index=near_z+1
		sprite_hand1_open.visible=not near_fist
	if sprite_arm1_lower:sprite_arm1_lower.z_index=near_z+2
	if sprite_arm1_upper:sprite_arm1_upper.z_index=23
	if sprite_hand2_fist:
		sprite_hand2_fist.z_index=7
		sprite_hand2_fist.visible=far_fist
	if sprite_hand2_open:
		sprite_hand2_open.z_index=7
		sprite_hand2_open.visible=not far_fist
	if sprite_arm2_lower:sprite_arm2_lower.z_index=8
	if sprite_arm2_upper:sprite_arm2_upper.z_index=9

func reset_ledge_visuals()->void:
	restore()
	_turn_front_timer=0.
	_turn_anim_timer=0.
	_dynamic_lean=0.
	if turn_front_sprite:turn_front_sprite.visible=false
	if skeleton_2d:skeleton_2d.visible=true
	if rig_root:
		rig_root.rotation=0.
		rig_root.scale=Vector2(_rig_base_scale.x*float(_facing),_rig_base_scale.y)
	if bone_foot1:bone_foot1.rotation=0.
	if bone_foot2:bone_foot2.rotation=0.
	if bone_skirt_root:bone_skirt_root.rotation=0.
	_update_arm_z_order()
	var hold_weapon:=(_sword_manifest>0.06) if hk_sword_mode else true
	_apply_hand_visual_state(hold_weapon)
	_jump_buffer_timer=0.
	_attack_buffer_timer=0.
	_dash_buffer_timer=0.
	_is_landing=false
	_land_timer=0.
	_was_on_floor=is_on_floor()
	_prev_velocity=velocity



