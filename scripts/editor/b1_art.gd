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
	state.layer=2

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
	draw_board(2,true)
	draw_ant_burrow()
	var ordered := editor_items.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary):return a.cell.x+a.cell.y<b.cell.x+b.cell.y)
	var groups := {}
	for item in ordered:
		if item.has("group"):
			var group: String=item.group
			var cell: Vector2i=item.cell
			groups[group]=groups.get(group,Rect2i(cell,Vector2i.ONE)).merge(Rect2i(cell,Vector2i.ONE))
	for bounds: Rect2i in groups.values():
		if bounds.size==Vector2i(2,2):
			B1.tile(self,B1.QUAD,iso(Vector2(bounds.position)+Vector2(0.5,0.5),2),grid_scale())
	for item in ordered:
		drawing_facing=item.get("facing",Vector2i.RIGHT)
		var p := iso(Vector2(item.cell),2)
		if item.kind in ["beetle","rival"]:
			draw_beetle_sprite(p,item.get("facing",Vector2i.RIGHT),item.kind=="rival")
		elif item.kind in ["key","cane"]:
			var cells: Array[Vector2i]=[]
			for i in range(2 if item.kind=="key" else 3): cells.append(item.cell+item.get("facing",Vector2i.RIGHT)*i)
			if item.kind=="key":
				level.key_cells=cells
				draw_antique_key()
			else:
				level.cane_cells=cells
				draw_walking_cane()
		else: draw_icon(item.kind,p,item,item.has("group") and groups[item.group].size==Vector2i(2,2))
	for y in range(8):
		for x in range(8):
			var p := iso(Vector2(x,y),1)
			draw_string(font,p+Vector2(-10,14),String.chr(65+y)+str(x+1),HORIZONTAL_ALIGNMENT_LEFT,-1,10,BRANCH)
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

func draw_icon(kind: String,p: Vector2,item: Dictionary={}, grouped := false) -> void:
	if kind=="water":
		var factor := 0.75 if not icon_kind.is_empty() else 1.0
		draw_water_tile(p,factor)
		B1.root(self,p,preload("res://scripts/editor/map_table.gd").ports_for({"kind":kind} if item.is_empty() else item),factor*grid_scale())
		return
	if kind=="worm":
		var positions: Array[Vector2]=[]
		for offset in item.get("worm_offsets",[Vector2i.ZERO]):
			var at := p+iso(Vector2(offset),2)-iso(Vector2.ZERO,2)
			positions.append(at)
			if icon_kind.is_empty(): B1.tile(self,B1.SLOT,at,grid_scale())
		B1.worm(self,positions,item.get("worm_joined",false),item.get("worm_rejoined",false),visual_clock,grid_scale())
		return
	if kind=="dung":
		draw_dung(p,0.0,0.0)
		return
	if kind=="rock":
		rock(p)
		return
	var s := 0.75 if not icon_kind.is_empty() else 1.0
	var fixed := kind in ["fixed_block","fixed_root"]
	s*=grid_scale()
	if not grouped and kind!="outlet": B1.tile(self,B1.FIXED if fixed else B1.MOVABLE,p,s)
	var ports := preload("res://scripts/editor/map_table.gd").ports_for({"kind":kind} if item.is_empty() else item)
	B1.root(self,p,ports,s)
	if kind=="outlet": B1.outlet(self,p,s,1.0)
