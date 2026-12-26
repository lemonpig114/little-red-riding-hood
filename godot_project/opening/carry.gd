extends RefCounted

# Opening-only additive layer. Actor.perform restores its own clip before every step.
var run=0.
var guard=0.
var phase=0.
var face=1.
var shown_face=1.
var swing=0.
var angular_speed=0.
var previous_speed=0.
var grounded=true
var settle=1.
var center=Vector2.ZERO
var started=false
var support=1.
var caution=0.

# Work in the original rig's space to keep the elbow branch when the actor mirrors.
func solve(h,near,target,weight,relaxed):
	var upper=h.bone_arm1_upper if near else h.bone_arm2_upper
	var lower=h.bone_arm1_lower if near else h.bone_arm2_lower
	var mount=h.dagger_mount if near else h.dagger_mount_2
	var rig=h.rig_root
	var start=rig.to_local(upper.global_position)
	var elbow=rig.to_local(lower.global_position)
	var a=elbow.distance_to(start)
	var b=elbow.distance_to(rig.to_local(mount.global_position))
	var delta=rig.to_local(h.to_global(target))-start
	var length=clampf(delta.length(),absf(a-b)+.5,a+b-.5)
	var flex=acos(clampf((a*a+length*length-b*b)/(2.*a*length),-1.,1.))
	var direction=delta.angle()+flex*(1.-relaxed)
	var joint=start+Vector2.from_angle(direction)*a
	var goal=start+delta.normalized()*length
	var from_upper=upper.rotation
	upper.rotation+=(elbow-start).angle_to(joint-start)
	var forearm=Vector2.from_angle(lerp_angle((goal-joint).angle(),delta.angle(),relaxed))
	var turn=(rig.to_local(mount.global_position)-joint).angle_to(forearm)
	var from_lower=lower.rotation
	lower.rotation+=turn
	# Adjust the lower far shoulder under the cape before blending back to the
	# running swing. Actor.perform restores the original bone positions each tick.
	if not near and relaxed>0.:
		upper.global_position+=(h.to_global(target)-mount.global_position)*weight
	lower.rotation=lerp_angle(from_lower,lower.rotation,weight)
	upper.rotation=lerp_angle(from_upper,upper.rotation,weight)

func pose(h,basket,dt,time):
	var speed=h.velocity.x/h.move_speed
	var floor_now=h.is_on_floor()
	if not grounded and floor_now:settle=0.
	grounded=floor_now
	settle=minf(1.,settle+dt/.36)
	var compression=sin(PI*settle)*(1.-settle)
	var f=float(h._facing)
	face=move_toward(face,f,dt*(14. if face*f<0. else 10.))
	var turn=sin(face*PI*.5)
	# The shared front cutaway has painted, empty hands. Keep the live skeleton
	# throughout the turn and change its facing as the basket crosses the waist.
	if h.turn_front_sprite:h.turn_front_sprite.hide()
	h.skeleton_2d.show()
	if absf(face)<1.:
		if face*f<0.:f=-f
		h.rig_root.scale.x=h._rig_base_scale.x*f*lerpf(.92,1.,absf(turn))
	run=move_toward(run,smoothstep(.52,.95,absf(speed)),dt*3.25)
	guard=move_toward(guard,1. if not grounded else 0.,dt*(6.3 if not grounded else 3.))
	var air=smoothstep(0.,1.,guard)
	var free=smoothstep(0.,1.,run)*(1.-air)
	support=1.-smoothstep(.02,.88,free)
	var look=smoothstep(1.46,1.99,time)*(1.-smoothstep(2.34,3.04,time))
	h.bone_head.rotation+=.099*look+.035*air
	phase+=absf(speed)*dt*10.1
	var wave=sin(phase)
	var lift=air*16.+look*4.+caution*11.
	var target=h.shoulder()+Vector2(f*(49.-free*13.-air*7.-caution*8.),49.+free*11.-lift)
	target.x=absf(target.x)
	target.y+=compression*9.+wave*free*2.3
	# Filter against the shoulder, not world space: the hand still follows jumps and stairs.
	var relative=target-h.rig_root.position
	center=center.lerp(relative,1.-exp(-dt*24.)) if started else relative
	started=true
	angular_speed+=clampf(speed-previous_speed,-1.,1.)*1.38
	previous_speed=speed
	angular_speed+=dt*(106.*(.14*wave*free*f-swing)-13.*angular_speed)
	swing=clampf(swing+dt*angular_speed,-.24,.24)
	basket.rotation=swing*(1.-.72*support)
	var near_offset=Vector2(-7.*support*turn,-30.+support*1.5).rotated(basket.rotation)
	var far_offset=Vector2(7.*turn,-28.5).rotated(basket.rotation)
	var goal=Vector2(center.x*turn,center.y)+h.rig_root.position+Vector2(0,30.)
	# On a facing change the skeleton mirrors before the basket crosses the body.
	# Keep both handles inside the far arm's reach through the front-facing frames.
	if support>.01:
		var shoulder=h.shoulder(false)
		var elbow=h.local_point(h.bone_arm2_lower)
		var radius=shoulder.distance_to(elbow)+elbow.distance_to(h.hand_point(false))-1.
		var allowed=shoulder+(goal+far_offset-shoulder).limit_length(radius)-far_offset
		goal=goal.lerp(allowed,smoothstep(.01,.8,support))
	# Let the load hang from straight arms. Ease back into the tucked pose in flight.
	var relaxed=support*(1.-air)
	var hang=h.shoulder()+Vector2((13.+wave*absf(speed)*4.)*turn,78.)
	solve(h,true,(goal+near_offset).lerp(hang,relaxed),1.,relaxed)
	basket.global_position=h.to_global(h.hand_point()-near_offset)
	var far_target=h.to_local(basket.global_position)+far_offset
	solve(h,false,far_target,1. if support>.999 else support,relaxed)
	h.sprite_hand1_open.hide()
	h.sprite_hand1_fist.show()
	h.sprite_hand1_fist.z_index=35
	h.sprite_arm1_lower.z_index=36
	var closed=smoothstep(.52,.96,support)
	h.sprite_hand2_open.visible=closed<1.
	h.sprite_hand2_fist.visible=closed>0.
	h.sprite_hand2_open.modulate.a=1.-closed
	h.sprite_hand2_fist.modulate.a=closed
	h.sprite_hand2_fist.z_index=32
	h.sprite_arm2_lower.z_index=8
	basket.modulate=h.modulate
	# Mirroring changes the transform determinant. Interpolating the basket
	# across this one discontinuity would leave it one frame behind the fist.
	if shown_face!=f:
		h.rig_root.reset_physics_interpolation()
		basket.reset_physics_interpolation()
		shown_face=f

# The nearer hand remains on the handle while the far one points or picks.
func free_hand(h,target,weight):
	if weight<=0.:return
	h.reach(target,weight,false,1.)
	var show=smoothstep(.03,.48,weight)
	h.sprite_hand2_open.visible=true
	h.sprite_hand2_open.modulate.a=show
	h.sprite_hand2_fist.visible=show<1.
	h.sprite_hand2_fist.modulate.a=1.-show
