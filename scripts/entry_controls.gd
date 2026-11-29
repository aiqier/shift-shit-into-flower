extends Node2D

const INK := Color("#fff7a5")
const DIM := Color("#b2bea0")
const TITLES := {"first_push":"Move & Push", "shift_hands_water":"Switch Maps"}
var level_id := ""
var glyphs: Dictionary

func set_guide(id: String, pixel_letters: Dictionary) -> void:
	glyphs=pixel_letters
	level_id=id
	visible=TITLES.has(id)
	queue_redraw()

func show_for(id: String, pixel_letters: Dictionary) -> void:
	set_guide(id,pixel_letters)
	center_in_viewport()

func center_in_viewport() -> void:
	var drawing_center := Vector2.ZERO if level_id=="first_push" else Vector2(49,14)
	global_position=(get_viewport_rect().get_center()-drawing_center*global_scale).round()

func keycap(at: Vector2, text: String, width: int) -> void:
	draw_rect(Rect2(at,Vector2(width,13)),DIM,false,1)
	var x := int(at.x)+(width-(6*text.length()-1))/2
	for letter in text:
		draw_letter(Vector2(x,at.y+3),letter)
		x+=6

func draw_letter(at: Vector2, letter: String) -> void:
	var rows: Array=glyphs[letter]
	for y in 7:
		for bit in 5:
			if rows[y] & (16>>bit):
				draw_rect(Rect2(at+Vector2(bit,y),Vector2.ONE),INK)

func tile(at: Vector2, half_width := 10) -> void:
	draw_polyline(PackedVector2Array([at+Vector2(-half_width,0),at+Vector2(0,-half_width*0.5),
		at+Vector2(half_width,0),at+Vector2(0,half_width*0.5),at+Vector2(-half_width,0)]),DIM,1)

func movement_board(center: Vector2) -> void:
	for row in range(-1,2):
		for col in range(-1,2):
			tile(center+Vector2((col-row)*14,(col+row)*7),14)
	preload("res://scripts/beetle_animation.gd").draw(self,center+Vector2(0,3),3,false,false,0,1,0.4)

func _draw() -> void:
	if level_id=="first_push":
		var keyboard := Vector2(-54,14)
		var mouse := Vector2(54,14)
		keycap(Vector2(-61,-38),"W",14)
		for i in 3: keycap(Vector2(-77+i*16,-23),"ASD"[i],14)
		movement_board(keyboard)
		draw_letter(keyboard+Vector2(-16,-10),"A")
		draw_letter(keyboard+Vector2(12,-10),"W")
		draw_letter(keyboard+Vector2(-16,4),"S")
		draw_letter(keyboard+Vector2(12,4),"D")

		draw_letter(Vector2(-5,-4),"O")
		draw_letter(Vector2(1,-4),"R")
		draw_polyline(PackedVector2Array([Vector2(49,-37),Vector2(59,-37),Vector2(64,-32),
			Vector2(64,-16),Vector2(59,-11),Vector2(49,-11),Vector2(44,-16),
			Vector2(44,-32),Vector2(49,-37)]),DIM,1)
		draw_line(Vector2(44,-25),Vector2(64,-25),DIM,1)
		draw_line(Vector2(54,-37),Vector2(54,-25),DIM,1)
		draw_rect(Rect2(48,-33,5,7),INK)
		movement_board(mouse)
		var target := mouse+Vector2(14,7)
		draw_colored_polygon(PackedVector2Array([target+Vector2(-11,0),target+Vector2(0,-5),
			target+Vector2(11,0),target+Vector2(0,5)]),Color(DIM,0.46))
		draw_colored_polygon(PackedVector2Array([target,target+Vector2(2,11),
			target+Vector2(5,7),target+Vector2(10,6)]),INK)
	elif level_id=="shift_hands_water":
		keycap(Vector2(0,7),"Shift",37)
		for center_y in [0,28]:
			for row in range(-1,2):
				for col in range(-1,2):
					tile(Vector2(66+(col-row)*6,center_y+(col+row)*3),6)
		draw_line(Vector2(94,0),Vector2(94,28),INK,1)
		draw_polyline(PackedVector2Array([Vector2(91,3),Vector2(94,0),Vector2(97,3)]),INK,1)
		draw_polyline(PackedVector2Array([Vector2(91,25),Vector2(94,28),Vector2(97,25)]),INK,1)
