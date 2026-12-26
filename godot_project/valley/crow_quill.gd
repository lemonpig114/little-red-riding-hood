extends "crow_shot.gd"
# One shed quill for the slope until the hedgehog can provide a live socket.
# An embedded projectile never joins this group.
func _ready():
	add_to_group("crow_quills")
	add_to_group("crow_shots")
	steel=true
	stuck=true
	age=1.
	exposed=Vector2(15,56).length()
	_angle=Vector2(15,56).angle()
	z_index=3

func grip():
	return position+Vector2(-15,-56)

func pluck():
	if broken or is_queued_for_deletion():return false
	queue_free()
	return true

func sword(swing:Dictionary)->bool:
	if not super.sword(swing):return false
	remove_from_group("crow_quills")
	return true

# The inherited material and draw code also render this partially buried spine.
