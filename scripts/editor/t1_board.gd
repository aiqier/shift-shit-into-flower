extends Control

signal dropped(data: Dictionary, cell: Vector2i)
signal selected(index: int)
signal erase_requested(cell: Vector2i)
var editor: Node
var art: Node2D

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	clip_contents=true
	art=load("res://scripts/editor/t1_art.gd").new()
	add_child(art)
	mouse_exited.connect(func():art.hover=Vector2i(-1,-1);art.queue_redraw())

func cell_at(at: Vector2) -> Vector2i:
	var delta: Vector2=(at-art.board_origin)/art.grid_scale()
	return Vector2i(roundi((delta.x/36+delta.y/18)/2),roundi((delta.y/18-delta.x/36)/2))

func _get_drag_data(at: Vector2) -> Variant:
	var index: int=editor.item_at(cell_at(at))
	if index<0: return null
	var item: Dictionary=editor.items[index]
	selected.emit(index)
	set_drag_preview(editor.drag_preview(item.kind))
	return {"kind":item.kind,"index":index,"facing":item.get("facing",Vector2i.RIGHT)}

func _can_drop_data(at: Vector2,data: Variant) -> bool:
	return data is Dictionary and data.has("kind") and editor.can_place(data,cell_at(at))

func _drop_data(at: Vector2,data: Variant) -> void:
	dropped.emit(data,cell_at(at))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		art.hover=cell_at(event.position)
		art.preview_allowed=editor.brush.is_empty() or editor.can_place({"kind":editor.brush},art.hover)
		art.queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		var cell := cell_at(event.position)
		if event.button_index==MOUSE_BUTTON_RIGHT: erase_requested.emit(cell)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if not editor.brush.is_empty() and editor.can_place({"kind":editor.brush},cell): dropped.emit({"kind":editor.brush},cell)
			elif editor.item_at(cell)>=0: selected.emit(editor.item_at(cell))
			elif not editor.brush.is_empty(): dropped.emit({"kind":editor.brush},cell)
			else: selected.emit(editor.item_at(cell))
