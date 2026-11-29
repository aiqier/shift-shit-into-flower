extends "res://scripts/world.gd"

const TITLE_HOLD_SECONDS := 3.0
const GUIDE_HOLD_SECONDS := 3.5
const GUIDE_FADE_SECONDS := 0.5
const FOG_CLEAR_SECONDS := 3.0
const ENTRY_DURATION := TITLE_HOLD_SECONDS + FOG_CLEAR_SECONDS
var entry_age := ENTRY_DURATION

func load_level(definition: Resource) -> bool:
	var previous_id := level.id if loaded_definition != null else ""
	if not super(definition): return false
	entry_age = 0.0 if level_index() >= 0 and level.id != previous_id else ENTRY_DURATION
	$EntryFog/LevelName.text = level.display_title()
	var guide = $EntryFog/LevelName/ControlsHint
	guide.show_for(level.id,GLYPHS)
	$EntryFog/Instructions.visible = guide.visible
	$EntryFog/Instructions/Heading.text = guide.TITLES.get(level.id,"")
	$EntryFog/Instructions/Description.text = level.intro if guide.visible else ""
	$EntryFog.material.set_shader_parameter("ink",CHAPTER_BACKGROUNDS.get(chapter_title(level),FOREST_DEEP))
	update_entry()
	return true

func draw_chapter_title() -> void:
	draw_rect(get_viewport_rect(),CHAPTER_BACKGROUNDS[chapter_title(level)])
	super()

func update_entry() -> void:
	$EntryFog.visible = not chapter_visible and entry_age < ENTRY_DURATION
	if not $EntryFog.visible: return
	var has_guide: bool = $EntryFog/Instructions.visible
	var reveal_start := GUIDE_HOLD_SECONDS + GUIDE_FADE_SECONDS if has_guide else TITLE_HOLD_SECONDS
	var fade_start := GUIDE_HOLD_SECONDS if has_guide else ENTRY_DURATION - 1.0
	var fade_end := reveal_start if has_guide else ENTRY_DURATION
	var opacity := 1.0-smoothstep(fade_start,fade_end,entry_age)
	$EntryFog/LevelName.modulate.a = opacity
	$EntryFog/Instructions.modulate.a = opacity
	$EntryFog.material.set_shader_parameter("reveal",clampf(inverse_lerp(reveal_start,ENTRY_DURATION,entry_age),0.0,1.0))

func _unhandled_input(event: InputEvent) -> void:
	if not chapter_visible and entry_age < ENTRY_DURATION:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			super(event)
			return
		var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		var confirmed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
		if clicked or confirmed:
			entry_age=maxf(entry_age,GUIDE_HOLD_SECONDS if $EntryFog/Instructions.visible else TITLE_HOLD_SECONDS)
			update_entry()
		get_viewport().set_input_as_handled()
		return
	if gameplay_shortcuts_visible() and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if UNDO_HINT.has_point(event.position):
			undo_move()
		elif RESTART_HINT.has_point(event.position):
			reset_garden()
		else:
			super(event)
			return
		get_viewport().set_input_as_handled()
		return
	var was_reading := chapter_visible
	super(event)
	if was_reading and not chapter_visible:
		update_entry()

func _ready() -> void:
	super()
	get_viewport().size_changed.connect(resize_background)
	resize_background()
	sync_background_layer()

func resize_background() -> void:
	$Sky.size = get_viewport_rect().size
	$EntryFog.size = $Sky.size
	$EntryFog/LevelName/ControlsHint.center_in_viewport()
	$Meadow.size = $Sky.size
	$Subsoil.size = $Sky.size

func _process(delta: float) -> void:
	if not chapter_visible and entry_age < ENTRY_DURATION:
		var entry_delta := minf(delta,ENTRY_DURATION - entry_age)
		entry_age += entry_delta
		delta -= entry_delta
		if delta<=0.0:
			update_entry()
			return
	super(delta)
	update_entry()
	sync_background_layer()

func sync_background_layer() -> void:
	$Sky.visible = state.layer == 0
	$Meadow.visible = state.layer == 1
	$Subsoil.visible = state.layer >= 2

func draw_sky_backdrop() -> void:
	# The playable layers supply their own background behind the board.
	pass

func guide_ink() -> Color:
	return UI_TEXT if state.layer >= 1 else UI_INK

func canopy_grid_color() -> Color:
	return Color("285671aa")

func draw_board_layer_label(right: Vector2, n: int, active: bool) -> void:
	var pixel := 3 if active and not overview else 2
	var center := right + Vector2(10 + 2.5 * pixel, 0)
	for letter in NAMES[n]:
		draw_glyph(letter,center,pixel,SUN if active and state.layer >= 1 else guide_ink())
		center.x += 6 * pixel

func coordinate_pixel() -> int:
	return 1 if overview else 2

func shortcut_destination() -> String:
	return ["Sky","Ground","Underground","Underground B2","Underground B3"][next_layer()]

const UNDO_HINT := Rect2(122,16,84,34)
const RESTART_HINT := Rect2(220,16,120,34)

func gameplay_shortcuts_visible() -> bool:
	return not chapter_visible and entry_age>=ENTRY_DURATION and not settlement_controls_locked() and defeat_hold_left<=0 and not defeat_dialog.visible and not defeat_in_progress()

func draw_hud() -> void:
	super()
	if gameplay_shortcuts_visible():
		draw_action_hint(UNDO_HINT,"Z","Undo")
		draw_action_hint(RESTART_HINT,"R","Restart")

func draw_action_hint(row: Rect2, key: String, caption: String) -> void:
	var ink := guide_ink()
	var center := Vector2(row.position.x+12,row.get_center().y)
	draw_rect(Rect2(center-Vector2(12,12),Vector2(24,24)),ink,false,1)
	draw_glyph(key,center,2,ink)
	center.x+=25
	for letter in caption:
		draw_glyph(letter,center,2,ink)
		center.x+=12

func layer_shortcut_rect() -> Rect2:
	var unit := coordinate_pixel() * view_zoom
	return Rect2(22,get_viewport_rect().size.y-59,(49+6*shortcut_destination().length())*unit,40)

func draw_layer_shortcut() -> void:
	var row := layer_shortcut_rect()
	var size_px := coordinate_pixel()
	var ink := guide_ink()
	draw_set_transform(Vector2(row.position.x,row.get_center().y).round(),0,Vector2.ONE*view_zoom)
	draw_rect(Rect2(0,-6*size_px,34*size_px,12*size_px),ink,false,1)
	var x := 5.0
	for letter in "Shift":
		draw_glyph(letter,Vector2(x,0)*size_px,size_px,ink)
		x += 6
	var arrow := Vector2.DOWN if next_layer()>state.layer else Vector2.UP
	var center := Vector2(40*size_px,0)
	var tip := center+arrow*3*size_px
	draw_line(center-arrow*3*size_px,tip,ink,size_px)
	draw_polyline(PackedVector2Array([tip+Vector2(-2,-2*arrow.y)*size_px,tip,tip+Vector2(2,-2*arrow.y)*size_px]),ink,size_px)
	x = 48
	for letter in shortcut_destination():
		draw_glyph(letter,Vector2(x,0)*size_px,size_px,ink)
		x += 6
	draw_set_transform(Vector2.ZERO)

func draw_map_coordinates(n: int) -> void:
	var scale_factor := grid_scale()
	var pixel := coordinate_pixel()
	for i in SIZE:
		draw_glyph(str(i+1),iso(Vector2(i,0),n)+Vector2(20,-24)*scale_factor,pixel,guide_ink())
		draw_glyph(String.chr(65+i),iso(Vector2(0,i),n)+Vector2(-20,-24)*scale_factor,pixel,guide_ink())

func direction_button_rect(direction: Vector2i) -> Rect2:
	var middle := Vector2.ONE * (SIZE - 1) * 0.5
	var transform := board_transform()
	var top_center := transform * iso(middle,state.layer)
	# Extend each active board axis 1.75 cells past the edge midpoint.
	var anchor := middle + Vector2(direction) * (SIZE * 0.5 + 1.75)
	var step := transform * iso(anchor,state.layer) - top_center
	var rise := roundi(absf(step.y))
	var center := top_center.round() + Vector2(signf(step.x)*2*rise,signf(step.y)*rise)
	return Rect2(center - Vector2(40,31),Vector2(80,62))

func draw_direction_guides(_tint: Color) -> void:
	if not direction_buttons_visible(): return
	for i in DIRECTIONS.size():
		var direction: Vector2i = DIRECTIONS[i]
		var rect := direction_button_rect(direction)
		var hot := rect.has_point(get_local_mouse_position())
		var pixel := 4 if hot else 3
		var ink := guide_ink()
		if direction == guide_direction and visual_clock-guide_flash_at < 0.18:
			if state.layer == 0:
				pixel += 1
			else:
				ink = SUN
		var center := rect.get_center()
		var axis_step := Vector2(2 * signi(direction.x-direction.y),signi(direction.x+direction.y))
		var glyph_center := center-axis_step*2*pixel
		var tip := center+axis_step*4*pixel
		var neck := center+axis_step*2*pixel
		var wing := axis_step.normalized().orthogonal()*2*pixel
		var triangle := PackedVector2Array([tip,(neck+wing).round(),(neck-wing).round()])
		# A narrow light rim keeps the lower controls legible over the distant boards.
		if state.layer < 2 and axis_step.y > 0:
			var rim := UI_TEXT if state.layer == 0 else UI_INK
			for offset in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				draw_glyph(KEYS[i],glyph_center+offset,pixel,rim)
			draw_line(center,neck+axis_step,rim,pixel+2)
			draw_polyline(PackedVector2Array([triangle[0],triangle[1],triangle[2],triangle[0]]),rim,2)
		draw_glyph(KEYS[i],glyph_center,pixel,ink)
		draw_line(center,neck+axis_step,ink,pixel)
		draw_colored_polygon(triangle,ink)

func outline_cell(c: Vector2i, color: Color) -> void:
	var center := iso(Vector2(c),state.layer)
	var half_tile := TILE*grid_scale()
	var corners := [Vector2(0,-half_tile.y),Vector2(half_tile.x,0),Vector2(0,half_tile.y),Vector2(-half_tile.x,0)]
	for i in corners.size():
		var corner: Vector2 = corners[i]
		var before := corner.lerp(corners[posmod(i-1,4)],0.30)
		var after := corner.lerp(corners[(i+1)%4],0.30)
		var points := PackedVector2Array([center+before,center+corner,center+after])
		draw_polyline(points,Color("263632"),4)
		draw_polyline(points,color,2)
