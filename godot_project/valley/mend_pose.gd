extends RefCounted

# Layered after perform() has saved the clean locomotion pose. The target
# lives on the torso so the palms breathe together, including when mirrored.
const Joint=preload("res://scripts/sword_motion.gd")

static func arc(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func wrist(upper,lower,hand,goal:Vector2,tilt:float,w:float):
	var angles=Joint.solve_joint(upper,lower,hand.position,goal,1.)
	upper.rotation=lerp_angle(upper.rotation,angles.x,w)
	lower.rotation=lerp_angle(lower.rotation,angles.y,w)
	hand.rotation=lerp_angle(hand.rotation,tilt,w)

static func suspended(h,t:float):
	# Unweight the legs in sequence, with the trailing knee bent and toes
	# tipped downward. The release blends back into the live falling pose.
	var back=arc(t,.035,.43,1.316,1.55)
	var front=arc(t,.101,.59,1.285,1.545)
	var fold=arc(t,.66,1.115,1.17,1.402)
	var extend=arc(t,1.176,1.366,1.366,1.54)
	var lead=arc(t,.615,1.074,1.127,1.353)
	h.bone_thigh1.rotation=lerp_angle(h.bone_thigh1.rotation,-.06-.098*fold+.047*extend,back)
	h.bone_shin1.rotation=lerp_angle(h.bone_shin1.rotation,.59+.32*fold-.22*extend,back)
	h.bone_foot1.rotation=lerp_angle(h.bone_foot1.rotation,.23-.11*fold+.18*extend,back)
	h.bone_thigh2.rotation=lerp_angle(h.bone_thigh2.rotation,-.32-.297*lead+.11*extend,front)
	h.bone_shin2.rotation=lerp_angle(h.bone_shin2.rotation,.46+.151*lead-.076*extend,front)
	h.bone_foot2.rotation=lerp_angle(h.bone_foot2.rotation,.51+.12*lead+.04*extend,front)
	h.bone_torso.rotation=lerp_angle(h.bone_torso.rotation,-.036,back)
	h.bone_head.rotation=lerp_angle(h.bone_head.rotation,0.,front)

static func apply(h,t:float,air:bool)->Vector2:
	if air:suspended(h,t)
	var close=arc(t,.012,.425,1.267,1.546)
	var far=arc(t,.051,.393,1.238,1.514)
	var bow=arc(t,.075,.54,1.135,1.327)
	var breath=arc(t,.24,.73,.77,1.098)
	var gather=arc(t,.785,1.09,1.12,1.251)
	var release=arc(t,1.135,1.293,1.305,1.529)
	h.bone_torso.rotation+=.109*bow-.034*breath+.075*gather-.083*release
	h.bone_head.rotation+=.217*bow+.06*gather-.067*arc(t,1.18,1.334,1.334,1.54)
	h._apply_blink_frame(roundi(3.*arc(t,.12,.316,1.236,1.383)))

	# Draw both palms in under the chin, then let the wrists separate
	# slightly after the chest opens. Keep the feet planted on the ground.
	var rise=arc(t,.157,.579,1.294,1.505)
	var cup=Vector2(162.-34.*rise-21.*gather+48.*release,-74.-46.*rise-11.*breath-17.*gather-4.*release)
	var open=arc(t,1.19,1.347,1.36,1.534)
	wrist(h.bone_arm1_upper,h.bone_arm1_lower,h.bone_hand1,cup+Vector2(-9.-19.*open,23.+28.*open),-.38*rise+.31*open,close)
	wrist(h.bone_arm2_upper,h.bone_arm2_lower,h.bone_hand2,cup+Vector2(11.+18.*open,14.-16.*open),-.17*rise-.19*open,far)
	if t<.20 and h._sword_manifest>0.:
		h._sword_manifest=minf(h._sword_manifest,1.-smoothstep(0.,.136,t))
		if h._sword_manifest_mat:
			h._sword_manifest_mat.set_shader_parameter("is_dissolving",1.)
			h._sword_manifest_mat.set_shader_parameter("manifest",h._sword_manifest)
	if close>.005:h.set_ledge_hand_visuals(h._sword_manifest>.1,false,close>.24)

	# Air first catches the hair, then fills the cloak, then lifts the
	# individual skirt layers. Leave their existing wind springs running.
	var draft=.65*arc(t,.12,.75,.842,1.41)+.98*arc(t,1.155,1.285,1.29,1.53)
	var lift=arc(t,.182,.805,.92,1.447)
	var roll=sin(9.9*t-2.4)*lift
	var swell=arc(t,1.169,1.323,1.336,1.55)
	var billow=(.70*lift+1.17*swell)*(1.27 if air else 1.)+.085*roll
	h.bone_cloak_back.rotation+=.151*billow-.067*bow
	h.bone_cloak_front.rotation+=.066*billow-.068*bow
	h.bone_hair_back.rotation+=.195*draft-.24*bow+.042*roll
	h.bone_hair_side_back.rotation+=.099*lift-.158*bow
	h.bone_hair_side_front.rotation-=.171*bow+.045*lift
	for item in h._wind_mats:
		if item.is_cloak:
			item.mat.set_shader_parameter("drag_offset",h._cloak_drag_pos+Vector2(-74.*billow,-106.*billow-22.*roll))
		elif item.skirt_layer<0:
			item.mat.set_shader_parameter("drag_offset",(h._drag_pos+Vector2(-48.,-68.)*draft)*item.drag_scale)
		else:
			var idx=item.skirt_layer
			var delay=.022*idx
			var hem=.62*arc(t,.21+delay,.84+delay,.97,1.411)
			hem+=1.12*arc(t,1.18+delay,1.315+delay,1.344+delay,1.55)
			var wave=sin(11.5*t-.73*idx)
			var flare=item.mat.get_shader_parameter("skirt_flare")
			var flutter=item.mat.get_shader_parameter("skirt_flutter")
			item.mat.set_shader_parameter("skirt_flare",flare+hem*(.148 if air else .081))
			item.mat.set_shader_parameter("skirt_flutter",flutter+hem*(1.12+.31*wave))
			item.mat.set_shader_parameter("skirt_swing",Vector2(h._skirt_ang1[idx],h._skirt_ang2[idx])+Vector2(.049,.112+.045*wave)*hem)
	return h.bone_torso.to_global(cup+Vector2(12,-18))
