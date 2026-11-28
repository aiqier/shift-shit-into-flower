extends "res://scripts/world.gd"

var icon_kind := ""
var icon_facing := Vector2i.RIGHT
var preview_kind := ""
var editor_items: Array[Dictionary] = []
var selected_cells: Array[Vector2i] = []
var preview_texture: Texture2D
var preview_allowed := true
var coordinate_font := FontVariation.new()
var board_origin := Vector2(325,110)

func _ready() -> void:
	coordinate_font.base_font=font
	coordinate_font.variation_embolden=0.65
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
		draw_icon(icon_kind,icon_origin(icon_kind),icon_facing)
		return
	preload("res://scripts/pixel_ground.gd").draw(self,board_origin,TILE*grid_scale())
	for item in editor_items:
		if item.kind=="gilded_border": PixelGround.draw_border(self,iso(Vector2(item.cell),1),TILE*grid_scale(),item.cell)
	var ordered := editor_items.duplicate()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary):return a.cell.x+a.cell.y<b.cell.x+b.cell.y)
	for item in ordered:
		if item.kind=="gilded_border": continue
		var p := iso(Vector2(item.cell),1)
		if item.kind in ["key","cane"]:
			var cells: Array[Vector2i]=[]
			for i in range(2 if item.kind=="key" else 3): cells.append(item.cell+item.get("facing",Vector2i.RIGHT)*i)
			if item.kind=="key":
				level.key_cells=cells
				draw_antique_key()
			else:
				level.cane_cells=cells
				draw_walking_cane()
		else: draw_icon(item.kind,p,item.get("facing",Vector2i.RIGHT))
	for y in range(8):
		for x in range(8):
			var p := iso(Vector2(x,y),1)
			draw_string(coordinate_font,(p+Vector2(-14,14)).round(),String.chr(65+y)+str(x+1),HORIZONTAL_ALIGNMENT_CENTER,28,14,SUN)
	for i in range(8):
		draw_string(font,iso(Vector2(i,0),1)+Vector2(17,-22),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,15,SUN)
		draw_string(font,iso(Vector2(0,i),1)+Vector2(-31,-20),String.chr(65+i),HORIZONTAL_ALIGNMENT_LEFT,-1,15,SUN)
	for cell in selected_cells:
		outline_cell(cell,WATER)
	if inside(hover):
		if hover not in selected_cells: outline_cell(hover,SUN if preview_allowed else SALMON)
		if preview_texture!=null:
			var p := iso(Vector2(hover),1)
			var preview_scale := prop_scale(preview_kind)
			draw_texture_rect(preview_texture,Rect2(p-icon_origin(preview_kind)*preview_scale,Vector2(64,64)*preview_scale),false,Color(1,1,1,0.72 if preview_allowed else 0.35))
	var center := Vector2(325,475)
	for i in range(4):
		var d: Vector2i=DIRECTIONS[i]
		var end := center+Vector2(d.x-d.y,(d.x+d.y)*0.5)*47
		draw_line(center,end,BRANCH,2)
		draw_string(font,end+Vector2(-5,5),KEYS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,18,SUN)

static func icon_origin(kind: String) -> Vector2:
	return Vector2(32,54) if kind=="plant" else Vector2(32,42)

func prop_scale(kind: String) -> float:
	if icon_kind.is_empty() and kind in ["dung","rock","plant","beetle","rival","opening_dung","ball"]:
		return TILE.x*grid_scale()/28.0
	return 1.0

func draw_icon(kind: String,p: Vector2,facing := Vector2i.RIGHT) -> void:
	var pixel_scale := prop_scale(kind)
	match kind:
		"gilded_border": PixelGround.draw_border(self,p,Vector2(28,14),Vector2i.ZERO)
		"dung": GroundProps.draw(self,GroundProps.HEAP,p,pixel_scale)
		"rock": GroundProps.draw(self,GroundProps.ROCK,p,pixel_scale)
		"plant": PlantBloom.draw(self,p,pixel_scale,0.0)
		"beetle","rival":
			Beetles.draw(self,p,DIRECTIONS.find(facing),kind=="rival",false,visual_clock,1.0,pixel_scale)
		"ball","opening_dung": BallSprite.draw(self,p+Vector2(0,4)*pixel_scale,0.0,pixel_scale/2)
		"ant":
			if not icon_kind.is_empty():
				PixelGround.draw_tile(self,p,Vector2(28,14),0)
			for lane in [-1,1]:
				for i in range(3): draw_small_ant(p+Vector2(i*10-10,lane*4),Vector2(1,0),1,0,Color.TRANSPARENT,1)
		"nest": draw_ant_nest(p,1.0)
		"cheese": draw_ant_cheese(p)
		"surface_water": draw_surface_water(p,TILE*grid_scale() if icon_kind.is_empty() else Vector2(28,17))
		"resin": draw_resin_puddle(p)
		"mycelium": draw_mycelium(p,Color.WHITE)
		"mushroom": draw_mushroom(p)
		"fruit": draw_fruit(p,1.0)
		"seed": draw_bean(p,1.0,false)
		"key", "cane":
			var texture := KEY_TEXTURE if kind=="key" else CANE_TEXTURE
			var size := texture.get_size()*(56.0/texture.get_width())
			draw_texture_rect(texture,Rect2((p-size*0.5).round(),size),false,keepsake_tint(texture))
