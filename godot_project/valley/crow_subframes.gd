extends RefCounted

# Load only for an actual encounter. Sharing atlas pages across birds still
# allows Godot to release the textures when the last one leaves the scene.
const INDEX := "res://valley/crow_subframes/frames.gd"
const SIZE := Vector2(384, 432)
var _frames := {}
var _steps := {}

func _init() -> void:
	if not ResourceLoader.exists(INDEX):
		return
	var data = load(INDEX)
	_steps = data.STEPS
	for clip in data.FRAMES:
		var samples: Array[AtlasTexture] = []
		for r in data.FRAMES[clip]:
			if r.is_empty():
				samples.append(null)
				continue
			var frame := AtlasTexture.new()
			frame.atlas = data.PAGES[r[0]]
			frame.region = Rect2(r[1], r[2], r[3], r[4])
			frame.margin = Rect2(Vector2(r[5], r[6]), SIZE - frame.region.size)
			frame.filter_clip = true
			samples.append(frame)
		_frames[clip] = samples

func get_frame(clip: String, index: int, fraction: float, original: Texture2D) -> Texture2D:
	var steps: int = _steps.get(clip, 1)
	# Treat a round-off error on a sampling boundary as the exact boundary.
	var sub := clampi(floori(fraction * steps + 0.000001), 0, steps - 1)
	if sub == 0 or index < 0:
		return original
	var slot := index * (steps - 1) + sub - 1
	var samples: Array = _frames[clip]
	if slot >= samples.size() or samples[slot] == null:
		return original
	return samples[slot]
