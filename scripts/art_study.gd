extends "res://scripts/world.gd"

const INK := Color("28271f")
const PAPER := Color("c9bd8f")
const MOSS := Color("777b50")
const EARTH := Color("8b704c")
const ART_LEVEL = preload("res://levels/art_study.tres")
const ART_HOME := Rect2(710,39,70,28)
var ground_art: Texture2D

func _ready() -> void:
	level=ART_LEVEL
	super._ready()
	if ResourceLoader.exists("res://assets/art_study/ground.png"):
		ground_art=load("res://assets/art_study/ground.png")

func target_origin(_n: int) -> Vector2:
	return Vector2(480,282)

func move_actor(direction: Vector2i) -> void:
	super.move_actor(direction)
	if not state.ball_push.is_empty(): state.beetle_facing=state.ball-state.ball_push.from

func _draw() -> void:
	draw_rect(Rect2(0,0,960,820),PAPER)
	for i in range(220):
		var at := Vector2(fposmod(i*131.7,960),fposmod(i*79.3,820))
		draw_line(at,at+Vector2(2+i%7,1),Color(INK,0.035),1)
	draw_set_transform_matrix(board_transform())
	for tree in [Vector2(205,260),Vector2(718,245),Vector2(430,250)]: draw_tree(tree)
	draw_board(1,true)
	draw_set_transform(Vector2.ZERO)
	if ending_time>=0: draw_ending_hud()
	else: draw_hud()

func contour(points: PackedVector2Array, fill: Color, width := 1.2) -> void:
	draw_colored_polygon(points,fill)
	var border := points.duplicate()
	border.append(border[0])
	draw_polyline(border,INK,width,true)

func oval(at: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(28): points.append(at+Vector2.from_angle(TAU*i/28)*radii)
	contour(points,fill)

func draw_tree(at: Vector2) -> void:
	contour(PackedVector2Array([at+Vector2(-55,18),at+Vector2(-24,-4),at+Vector2(-17,-135),at+Vector2(17,-142),at+Vector2(20,-8),at+Vector2(55,23),at+Vector2(13,12),at+Vector2(-8,6)]),EARTH.darkened(0.18))
	for i in range(10):
		var x := -14+i*3.0
		draw_polyline(PackedVector2Array([at+Vector2(x,-130),at+Vector2(x+sin(i)*3,-72),at+Vector2(x+2,-10),at+Vector2(x*2,7)]),INK,0.7,true)
	for side in [-1,1]:
		for i in range(4):
			var base := at+Vector2(side*(20+i*6),6+i*3)
			draw_line(base,base+Vector2(side*4,-14-i*3),INK,1,true)
			draw_line(base+Vector2(side*2,-6),base+Vector2(side*10,-9),INK,0.8,true)

func draw_board(_n: int, _active: bool) -> void:
	var top := iso(Vector2.ZERO,1)-Vector2(0,18)
	var left := iso(Vector2(0,7),1)-Vector2(36,0)
	var right := iso(Vector2(7,0),1)+Vector2(36,0)
	var front := iso(Vector2(7,7),1)+Vector2(0,18)
	var thickness := Vector2(0,54)
	contour(PackedVector2Array([left,front,front+thickness,left+thickness]),EARTH)
	contour(PackedVector2Array([front,right,right+thickness,front+thickness]),EARTH.darkened(0.25))
	for i in range(45):
		var t := (i+0.5)/45.0
		for edge in [[left,front],[front,right]]:
			var at: Vector2=edge[0].lerp(edge[1],t)
			draw_polyline(PackedVector2Array([at+Vector2(0,3),at+Vector2(sin(i*2.1)*5,22),at+Vector2(cos(i)*7,50)]),Color(INK,0.65),0.7,true)
	contour(PackedVector2Array([top,right,front,left]),MOSS)
	if ground_art!=null: draw_texture_rect(ground_art,Rect2(Vector2(left.x,top.y),Vector2(right.x-left.x,front.y-top.y)),false)
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>=8: continue
			var at := iso(Vector2(x,y),1)
			var corners := PackedVector2Array([at-Vector2(0,18),at+Vector2(36,0),at+Vector2(0,18),at-Vector2(36,0),at-Vector2(0,18)])
			draw_polyline(corners,Color(PAPER,0.42),0.65,true)
	if ending_time<0: draw_preview()
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>=8: continue
			var cell := Vector2i(x,y)
			var at := iso(Vector2(cell),1)
			if cell in level.obstacles: rock(at)
			if cell==level.target: draw_plant(at)
			if cell==state.beetle: draw_beetle(beetle_push_position(at))
	draw_surface_dung()

func rock(at: Vector2, s: float=1.0) -> void:
	var shape := Transform2D(Vector2(s,0),Vector2(0,s),at)
	contour(shape*PackedVector2Array([Vector2(-18,1),Vector2(-19,-9),Vector2(-10,-24),Vector2(4,-28),Vector2(18,-16),Vector2(19,-2),Vector2(6,5)]),Color("94917a"))
	for i in range(7): draw_line(at+Vector2(-10+i*3,-19)*s,at+Vector2(-17+i*3,-3)*s,Color(INK,0.7),0.65,true)
	draw_polyline(shape*PackedVector2Array([Vector2(-10,-24),Vector2(-2,-14),Vector2(6,5)]),INK,0.8,true)

func draw_dung(p: Vector2, roundness: float, angle: float, size: float=1.0, _opacity: float=1.0, _rolling := false) -> void:
	var s := grid_scale()*size
	var centre := p-Vector2(0,15)*s
	var radii := Vector2(17,17)*s
	if roundness<1: radii.y=lerpf(20,17,roundness)*s
	oval(centre,radii,Color("846d42"))
	for i in range(14):
		var t := -0.9+i*1.8/13
		var span := sqrt(1-t*t)
		draw_line(centre+Vector2(t*17,-span*16)*s,centre+Vector2(t*17-2,span*16)*s,Color(INK,0.6),0.65,true)
	for i in range(18):
		var at := centre+Vector2.from_angle(i*2.4+angle)*Vector2(13,11)*s*(0.4+0.5*sin(i)*sin(i))
		draw_line(at,at+Vector2(2,1)*s,INK,0.7,true)

func draw_beetle(p: Vector2, _facing := Vector2i.ZERO, _rival := false) -> void:
	var f := (iso(Vector2(state.beetle_facing),1)-iso(Vector2.ZERO,1)).normalized()
	var side := f.orthogonal()
	var pushing := not state.ball_push.is_empty()
	var back := p-Vector2(0,13)-f*5
	for sign_value in [-1,1]:
		for i in range(2):
			var hip: Vector2= back-f*(i*5)+side*sign_value*6
			var foot: Vector2= p-f*(3+i*7)+side*sign_value*12
			draw_polyline(PackedVector2Array([hip,foot-Vector2(1,4),foot]),INK,2,true)
	oval(back,Vector2(13,16),Color("655e3e"))
	for i in range(7): draw_line(back+Vector2(-8+i*2,-9),back+Vector2(-10+i*2,9),INK,0.65,true)
	var head := p+f*10-Vector2(0,21)
	oval(head,Vector2(8,7),Color("a29061"))
	for sign_value in [-1,1]:
		var shoulder: Vector2= back+f*5+side*sign_value*7
		var hand: Vector2= p+f*(23 if pushing else 14)+side*sign_value*6-Vector2(0,14 if pushing else 5)
		var elbow: Vector2= shoulder.lerp(hand,0.5)+Vector2(0,4)
		draw_polyline(PackedVector2Array([shoulder,elbow,hand]),INK,2.2,true)
		oval(hand,Vector2(2.4,1.8),Color("a29061"))
	oval(head-Vector2(0,6),Vector2(12,3),Color("554c32"))
	oval(head-Vector2(0,9),Vector2(7,4),Color("756b48"))
	oval(head+f*5,Vector2(1.5,1.5),INK)

func draw_plant(at: Vector2) -> void:
	oval(at,Vector2(21,8),EARTH)
	var tip := at-Vector2(0,45)
	draw_polyline(PackedVector2Array([at,at+Vector2(-4,-22),tip]),INK,3,true)
	draw_polyline(PackedVector2Array([at,at+Vector2(-4,-22),tip]),MOSS,1.5,true)
	for sign_value in [-1,1]:
		var base := at+Vector2(-2,-23-sign_value*4)
		contour(PackedVector2Array([base,base+Vector2(sign_value*12,-12),base+Vector2(sign_value*20,-10),base+Vector2(sign_value*12,-2)]),MOSS)
		for i in range(3): draw_line(base+Vector2(sign_value*(5+i*3),-4),base+Vector2(sign_value*(7+i*3),-9),INK,0.6,true)
	var progress := flower_progress()
	if progress>0:
		for i in range(9):
			var dir := Vector2.from_angle(TAU*i/9)
			oval(tip+dir*8*progress,Vector2(5,5)*progress,Color("b56440"))
	oval(tip,Vector2(4,5),Color("b79a52"))

func draw_preview() -> void:
	for i in range(4):
		var cell: Vector2i=state.beetle+DIRECTIONS[i]
		if inside(cell) and can_move(DIRECTIONS[i]): label_at(iso(Vector2(cell),1)+Vector2(-3,5),KEYS[i],11,INK)

func draw_hud() -> void:
	draw_rect(Rect2(18,16,924,76),PAPER)
	draw_rect(Rect2(18,16,924,76),INK,false,2)
	label_at(Vector2(38,49),"SHIFT SHIT",27,INK,HEADING_FONT)
	label_at(Vector2(39,74),"0  /  ART STUDY",15,INK)
	if home_requested.has_connections():
		draw_rect(ART_HOME,INK,false,1)
		label_at(ART_HOME.position+Vector2(15,19),"HOME",14,INK)
	label_at(Vector2(806,53),"MOVES  %02d" % state.moves,17,INK)
	draw_line(Vector2(36,728),Vector2(924,728),INK,1)
	label_at(Vector2(38,759),"Bring the dung to the flower bud.",19,INK)
	label_at(Vector2(38,791),"Q E A D  MOVE     CLICK  STEP     Z  UNDO     R  RESTART     ESC  HOME",14,INK)

func draw_ending_hud() -> void:
	draw_hud()
	label_at(Vector2(500,759),"THE FLOWER OPENS" if level_complete else "...",20,INK)

func handle_level_navigation(event: InputEvent) -> bool:
	if not home_requested.has_connections(): return false
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		home_requested.emit()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and ART_HOME.has_point(event.position):
		home_requested.emit()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_V: return
	super._unhandled_input(event)
