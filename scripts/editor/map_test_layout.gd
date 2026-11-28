extends RefCounted

const Definition=preload("res://scripts/level_definition.gd")

static func build(items: Array) -> Dictionary:
	var result := {"level":null,"has_target":false,"errors":PackedStringArray()}
	var groups := {}
	for item in items:
		if not groups.has(item.kind): groups[item.kind]=[]
		groups[item.kind].append(item)
	if groups.get("beetle",[]).size()!=1: result.errors.append("请放置且只放置一只主角")
	for entry in [["dung","粪便"],["nest","蚁穴"],["cheese","奶酪"]]:
		if groups.get(entry[0],[]).size()>1: result.errors.append("当前测试最多支持一个"+entry[1])
	var targets: Array=groups.get("plant",[])+groups.get("seed",[])+groups.get("fruit",[])
	if targets.size()>1: result.errors.append("苹果、种子、植物合计只能放一个，作为本次测试目标")
	if groups.has("cheese") and not groups.has("nest"): result.errors.append("放置奶酪时需要一个蚁穴")
	if groups.has("fruit") and (not groups.has("nest") or not groups.has("ant")): result.errors.append("苹果测试需要蚁穴和蚂蚁搬运果肉")
	if not result.errors.is_empty(): return result
	var definition=Definition.new()
	definition.id="f_editor_test"
	definition.title="F / GROUND TEST"
	definition.water_available=true
	definition.target=targets[0].cell if not targets.is_empty() else groups.beetle[0].cell
	definition.initial_state={"beetle":groups.beetle[0].cell,"beetle_facing":groups.beetle[0].get("facing",Vector2i.RIGHT)}
	if groups.has("dung"): definition.initial_state.ball=groups.dung[0].cell
	if groups.has("opening_dung"): definition.opening_dung=groups.opening_dung[0].cell
	if groups.has("nest"): definition.ant_nest=groups.nest[0].cell
	if groups.has("cheese"): definition.ant_cheese=groups.cheese[0].cell
	var ants: Array[Vector2i]=[]
	var rivals: Array[Dictionary]=[]
	for item in items:
		match item.kind:
			"ant": ants.append(item.cell)
			"mycelium": definition.mycelium_tiles.append(item.cell)
			"gilded_border":
				definition.gilded_border=true
				definition.obstacles.append(item.cell)
			"rock": definition.obstacles.append(item.cell)
			"surface_water": definition.surface_water_tiles.append(item.cell)
			"resin": definition.resin_tiles.append(item.cell)
			"rival": rivals.append({"cell":item.cell,"facing":item.get("facing",Vector2i.RIGHT)})
	definition.initial_state.ant_sections=ants
	definition.initial_state.rivals=rivals
	if groups.has("fruit"):
		definition.fruit_pieces=4
	elif not targets.is_empty():
		definition.initial_state.seed=definition.target
		definition.initial_state.root_growth=1.0
		definition.initial_state.plant_growth=2.0
	definition.intro="Test the current ground layout. ESC returns to the editor."
	result.errors.append_array(definition.validate())
	result.level=definition
	result.has_target=not targets.is_empty()
	return result
