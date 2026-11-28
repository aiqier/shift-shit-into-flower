extends "res://scripts/world.gd"

var icon_kind := ""
var drawing_facing := Vector2i.RIGHT
var editor_items: Array[Dictionary] = []
var selected_cells: Array[Vector2i] = []
var preview_texture: Texture2D
var preview_allowed := true
var board_origin := Vector2(325,110)

func _ready() -> void:
	level=LevelDefinition.new()
	level.target=GameState.ABSENT
	state=GameState.new()
	state.layer=0
	level.eat_limit=3

func canopy_apple_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i]=[]
	if not icon_kind.is_empty(): return cells
	for item in editor_items:
		if item.kind=="fruit": cells.append(item.cell)
	return cells

func origin(_n: int) -> Vector2:
	return board_origin

func grid_scale() -> float:
	return 1.04 if icon_kind.is_empty() else 1.0

func _process(delta: float) -> void:
	visual_clock+=delta
	queue_redraw()

func _unhandled_input(_event: InputEvent) -> void:
	pass

func _draw() -> void:
	if font==null: return
	if not icon_kind.is_empty():
		draw_icon(icon_kind,Vector2(32,42))
		return
	draw_sky_grid()
	var ordered := editor_items.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary):
		if a.cell==b.cell: return a.kind in load("res://scripts/editor/map_table.gd").CANOPY_PORTS and b.kind not in load("res://scripts/editor/map_table.gd").CANOPY_PORTS
		return a.cell.x+a.cell.y<b.cell.x+b.cell.y)
	draw_connections(ordered)
	for item in ordered:
		if item.kind=="fruit": draw_hanging_apple(iso(Vector2(item.cell),2))
	for item in ordered:
		if item.kind=="fruit": continue
		drawing_facing=item.get("facing",Vector2i.RIGHT)
		var p := iso(Vector2(item.cell),2)
		draw_icon(item.kind,p,item)
	for y in range(8):
		for x in range(8):
			var p := iso(Vector2(x,y),1)
			draw_string(font,p+Vector2(-10,14),String.chr(65+y)+str(x+1),HORIZONTAL_ALIGNMENT_LEFT,-1,10,LEAF)
	for i in range(8):
		draw_string(font,iso(Vector2(i,0),1)+Vector2(17,-22),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,15,SUN)
		draw_string(font,iso(Vector2(0,i),1)+Vector2(-31,-20),String.chr(65+i),HORIZONTAL_ALIGNMENT_LEFT,-1,15,SUN)
	for cell in selected_cells:
		outline_cell(cell,WATER)
	if inside(hover):
		if hover not in selected_cells: outline_cell(hover,SUN if preview_allowed else SALMON)
		if preview_texture!=null:
			var p := iso(Vector2(hover),1)
			draw_texture_rect(preview_texture,Rect2(p-Vector2(32,42),Vector2(64,64)),false,Color(1,1,1,0.72 if preview_allowed else 0.35))
	var center := Vector2(325,475)
	for i in range(4):
		var d: Vector2i=DIRECTIONS[i]
		var end := center+Vector2(d.x-d.y,(d.x+d.y)*0.5)*47
		draw_line(center,end,BRANCH,2)
		draw_string(font,end+Vector2(-5,5),KEYS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,18,SUN)

func draw_sky_grid() -> void:
	for y in range(8):
		for x in range(8):
			diamond(iso(Vector2(x,y),0),Color(FOREST,0.12),Color(GRASS,0.4))

func draw_connections(ordered: Array) -> void:
	var table=load("res://scripts/editor/map_table.gd")
	var supports := {}
	for item in ordered:
		if table.CANOPY_PORTS.has(item.kind): supports[item.cell]=item
	var drawn := []
	for cell in supports:
		var item: Dictionary=supports[cell]
		if item.has("mount_offset"):
			var mount := iso(Vector2(cell)+Vector2(item.mount_offset),0)
			draw_canopy_fork(mount,iso(Vector2(cell),0),true,grid_scale())
		for port in table.ports_for(item):
			var d: Vector2i=DIRECTIONS[port]
			var next: Vector2i=cell+d
			if not supports.has(next):
				var p := iso(Vector2(cell),0)
				draw_branch_segment(p,p.lerp(iso(Vector2(next),0),0.5))
				continue
			if [next,cell] in drawn: continue
			drawn.append([cell,next])
			var first := iso(Vector2(cell),0)
			var last := iso(Vector2(next),0)
			draw_branch_segment(first,first.lerp(last,0.5))
			draw_branch_segment(last,last.lerp(first,0.5))

func draw_icon(kind: String,p: Vector2,item: Dictionary={}) -> void:
	var s := 0.72 if not icon_kind.is_empty() else grid_scale()
	if kind=="caterpillar":
		state.facing=drawing_facing
		draw_canopy_actor(p)
		return
	if kind=="fruit":
		draw_fruit(p,1.0)
		return
	if kind=="rock":
		draw_canopy_rock(p,grid_scale()*0.8)
		return
	if not icon_kind.is_empty():
		for port in preload("res://scripts/editor/map_table.gd").ports_for({"kind":kind} if item.is_empty() else item):
			var d: Vector2i=DIRECTIONS[port]
			var tip := p+Vector2((d.x-d.y)*18,(d.x+d.y)*9)*s
			draw_branch_segment(p,tip)
	if kind.begins_with("leaf_"):
		draw_canopy_leaf(p,s,0.0,canopy_leaf_opacity(item.get("cell",GameState.ABSENT)))
