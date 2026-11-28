extends RefCounted

const FRAMES := preload("res://art/plant_bloom_study/plant_bloom_balanced_sheet.png")
const GROWTH := preload("res://art/plant_bloom_study/plant_growth_sheet.png")
const FLOWER := preload("res://art/plant_bloom_study/plant_bloom_balanced.png")
# Cumulative frame ends in milliseconds from plant_bloom_balanced.aseprite.
const FRAME_ENDS_MS := [125,190,260,322,387,457,529,601,676,756,841,931,1026,1136,1286,1866]
const DURATION := float(FRAME_ENDS_MS[-1])/1000.0
const ANCHOR := Vector2(32,84)

static func draw(canvas: CanvasItem, ground: Vector2, scale_factor: float, elapsed: float, tint := Color.WHITE) -> void:
	var size := FLOWER.get_size()
	var dest := Rect2((ground-ANCHOR*scale_factor).round(),size*scale_factor)
	for frame in range(FRAME_ENDS_MS.size()):
		if elapsed*1000.0 < FRAME_ENDS_MS[frame]:
			canvas.draw_texture_rect_region(FRAMES,dest,Rect2(Vector2(size.x*frame,0),size),tint)
			return
	canvas.draw_texture_rect(FLOWER,dest,false,tint)

static func draw_growth(canvas: CanvasItem, ground: Vector2, scale_factor: float, growth: float) -> void:
	var size := FLOWER.get_size()
	var frame := clampi(roundi(growth*4.0)-1,0,7)
	var dest := Rect2((ground-ANCHOR*scale_factor).round(),size*scale_factor)
	canvas.draw_texture_rect_region(GROWTH,dest,Rect2(Vector2(size.x*frame,0),size))
