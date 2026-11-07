extends RefCounted
## Mutable puzzle state. Level layout and presentation belong to their own owners.

const ABSENT := Vector2i(-9, -9)
const DIRECTIONS := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]

var layer := -1
var beetle := ABSENT
var ball := ABSENT
var ball_rolled := false
var ball_spin := 0.0
var ball_push: Dictionary = {}
var dung_delivery_age := -1.0
var seed := ABSENT
var seed_fall := -1.0
var soil := ABSENT
var soil_pushed := false
var soil_crumbled := false
var soil_delivered := false
var root_growth := 0.0
var soil_scatter_age := 1.0
var worm := ABSENT
var worm_layer := -1
var caterpillar := ABSENT
var facing := Vector2i(1, 0)
var eaten: Array[Vector2i] = []
var fallen_leaves: Dictionary = {}
var bite_age := -1.0
var pupated := false
var pupa_age := 0.0
var cargo_motion: Dictionary = {}
var soil_carried := false
var soil_direction := Vector2i(1, 0)
var ant_turns: Dictionary = {}
var fertilized := false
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
	state.ant_turns.clear()
	for cell in definition.ant_tiles:
		var tile: Dictionary = definition.ant_tiles[cell]
		if tile.get("turnable", false):
			var direction_index := DIRECTIONS.find(tile.get("outgoing", Vector2i.ZERO))
			if direction_index >= 0:
				state.ant_turns[cell] = direction_index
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
