extends Node2D
## Entrance-specific opaque brush silhouettes. The old grove is reused
## past the paint joint as an atlas, and flower_hill still uses grove.gd.
const PAINT := ["grove_entry0", "grove_entry1", "grove_entry2"]
const LEGACY := ["grove0", "grove1", "grove2"]
const SPEED := [Vector2(.55,.11), Vector2(.68,.22), Vector2(.86,.39)]
const PIVOT := Vector2(8200,-240)
const ORIGIN := Vector2(6610,-1310)
# Must match tools/dawn_grove_entry.py (source pixels, then scale x2).
const PAD := 192.0
const RIGHT := 1680.0
const OVERLAP := 2.0
var layers: Array[Node2D] = []
var legacy_midground := false


func build(cached: Dictionary) -> void:
	for i in PAINT.size():
		var group := Node2D.new()
		add_child(group)
		layers.append(group)

		var legacy: Texture2D = cached["res://opening/art/"+LEGACY[i]+".png"]
		var strip := AtlasTexture.new()
		strip.atlas = legacy
		strip.filter_clip = true
		strip.region = Rect2(RIGHT-OVERLAP,0.0,legacy.get_width()-RIGHT+OVERLAP,legacy.get_height())
		_plane(group,strip,2.0*(RIGHT-OVERLAP))

		var paint: Texture2D = cached["res://opening/art/"+PAINT[i]+".png"]
		_plane(group,paint,-2.0*PAD)
		# Keep distant atmospheric layer 0; layers 1 & 2 are replaced by the real 3D morning forest!
		if i > 0:
			group.visible = legacy_midground


func set_legacy_midground(on: bool) -> void:
	legacy_midground = on
	for i in range(1, layers.size()):
		layers[i].visible = on


func _plane(parent: Node2D, texture: Texture2D, offset: float) -> void:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = texture
	sprite.scale = Vector2.ONE*2.0
	sprite.position.x = offset
	parent.add_child(sprite)


func update_view(cx: float, cy: float) -> void:
	var delta := Vector2(cx,cy)-PIVOT
	for i in layers.size():
		layers[i].position = ORIGIN + (Vector2.ONE-SPEED[i])*delta

