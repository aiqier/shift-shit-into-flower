extends RefCounted

const World = preload("res://scripts/world.gd")
const Table = preload("res://scripts/editor/map_table.gd")

static func add_picker(editor: Control, layer: int, callback: Callable) -> void:
	var picker := MenuButton.new()
	picker.text = "载入关卡 ▾"
	picker.flat = false
	picker.position = Vector2(390,18)
	picker.size = Vector2(275,36)
	editor.add_child(picker)
	var levels := World.LEVELS + [World.DEMO, preload("res://levels/art_study.tres")]
	var menu := picker.get_popup()
	for i in range(levels.size()):
		if layer in levels[i].active_layers:
			menu.add_item(levels[i].title, i)
	menu.id_pressed.connect(func(id: int):
		callback.call(levels[id])
		picker.text = "载入关卡 · " + levels[id].title.get_slice(" / ",0)
	)

static func item(kind: String, cell: Vector2i, facing := Vector2i.RIGHT) -> Dictionary:
	return {"kind":kind, "cell":cell, "facing":facing}

static func surface(level) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var state = World.GameState.from_level(level)
	items.append(item("beetle", state.beetle, state.beetle_facing))
	if state.ball != World.GameState.ABSENT: items.append(item("dung",state.ball))
	if level.opening_dung != World.GameState.ABSENT: items.append(item("opening_dung",level.opening_dung))
	if state.seed != World.GameState.ABSENT:
		items.append(item("plant" if state.plant_growth >= 1 else "seed",state.seed))
	elif state.fruit_remaining > 0 and not level.fruit_in_canopy:
		items.append(item("fruit",level.target))
	if level.ant_nest != World.GameState.ABSENT: items.append(item("nest",level.ant_nest))
	if level.ant_cheese != World.GameState.ABSENT: items.append(item("cheese",level.ant_cheese))
	for cell in state.ant_sections: items.append(item("ant",cell))
	for rival in state.rivals: items.append(item("rival",rival.cell,rival.facing))
	# The decorative props already occupy individual collision cells in obstacles.
	for cell in level.obstacles: items.append(item("gilded_border" if level.is_gilded_cell(cell) else "rock",cell))
	for key in level.initial_pipes:
		if level.initial_pipes[key].get("surface_rock",false): items.append(item("rock",Vector2i(key.x,key.y)))
	for cell in level.surface_water_tiles: items.append(item("surface_water",cell))
	for cell in level.resin_tiles: items.append(item("resin",cell))
	for cell in level.mycelium_tiles: items.append(item("mycelium",cell))
	return items

static func connector_shape(ports: Array) -> String:
	match ports.size():
		0,1: return "end"
		2: return "straight" if Table.DIRECTIONS[ports[0]] == -Table.DIRECTIONS[ports[1]] else "corner"
		3: return "t"
	return "cross"

static func underground(level) -> Array[Dictionary]:
	var items: Array[Dictionary] = [item("worm",level.initial_state.worm)]
	var body: Array=level.initial_state.get("worm_cells",[])
	if body.size()==2:
		items[0].worm_offsets=[Vector2i.ZERO,body[1]-body[0]]
		items[0].worm_joined=level.initial_state.get("worm_joined",false)
		items[0].worm_rejoined=level.initial_state.get("worm_rejoined",false)
	for key in level.initial_pipes:
		if key.z != 2: continue
		var cell := Vector2i(key.x,key.y)
		var pipe: Dictionary = level.initial_pipes[key]
		var fixed: bool = pipe.get("fixed",false) or not level.root_region.has_point(cell)
		var kind: String
		if key == level.water_source: kind = "water"
		elif key == level.root_outlet: kind = "outlet"
		elif pipe.ports.is_empty(): kind = "fixed_block" if fixed else "soil_block"
		else: kind = "fixed_root" if fixed else "root_"+connector_shape(pipe.ports)
		var block := item(kind,cell)
		block.ports = pipe.ports.duplicate()
		if fixed and level.root_region.has_point(cell): block.in_region = true
		if pipe.has("group"): block.group = pipe.group
		items.append(block)
	return items

static func sky(level) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var ports := {}
	for cell in level.canopy_nodes: ports[cell] = []
	for edge in level.canopy_edges:
		ports[edge[0]].append(Table.DIRECTIONS.find(edge[1]-edge[0]))
		ports[edge[1]].append(Table.DIRECTIONS.find(edge[0]-edge[1]))
	for cell in level.canopy_nodes:
		var kind: String = "branch" if level.canopy_nodes[cell]=="branch" else "leaf_"+connector_shape(ports[cell])
		var support := item(kind,cell)
		support.ports = ports[cell]
		if level.canopy_mounts.has(cell): support.mount_offset = level.canopy_mounts[cell]-Vector2(cell)
		items.append(support)
	items.append(item("caterpillar",level.initial_state.caterpillar,level.initial_state.facing))
	if level.fruit_in_canopy: items.append(item("fruit",level.target))
	for cell in level.canopy_rocks: items.append(item("rock",cell))
	return items
