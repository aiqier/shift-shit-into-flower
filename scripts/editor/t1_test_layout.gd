extends RefCounted

const Definition=preload("res://scripts/level_definition.gd")
const Table=preload("res://scripts/editor/map_table.gd")

static func build(items: Array, bites: int) -> Dictionary:
	var result := {"level":null,"fruit_cells":[],"errors":PackedStringArray()}
	var definition=Definition.new()
	definition.id="t1_editor_test"
	definition.title="T1 / SKY TEST"
	definition.active_layers.assign([0,1])
	definition.start_layer=0
	definition.mechanics=PackedStringArray(["canopy"])
	definition.eat_limit=clampi(bites,1,8)
	definition.plant_requirements=PackedStringArray(["dung"])
	definition.goal_requirements=PackedStringArray(["pupa"])
	var ports := {}
	var actors: Array[Dictionary]=[]
	for item in items:
		var cell: Vector2i=item.cell
		if Table.CANOPY_PORTS.has(item.kind):
			definition.canopy_nodes[cell]="branch" if item.kind=="branch" else "leaf"
			var facing: Vector2i=item.get("facing",Vector2i.RIGHT)
			var turns: int=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP].find(facing)
			ports[cell]=[]
			for port in Table.CANOPY_PORTS[item.kind]:
				var direction: Vector2i=Table.DIRECTIONS[port]
				for i in range(maxi(0,turns)): direction=Vector2i(-direction.y,direction.x)
				ports[cell].append(direction)
		elif item.kind=="caterpillar": actors.append(item)
		elif item.kind=="fruit": result.fruit_cells.append(cell)
		elif item.kind=="rock": definition.canopy_rocks.append(cell)
	if actors.size()!=1: result.errors.append("请放置且只放置一只毛毛虫")
	elif definition.canopy_nodes.get(actors[0].cell)!="leaf": result.errors.append("毛毛虫必须放在叶子上")
	for cell in result.fruit_cells+definition.canopy_rocks:
		if not definition.canopy_nodes.has(cell): result.errors.append("%s 上的物件需要叶子或树枝承托" % (String.chr(65+cell.y)+str(cell.x+1)))
	if not result.errors.is_empty(): return result
	definition.target=actors[0].cell
	definition.initial_state={"caterpillar":actors[0].cell,"facing":actors[0].get("facing",Vector2i.RIGHT)}
	for cell in ports:
		for direction in ports[cell]:
			var next: Vector2i=cell+direction
			if next.x<0 or next.y<0 or next.x>=8 or next.y>=8:
				if not definition.canopy_mounts.has(cell): definition.canopy_mounts[cell]=Vector2(cell)+Vector2(direction)*0.75
				continue
			if not ports.has(next): continue
			if [next,cell] not in definition.canopy_edges: definition.canopy_edges.append([cell,next])
	result.errors.append_array(definition.validate())
	result.level=definition
	return result
