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
	var ordered := editor_items.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary):return a.cell.x+a.cell.y<b.cell.x+b.cell.y)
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
		else: draw_icon(item.kind,p)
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
	if kind=="water":
		draw_water_tile(p,0.75 if not icon_kind.is_empty() else 1.0)
		return
	if kind=="worm":
		draw_worm(p)
		return
	if kind=="dung":
		draw_dung(p,0.0,0.0)
		return
	if kind=="rock":
		rock(p)
		return
	var s := 0.75 if not icon_kind.is_empty() else 1.0
	var fixed := kind in ["fixed_block","fixed_root"]
	var corners := PackedVector2Array([p+Vector2(0,-16)*s,p+Vector2(32,0)*s,p+Vector2(0,16)*s,p+Vector2(-32,0)*s,p+Vector2(0,-16)*s])
	draw_colored_polygon(corners,SOIL if fixed else CLAY)
	draw_polyline(corners,BRANCH if fixed else SAND,1.5)
	if fixed:
		for side in [-1,1]: draw_rect(Rect2(p+Vector2(side*23,-1)*s,Vector2(3,3)),BRANCH)
	var ports: Array=[]
	match kind:
		"root_straight","fixed_root": ports=[0,3]
		"root_corner": ports=[0,1]
		"root_t": ports=[0,1,3]
		"root_end","outlet": ports=[2]
		"water": ports=[3]
	var turns: int=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP].find(drawing_facing)
	for port in ports:
		var d: Vector2i=DIRECTIONS[port]
		for i in range(maxi(0,turns)): d=Vector2i(-d.y,d.x)
		var v := Vector2((d.x-d.y)*30,(d.x+d.y)*15)*s
		draw_root_surface(p,v,BRANCH,0.0)
	if kind=="water":
		draw_circle(p,7*s,WATER_DARK)
		draw_circle(p-Vector2(1,2)*s,5*s,WATER)
	if kind=="outlet":
		draw_line(p,p-Vector2(0,22)*s,BRANCH,4*s)
		draw_line(p-Vector2(0,22)*s,p+Vector2(-8,-30)*s,BRANCH,2*s)
		draw_line(p-Vector2(0,22)*s,p+Vector2(8,-30)*s,BRANCH,2*s)
