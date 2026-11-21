extends "res://scripts/art_study.gd"

const PIXEL_BG := Color("192d25")
const PIXEL_INK := Color("26251d")
const PIXEL_CREAM := Color("efe1ac")
const PIXEL_GOLD := Color("c89c48")
const ASSET_PATH := "res://assets/art_study/pixel/"
const BEETLE_ASSETS := {
	Vector2i(-1,0):"beetle_q", Vector2i(0,-1):"beetle_e",
	Vector2i(0,1):"beetle_a", Vector2i(1,0):"beetle_d"
}
const PIXEL_HOME := Rect2(772,14,166,40)
const PIXEL_UNDO := Rect2(22,768,120,36)
const PIXEL_RESET := Rect2(154,768,120,36)
var turf: Array[Texture2D] = []
var pixels: Dictionary = {}

func _ready() -> void:
	super._ready()
	font=ThemeDB.fallback_font
	for name in ["grass_light","grass_dark","soil_left","soil_right","beetle_q","beetle_e","beetle_a","beetle_d","dung_heap","dung_ball","rock","plant_bud"]:
		pixels[name]=load(ASSET_PATH+name+".png")
	turf.assign([pixels.grass_light,pixels.grass_dark])
	queue_redraw()

func target_origin(_n: int) -> Vector2:
	return Vector2(480,162)

func iso(cell: Vector2, _n: int) -> Vector2:
	return target_origin(1)+Vector2((cell.x-cell.y)*56,(cell.x+cell.y)*34)

func board_transform() -> Transform2D:
	return Transform2D.IDENTITY

func grid_scale() -> float:
	return 2.0

func cell_at(position: Vector2, _n: int) -> Vector2i:
	var d := position-target_origin(1)
	return Vector2i(roundi((d.x/56+d.y/34)/2),roundi((d.y/34-d.x/56)/2))

func pixel_poly(points: Array, color: Color) -> void:
	var stepped := PackedVector2Array()
	for i in range(points.size()):
		var a: Vector2=points[i]
		var b: Vector2=points[(i+1)%points.size()]
		var count := maxi(1,ceili(maxf(absf(b.x-a.x),absf(b.y-a.y))/2))
		for step in range(count): stepped.append((a.lerp(b,float(step)/count)/2).round()*2)
	draw_colored_polygon(stepped,color)

func _draw() -> void:
	draw_rect(Rect2(0,0,960,820),PIXEL_BG)
	if turf.size()<2 or font==null: return
	draw_board(1,true)
	if ending_time<0: draw_preview()
	draw_hud()

func draw_board(_n: int, _active: bool) -> void:
	var left := iso(Vector2(0,7),1)-Vector2(56,0)
	var front := iso(Vector2(7,7),1)+Vector2(0,34)
	for i in range(8):
		draw_texture_rect(pixels.soil_left,Rect2(left+Vector2(56,34)*i,Vector2(56,98)),false)
		draw_texture_rect(pixels.soil_right,Rect2(front+Vector2(56,-34)*i-Vector2(0,34),Vector2(56,98)),false)
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>7: continue
			var at := iso(Vector2(x,y),1)
			draw_texture_rect(turf[(x+y)%2],Rect2(at-Vector2(56,34),Vector2(112,68)),false)
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>7: continue
			var cell := Vector2i(x,y)
			var at := iso(Vector2(cell),1)
			if cell in level.obstacles: rock(at)
			if cell==level.target: draw_plant(at)
			if cell==state.ball: draw_surface_dung()
			if cell==state.beetle: draw_beetle(beetle_push_position(at))
	if not inside(state.ball) and state.dung_delivery_age>=0: draw_dung_delivery()
	for i in range(8):
		label_at(iso(Vector2(i,0),1)+Vector2(16,-42),str(i+1),16,PIXEL_CREAM)
		label_at(iso(Vector2(0,i),1)+Vector2(-46,-30),String.chr(65+i),16,PIXEL_CREAM)

func asset_at(name: String,p: Vector2, size := 1.0, opacity := 1.0) -> void:
	var texture: Texture2D=pixels[name]
	var anchor := Vector2(32,84) if name=="plant_bud" else Vector2(32,52)
	var dimensions := Vector2(texture.get_size())*2*size
	var destination := Rect2((p/2).round()*2-anchor*2*size,dimensions)
	draw_texture_rect(texture,destination,false,Color(1,1,1,opacity))

func draw_beetle(p: Vector2, _facing := Vector2i.ZERO, _rival := false) -> void:
	asset_at(BEETLE_ASSETS.get(state.beetle_facing,"beetle_d"),p)

func rock(p: Vector2, s: float=1.0) -> void:
	asset_at("rock",p,s)

func draw_dung(p: Vector2, roundness: float, _angle: float, size: float=1.0, opacity: float=1.0) -> void:
	if roundness<1: asset_at("dung_heap",p,size,opacity*(1.0-roundness))
	if roundness>0: asset_at("dung_ball",p,size,opacity*roundness)

func draw_plant(at: Vector2) -> void:
	var p := (at/2).round()*2
	pixel_poly([p+Vector2(-38,0),p+Vector2(0,-22),p+Vector2(38,0),p+Vector2(0,22)],Color("795737") if not state.fertilized else Color("493b2b"))
	asset_at("plant_bud",p)
	var progress := flower_progress()
	if progress<=0: return
	# The supplied set has a closed bud; expand petals only during completion.
	var tip := p+Vector2(0,-86)
	for i in range(8):
		var offset := (Vector2.from_angle(i*TAU/8)*14*progress/2).round()*2
		draw_rect(Rect2(tip+offset-Vector2(6,6),Vector2(12,12)*progress),Color("b48138") if i%2==0 else Color("cd9e48"))
	draw_rect(Rect2(tip-Vector2(4,4),Vector2(8,8)),PIXEL_CREAM)

func draw_dung_delivery() -> void:
	var p := iso(Vector2(level.target),1)
	var rise := smoothstep(0.0,DUNG_ABSORB_AT,state.dung_delivery_age)
	var swallow := smoothstep(DUNG_ABSORB_AT,DUNG_ABSORB_AT+0.39,state.dung_delivery_age)
	if swallow<0.95: draw_dung(p-Vector2(0,72*rise),1.0,state.ball_spin,1.0-swallow)

func outline_cell(c: Vector2i, color: Color) -> void:
	var p := iso(Vector2(c),1)
	for offset in [Vector2(-48,0),Vector2(48,0),Vector2(0,-28),Vector2(0,28)]:
		draw_rect(Rect2(p+offset-Vector2(4,4),Vector2(8,8)),color)

func draw_preview() -> void:
	if actions_locked() or ground_motion_active(): return
	for i in range(4):
		var cell: Vector2i=state.beetle+DIRECTIONS[i]
		if inside(cell) and can_move(DIRECTIONS[i]): label_at(iso(Vector2(cell),1)+Vector2(-4,18),KEYS[i],14,PIXEL_CREAM)
	if inside(hover): outline_cell(hover,PIXEL_GOLD if click_cell_available(hover) else Color("b56645"))

func panel(rect: Rect2, title: String) -> void:
	draw_rect(rect.grow(2),PIXEL_INK)
	draw_rect(rect,Color("664a35"))
	draw_rect(Rect2(rect.position+Vector2(2,2),Vector2(rect.size.x-4,4)),Color("96704c"))
	label_at(rect.position+Vector2(14,25),title,16,PIXEL_CREAM)

func draw_hud() -> void:
	label_at(Vector2(22,33),"SHIFT SHIT",25,PIXEL_CREAM)
	label_at(Vector2(22,56),"1 / ART STUDY",14,PIXEL_GOLD)
	label_at(Vector2(422,32),"MOVES  %02d" % state.moves,15,PIXEL_CREAM)
	panel(PIXEL_HOME,"HOME / 返回")
	panel(PIXEL_UNDO,"Z  UNDO")
	panel(PIXEL_RESET,"R  RESTART")
	label_at(Vector2(304,788),"THE FLOWER OPENS" if level_complete else "Q E A D  MOVE     CLICK  WALK / PUSH",15,PIXEL_CREAM)
	label_at(Vector2(304,808),"Bring the dung to the flower bud.",13,PIXEL_GOLD)

func handle_level_navigation(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		home_requested.emit()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if PIXEL_HOME.has_point(event.position): home_requested.emit(); return true
		if PIXEL_UNDO.has_point(event.position): undo_move(); return true
		if PIXEL_RESET.has_point(event.position): reset_garden(); return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if handle_level_navigation(event): return
	if event is InputEventMouseMotion:
		hover=cell_at(event.position,1)
		queue_redraw()
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and ending_time<0 and event.position.y>64 and event.position.y<756:
			var cell := cell_at(event.position,1)
			if inside(cell): click_surface(cell)
		return
	super._unhandled_input(event)
