extends RefCounted

const Definition=preload("res://scripts/level_definition.gd")
const Table=preload("res://scripts/editor/map_table.gd")
const MOVABLE := ["root_straight","root_corner","root_t","root_end","soil_block","dung"]

static func build(items: Array) -> Dictionary:
	var result := {"level":null,"errors":PackedStringArray()}
	var groups := {}
	for item in items:
		if not groups.has(item.kind): groups[item.kind]=[]
		groups[item.kind].append(item)
	for entry in [["worm","蚯蚓"],["water","水源"],["outlet","植物根"]]:
		if groups.get(entry[0],[]).size()!=1: result.errors.append("请放置且只放置一个"+entry[1])
	if not result.errors.is_empty(): return result
	var worm: Vector2i=groups.worm[0].cell
	var body: Array=[]
	for offset in groups.worm[0].get("worm_offsets",[]): body.append(worm+offset)
	var lower := worm
	var upper := worm
	for item in items:
		if item.kind not in MOVABLE and not item.get("in_region",false): continue
		lower=Vector2i(mini(lower.x,item.cell.x),mini(lower.y,item.cell.y))
		upper=Vector2i(maxi(upper.x,item.cell.x),maxi(upper.y,item.cell.y))
	for cell in body:
		lower=Vector2i(mini(lower.x,cell.x),mini(lower.y,cell.y))
		upper=Vector2i(maxi(upper.x,cell.x),maxi(upper.y,cell.y))
	var region := Rect2i(lower,upper-lower+Vector2i.ONE)
	if region.has_point(groups.water[0].cell) or region.has_point(groups.outlet[0].cell):
		result.errors.append("水源、植物根需放在蚯蚓和活动块围成的矩形滑动区外侧")
		return result
	var definition=Definition.new()
	definition.id="b1_editor_test"
	definition.title="B1 / ROOT TEST"
	definition.active_layers.assign([2])
	definition.start_layer=2
	definition.mechanics=PackedStringArray(["roots"])
	definition.worm_layers.assign([2])
	definition.sliding_roots=true
	definition.root_region=region
	definition.target=groups.outlet[0].cell
	definition.water_source=Vector3i(groups.water[0].cell.x,groups.water[0].cell.y,2)
	definition.root_outlet=Vector3i(definition.target.x,definition.target.y,2)
	definition.initial_state={"worm":worm,"worm_layer":2,"seed":definition.target,"root_growth":1.0}
	if body.size()==2:
		definition.initial_state.worm_cells=body
		definition.initial_state.worm_joined=groups.worm[0].get("worm_joined",false)
		definition.initial_state.worm_rejoined=groups.worm[0].get("worm_rejoined",false)
	definition.intro="Slide the roots to connect water to the plant outlet. ESC returns to the editor."
	var occupied := 0
	for item in items:
		if item.kind=="worm": continue
		var key := Vector3i(item.cell.x,item.cell.y,2)
		definition.initial_pipes[key]={"ports":Table.ports_for(item),"fixed":item.kind not in MOVABLE,"editor_kind":item.kind}
		if item.has("group"): definition.initial_pipes[key].group=item.group
		if region.has_point(item.cell): occupied+=1
	definition.root_empty_cells=region.size.x*region.size.y-occupied
	result.errors.append_array(definition.validate())
	result.level=definition
	return result
