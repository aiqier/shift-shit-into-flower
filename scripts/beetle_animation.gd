extends RefCounted

# Each row follows DIRECTIONS (NW, NE, SW, SE). Columns are the four authored frames.
const HERO_SHEET := preload("res://assets/art_study/pixel/beetle_brown_anim.png")
const RIVAL_SHEET := preload("res://assets/art_study/pixel/beetle_gray_anim.png")
const FRAME_SIZE := Vector2(48,48)
const IDLE_FRAME_SECONDS := 0.50
const WALK_FRAME_SECONDS := 0.15
# Align the centre of the feet on the isometric ground plane to the cell centre.
const BEETLE_ANCHOR := Vector2(24,33)

static func draw(canvas: CanvasItem, p: Vector2, row: int, rival: bool, moving: bool, clock: float, opacity := 1.0, pixel_scale := 2.0) -> void:
	var frame := 2+floori(clock/WALK_FRAME_SECONDS)%2 if moving else floori(clock/IDLE_FRAME_SECONDS)%2
	var region := Rect2(Vector2(frame,row)*FRAME_SIZE,FRAME_SIZE)
	var dest := Rect2(((p/pixel_scale).round()-BEETLE_ANCHOR)*pixel_scale,FRAME_SIZE*pixel_scale)
	canvas.draw_texture_rect_region(RIVAL_SHEET if rival else HERO_SHEET,dest,region,Color(1,1,1,opacity))
