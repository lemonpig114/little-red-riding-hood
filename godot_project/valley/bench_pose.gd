extends RefCounted
# Poses are authored in the actor's unscaled 2D space. The ankle and pelvis
# constraints are evaluated in the actual rig basis, including the opening scale.
const Joint=preload("res://scripts/sword_motion.gd")
const HIP=Vector2(-42.,-86.)
const ANKLE_L=Vector2(-9.,-23.)
const ANKLE_R=Vector2(34.,-23.)
const BAG=Vector2(-111.,-84.)
var fabrics=[]
var drape=-1.

func bind(h):
	# Retain each authored UV lattice, triangle list and silhouette. The upper
	# third is fastened at the waist. A controlled fold covers both knees, then
	# the loose hem turns down over the front edge of the oak.
	var waist=h.bone_skirt_root
	for part in waist.get_children():
		if not part is Polygon2D:continue
		var fold=part.polygon.duplicate()
		for i in fold.size():
			var p=(fold[i]+part.position+waist.position)*.24
			var u=clampf((p.x+61.)/120.,0.,1.)
			var hang=smoothstep(-28.,35.,p.y)
			var reach=smoothstep(-32.,20.,p.y+u*13.)
			var lap=smoothstep(.06,.86,u)
			var x=p.x*(1.-.16*hang)+(15.+29.*lap)*reach+7.*hang
			var y=p.y-(15.+15.*lap)*reach+3.*hang
			fold[i]=Vector2(x,y)/.24-part.position-waist.position
		fabrics.append([part,part.polygon,fold])

func gather(h,w):
	if not is_equal_approx(w,drape):
		drape=w
		for f in fabrics:
			var mesh:PackedVector2Array=f[1].duplicate()
			for i in mesh.size():mesh[i]=mesh[i].lerp(f[2][i],w)
			f[0].polygon=mesh
	# Idle motion still drives the hem and cloak, at reduced amplitude.
	for item in h._wind_mats:
		var idx=item.skirt_layer
		var m=item.mat
		if idx>=0:
			var quiet=1.-.86*w
			m.set_shader_parameter("skirt_swing",Vector2(h._skirt_ang1[idx],h._skirt_ang2[idx])*quiet)
			m.set_shader_parameter("skirt_leg_spread",Vector2(h._skirt_leg_back,h._skirt_leg_front)*quiet)
			m.set_shader_parameter("skirt_flutter",.65-.43*w)
		elif item.is_cloak:
			m.set_shader_parameter("drag_offset",h._cloak_drag_pos.lerp(Vector2(46.,-73.),.91*w))
			m.set_shader_parameter("strength",item.base_strength*(1.-.70*w))

func release(h):
	for f in fabrics:
		if is_instance_valid(f[0]):f[0].polygon=f[1]
	fabrics.clear()
	drape=-1.
	h.restore()
	h._apply_blink_frame(0)
	h._update_arm_z_order()
	h.sprite_hand2_open.z_index=7

func foot(h,thigh,shin,boot,end,weight):
	var desired=thigh.get_parent().to_local(h.to_global(end))
	var joint=Joint.solve_joint(thigh,shin,boot.position,desired,-1.)
	thigh.rotation=lerp_angle(thigh.rotation,joint.x,weight)
	shin.rotation=lerp_angle(shin.rotation,joint.y,weight)
	var pitch=-shin.rotation-thigh.rotation-h.bone_hip.rotation-h.rig_root.rotation
	boot.rotation=lerp_angle(boot.rotation,pitch,weight)

func pose(h,w,lean,contact,age,settle,bag,to_bag):
	var breath=sin(age*2.03)
	var sleepy=smoothstep(6.0,7.4,age)*contact
	var settle_head=smoothstep(0.,1.,age)*contact
	var inspect=sin(smoothstep(0.,2.75,age)*PI)*contact
	var pause=sin(PI*w)
	var hip=h.bone_hip
	var center=h.local_point(hip).lerp(HIP,w)
	center+=Vector2(2.*pause,10.*pause+settle)
	hip.global_position=h.to_global(center)
	hip.rotation*=1.-w
	h.bone_torso.rotation=lerp_angle(h.bone_torso.rotation,
			.014*breath-.065+.14*inspect+.072*sleepy,w)+.305*lean
	h.bone_head.rotation+=.19*lean+w*(.022*breath+.10-.112*settle_head+.195*sleepy+.16*inspect)
	var pin=smoothstep(.0,.017,w)
	foot(h,h.bone_thigh1,h.bone_shin1,h.bone_foot1,
			Vector2(-21.12,-22.84).lerp(ANKLE_L,w),pin)
	foot(h,h.bone_thigh2,h.bone_shin2,h.bone_foot2,
			Vector2(22.80,-24.76).lerp(ANKLE_R,w),pin)
	h.bone_cloak_back.rotation-=.18*w
	h.bone_cloak_front.rotation-=.115*w
	h.bone_skirt_root.rotation*=1.-w
	gather(h,smoothstep(.0,.91,w))
	h.sprite_hand2_fist.modulate.a=1.
	h.sprite_hand2_open.modulate.a=1.
	var knee=h.local_point(h.bone_shin1)
	var palm=knee+Vector2(-19.,-20.+1.25*breath)
	var adjust=bag+Vector2(-6.,-24.).lerp(Vector2(6.,-21.),w)
	h.reach(palm.lerp(adjust,to_bag),maxf(to_bag,w),true,1.,to_bag>.48)
	h.reach(knee+Vector2(1.,-20.+breath),w,false,1.)
	if sleepy>.48:h._apply_blink_frame(3)
	elif sleepy>.28:h._apply_blink_frame(2)
	elif sleepy>.11:h._apply_blink_frame(1)
	elif w<.96:h._apply_blink_frame(0)

