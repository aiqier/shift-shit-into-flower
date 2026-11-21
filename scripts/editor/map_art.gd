extends "res://scripts/world.gd"

var icon_kind := ""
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
	state.layer=1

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
	draw_board(1,true)
	var ordered := editor_items.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary):return a.cell.x+a.cell.y<b.cell.x+b.cell.y)
	for item in ordered:
		var p := iso(Vector2(item.cell),1)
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
		else: draw_icon(item.kind,p)
	for y in range(8):
		for x in range(8):
			var p := iso(Vector2(x,y),1)
			draw_string(font,p+Vector2(-10,14),String.chr(65+y)+str(x+1),HORIZONTAL_ALIGNMENT_LEFT,-1,10,SOIL_DARK)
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

func draw_icon(kind: String,p: Vector2) -> void:
	match kind:
		"beetle": draw_beetle_sprite(p,Vector2i.RIGHT,false)
		"dung": draw_dung(p,0.0,0.0)
		"ball": draw_dung(p,1.0,0.0)
		"ant":
			if not icon_kind.is_empty():
				poly([p+Vector2(0,-14),p+Vector2(28,0),p+Vector2(0,14),p+Vector2(-28,0)],GRASS)
			for lane in [-1,1]:
				for i in range(3): draw_small_ant(p+Vector2(i*10-10,lane*4),Vector2(1,0),1,0,Color.TRANSPARENT,1)
		"nest": draw_ant_nest(p,1.0)
		"cheese": draw_ant_cheese(p)
		"rock": rock(p)
		"resin": draw_resin_puddle(p)
		"mycelium": draw_mycelium(p,Color.WHITE)
		"mushroom": draw_mushroom(p)
		"rival": draw_beetle_sprite(p,Vector2i.LEFT,true)
		"fruit": draw_fruit(p,1.0,true)
		"seed": draw_bean(p,1.0,false)
		"plant":
			draw_line(p,p-Vector2(0,28),SPROUT,3)
			draw_plant_leaf(p-Vector2(0,14),-1,16)
			draw_plant_leaf(p-Vector2(0,18),1,16)
			draw_circle(p-Vector2(0,30),6,BLOOM)
		"key", "cane":
			draw_line(p-Vector2(20,5),p+Vector2(22,5),BRANCH,5)
			if kind=="key": draw_arc(p-Vector2(20,5),8,0,TAU,12,BRANCH,4)
			else: draw_arc(p-Vector2(17,10),9,PI,TAU,12,BRANCH,4)
