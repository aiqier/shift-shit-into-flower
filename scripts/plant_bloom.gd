extends RefCounted

const BUD := preload("res://assets/art_study/pixel/plant_bud.png")
const FRAMES := preload("res://assets/art_study/pixel/plant_bloom_frames.png")
const FLOWER := preload("res://assets/art_study/pixel/plant_bloom.png")
# Cumulative frame ends in seconds from plant_bloom.aseprite.
const FRAME_ENDS := [0.22, 0.34, 0.48, 0.65, 0.86, 1.22]
const ANCHOR := Vector2(32,84)

static func draw(canvas: CanvasItem, ground: Vector2, scale_factor: float, elapsed: float) -> void:
	var size := BUD.get_size()
	var dest := Rect2((ground-ANCHOR*scale_factor).round(),size*scale_factor)
	if elapsed <= 0.0:
		canvas.draw_texture_rect(BUD,dest,false)
		return
	for frame in range(FRAME_ENDS.size()):
		if elapsed < FRAME_ENDS[frame]:
			canvas.draw_texture_rect_region(FRAMES,dest,Rect2(Vector2(size.x*frame,0),size))
			return
	canvas.draw_texture_rect(FLOWER,dest,false)
