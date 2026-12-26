extends Node2D

# Local origin follows the camera. A different depth per painted plane.
var air: Sprite2D
var village: Sprite2D
var meadow: Sprite2D
var sails: Sprite2D
const HEADS = preload("art/flock.gd").HEADS
var poses: Array[Sprite2D] = []
var pasture_time := 0.0
var grazing_clock=preload("res://scripts/animal_frames.gd").new()

func _plane(key: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://opening/art/sky_" + key + ".png")
	s.centered = false
	add_child(s)
	return s

func build() -> void:
	air = _plane("air")
	village = _plane("village")
	meadow = _plane("field")
	for i in HEADS.size():
		var patch := Sprite2D.new()
		patch.texture = preload("art/sky_nod.png")
		patch.material = ShaderMaterial.new()
		patch.material.shader = preload("graze.gdshader")
		patch.centered = false
		patch.region_enabled = true
		patch.region_rect = Rect2(2, i * 50 + 2, 32, 46)
		patch.position = Vector2(HEADS[i].x, HEADS[i].y)
		meadow.add_child(patch)
		poses.append(patch)
	sails = _plane("rotor")
	sails.centered = true
	sails.rotation = .38
	update_view(300., -240., 0.)

func update_view(cx: float, cy: float, dt: float) -> void:
	var dy := cy + 240.
	air.position = Vector2(-1270. - cx * .04, -726. - dy * .035)
	village.position = Vector2(-1260. - cx * .22, -716. - dy * .095)
	meadow.position = Vector2(-1244. - cx * .56, -728. - dy * .22)
	pasture_time += dt
	grazing_clock.record("pasture",pasture_time)
	sails.position = meadow.position + Vector2(4660., 499.)
	sails.rotation = wrapf(sails.rotation + .195 * dt, 0., TAU)

func _process(_dt:float) -> void:
	if not is_visible_in_tree() or poses.is_empty():return
	var t:float=grazing_clock.at(grazing_clock.fraction())
	for i in poses.size():
		var cycle := 3.6 + (i * 7 % 13) * .17
		var phase := fposmod(t / cycle + i * .618034, 1.)
		# Retain the original stagger and long holds. Tilt over 0.3 s.
		var width := .15 / cycle
		var grazing := smoothstep(-width,width,phase-1. if phase>.86 else phase)
		if phase>.5 and phase<=.86:grazing=1.-smoothstep(.72-width,.72+width,phase)
		var progress := 1.-grazing if HEADS[i].z==1 else grazing
		var patch := poses[i]
		patch.visible=progress>0.
		if patch.visible:patch.material.set_shader_parameter("pose",progress*16.)
