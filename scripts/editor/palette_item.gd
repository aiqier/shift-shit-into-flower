extends Button

var kind := ""
var editor: Node

func _get_drag_data(_at: Vector2) -> Variant:
	editor.brush=kind
	editor.selection=-1
	editor.refresh_status()
	set_drag_preview(editor.drag_preview(kind))
	return {"kind":kind}
