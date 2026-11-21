extends "res://scripts/world.gd"

var icon_kind := ""
var drawing_facing := Vector2i.RIGHT
var editor_items: Array[Dictionary] = []
var selected_cells: Array[Vector2i] = []
var preview_texture: Texture2D
var preview_allowed := true
var board_origin := Vector2(325,110)

func _ready() -> void:
	font=ThemeDB.fallback_font
	grass_tiles=load("res://assets/terrain/grass_tiles.png")
	level=LevelDefinition.new()
	level.target=GameState.ABSENT
	state=GameState.new()
	state.layer=0
	level.eat_limit=3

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
		drawing_facing=item.get("facing",Vector2i.RIGHT)
		var p := iso(Vector2(item.cell),2)
		draw_icon(item.kind,p)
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
		outline_cell(hover,SUN if preview_allowed else SALMON)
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
		var turns: int=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP].find(item.get("facing",Vector2i.RIGHT))
		for port in table.CANOPY_PORTS[item.kind]:
			var d: Vector2i=DIRECTIONS[port]
			for i in range(maxi(0,turns)): d=Vector2i(-d.y,d.x)
			var next: Vector2i=cell+d
			if not supports.has(next) or [next,cell] in drawn: continue
			drawn.append([cell,next])
			draw_line(iso(Vector2(cell),0),iso(Vector2(next),0),SOIL,7*grid_scale())
			draw_line(iso(Vector2(cell),0),iso(Vector2(next),0),BRANCH,4*grid_scale())

func draw_icon(kind: String,p: Vector2) -> void:
	var s := 0.72 if not icon_kind.is_empty() else grid_scale()
	if kind=="caterpillar":
		state.facing=drawing_facing
		draw_canopy_actor(p)
		return
	if kind=="fruit":
		draw_fruit(p,1.0)
		return
	if kind=="rock":
		rock(p)
		return
	var ports: Array=load("res://scripts/editor/map_table.gd").CANOPY_PORTS.get(kind,[])
	var turns: int=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP].find(drawing_facing)
	for port in ports:
		var d: Vector2i=DIRECTIONS[port]
		for i in range(maxi(0,turns)): d=Vector2i(-d.y,d.x)
		var tip := p+Vector2((d.x-d.y)*36,(d.x+d.y)*18)*s
		draw_line(p,tip,SOIL,7*s)
		draw_line(p,tip,BRANCH,4*s)
	if kind.begins_with("leaf_"):
		draw_canopy_leaf(p,LEAF,s*0.76)
	elif kind=="branch":
		draw_rect(Rect2(p-Vector2(3,2)*s,Vector2(6,4)*s),BRANCH)
