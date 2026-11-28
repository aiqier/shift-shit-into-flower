extends RefCounted
## Mutable puzzle state. Level layout and presentation belong to their own owners.

const ABSENT := Vector2i(-9, -9)

var layer := -1
var beetle := ABSENT
var beetle_facing := Vector2i(1, 0)
var water_fall_cell := ABSENT
var water_fall_age := 0.0
var resin_trap_age := -1.0
var cleared_resin: Array[Vector2i] = []
var rivals: Array[Dictionary] = []
var rival_failed := false
var rival_theft: Dictionary = {}
var mushrooms: Array[Vector2i] = []
var ball := ABSENT
var ball_rolled := false
var ball_spin := 0.0
var ball_push: Dictionary = {}
var ant_sections: Array[Vector2i] = []
var ant_walk: Dictionary = {}
var ant_retreat: Array[Vector2i] = []
var ant_retreat_phases: Array[float] = []
var burrow_walk_time := 0.0
var burrow_last_departure := -1.0
var ant_retreat_age := 0.0
var fruit_remaining := 0
var fruit_fall := 1.0
var seed_reveal_age := -1.0
var ant_cut_age := -1.0
var ant_piece_age := -1.0
var dung_delivery_age := -1.0
var seed := ABSENT
var seed_fall := -1.0
var root_growth := 0.0
var plant_growth := 0.0
var seed_water_age := 0.0
var worm := ABSENT
var worm_layer := -1
var worm_cells: Array[Vector2i] = []
var worm_joined := false
var worm_rejoined := false
var caterpillar := ABSENT
var facing := Vector2i(1, 0)
var canopy_runs_used := 0
var eaten: Array[Vector2i] = []
var fallen_leaves: Dictionary = {}
var caterpillar_run: Dictionary = {}
var fallen_rocks: Dictionary = {}
var pupated := false
var pupa_age := 0.0
var fertilized := false
var fertilizer_burned := false
var watered := false
var bloomed := false
var goal_reached := false
var moves := 0
var pipes: Dictionary = {}
var wet: Dictionary = {}
var seed_connected: Dictionary = {}
var message := ""

static func from_level(definition) -> RefCounted:
	var state = load("res://scripts/game_state.gd").new()
	state.restore(definition.initial_state)
	state.pipes = definition.initial_pipes.duplicate(true)
	if state.seed != definition.target:
		state.root_growth=0.0
		state.plant_growth=0.0
		state.fruit_remaining = definition.fruit_pieces
		if definition.fruit_in_canopy and state.fruit_remaining>0: state.fruit_fall=-1.0
	elif not definition.has_mechanic("roots") and not definition.has_mechanic("canopy"):
		state.root_growth=1.0
		state.plant_growth=2.0
	state.layer = definition.start_layer
	state.message = definition.intro
	return state

func capture() -> Dictionary:
	var snapshot: Dictionary = {}
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			snapshot[property.name] = _copy_value(get(property.name))
	return snapshot

func restore(snapshot: Dictionary) -> void:
	for property in get_property_list():
		if not (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not snapshot.has(property.name):
			continue
		var value: Variant = _copy_value(snapshot[property.name])
		var current: Variant = get(property.name)
		if current is Array and value is Array:
			current.assign(value)
		else:
			set(property.name, value)

static func _copy_value(value: Variant) -> Variant:
	if value is Array or value is Dictionary:
		return value.duplicate(true)
	return value
