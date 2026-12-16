extends Node
# Scrub stills for shot composition. Never used during play or the real-time reel.
const Cue=preload("res://silver_stitch/fable/guide.gd")
var frame:=0
var scene
var sequence:PackedStringArray
var out:=""

func _ready()->void:
	scene=get_parent()
	var args=OS.get_cmdline_user_args()
	var off=args.find("survey")
	sequence=args[off+1].split(",")
	out=ProjectSettings.globalize_path("res://../exports/fable/"+args[off+2])
	DirAccess.make_dir_recursive_absolute(out)

func _process(_dt:float)->void:
	var shot=int(frame/4)
	if shot>=sequence.size():return
	var token=sequence[shot]
	var value=token.substr(1).to_float()
	scene.phase=scene.Beat.RECALL
	scene.at=value
	scene.elapsed=value+10.
	scene.contact=-1.
	var x=Cue.MARK
	if token.begins_with("w"):
		scene.phase=scene.Beat.WOLF
		x=scene.walk.START
	if token.begins_with("b"):
		scene.phase=scene.Beat.STRIKE
		scene.contact=value
	if token.begins_with("x"):
		scene.phase=scene.Beat.BEYOND
		x=value
		scene.contact=7.
		scene.crossing=value+1.
	var g=scene.walk.girl
	g.position=Vector2(x,-Cue.ground(x))/Cue.UNIT
	g.restore()
	g.velocity=Vector2.ZERO
	g._update_animation(true,0.,false)
	g._update_pose(1./60.,true,0.)
	g.remember()
	if scene.phase>=scene.Beat.STRIKE:
		g.release_pose()
		g._sword_manifest=0.
		g._dagger_sprites[0].visible=false
	scene.render(0.)
	frame+=1
	if frame%4==0:
		await RenderingServer.frame_post_draw
		var img=get_viewport().get_texture().get_image()
		img.save_png(out+"/%03d.png"%shot)
		if shot+1>=sequence.size():get_tree().quit()
