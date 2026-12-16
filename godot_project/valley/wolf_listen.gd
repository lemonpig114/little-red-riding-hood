extends "res://valley/wolf_motion.gd"

const Track=preload("talk_track.gd")
const START=3.5
const DURATION=4.
var eyes=Vector2.ZERO

func clip_sources():
	return [["walk",24,"stride"],["settle",12,"brake"],["talk",Track.POS.size(),"talk"]]

func _ready():
	super()
	material=material.duplicate()

func perform(t:float,landing:Vector2,target:Vector2,dt:float):
	var tick=floori(t*24.+.00001)
	if tick<84:
		sample(t,landing)
		eyes=Vector2.ZERO
		material.set_shader_parameter("gaze_shift",eyes)
		return
	position=landing-Vector2(0,190.*scale.y)
	var frame=(tick-84)%Track.POS.size()
	texture=clips.talk[frame]
	var center:Vector2=Track.POS[frame]
	var eye=center-texture.get_size()*.5
	var aim=to_local(target)
	var direction=(aim-eye).normalized()
	# Proportional to the small visible iris. Avoid shifting the lids during blinks.
	var desired=direction*Vector2(1.45,1.25)
	eyes=eyes.lerp(desired,1.-exp(-dt*19.))
	material.set_shader_parameter("iris_center",center)
	material.set_shader_parameter("gaze_shift",Vector2.ZERO if frame in [14,15,16,53,54] else eyes)

