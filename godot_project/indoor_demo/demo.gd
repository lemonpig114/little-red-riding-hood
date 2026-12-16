extends "res://road/road.gd"

const Interior = preload("res://indoor_demo/interior.gd")
var inside

func _ready():
	super()
	DisplayServer.window_set_title("半个钟头 · 外婆家的两声敲门")
	path.girl.position = Vector2(15, -5.95) / Q.UNIT
	path.track()
	clock = 6.
	chase = 6.
	cam = path.feet() + Vector3(1.6, 1.55, 14.)
	show_world(0.)

func show_world(dt):
	super(dt)
	if entering >= 0. or at_house(path.feet()):
		ui.clear()
		ui.hint("外婆家" if entering >= 0. else "E　推开外婆家的门", 1., 0.)

func _input(e):
	if inside == null:
		super(e)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			get_tree().quit()
		elif e.keycode == KEY_R:
			leave_house(second)

func _physics_process(dt):
	if inside != null:
		return
	if entering >= 0. and entering + dt >= 1.55:
		inside = Interior.new()
		var font = SystemFont.new()
		font.font_names = ["Microsoft YaHei", "Noto Sans CJK SC", "SimHei"]
		inside.ui_font = font
		inside.scale = Vector2.ONE * 1.5
		inside.finished.connect(leave_house.bind(true))
		inside.knocked.connect(play_effect)
		add_child(inside)
		return
	super(dt)

func leave_house(revisit):
	inside.set_process_input(false)
	inside.queue_free()
	inside = null
	reset(revisit)

func play_effect(count: int):
	var player = AudioStreamPlayer.new()
	var sound = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data = PackedByteArray()
	data.resize(22050)
	var rng = RandomNumberGenerator.new()
	var low := 0.
	for i in 11025:
		var t := i / 22050.
		var noise := rng.randf_range(-1., 1.)
		low = lerpf(low, noise, .075)
		var v := (low + .38 * sin(650. * t)) * exp(-13. * t)
		if count == 2:
			var u := fmod(t, .064)
			v = noise * exp(-145. * u - 15. * t) + .16 * sin(14200. * t) * exp(-28. * t)
		data.encode_s16(i * 2, int(clampf(v, -1., 1.) * 24000))
	sound.data = data
	player.stream = sound
	inside.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
