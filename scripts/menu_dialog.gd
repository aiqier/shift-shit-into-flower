extends ColorRect

func _ready() -> void:
	get_viewport().size_changed.connect(fit_viewport)
	visibility_changed.connect(fit_viewport)
	fit_viewport()

func fit_viewport() -> void:
	if not is_visible_in_tree(): return
	var bounds := get_viewport_rect()
	global_position=bounds.position
	size=bounds.size
	$Center.position=Vector2.ZERO
	$Center.size=bounds.size
	$Center.queue_sort()
