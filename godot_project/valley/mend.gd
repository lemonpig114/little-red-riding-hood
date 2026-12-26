extends Node2D

const Motion=preload("mend_pose.gd")
const Spring=preload("winding.gd")
# All pose and effect cues are in seconds from the Q press.
const END:=Spring.DURATION+.58
var dial=preload("mend_dial.gd").new()
var petals=preload("mend_petals.gd").new()
var clock=AudioStreamPlayer.new()
var chime=AudioStreamPlayer.new()
var v
var age:=-1.
var focus:=Vector2.ZERO
var strike:=false
var detached:=false

func setup(game):
	v=game
	dial.z_index=-1
	petals.z_index=59
	add_child(dial)
	add_child(petals)
	clock.stream=preload("sfx/mend_clock.wav")
	clock.pitch_scale=clock.stream.get_length()/Spring.COMMIT
	chime.stream=preload("sfx/mend_chime.wav")
	chime.volume_db=-8.
	for player in [clock,chime]:
		player.bus=&"SFX"
		add_child(player)
	hide()
	set_process(false)

func begin():
	var h=v.hero
	detached=false
	age=0.
	strike=false
	h._sword_linger_timer=0.
	h._sword_dissolve_vfx_fired=true
	h._blink_stage=-1
	h._blink_cooldown=2.23
	global_position=h.global_position
	scale=h.scale.abs()
	focus=Vector2(35.*h._facing,-193.)
	dial.position=Vector2(0.,-203.)
	clock.volume_db=-6.5
	clock.play()
	present()
	show()
	set_process(true)

func pose(t:float):
	if age<0.:return
	age=t
	global_position=v.hero.global_position
	var palm=Motion.apply(v.hero,age,v.winding.airborne)
	if not strike:focus=to_local(palm)
	# Let the last ratchet die away just before the separate metal strike.
	if t<Spring.COMMIT:clock.volume_db=-6.5-13.*smoothstep(.97,1.13,t)
	if t>=Spring.COMMIT and not strike:
		strike=true
		clock.stop()
		chime.play()
	present()

func advance(dt:float):
	# Keep the release in world space while the player is free to run again.
	if age<Spring.DURATION and not detached:return
	age+=dt
	if age>=END:clear_effect()
	else:present()

func interrupt():
	# A hit after the bell can break the recovery pose, but the paid
	# release still finishes where it happened. No dial fragments then.
	clock.stop()
	if strike:detached=true
	else:clear_effect()

func present():
	dial.present(age)
	var pull=Motion.arc(age,.19,.81,.89,1.12)
	var flash=Motion.arc(age,1.155,1.218,1.228,1.55) if strike else 0.
	var shade=Motion.arc(age,.12,1.12,1.155,1.34)
	var wave=clampf((age-Spring.COMMIT)/.54,0.,1.) if strike else 0.
	# Keep the face readable when the front of the wave crosses her eyes.
	var h=v.hero
	var face=to_local(h.sprite_blink_closed.global_position if h.sprite_blink_closed else h.bone_head.global_position)
	petals.present(age,focus,pull,flash,face)
	v.paper.set_shader_parameter("mend_energy",Vector2(pull,flash))
	v.paper.set_shader_parameter("mend_wave",Vector4(shade,wave,face.x-focus.x,face.y-focus.y))

func _process(_dt):
	# Read the final camera transform after the valley's follow step.
	var xf=get_global_transform_with_canvas()
	var size=get_viewport_rect().size
	var uv=(xf*focus)/size
	v.paper.set_shader_parameter("mend_origin",Vector4(uv.x,uv.y,size.x/xf.x.length(),size.y/xf.y.length()))

func clear_effect():
	age=-1.
	detached=false
	set_process(false)
	hide()
	v.paper.set_shader_parameter("mend_energy",Vector2.ZERO)
	v.paper.set_shader_parameter("mend_wave",Vector4.ZERO)

func cancel():
	clock.stop()
	chime.stop()
	if age<0.:return
	clear_effect()
