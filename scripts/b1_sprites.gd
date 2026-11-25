extends RefCounted

const DIR := "res://art/b1_components/"
const BASE := preload(DIR+"b1_base_soil.png")
const SOILS := [preload(DIR+"b1_soil_light.png"),preload(DIR+"b1_soil_dark.png")]
const SLOT := preload(DIR+"b1_empty_slot.png")
const FIXED := preload(DIR+"b1_fixed_block.png")
const MOVABLE := preload(DIR+"b1_movable_block.png")
const QUAD := preload(DIR+"b1_quad_block.png")
const WATER := preload(DIR+"b1_water_source.png")
const OUTLET := preload(DIR+"b1_root_outlet.png")
const WORM := preload(DIR+"worm_long_rose_wrapped_se_sheet.png")
const HOLE_BACK := preload(DIR+"ant_hole_back.png")
const HOLE_FRONT := preload(DIR+"ant_hole_front.png")
const ANT_NE := preload(DIR+"ant_worker_ne_sheet.png")
const ANT_SE := preload(DIR+"ant_worker_se_sheet.png")
# Keys are bit masks of Q, E, A and D respectively.
const TUNNELS := {
	3:preload(DIR+"ant_tunnel_rough_nw_ne.png"),5:preload(DIR+"ant_tunnel_rough_nw_sw.png"),
	9:preload(DIR+"ant_tunnel_rough_nw_se.png"),6:preload(DIR+"ant_tunnel_rough_sw_ne.png"),
	10:preload(DIR+"ant_tunnel_rough_ne_se.png"),12:preload(DIR+"ant_tunnel_rough_sw_se.png")
}
const ROOTS := {
	4:preload(DIR+"root_end.png"),3:preload(DIR+"root_corner.png"),
	9:preload(DIR+"root_straight.png"),11:preload(DIR+"root_t.png")
}

static func tile(canvas: CanvasItem, texture: Texture2D, p: Vector2, s: float) -> void:
	var size := texture.get_size()*s
	canvas.draw_texture_rect(texture,Rect2((p-size*0.5).round(),size),false)

static func root(canvas: CanvasItem,p: Vector2,ports: Array,s: float) -> void:
	if ports.is_empty(): return
	if ports.size()==4:
		root(canvas,p,[0,3],s)
		root(canvas,p,[1,2],s)
		return
	var mask := 0
	for port in ports: mask |= 1 << int(port)
	var corners := PackedVector2Array([Vector2(-36,-18),Vector2(36,-18),Vector2(36,18),Vector2(-36,18)])
	for turn in range(4):
		if ROOTS.has(mask):
			for i in corners.size(): corners[i]=(p+corners[i]*s).round()
			canvas.draw_polygon(corners,PackedColorArray([Color.WHITE]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),ROOTS[mask])
			return
		# Undo a board quarter-turn on the mask, apply it to the artwork in isometric space.
		mask=((mask & 1)<<2)|((mask & 2)>>1)|((mask & 8)>>2)|((mask & 4)<<1)
		for i in corners.size(): corners[i]=Vector2(-2*corners[i].y,0.5*corners[i].x)

static func outlet(canvas: CanvasItem,p: Vector2,s: float,growth: float) -> void:
	var region := Rect2(0,0,72,16+25*growth)
	canvas.draw_texture_rect_region(OUTLET,Rect2((p-Vector2(36,40)*s).round(),region.size*s),region)
