extends "res://scripts/art_study.gd"

const PIXEL_BG := Color("192d25")
const PIXEL_INK := Color("26251d")
const PIXEL_CREAM := Color("efe1ac")
const PIXEL_GOLD := Color("c89c48")
const PIXEL_HOME := Rect2(772,14,166,40)
const PIXEL_UNDO := Rect2(22,768,120,36)
const PIXEL_RESET := Rect2(154,768,120,36)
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
	if level==null: return
	draw_board(1,true)
	draw_hud()

func draw_board(_n: int, _active: bool) -> void:
	preload("res://scripts/pixel_ground.gd").draw(self,iso(Vector2.ZERO,1),Vector2(56,34))
	if ending_time<0: draw_preview()
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>7: continue
			var cell := Vector2i(x,y)
			var at := iso(Vector2(cell),1)
			if cell in level.obstacles: rock(at)
			if cell==level.target: draw_plant(at)
			if cell==state.ball: draw_surface_dung()
			if cell==state.beetle:
				var position_on_board := beetle_push_position(at)
				if last_step_at>=0 and state.ball_push.is_empty():
					var progress := smoothstep(0,WALK_STEP_SECONDS,visual_clock-last_step_at)
					position_on_board = iso(Vector2(step_from),1).lerp(at,progress)
				draw_beetle(position_on_board)
			draw_surface_rivals(cell)
	if not inside(state.ball) and state.dung_delivery_age>=0: draw_dung_delivery()
	for i in range(8):
		label_at(iso(Vector2(i,0),1)+Vector2(16,-42),str(i+1),16,PIXEL_CREAM)
		label_at(iso(Vector2(0,i),1)+Vector2(-46,-30),String.chr(65+i),16,PIXEL_CREAM)

func draw_beetle(p: Vector2, facing := Vector2i.ZERO, rival := false) -> void:
	draw_beetle_sprite(p,facing,rival)

func draw_beetle_sprite(p: Vector2, rival_facing: Vector2i, rival: bool, _rival_pushing := false, _stride := 0.0, opacity := 1.0, rival_moving := false) -> void:
	var facing := rival_facing if rival else state.beetle_facing
	var moving := rival_moving
	var clock := visual_clock
	if not rival:
		moving = not state.ball_push.is_empty() or (last_step_at>=0 and visual_clock-last_step_at<2*Beetles.WALK_FRAME_SECONDS)
		if moving: clock = visual_clock-walk_started_at
	Beetles.draw(self,p,DIRECTIONS.find(facing),rival,moving,clock,opacity)

func rock(p: Vector2, s: float=1.0) -> void:
	GroundProps.draw(self,GroundProps.ROCK,p,2.0*s)

func draw_dung(p: Vector2, roundness: float, angle: float, size: float=1.0, opacity: float=1.0, rolling := false) -> void:
	if roundness<1: GroundProps.draw(self,GroundProps.HEAP,p,2.0*size,opacity*(1.0-roundness))
	if roundness>0: BallSprite.draw(self,p+Vector2(0,8)*size,angle,size,opacity*roundness,rolling)

func draw_plant(at: Vector2) -> void:
	var p := (at/2).round()*2
	pixel_poly([p+Vector2(-38,0),p+Vector2(0,-22),p+Vector2(38,0),p+Vector2(0,22)],Color("795737") if not state.fertilized else Color("493b2b"))
	PlantBloom.draw(self,p,grid_scale(),flower_progress()*BLOOM_SECONDS)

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
	label_at(Vector2(22,33),"SHIFT SHIT",25,PIXEL_CREAM,HEADING_FONT)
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
