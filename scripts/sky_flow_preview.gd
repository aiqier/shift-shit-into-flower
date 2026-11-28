extends "res://scripts/world.gd"

func _ready() -> void:
	level = preload("res://levels/shift_life_together.tres").duplicate(true)
	level.id = "sky_flow_preview"
	level.start_layer = 0
	super()
	get_viewport().size_changed.connect(resize_background)
	resize_background()

func resize_background() -> void:
	$Sky.size = get_viewport_rect().size
	$Meadow.size = $Sky.size
	$Subsoil.size = $Sky.size

func _process(delta: float) -> void:
	super(delta)
	$Sky.visible = state.layer == 0
	$Meadow.visible = state.layer == 1
	$Subsoil.visible = state.layer == 2

func draw_sky_backdrop() -> void:
	# The preview layers supply their own background behind the board.
	pass

# Five-column bitmap glyphs shared by the board axes and movement guides.
const GLYPHS := {
	"A":[14,17,17,31,17,17,17], "B":[30,17,17,30,17,17,30],
	"C":[14,17,16,16,16,17,14], "D":[30,17,17,17,17,17,30],
	"E":[31,16,16,30,16,16,31], "F":[31,16,16,30,16,16,16],
	"G":[14,17,16,23,17,17,15], "H":[17,17,17,31,17,17,17],
	"1":[4,12,4,4,4,4,14], "2":[14,17,1,2,4,8,31],
	"3":[30,1,1,14,1,1,30], "4":[2,6,10,18,31,2,2],
	"5":[31,16,16,30,1,1,30], "6":[14,16,16,30,17,17,14],
	"7":[31,1,2,4,8,8,8], "8":[14,17,17,14,17,17,14],
	"S":[15,16,16,14,1,1,30], "W":[17,17,17,21,21,27,17],
}

func guide_ink() -> Color:
	return Color("fff1ce") if state.layer == 2 else Color("193332")

func canopy_grid_color() -> Color:
	return Color("285671aa")

func draw_glyph(letter: String, center: Vector2, pixel: int, ink: Color) -> void:
	var rows: Array = GLYPHS[letter]
	var origin := (center - Vector2(5,7) * pixel * 0.5).round()
	for y in rows.size():
		for x in 5:
			if int(rows[y]) & (16 >> x):
				draw_rect(Rect2(origin + Vector2(x,y)*pixel,Vector2.ONE*pixel),ink)

func draw_board_layer_label(right: Vector2, n: int, active: bool) -> void:
	var pixel := 3 if active and not overview else 2
	var center := right + Vector2(10 + 2.5 * pixel, 0)
	for letter in NAMES[n]:
		draw_glyph(letter,center,pixel,guide_ink())
		center.x += 6 * pixel

func draw_map_coordinates(n: int) -> void:
	var scale_factor := grid_scale()
	var pixel := 1 if overview else 2
	for i in SIZE:
		draw_glyph(str(i+1),iso(Vector2(i,0),n)+Vector2(20,-24)*scale_factor,pixel,guide_ink())
		draw_glyph(String.chr(65+i),iso(Vector2(0,i),n)+Vector2(-20,-24)*scale_factor,pixel,guide_ink())

func direction_button_rect(direction: Vector2i) -> Rect2:
	var lower := direction.x + direction.y > 0
	var layer_at_edge := state.layer
	if lower:
		layer_at_edge = level.active_layers.max()
	var middle := Vector2.ONE * (SIZE - 1) * 0.5
	var edge := iso(middle + Vector2(direction) * (SIZE * 0.5), layer_at_edge)
	if lower and layer_at_edge > 0:
		edge.y += SOIL_THICKNESS * grid_scale()
	var normal := Vector2(signi(direction.x - direction.y) * TILE.y,
			signi(direction.x + direction.y) * TILE.x).normalized()
	var center := (board_transform() * edge + normal * 76.0).round()
	return Rect2(center - Vector2(40,31), Vector2(80,62))

func draw_direction_guides(_tint: Color) -> void:
	if not direction_buttons_visible(): return
	for i in DIRECTIONS.size():
		var direction: Vector2i = DIRECTIONS[i]
		var rect := direction_button_rect(direction)
		var hot := rect.has_point(get_local_mouse_position())
		var pixel := 4 if hot else 3
		var ink := guide_ink()
		if direction == guide_direction and visual_clock-guide_flash_at < 0.18:
			ink = Color("ffc859")
		var center := rect.get_center()
		draw_glyph(KEYS[i],center+Vector2(0,-11),pixel,ink)
		var axis := (iso(Vector2(direction),state.layer)-iso(Vector2.ZERO,state.layer)).normalized()
		var at := center+Vector2(0,13)
		var tip := (at+axis*5*pixel).round()
		var neck := (tip-axis*3*pixel).round()
		var wing := axis.orthogonal()*2*pixel
		draw_line((at-axis*5*pixel).round(),neck+axis,ink,pixel)
		draw_colored_polygon(PackedVector2Array([tip,(neck+wing).round(),(neck-wing).round()]),ink)

func outline_cell(c: Vector2i, color: Color) -> void:
	var center := iso(Vector2(c),state.layer)
	var half_tile := TILE*grid_scale()
	var corners := [Vector2(0,-half_tile.y),Vector2(half_tile.x,0),Vector2(0,half_tile.y),Vector2(-half_tile.x,0)]
	for i in corners.size():
		var corner: Vector2 = corners[i]
		var before := corner.lerp(corners[posmod(i-1,4)],0.30)
		var after := corner.lerp(corners[(i+1)%4],0.30)
		var points := PackedVector2Array([center+before,center+corner,center+after])
		draw_polyline(points,Color("263632"),4)
		draw_polyline(points,color,2)
