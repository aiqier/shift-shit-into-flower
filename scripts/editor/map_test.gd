extends "res://scripts/world.gd"

const BACK := Rect2(718,10,218,30)
var test_has_target := false

func _ready() -> void:
	grass_tiles=load("res://assets/terrain/grass_tiles.png")
	super._ready()

func load_level(definition: Resource) -> bool:
	if not super.load_level(definition): return false
	if not test_has_target:
		# Keep an empty sandbox free of implicit targets and delivery triggers.
		level.target=Vector2i(-8,-8)
		recompute()
	return true

func draw_level_selector() -> void:
	label_at(Vector2(468,29),"F / GROUND TEST",14,SUN)
	draw_rect(BACK,FOREST)
	canopy_text(BACK.position+Vector2(12,21),"返回编辑器 / ESC",15,SUN)

func draw_hud() -> void:
	super.draw_hud()
	draw_rect(Rect2(0,78,960,36),FOREST_DEEP)
	canopy_text(Vector2(24,101),"地面测试：按当前摆放运行，水和阳光默认满足。",14,LEAF)
	draw_rect(Rect2(0,778,960,42),FOREST_DEEP)
	canopy_text(Vector2(24,807),"点击寻路 / 邻格粪便推动    Q E A D 移动    Z 撤销    R 重试    ESC 返回编辑器",14,BRANCH)

func draw_ending_hud() -> void:
	draw_hud()
	canopy_text(Vector2(24,746),"开花完成。R 重新测试，或 ESC 返回编辑器修改摆放。" if level_complete else "正在开花……",15,SUN)

func handle_level_navigation(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		home_requested.emit()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and BACK.has_point(event.position):
		home_requested.emit()
		return true
	return event is InputEventKey and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]
