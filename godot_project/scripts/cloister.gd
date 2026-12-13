extends Node2D

const WALL = preload("res://assets/cloister/wall.png")
const BRIDGE = preload("res://assets/cloister/bridge.png")
@onready var old_stage := $"../Ground/StageDecor"


func _ready() -> void:
	old_stage.hide()
	# Mirror the end spans so the stones meet without a hard seam.
	for i in [-1, 0, 1]:
		var wall := Sprite2D.new()
		wall.z_index = -1
		wall.texture = WALL
		wall.flip_h = i != 0
		wall.scale = Vector2(3000.0 / WALL.get_width(), 1.28)
		wall.position = Vector2(i * 3000, 190 - WALL.get_height() * 0.64)
		wall.modulate = Color(0.71, 0.72, 0.75)
		add_child(wall)
		var span := Sprite2D.new()
		span.texture = BRIDGE
		span.region_enabled = true
		span.region_rect = Rect2(0, 114, BRIDGE.get_width(), BRIDGE.get_height() - 114)
		span.centered = false
		span.flip_h = i != 0
		span.scale = Vector2(1200.0 / BRIDGE.get_width(), 0.82)
		span.position = Vector2(i * 1200 - 600, 178)
		add_child(span)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_H:
		visible = not visible
		old_stage.visible = not visible
