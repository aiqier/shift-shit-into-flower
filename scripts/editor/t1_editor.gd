extends Control

signal home_requested

const KINDS := {
	"caterpillar":"毛毛虫", "leaf_end":"单接叶", "leaf_straight":"直连叶",
	"leaf_corner":"转角叶", "leaf_t":"三接叶", "leaf_cross":"四接叶",
	"fruit":"苹果", "rock":"石头", "branch":"树枝"
}
const SUPPORTS := ["leaf_end","leaf_straight","leaf_corner","leaf_t","leaf_cross","branch"]
const MAP_TABLE = preload("res://scripts/editor/map_table.gd")
const ABSENT := Vector2i(-9,-9)
const ART = preload("res://scripts/editor/t1_art.gd")
var items: Array[Dictionary] = []
var board: Control
var status: Label
var brush := ""
var selection := -1
var icon_textures: Dictionary = {}
var palette_buttons: Dictionary = {}
var run_limit: SpinBox
var test_button: Button
var test_view: Node2D

func _ready() -> void:
	var background := ColorRect.new()
	background.color=Color("142e25")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background)
	theme=Theme.new()
	theme.default_font=preload("res://assets/ui/fonts/reading.tres")
	theme.default_font_size=16
	button("返回",Rect2(18,18,72,36),func():home_requested.emit())
	label("T1 天空摆放",Rect2(110,18,260,38),26).add_theme_font_override("font",preload("res://assets/ui/fonts/heading.tres"))
	label("8 × 8 · T1 天空",Rect2(18,75,250,30),18)
	label("点图标再点格子放置，或直接拖入。点地图上的物件可选中。",Rect2(18,112,660,26),16)
	label("元素",Rect2(704,75,230,30),20)
	button("取消选择",Rect2(18,705,135,38),select_item.bind(-1))
	button("删除选中",Rect2(163,705,115,38),delete_selected)
	button("旋转朝向",Rect2(288,705,115,38),rotate_selected)
	button("一键复制",Rect2(418,705,135,38),copy_table)
	label("Esc 取消选择 · 右键或 Delete 删除 · R 旋转连接 / 毛毛虫方向",Rect2(18,758,650,26),14)
	status=label("",Rect2(18,670,650,28),15)
	board=load("res://scripts/editor/t1_board.gd").new()
	board.position=Vector2(18,150)
	board.size=Vector2(650,515)
	board.editor=self
	board.dropped.connect(place_item)
	board.selected.connect(select_item)
	board.erase_requested.connect(erase_at)
	add_child(board)
	for i in range(KINDS.size()):
		var kind: String=KINDS.keys()[i]
		var viewport := SubViewport.new()
		viewport.size=Vector2i(64,64)
		viewport.transparent_bg=true
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var art := ART.new()
		art.icon_kind=kind
		viewport.add_child(art)
		icon_textures[kind]=viewport.get_texture()
		var entry=load("res://scripts/editor/palette_item.gd").new()
		entry.kind=kind
		entry.editor=self
		entry.position=Vector2(698+(i%2)*122,117+(i/2)*80)
		entry.size=Vector2(116,72)
		entry.text=KINDS[kind]
		entry.add_theme_font_size_override("font_size",14)
		entry.alignment=HORIZONTAL_ALIGNMENT_RIGHT
		entry.toggle_mode=true
		var selected_style := StyleBoxFlat.new()
		selected_style.bg_color=Color("2d6a4f")
		selected_style.border_color=Color("fff7a5")
		selected_style.set_border_width_all(3)
		entry.add_theme_stylebox_override("pressed",selected_style)
		entry.pressed.connect(func():
			brush = "" if brush == kind else kind
			selection = -1
			refresh_status()
		)
		palette_buttons[kind]=entry
		add_child(entry)
		var icon := TextureRect.new()
		icon.texture=viewport.get_texture()
		icon.position=Vector2(2,5)
		icon.size=Vector2(58,58)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		entry.add_child(icon)
	refresh()
	label("化蛹趟数",Rect2(704,548,100,32),16)
	run_limit=SpinBox.new()
	run_limit.position=Vector2(810,548)
	run_limit.size=Vector2(120,34)
	run_limit.min_value=1
	run_limit.max_value=8
	run_limit.value=3
	add_child(run_limit)
	label("单侧连接即可；整片通到棋盘边缘就不掉",Rect2(698,596,242,46),12)
	test_button=button("开始测试",Rect2(574,705,96,38),start_test)

	preload("res://scripts/editor/level_import.gd").add_picker(self,0,load_layout)

func load_layout(definition: Resource) -> void:
	items = preload("res://scripts/editor/level_import.gd").sky(definition)
	brush = ""
	selection = -1
	run_limit.value = definition.eat_limit
	refresh()

func start_test() -> void:
	if is_instance_valid(test_view): return
	var result=load("res://scripts/editor/t1_test_layout.gd").build(items,int(run_limit.value))
	if not result.errors.is_empty():
		status.text="；".join(result.errors)
		return
	var view=load("res://scripts/editor/t1_test.gd").new()
	view.level=result.level
	view.fruit_cells.assign(result.fruit_cells)
	view.home_requested.connect(stop_test)
	test_view=view
	hide()
	process_mode=Node.PROCESS_MODE_DISABLED
	get_parent().add_child(view)

func stop_test() -> void:
	if is_instance_valid(test_view):
		test_view.process_mode=Node.PROCESS_MODE_DISABLED
		test_view.queue_free()
	test_view=null
	process_mode=Node.PROCESS_MODE_INHERIT
	show()
	refresh()
	test_button.grab_focus()

func button(text: String,rect: Rect2,callback: Callable) -> Button:
	var node := Button.new()
	node.text=text
	node.position=rect.position
	node.size=rect.size
	node.pressed.connect(callback)
	add_child(node)
	return node

func label(text: String,rect: Rect2,font_size: int) -> Label:
	var node := Label.new()
	node.text=text
	node.position=rect.position
	node.size=rect.size
	node.add_theme_font_size_override("font_size",font_size)
	add_child(node)
	return node

func drag_preview(kind: String) -> Control:
	var icon := TextureRect.new()
	icon.texture=icon_textures[kind]
	icon.custom_minimum_size=Vector2(64,64)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	return icon

func footprint(item: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i]=[item.cell]
	var count := 1
	for i in range(1,count): cells.append(item.cell+item.get("facing",Vector2i.RIGHT)*i)
	return cells

func item_at(cell: Vector2i) -> int:
	for i in range(items.size()-1,-1,-1):
		if items[i].cell==cell and items[i].kind not in SUPPORTS: return i
	for i in range(items.size()-1,-1,-1):
		if items[i].cell==cell: return i
	return -1

func can_place(data: Dictionary,cell: Vector2i) -> bool:
	if not KINDS.has(data.get("kind","")) or cell.x<0 or cell.y<0 or cell.x>7 or cell.y>7: return false
	for i in range(items.size()):
		if i==int(data.get("index",-1)) or items[i].cell!=cell: continue
		if (items[i].kind in SUPPORTS)==(data.kind in SUPPORTS): return false
	return true

func place_item(data: Dictionary,cell: Vector2i) -> void:
	if not can_place(data,cell):
		status.text="同格只能放一片叶子 / 树枝和一个物件，且不能超出地图"
		return
	var item := {"kind":data.kind,"cell":cell,"facing":data.get("facing",Vector2i.RIGHT)}
	var index := int(data.get("index",-1))
	if index>=0:
		items[index].cell=cell
		selection=index
	else:
		items.append(item)
		selection=items.size()-1
	brush=""
	refresh()

func select_item(index: int) -> void:
	selection=index
	brush=""
	refresh_status()

func erase_at(cell: Vector2i) -> void:
	var index := item_at(cell)
	if index<0: return
	items.remove_at(index)
	selection=-1
	refresh()

func delete_selected() -> void:
	if selection<0 or selection>=items.size(): return
	items.remove_at(selection)
	selection=-1
	refresh()

func rotate_selected() -> void:
	if selection<0 or selection>=items.size(): return
	var item: Dictionary=items[selection]
	if item.kind not in SUPPORTS+["caterpillar"]: return
	var facing: Vector2i=item.get("facing",Vector2i.RIGHT)
	var rotated := Vector2i(-facing.y,facing.x)
	var candidate := {"kind":item.kind,"facing":rotated,"index":selection}
	if can_place(candidate,item.cell):
		item.facing=rotated
		refresh()

func refresh_status() -> void:
	for kind in palette_buttons:
		palette_buttons[kind].set_pressed_no_signal(kind==brush)
	board.art.selected_cells.clear()
	board.art.preview_texture=icon_textures.get(brush)
	if selection>=0 and selection<items.size():
		var item: Dictionary=items[selection]
		board.art.selected_cells=footprint(item)
		status.text="T1 · "+KINDS[item.kind]+" · "+String.chr(65+item.cell.y)+str(item.cell.x+1)
	else:
		status.text="当前："+("选择 / 拖动" if brush.is_empty() else KINDS[brush]+"（也可点击格子放置）")
	board.art.queue_redraw()

func refresh() -> void:
	board.art.editor_items=items
	board.art.queue_redraw()
	refresh_status()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(test_view): return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_DELETE,KEY_BACKSPACE]: delete_selected()
		elif event.keycode==KEY_R: rotate_selected()
		elif event.keycode==KEY_ESCAPE: select_item(-1)

func copy_table() -> void:
	DisplayServer.clipboard_set(MAP_TABLE.build("T1",items,KINDS))
	status.text="已复制 T1 的 8×8 表格，可直接粘贴到聊天"
