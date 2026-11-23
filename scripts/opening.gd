extends Node2D

signal finished

const PlantBloom := preload("res://scripts/plant_bloom.gd")
const DungBall := preload("res://scripts/pixel_dung_ball.gd")
const BeetleAnimation := preload("res://scripts/beetle_animation.gd")
const TITLE_FONT := preload("res://assets/ui/fonts/heading.tres")
const E_ROW := 1
const BG := Color("192d25")
const CREAM := Color("efe1ac")
const GOLD := Color("c89c48")
const SUBTITLE_START_AT := 0.85
const SUBTITLE_SETTLED_AT := 2.35
const BRACKET_AT := 2.95
const SLIDE_F_AT := 3.85
const FLOWER_WORD_AT := 4.65
const CONTACT_AT := 5.8
const BLOOM_AT := 6.5
const BLOOM_DONE_AT := 7.4
const POSTER_AT := BLOOM_DONE_AT + 4.0
const POSTER_READY_AT := POSTER_AT + 1.2
const END_AT := POSTER_READY_AT + 2.5
const POSTER_RECT := Rect2(180,10,600,800)
const SKIP := Rect2(808,18,132,36)
const PATH := "res://assets/art_study/pixel/"
var elapsed := 0.0
var done := false
var art: Dictionary={}
var font: Font = preload("res://assets/ui/fonts/reading.tres")
var poster: TextureRect

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for key in ["grass_light","grass_dark"]: art[key]=load(PATH+key+".png")
	poster=preload("res://scenes/framed_poster.tscn").instantiate()
	poster.position=POSTER_RECT.position
	poster.size=POSTER_RECT.size
	poster.modulate.a=0.0
	add_child(poster)
	queue_redraw()

func _process(delta: float) -> void:
	if done: return
	elapsed=minf(END_AT,elapsed+delta)
	if elapsed>=END_AT: finish()
	queue_redraw()

func finish() -> void:
	if done: return
	done=true
	set_process(false)
	finished.emit()

func _input(event: InputEvent) -> void:
	if done: return
	var skip: bool=event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		skip=SKIP.has_point(event.position) or elapsed>=POSTER_READY_AT
	if skip:
		get_viewport().set_input_as_handled()
		finish()

func text_width(word: String, size: int) -> float:
	return font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func lettering(word: String, x: float, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(x, y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func draw_subtitle(center_x: float, y: float, size: int, brackets: float, slide: float, unfold: float) -> void:
	var stem := text_width("shi", size)
	var left_gap := text_width("[", size) * brackets
	var right_gap := text_width("]", size) * brackets
	var f_width := text_width("f", size)
	var t_width := text_width("t", size)
	var gap := text_width(" ", size)
	var into_offset := stem + t_width + gap
	var flower_offset := into_offset + text_width("into", size) + gap
	var t_offset := stem + (left_gap + f_width + right_gap) * (1.0 - slide)
	var f_offset := lerpf(stem + left_gap, flower_offset, slide)
	var lower_width := text_width("lower", size)
	var width := maxf(t_offset + t_width, f_offset + f_width + maxf(right_gap, lower_width * unfold))
	var x := roundf(center_x - width * 0.5)
	lettering("shi", x, y, size, CREAM)
	lettering("t", x + t_offset, y, size, CREAM)
	var bracket_ink := Color(GOLD, brackets * (1.0 - unfold))
	lettering("[", x + f_offset - left_gap, y, size, bracket_ink)
	lettering("f", x + f_offset, y, size, CREAM.lerp(GOLD, brackets))
	lettering("]", x + f_offset + f_width, y, size, bracket_ink)
	if unfold > 0.0:
		# Reveal the suffix in the space the centered line has gained this frame.
		draw_set_transform(Vector2(x + f_offset + f_width, y), 0.0, Vector2(unfold, 1.0))
		lettering("lower", 0, 0, size, Color(GOLD, unfold))
		draw_set_transform(Vector2.ZERO)
		lettering("into", x + into_offset, y, size, Color(CREAM, unfold))

func draw_title() -> void:
	var center_x := 480.0
	var title_size := 94
	var title_width := TITLE_FONT.get_string_size("shift", HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	draw_string(TITLE_FONT, Vector2(roundf(center_x - title_width * 0.5), 244), "shift", HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, CREAM)
	var size := 32
	var baseline := 290.0
	if elapsed <= SUBTITLE_START_AT: return
	if elapsed < SUBTITLE_SETTLED_AT:
		var drift := smoothstep(SUBTITLE_START_AT, SUBTITLE_SETTLED_AT, elapsed)
		var fade := smoothstep(SUBTITLE_START_AT, SUBTITLE_START_AT + 1.0, elapsed)
		lettering("shift", roundf(center_x - text_width("shift", size) * 0.5), roundf(lerpf(256.0, baseline, drift)), size, Color(CREAM, fade))
		return
	var brackets := smoothstep(BRACKET_AT, BRACKET_AT + 0.45, elapsed)
	var slide := smoothstep(SLIDE_F_AT, SLIDE_F_AT + 0.8, elapsed)
	var unfold := smoothstep(FLOWER_WORD_AT, FLOWER_WORD_AT + 0.5, elapsed)
	draw_subtitle(center_x, baseline, size, brackets, slide, unfold)

func draw_flower_light(flower: Vector2) -> void:
	var top := Vector2(flower.x + 94, 0)
	# A brighter centre and translucent edges keep the flower visible inside the shaft.
	var widths := [-1.0, -0.55, 0.25, 1.0]
	var opacity := [0.0, 0.14, 0.18, 0.0]
	for i in range(widths.size() - 1):
		var a: float = widths[i]
		var b: float = widths[i + 1]
		draw_polygon(PackedVector2Array([
			top + Vector2.RIGHT * 16 * a, top + Vector2.RIGHT * 16 * b,
			flower + Vector2.RIGHT * 43 * b, flower + Vector2.RIGHT * 43 * a
		]), PackedColorArray([
			Color(CREAM, opacity[i] * 0.6), Color(CREAM, opacity[i + 1] * 0.6),
			Color(CREAM, opacity[i + 1]), Color(CREAM, opacity[i])
		]))
	draw_set_transform(flower, 0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 42, Color(GOLD, 0.16))
	draw_circle(Vector2.ZERO, 26, Color(CREAM, 0.12))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	draw_rect(Rect2(0,0,960,820),BG)
	if art.is_empty(): return
	var arrival := smoothstep(0.0,CONTACT_AT,elapsed)
	var start := Vector2(218, 700)
	var stride := Vector2(56, -34)
	var across := Vector2(56, 34)
	for step in range(8, -1, -1):
		for lane in range(-1, 2):
			var p := start + stride * step + across * lane
			draw_texture_rect(art.grass_light if (step+lane)%2==0 else art.grass_dark,Rect2(p-Vector2(56,34),Vector2(112,68)),false)
	var flower := start+stride*8
	draw_flower_light(flower)
	PlantBloom.draw(self,flower,2.0,elapsed-BLOOM_AT)
	var consume := smoothstep(CONTACT_AT,BLOOM_AT,elapsed)
	var beetle := start+stride*(arrival*7)
	var effort := sin(arrival*TAU*14)*(1.0-consume)
	if consume<1:
		var ball := beetle+stride-Vector2(0,34*consume)
		var scale_factor := 1.0-consume
		# Arc length divided by the displayed ball radius gives the roll angle.
		var angle := signf(stride.x)*arrival*7.0*stride.length()/33.0
		DungBall.draw(self,ball,angle,scale_factor,1.0,arrival>0.0 and arrival<1.0)
	var walking := elapsed < CONTACT_AT
	var animation_time := elapsed if walking else elapsed-CONTACT_AT
	BeetleAnimation.draw(self,beetle+Vector2(0,-absf(effort)*2),E_ROW,false,walking,animation_time)
	draw_title()
	var reveal := smoothstep(POSTER_AT,POSTER_READY_AT,elapsed)
	poster.modulate.a=reveal
	if reveal>0:
		draw_rect(Rect2(0,0,960,820),Color(BG,reveal))
	draw_rect(SKIP,Color(BG,0.85))
	draw_string(font,SKIP.position+Vector2(12,24),"跳过 / ESC" if reveal<1 else "继续 / ENTER",HORIZONTAL_ALIGNMENT_LEFT,-1,15,CREAM)
