extends RefCounted

# Times are measured from landing. Author in unscaled, right-facing player space.
const Joint=preload("res://scripts/sword_motion.gd")
const FIRST_KNEE=.66
const BOTH_KNEES=.86
var start={}
var folds=[]
var hip_start:Vector2
var rig_scale:Vector2
var rig_tilt:float
var facing:Vector2
var blade:float

func begin(v):
	var h=v.hero
	start.clear()
	folds.clear()
	facing=Vector2(h._facing,1.)
	h.turn_front_sprite.hide()
	h.skeleton_2d.show()
	h.modulate.a=1.
	blade=h._sword_manifest
	hip_start=h.local_point(h.bone_hip)*facing
	# Keep rotation and signed scale separate. Decomposing a mirrored root
	# transform in Godot can re-express its negative X as a half-turn.
	rig_scale=h.rig_root.scale.abs()*facing
	rig_tilt=(h.rig_root.transform.x*facing.x).angle()
	for b in h._parts+[h.bone_skirt_root,h.bone_hair_back,h.bone_hair_side_front,h.bone_hair_side_back]:
		start[b]=b.transform
	# Keep the waist fixed while the hem gathers over the forward knee.
	var waist=h.bone_skirt_root
	for p in waist.get_children():
		if not p is Polygon2D:continue
		var flat=p.polygon
		var folded=flat.duplicate()
		for j in flat.size():
			var pt=(flat[j]+p.position+waist.position)*h._rig_base_scale
			var front=smoothstep(-38.,46.,pt.x)
			var lower=smoothstep(-20.,34.,pt.y)
			var slide=Vector2(20.+3.*front,-24.-6.*(1.-front))
			folded[j]+=slide*lower/h._rig_base_scale
		folds.append([p,flat,folded])

func leg(h,thigh,shin,foot,ankle,pitch,w):
	var target=thigh.get_parent().to_local(h.to_global(ankle*facing))
	var solution=Joint.solve_joint(thigh,shin,foot.position,target,-1.)
	thigh.rotation=lerp_angle(thigh.rotation,solution.x,w)
	shin.rotation=lerp_angle(shin.rotation,solution.y,w)
	foot.rotation=lerp_angle(foot.rotation,pitch-h.bone_hip.rotation-solution.x-solution.y,w)

func arm(h,upper,lower,hand,offset,w):
	var wrist=h.local_point(upper)+offset*facing
	var target=h.bone_torso.to_local(h.to_global(wrist))
	var solution=Joint.solve_joint(upper,lower,hand.position,target,1.)
	upper.rotation=lerp_angle(upper.rotation,solution.x,w)
	lower.rotation=lerp_angle(lower.rotation,solution.y,w)
	hand.rotation=lerp_angle(hand.rotation,0.,w)

func cloth(h,t,drop,fold):
	var lag=sin(PI*smoothstep(.23,.80,t))
	var rest=smoothstep(.71,1.41,t)
	h.bone_skirt_root.rotation*=1.-drop
	for f in folds:
		var mesh=f[1].duplicate()
		for i in mesh.size():mesh[i]=mesh[i].lerp(f[2][i],fold)
		f[0].polygon=mesh
	var mantle=.12*lag-.63*rest
	h.bone_cloak_back.rotation=lerp_angle(h.bone_cloak_back.rotation,mantle,drop)
	h.bone_cloak_front.rotation=lerp_angle(h.bone_cloak_front.rotation,mantle,drop)
	h.bone_hair_back.rotation=lerp_angle(h.bone_hair_back.rotation,.14*lag-.58*rest,drop)
	h.bone_hair_side_front.rotation=lerp_angle(h.bone_hair_side_front.rotation,-.32*rest,drop)
	h.bone_hair_side_back.rotation=lerp_angle(h.bone_hair_side_back.rotation,-.28*rest,drop)
	for item in h._wind_mats:
		var m=item.mat
		m.set_shader_parameter("strength",item.base_strength*(1.-.95*rest))
		if item.skirt_layer>=0:
			var idx=item.skirt_layer
			m.set_shader_parameter("skirt_swing",Vector2(h._skirt_ang1[idx],h._skirt_ang2[idx])*(1.-drop))
			m.set_shader_parameter("skirt_leg_spread",Vector2(h._skirt_leg_back,h._skirt_leg_front)*(1.-drop))
			m.set_shader_parameter("skirt_flutter",.52*(1.-rest))
			m.set_shader_parameter("skirt_flare",h._skirt_flare_state.x*(1.-drop))
		elif item.is_cloak:
			m.set_shader_parameter("drag_offset",h._cloak_drag_pos.lerp(Vector2(-16.,-84.)*lag+Vector2(-22.,-53.)*rest,drop))
		else:
			m.set_shader_parameter("drag_offset",h._drag_pos*item.drag_scale*(1.-drop))

func apply_pose(v,seconds):
	var h=v.hero
	var t=maxf(0.,seconds)
	var plant=smoothstep(0.,.21,t)
	var recoil=sin(PI*smoothstep(0.,.34,t))
	var buckle=smoothstep(.16,.43,t)
	var fall=pow(clampf((t-.31)/(FIRST_KNEE-.31),0.,1.),1.74)
	var sink=smoothstep(FIRST_KNEE,.99,t)
	var bow=smoothstep(.77,1.31,t)
	var impact=sin(PI*smoothstep(FIRST_KNEE,.82,t))
	for b in start:b.transform=start[b]
	h.rig_root.scale=rig_scale.lerp(h._rig_base_scale*facing,plant)
	h.rig_root.rotation=rig_tilt*(1.-plant)
	var pelvis=hip_start.lerp(Vector2(8.,-139.),plant)
	pelvis+=Vector2(-6.,3.)*recoil+Vector2(-5.,17.)*buckle
	pelvis+=Vector2(7.,55.)*fall+Vector2(-25.,18.)*sink+Vector2(-2.,3.)*impact
	h.bone_hip.global_position=h.to_global(pelvis*facing)
	h.bone_hip.rotation*=1.-plant
	var near=smoothstep(.28,FIRST_KNEE,t)
	var far=smoothstep(.54,BOTH_KNEES,t)
	var foot1=Vector2(-21.,-23.).lerp(Vector2(-47.,-16.),near)
	var foot2=Vector2(23.,-25.).lerp(Vector2(-29.,-22.),far)
	foot1.y-=6.*sin(near*PI)
	foot2.y-=10.*sin(far*PI)
	leg(h,h.bone_thigh1,h.bone_shin1,h.bone_foot1,foot1,1.65*near,plant)
	leg(h,h.bone_thigh2,h.bone_shin2,h.bone_foot2,foot2,1.68*far,plant)
	var lean=-.20*recoil+.15*buckle+.22*fall+.13*impact+.37*bow
	h.bone_torso.rotation=lerp_angle(h.bone_torso.rotation,lean,smoothstep(0.,.14,t))
	h.bone_head.rotation=lerp_angle(h.bone_head.rotation,-.11*recoil-.16*fall+.22*sink+.35*smoothstep(.88,1.37,t),plant)
	h._apply_blink_frame(roundi(3.*smoothstep(.27,.58,t)))
	if h._sword_manifest_mat:
		h._sword_manifest_mat.set_shader_parameter("manifest",blade*(1.-smoothstep(0.,.27,t)))
		h._sword_manifest_mat.set_shader_parameter("is_dissolving",1.)
	var release=smoothstep(.02,.33,t)
	var reach=smoothstep(.38,.78,t)
	var slack=smoothstep(.79,1.20,t)
	arm(h,h.bone_arm1_upper,h.bone_arm1_lower,h.bone_hand1,Vector2(-19.+31.*reach-8.*slack,65.),release)
	arm(h,h.bone_arm2_upper,h.bone_arm2_lower,h.bone_hand2,Vector2(12.+15.*reach-23.*slack,64.),release)
	h.set_ledge_hand_visuals(blade>.1 and t<.18,false,false)
	cloth(h,t,smoothstep(.05,.52,t),smoothstep(.23,.94,t))
