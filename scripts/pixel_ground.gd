extends RefCounted

const SUNLIT := [preload("res://art/grass_texture_study/grass_light_sunlit.png"),preload("res://art/grass_texture_study/grass_dark_sunlit.png")]
const SHADE := preload("res://art/grass_texture_study/grass_dark.png")
const LEFT := preload("res://art/grass_texture_study/grass_side_left.png")
const RIGHT := preload("res://art/grass_texture_study/grass_side_right.png")

static func draw(canvas: CanvasItem, origin: Vector2, half_tile: Vector2) -> void:
	draw_sides(canvas,origin,half_tile)
	for depth in range(15):
		for x in range(maxi(0,depth-7),mini(7,depth)+1):
			var y := depth-x
			var center := origin+Vector2(x-y,depth)*half_tile
			draw_tile(canvas,center,half_tile,depth)

static func draw_tile(canvas: CanvasItem, center: Vector2, half_tile: Vector2, depth: int, tint := Color.WHITE, shaded := false) -> void:
	var texture: Texture2D = SHADE if shaded else SUNLIT[depth%2]
	canvas.draw_texture_rect(texture,Rect2(center-half_tile,half_tile*2),false,tint)

static func draw_sides(canvas: CanvasItem, origin: Vector2, half_tile: Vector2) -> void:
	var left := origin+Vector2(-8,7)*half_tile
	var front := origin+Vector2(0,15)*half_tile
	var side_size := Vector2(half_tile.x,half_tile.y*49.0/17.0)
	for i in range(8):
		canvas.draw_texture_rect(LEFT,Rect2(left+half_tile*i,side_size),false)
		var side_offset := Vector2(i,-i-1)*half_tile
		canvas.draw_texture_rect(RIGHT,Rect2(front+side_offset,side_size),false)

static func draw_border(canvas: CanvasItem, center: Vector2, half_tile: Vector2, cell: Vector2i, tint := Color.WHITE) -> void:
	const ATLAS := preload("res://art/gilded_ground/gilded_border.png")
	var col := 0 if cell.x==0 else 2 if cell.x==7 else 1
	var row := 0 if cell.y==0 else 2 if cell.y==7 else 1
	canvas.draw_texture_rect_region(ATLAS,Rect2(center-half_tile,half_tile*2),Rect2(col*72,row*36,72,36),tint)
