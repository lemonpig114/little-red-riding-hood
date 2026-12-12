extends Node2D

const MIST = preload("res://assets/cloister/mist.png")
const BRIDGE = preload("res://assets/cloister/bridge.png")
@onready var old_stage := $"../Ground/StageDecor"
@onready var camera: Camera2D = $"../Player/Camera2D"
var arcade := Sprite2D.new()


func _ready() -> void:
	old_stage.hide()
	arcade.texture = MIST
	arcade.scale = Vector2(1.56, 1.18)
	arcade.modulate = Color(0.70, 0.74, 0.78)
	add_child(arcade)
	# Mirror the end spans so the stones meet without a hard seam.
	for i in [-1, 0, 1]:
		var span := Sprite2D.new()
		span.texture = BRIDGE
		span.region_enabled = true
		span.region_rect = Rect2(0, 114, BRIDGE.get_width(), BRIDGE.get_height() - 114)
		span.centered = false
		span.flip_h = i != 0
		span.scale = Vector2(1200.0 / BRIDGE.get_width(), 0.82)
		span.position = Vector2(i * 1200 - 600, 178)
		add_child(span)


func _process(_delta: float) -> void:
	var center := camera.get_screen_center_position()
	var half := get_viewport_rect().size * 0.5 / camera.zoom
	arcade.scale.x = maxf(1.56, (half.x * 2.0 + 840.0) / MIST.get_width())
	arcade.scale.y = maxf(1.18, (half.y + 350.0) / MIST.get_height())
	arcade.position.x = center.x - clampf(center.x * 0.22, -410.0, 410.0)
	arcade.position.y = minf(290.0, center.y - half.y + MIST.get_height() * arcade.scale.y - 2.0) - MIST.get_height() * arcade.scale.y * 0.5


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_F8:
		visible = not visible
		old_stage.visible = not visible
