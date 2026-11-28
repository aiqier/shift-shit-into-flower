extends "res://scripts/world.gd"

const BACK := Rect2(718,10,218,30)
var fruit_cells: Array[Vector2i]=[]
var fruit_falls: Dictionary={}
var fruit_history: Array[Dictionary]=[]

func _ready() -> void:
	super._ready()
	mark_detached()

func canopy_object_blocks(cell: Vector2i) -> bool:
	return super.canopy_object_blocks(cell) or (cell in fruit_cells and not fruit_falls.has(cell))

func recompute() -> void:
	super.recompute()
	# Sandbox testing keeps the pupa on screen rather than playing a campaign ending.
	state.goal_reached=false

func mark_detached() -> void:
	for cell in canopy_losing_support():
		if not state.fallen_leaves.has(cell): state.fallen_leaves[cell]=0.0
	for cell in level.canopy_rocks:
		if not canopy_present(cell) and not state.fallen_rocks.has(cell): state.fallen_rocks[cell]=0.0
	for cell in fruit_cells:
		if not canopy_present(cell) and not fruit_falls.has(cell): fruit_falls[cell]=0.0

func settle_canopy() -> void:
	super.settle_canopy()
	mark_detached()

func _process(delta: float) -> void:
	super._process(delta)
	for cell in fruit_falls: fruit_falls[cell]=minf(1.0,float(fruit_falls[cell])+delta/FRUIT_FALL_SECONDS)

func save_step() -> void:
	super.save_step()
	fruit_history.append(fruit_falls.duplicate(true))

func undo_move() -> void:
	if history.is_empty(): return
	super.undo_move()
	fruit_falls=fruit_history.pop_back()

func reset_garden() -> void:
	super.reset_garden()
	fruit_falls.clear()
	fruit_history.clear()
	mark_detached()

func draw_canopy_board() -> void:
	super.draw_canopy_board()
	for cell in fruit_cells:
		if canopy_present(cell): draw_fruit(iso(Vector2(cell),0),1.0)

func draw_canopy_fruit() -> void:
	for cell in fruit_falls:
		var progress: float=fruit_falls[cell]
		if state.layer==1 and progress>=1.0: continue
		draw_fruit(iso(Vector2(cell),0).lerp(iso(Vector2(cell),1),progress*progress),1.0)

func draw_surface(cell: Vector2i,p: Vector2) -> void:
	# This ground is only a landing reference, with no added puzzle objects.
	if float(state.fallen_rocks.get(cell,-1.0))>=1.0: draw_canopy_rock(p,grid_scale())
	if float(fruit_falls.get(cell,-1.0))>=1.0: draw_fruit(p,1.0,true)

func draw_level_selector() -> void:
	label_at(Vector2(468,29),"T1 / SKY TEST",14,SUN)
	draw_rect(BACK,FOREST)
	canopy_text(BACK.position+Vector2(12,21),"返回编辑器 / ESC",15,SUN)

func draw_hud() -> void:
	super.draw_hud()
	draw_rect(Rect2(0,78,960,36),FOREST_DEEP)
	canopy_text(Vector2(24,101),"天空测试：单侧连接即可，整片只要有一条连接通到棋盘边缘就不会掉落。",14,LEAF)
	draw_rect(Rect2(0,725,960,95),FOREST_DEEP)
	var caption := "点击同一直线上的叶子，或按 Q / E / A / D：沿路吃到头。"
	if not canopy_present(state.caterpillar): caption="毛毛虫失去支撑掉落。Z 撤销，R 重试，ESC 返回修改。"
	elif state.pupated: caption="已吃饱化蛹。可切到 F 查看掉落物，或返回编辑器修改。"
	canopy_text(Vector2(24,748),caption,15,SUN)
	canopy_text(Vector2(24,775),"已走 %d / %d 趟  |  苹果掉落 %d / %d  |  石头掉落 %d / %d" % [state.canopy_runs_used,level.eat_limit,fruit_falls.size(),fruit_cells.size(),state.fallen_rocks.size(),level.canopy_rocks.size()],14,LEAF)
	canopy_text(Vector2(24,802),"SHIFT 切换 T1 / F    Z 撤销    R 重新测试    ESC 返回编辑器",14,BRANCH)

func handle_level_navigation(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		home_requested.emit()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and BACK.has_point(event.position):
		home_requested.emit()
		return true
	# Keep campaign navigation and the demo toggle out of the test session.
	return event is InputEventKey and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]
