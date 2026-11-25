extends RefCounted

const TEXTURE := preload("res://assets/art_study/pixel/dung_ball.png")
const CRUMBLE := preload("res://assets/art_study/pixel/dung_ball_crumble.png")
const FRAME_SIZE := Vector2(64,64)
const CENTER := Vector2(32.5,36.5)
const CONTACT := Vector2(32,52)

static func draw(canvas: CanvasItem, ground: Vector2, angle: float, size := 1.0, opacity := 1.0, rolling := false) -> void:
	var scale_factor := 2.0*size
	var pivot := ground.round()+(CENTER-CONTACT)*scale_factor
	var source := Rect2(Vector2(64,0) if rolling else Vector2.ZERO,FRAME_SIZE)
	var corners := PackedVector2Array([Vector2.ZERO,Vector2(FRAME_SIZE.x,0),FRAME_SIZE,Vector2(0,FRAME_SIZE.y)])
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for corner in corners:
		points.append(pivot+((corner-CENTER)*scale_factor).rotated(angle if rolling else 0.0))
		uv.append((source.position+corner)/TEXTURE.get_size())
	canvas.draw_colored_polygon(points,Color(Color.WHITE,opacity),uv,TEXTURE)

# One-shot frames from dung_ball_crumble.aseprite, followed by empty space.
static func draw_crumble(canvas: CanvasItem, ground: Vector2, pixel_scale: float, age: float) -> void:
	if age < 0.0 or age >= 0.21:
		return
	var frame_offset := 0.0 if age < 0.11 else FRAME_SIZE.x
	var dest := Rect2((ground-CONTACT*pixel_scale).round(),FRAME_SIZE*pixel_scale)
	canvas.draw_texture_rect_region(CRUMBLE,dest,Rect2(Vector2(frame_offset,0),FRAME_SIZE))
