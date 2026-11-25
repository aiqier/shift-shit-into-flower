extends "res://scripts/world.gd"

const BACK := Rect2(718,10,218,30)

func recompute() -> void:
	super.recompute()
	state.goal_reached=false

func draw_active_roots() -> void:
	for key in state.pipes:
		var cell := Vector2i(key.x,key.y)
		if level.root_region.has_point(cell): continue
		if state.pipes[key].get("editor_kind","") in ["fixed_block","fixed_root","rock"]:
			var p := iso(Vector2(cell),2)
			B1.tile(self,B1.FIXED,p,grid_scale())
	super.draw_active_roots()
	for key in state.pipes:
		var kind: String=state.pipes[key].get("editor_kind","")
		var p := iso(sliding_cell_position(Vector2i(key.x,key.y),2),2)
		if kind=="rock": rock(p)
		elif kind=="dung": draw_dung(p,0.0,0.0)

func draw_level_selector() -> void:
	label_at(Vector2(468,29),"B1 / ROOT TEST",14,SUN)
	draw_rect(BACK,FOREST)
	canopy_text(BACK.position+Vector2(12,21),"返回编辑器 / ESC",15,SUN)

func draw_hud() -> void:
	super.draw_hud()
	draw_rect(Rect2(0,78,960,36),FOREST_DEEP)
	canopy_text(Vector2(24,101),"地下测试：仅滑动，不旋转。水源、植物根、石头和固定块保持不动。",14,LEAF)
	draw_rect(Rect2(0,725,960,95),FOREST_DEEP)
	canopy_text(Vector2(24,748),"根系已接通水源。可以继续测试，或返回编辑器修改。" if state.watered else "根系尚未接通：通过滑动调整位置，让水源连接植物根。",15,SUN)
	var frame: Rect2i=level.root_region
	canopy_text(Vector2(24,775),"滑动区 %s%d—%s%d  |  空位 %d  |  步数 %d  |  已通水根块 %d" % [String.chr(65+frame.position.y),frame.position.x+1,String.chr(64+frame.end.y),frame.end.x,level.root_empty_cells,state.moves,state.wet.size()],14,LEAF)
	canopy_text(Vector2(24,802),"点击方向 / Q E A D 滑动    Z 撤销    R 重新测试    ESC 返回编辑器",14,BRANCH)

func handle_level_navigation(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		home_requested.emit()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and BACK.has_point(event.position):
		home_requested.emit()
		return true
	return event is InputEventKey and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]
