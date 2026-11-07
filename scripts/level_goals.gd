extends RefCounted
## Goal evaluation is independent of the level's ending animation.

static func facts(definition, state, has_light: bool) -> Dictionary:
	return {
		"seed": state.seed == definition.target,
		"soil": state.soil_delivered,
		"light": has_light,
		"dung": state.fertilized,
		"water": state.watered,
		"bloom": state.bloomed,
		"pupa": state.pupated and not state.fallen_leaves.has(state.caterpillar),
	}

static func evaluate(definition, state, has_light: bool) -> void:
	state.bloomed = _all_required(definition.plant_requirements, facts(definition, state, has_light))
	state.goal_reached = _all_required(definition.goal_requirements, facts(definition, state, has_light))

static func _all_required(required: PackedStringArray, conditions: Dictionary) -> bool:
	if required.is_empty():
		return false
	for condition in required:
		if not conditions.get(condition, false):
			return false
	return true
