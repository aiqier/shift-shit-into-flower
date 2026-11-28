extends RefCounted

const DIR := "res://art/b1_components/"
const SOILS := [preload(DIR+"b1_soil_light.png"),preload(DIR+"b1_soil_dark.png")]
const SLOT := preload(DIR+"b1_empty_slot.png")
const FIXED := preload(DIR+"b1_fixed_block.png")
const MOVABLE := preload(DIR+"b1_movable_block.png")
const QUAD := preload(DIR+"b1_quad_block.png")
const WATER := preload(DIR+"b1_water_source.png")
const OUTLET := preload(DIR+"b1_root_outlet.png")
const WORM := preload(DIR+"worm_long_rose_se_sheet.png")
const WRAP_FRAMES := preload(DIR+"worm_bandage_wrap.png")
const WORM_WRAPPED := preload(DIR+"worm_long_rose_wrapped_se_sheet.png")
const ASCENT_SHAFT := preload(DIR+"ant_ascent_shaft.png")
const HOLE_BACK := preload(DIR+"ant_hole_back.png")
const HOLE_FRONT := preload(DIR+"ant_hole_front.png")
# Keys are bit masks of NW, NE, SW and SE respectively.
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

static func root(canvas: CanvasItem,p: Vector2,ports: Array,s: float,pulse := 0.0) -> void:
	if ports.is_empty(): return
	if ports.size()==4:
		root(canvas,p,[0,3],s,pulse)
		root(canvas,p,[1,2],s,pulse)
		return
	var mask := 0
	for port in ports: mask |= 1 << int(port)
	var corners := PackedVector2Array([Vector2(-36,-18),Vector2(36,-18),Vector2(36,18),Vector2(-36,18)])
	for turn in range(4):
		if ROOTS.has(mask):
			for i in corners.size(): corners[i]=(p+corners[i]*s).round()
			var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
			# Keep the port centres fixed while the bark expands around the water.
			var depth := maxf(1.0,roundf((1.0+3.0*pulse)*s))
			var lower := corners.duplicate()
			for i in corners.size():
				lower[i].y+=ceilf(depth*0.5)
				corners[i].y-=floorf(depth*0.5)
			canvas.draw_polygon(lower,PackedColorArray([Color.WHITE.darkened(0.18)]),uv,ROOTS[mask])
			canvas.draw_polygon(corners,PackedColorArray([Color.WHITE]),uv,ROOTS[mask])
			return
		# Undo a board quarter-turn on the mask, apply it to the artwork in isometric space.
		mask=((mask & 1)<<2)|((mask & 2)>>1)|((mask & 8)>>2)|((mask & 4)<<1)
		for i in corners.size(): corners[i]=Vector2(-2*corners[i].y,0.5*corners[i].x)

static func outlet(canvas: CanvasItem,p: Vector2,s: float,growth: float,pulse := 0.0) -> void:
	var region := Rect2(0,0,72,16+25*growth)
	var scale_xy := Vector2(1.15+0.5*pulse,1.0)*s
	canvas.draw_texture_rect_region(OUTLET,Rect2((p-Vector2(36,40)*scale_xy).round(),region.size*scale_xy),region)

# Both sizes use the same blunt-ended rose artwork. The short worm is compressed,
# never replaced with the old pointed-tail sprite.
static func worm(canvas: CanvasItem, positions: Array[Vector2], joined: bool, bandaged: bool, clock: float, scale_factor: float, wrap_progress := -1.0) -> void:
	if positions.size()==2 and joined:
		var center := (positions[0]+positions[1])*0.5
		var direction := positions[1]-positions[0]
		worm_sprite(canvas,center,Vector2(direction.length()/scale_factor+38,38)*scale_factor,bandaged,clock,direction.x*direction.y<0,wrap_progress)
	else:
		for p in positions:
			worm_sprite(canvas,p,Vector2(42,25)*scale_factor,false,clock,false)

static func worm_sprite(canvas: CanvasItem, p: Vector2, size: Vector2, bandaged: bool, clock: float, mirrored: bool, wrap_progress := -1.0) -> void:
	var texture: Texture2D=WORM_WRAPPED if bandaged else WORM
	var frame := 0 if fmod(clock,0.52)<0.30 else 1
	var region := Rect2(19+frame*texture.get_width()/2.0,10,69,30)
	if wrap_progress>=0.0:
		texture=WRAP_FRAMES
		region=Rect2(69*mini(7,int(wrap_progress*8)),0,69,30)
	var points := PackedVector2Array([p-size*0.5,p+Vector2(size.x,-size.y)*0.5,p+size*0.5,p+Vector2(-size.x,size.y)*0.5])
	var uv := PackedVector2Array()
	for corner in [Vector2(1 if mirrored else 0,0),Vector2(0 if mirrored else 1,0),Vector2(0 if mirrored else 1,1),Vector2(1 if mirrored else 0,1)]:
		uv.append((region.position+corner*region.size)/texture.get_size())
	canvas.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,texture)

static func cut_effect(canvas: CanvasItem, first: Vector2, second: Vector2, s: float, t: float) -> void:
	if t<0.0 or t>=1.0: return
	var along := (second-first).normalized()
	var stroke := along.orthogonal()
	if stroke.y<0: stroke=-stroke
	var center := (first+second)*0.5
	var tip := roundi(lerpf(-11,12,smoothstep(0.0,0.45,t)))
	var tail := roundi(lerpf(-12,11,smoothstep(0.53,1.0,t)))
	for pixel in range(tail,tip+1):
		var at := center+(stroke*pixel+along*0.06*pixel).round()*s
		var width := 2 if absi(pixel)>8 else 3
		var color := Color("ffe9bf") if pixel>tip-5 else Color("efaa89")
		color.a=1.0-smoothstep(0.72,1.0,t)
		canvas.draw_rect(Rect2(at.round(),Vector2(width,2)*s),color)
