extends RefCounted

const Joint=preload("res://scripts/sword_motion.gd")
const CLOTH=preload("bed_audio/real_pocket.wav")
const SET=preload("bed_audio/real_basket_set.wav")
const GLASS=preload("bed_audio/real_setdown.wav")
const STEEL=preload("res://assets/audio/candidates/parry/08_metal_ring.wav")
const LENGTH=9.25
const REST=2.65
const LIP=Vector2(69,-37)
var elapsed=0.
var blade:Sprite2D
var start=Vector2.ZERO
var started=false
var rest_age=-1.

func cue(h,clip,db,pitch):
	var voice=AudioStreamPlayer.new()
	voice.stream=clip
	voice.bus=&"SFX"
	voice.volume_db=db
	voice.pitch_scale=pitch
	h.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func advance(h,dt):
	var old=elapsed
	elapsed=minf(LENGTH,elapsed+dt)
	if elapsed==LENGTH:return
	for beat in [[1.5,SET,-8.,1.04],[2.04,CLOTH,-7.,1.12],[2.71,GLASS,-10.,1.24],
			[3.44,CLOTH,-9.,.74],[4.16,STEEL,-17.,.64],[6.19,STEEL,-9.,1.19],
			[7.24,CLOTH,-8.,1.1],[8.47,CLOTH,-8.,.84]]:
		if old<beat[0] and elapsed>=beat[0]:cue(h,beat[1],beat[2],beat[3])

func crouch(h,w):
	if w<=0.:return
	var hip=h.bone_hip
	var old=hip.transform
	hip.position+=Vector2(-18,443)*w
	var delta=hip.transform.affine_inverse()*old
	for leg in [[h.bone_thigh1,h.bone_shin1,h.bone_foot1],[h.bone_thigh2,h.bone_shin2,h.bone_foot2]]:
		var foot_angle=leg[0].rotation+leg[1].rotation+leg[2].rotation
		var target=delta*(leg[0].transform*leg[1].transform*leg[2].position)
		var joint=Joint.solve_joint(leg[0],leg[1],leg[2].position,target,-1.)
		leg[0].rotation=joint.x
		leg[1].rotation=joint.y
		leg[2].rotation=foot_angle-joint.x-joint.y
	h.bone_torso.rotation+=w*.56
	h.bone_head.rotation-=w*.27

func props(s,h,dt,fold,rattle):
	var b=s.basket
	b.modulate=h.modulate
	b.material.set_shader_parameter("fold",fold)
	b.move_contents(h,dt,0.)
	b.bottle.rotation+=.24*rattle
	b.cake.position+=Vector2(-42,-22)*rattle
	b.bottle.position.x+=46*rattle

func stow(s):
	s.basket.hide()
	s.basket.z_index=31
	s.basket.rotation=0.
	s.basket.material.set_shader_parameter("fold",0.)

# Reveal from the pommel toward the tip. Cropping keeps the guard and etched
# blade at a constant scale, even when only two centimetres are visible.
func draw_steel(h,t):
	if not is_instance_valid(blade):
		blade=Sprite2D.new()
		blade.texture=h._dagger_sprites[0].texture
		blade.centered=false
		blade.region_enabled=true
		blade.z_as_relative=false
		blade.z_index=33
		h.add_child(blade)
	var grip=h.hand_point()
	var axis=LIP-grip
	# Match the real blade, including the hand mount and rig scale.
	var weapon=h._dagger_sprites[0]
	var basis=h.global_transform.affine_inverse()*weapon.global_transform
	var pivot=-weapon.get_rect().position
	var tex=weapon.texture.get_size()
	blade.scale=Vector2(basis.x.length(),basis.y.length())
	var top=maxf(0.,pivot.y-axis.length()/blade.scale.y) if t<6.23 else 0.
	blade.region_rect=Rect2(0,top,tex.x,tex.y-top)
	blade.offset=Vector2(0,top)-pivot
	blade.position=grip
	var turn=smoothstep(6.23,7.12,t)
	var bearing=atan2(axis.y,axis.x)+PI*.5
	blade.rotation=lerpf(bearing,1.14,turn)-.48*smoothstep(8.45,LENGTH,t)
	blade.modulate.a=smoothstep(3.38,3.57,t)
	blade.visible=t>=3.38

func pose(s,h,dt):
	var t=elapsed
	var b=s.basket
	if not started:
		start=h.to_local(b.global_position)
		started=true
	var down=smoothstep(.59,1.6,t)*(1.-smoothstep(4.18,5.96,t))
	var lift=smoothstep(3.47,6.21,t)
	var reach_back=smoothstep(6.7,7.4,t)*(1.-smoothstep(7.74,8.51,t))
	crouch(h,down+.87*reach_back)
	h.bone_head.rotation+=.31*smoothstep(.24,.68,t)*(1.-lift)+.22*reach_back
	h.bone_torso.rotation-=.09*sin(PI*smoothstep(5.61,6.58,t))
	var rummage=sin(11.*t)*smoothstep(1.94,2.35,t)*(1.-smoothstep(3.03,3.46,t))
	var fold=smoothstep(1.82,2.37,t)*(1.-smoothstep(7.15,7.57,t))
	var lift_bag=smoothstep(7.65,8.49,t)
	var tuck=smoothstep(8.26,8.89,t)
	var center=start.lerp(LIP+Vector2(0,5),smoothstep(.42,1.62,t))
	center=center.lerp(Vector2(41,-91),lift_bag).lerp(Vector2(-12,-118),tuck)
	b.global_position=h.to_global(center)
	b.rotation=.04*rummage-.24*tuck
	b.z_index=31 if tuck<.48 else -1
	b.visible=tuck<.85
	props(s,h,dt,fold,rummage)
	var grip=center-Vector2(0,30)
	grip=grip.lerp(LIP+Vector2(6*rummage,-6+4*rummage),smoothstep(1.65,2.29,t))
	grip=grip.lerp(Vector2(49,-270),lift)
	grip=grip.lerp(h.shoulder()+Vector2(67,-12),smoothstep(6.24,7.18,t))
	grip+=Vector2(-12,-19)*smoothstep(8.39,LENGTH,t)
	h.reach(grip,1.,true,1.,t<1.76 or t>3.34)
	var far=center+Vector2(9,-31)
	far.y+=24.*smoothstep(1.68,2.16,t)*(1.-smoothstep(7.34,7.68,t))
	var steady=1.-smoothstep(3.58,4.4,t)+smoothstep(6.69,7.35,t)
	h.reach(far,steady*(1.-smoothstep(8.6,9.17,t)),false,1.,t>7.56)
	h.sprite_hand2_fist.modulate.a=1.
	draw_steel(h,t)
	if t>=LENGTH:stow(s)

func finish(s):
	if is_instance_valid(blade):
		blade.hide()
		blade.queue_free()
	blade=null
	stow(s)

func tidy(s,h,dt):
	if rest_age<0.:return
	rest_age+=dt
	if rest_age>=REST or not h.is_on_floor() or absf(h.velocity.x)>1. or h._is_attacking or h._is_dashing:
		rest_age=-1.
		stow(s)
		return
	var t=rest_age
	var w=smoothstep(0.,.57,t)*(1.-smoothstep(2.04,REST,t))
	var fold=smoothstep(.45,.95,t)*(1.-smoothstep(1.65,2.,t))
	h.bone_head.rotation+=.3*w
	var side=h._facing
	var bag=Vector2(lerpf(-12,49,w)*side,-101)
	h.reach(bag-Vector2(0,29),w,true,1.,true)
	h.reach(bag+Vector2(9*side,-5),fold,false,1.)
	s.basket.global_position=h.to_global(bag)
	s.basket.visible=w>.1
	s.basket.z_index=31 if w>.48 else -1
	props(s,h,dt,fold,fold*sin(t*9.)*.62)
	if t-dt<.64 and t>=.64:cue(h,CLOTH,-10.,1.14)
