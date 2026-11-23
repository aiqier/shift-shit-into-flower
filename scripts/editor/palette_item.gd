extends Button

var kind := ""
var editor: Node

func _get_drag_data(_at: Vector2) -> Variant:
	editor.select_item(-1)
	set_drag_preview(editor.drag_preview(kind))
	return {"kind":kind}
