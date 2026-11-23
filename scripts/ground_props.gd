extends RefCounted

const ROCK := preload("res://assets/art_study/pixel/rock.png")
const HEAP := preload("res://assets/art_study/pixel/dung_heap.png")
const ANCHOR := Vector2(32,48)

static func draw(canvas: CanvasItem, texture: Texture2D, cell: Vector2, pixel_scale: float, opacity := 1.0) -> void:
	var rect := Rect2((cell-ANCHOR*pixel_scale).round(),texture.get_size()*pixel_scale)
	canvas.draw_texture_rect(texture,rect,false,Color(Color.WHITE,opacity))
