extends RefCounted

const LIGHT := Color("fae19d")

static func draw(canvas: CanvasItem, source: Vector2, landing: Vector2, pixel_size: float, strength := 1.0, spread_range := Vector2(7, 19)) -> void:
	var start := (source / pixel_size).round()
	var end := (landing / pixel_size).round()
	var rows := roundi(end.y - start.y)
	if rows <= 0:
		return

	var main := PackedVector2Array()
	var sliver := PackedVector2Array()
	for row in range(rows):
		var t := (row + 0.5) / rows
		var centre := lerpf(start.x, end.x, t)
		var spread := lerpf(spread_range.x, spread_range.y, t)
		var left := floorf(centre - spread * 0.58)
		var right := floorf(centre + spread * 0.37) + 1.0
		var y := start.y + row + 0.5
		main.append(Vector2(left, y) * pixel_size)
		main.append(Vector2(right, y) * pixel_size)
		if t < 0.82:
			sliver.append(Vector2(right + 3, y) * pixel_size)
			sliver.append(Vector2(right + 8, y) * pixel_size)

	canvas.draw_multiline(main, Color(LIGHT, 0.15 * strength), pixel_size)
	if not sliver.is_empty():
		canvas.draw_multiline(sliver, Color(LIGHT, 0.075 * strength), pixel_size)
