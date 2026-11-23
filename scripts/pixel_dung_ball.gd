extends RefCounted

const TEXTURE := preload("res://assets/art_study/pixel/dung_ball.png")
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
