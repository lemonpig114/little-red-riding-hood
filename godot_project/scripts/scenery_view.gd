extends SubViewport
## Opt in only the 3D scenery. The output texture always keeps its authored
## dimensions, so silhouettes, water sampling and the 2D camera stay aligned.

const LOW_SCALE := 2.0 / 3.0
var cache_when_idle := false
var _full_msaa: Viewport.MSAA
var _full_scale: float

func _ready() -> void:
	_full_msaa = msaa_3d
	_full_scale = scaling_3d_scale
	var settings := get_node_or_null("/root/GameSettings")
	if settings:
		settings.quality_changed.connect(_apply_quality)
		if settings.low_quality:
			_apply_quality(true)

func _apply_quality(low: bool) -> void:
	var samples := Viewport.MSAA_DISABLED if low else _full_msaa
	var factor := _full_scale * LOW_SCALE if low else _full_scale
	if msaa_3d == samples and is_equal_approx(scaling_3d_scale, factor):
		return
	msaa_3d = samples
	scaling_3d_scale = factor
	# Cached scenery such as the stone bridge normally redraws only on
	# sunlight changes. Refresh its existing image once, even during pause.
	if cache_when_idle and is_node_ready() and render_target_update_mode == UPDATE_DISABLED:
		render_target_update_mode = UPDATE_ONCE
