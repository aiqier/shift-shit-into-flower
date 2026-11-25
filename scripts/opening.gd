extends Node2D

signal finished

const PixelGround := preload("res://scripts/pixel_ground.gd")
const PixelSunbeam := preload("res://scripts/pixel_sunbeam.gd")
const PlantBloom := preload("res://scripts/plant_bloom.gd")
const DungBall := preload("res://scripts/pixel_dung_ball.gd")
const BeetleAnimation := preload("res://scripts/beetle_animation.gd")
const E_ROW := 1
const D_ROW := 3
const BG := Color.BLACK
const INK := Color("e4ded1")
const EARTH := Color("bb8872")
const PETAL := Color("fba02a")
const TITLE_START_AT := 0.15
const TITLE_SETTLED_AT := 0.80
const SUBTITLE_START_AT := 0.85
const SUBTITLE_SETTLED_AT := 2.35
const COPY_START_AT := SUBTITLE_SETTLED_AT + 0.15
const COPY_SETTLED_AT := COPY_START_AT + 0.9
const SLIDE_F_AT := 3.85
const F_SETTLED_AT := SLIDE_F_AT + 0.8
const FLOWER_WORD_AT := F_SETTLED_AT + 0.3
const TITLE_DONE_AT := FLOWER_WORD_AT + 0.85
const BOARD_AT := TITLE_DONE_AT + 0.35
const WALK_AT := BOARD_AT + 0.45
const PUSH_AT := WALK_AT + 0.65
const PUSH_SECONDS := 0.66
const PUSH_PAUSE := 0.22
const SECOND_BOARD_AT := PUSH_AT + PUSH_SECONDS
const CONTACT_AT := PUSH_AT + 3 * PUSH_SECONDS + 2 * PUSH_PAUSE
const BLOOM_AT := CONTACT_AT + 0.7
const BLOOM_DONE_AT := BLOOM_AT + PlantBloom.DURATION
const POSTER_AT := BLOOM_DONE_AT + 4.0
const POSTER_READY_AT := POSTER_AT + 1.2
const END_AT := POSTER_READY_AT + 2.5
const POSTER_RECT := Rect2(183,14,594,792)
const SKIP := Rect2(808,18,132,36)
const PATCH_SIZE := 3
const HALF_TILE := Vector2(56,34)
var elapsed := 0.0
var done := false
const TITLE_FONT := preload("res://assets/ui/fonts/heading.tres")
const UI_FONT := preload("res://assets/ui/fonts/reading.tres")
var poster: TextureRect

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
	return TITLE_FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func lettering(word: String, x: float, y: float, size: int, color: Color) -> void:
	draw_string(TITLE_FONT, Vector2(x, y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func draw_title() -> void:
	const LEFT := 68.0
	const TITLE_SIZE := 94
	const HOOK_GAP := 6.0
	const SIZE := 32
	const BASELINE := 360.0
	var title_fade := smoothstep(TITLE_START_AT,TITLE_SETTLED_AT,elapsed)
	var title_x := LEFT
	for part: String in ["shi","(","f",")","t"]:
		var color := INK
		match part:
			"(",")": color=EARTH
			"f": color=PETAL
		lettering(part,title_x,BASELINE-54.0,TITLE_SIZE,BG.lerp(color,title_fade))
		title_x+=text_width(part,TITLE_SIZE)
		if part=="f": title_x+=HOOK_GAP
	if elapsed<=SUBTITLE_START_AT: return

	var word := text_width("shift",SIZE)
	var gap := text_width(" ",SIZE)
	var copy := smoothstep(COPY_START_AT,COPY_SETTLED_AT,elapsed)
	var slide := smoothstep(SLIDE_F_AT,F_SETTLED_AT,elapsed)
	var stem := text_width("shi",SIZE)
	var f_width := text_width("f",SIZE)
	var second_width := stem+text_width("t",SIZE)
	var into_offset := second_width+gap
	var flower_offset := into_offset+text_width("into",SIZE)+gap
	var pushed := smoothstep(COPY_START_AT+0.15,COPY_SETTLED_AT,elapsed)
	var second_offset := (word+gap)*pushed
	var left := roundf(LEFT-16.0*(1.0-copy))
	var drift := smoothstep(SUBTITLE_START_AT,SUBTITLE_SETTLED_AT,elapsed)
	var fade := smoothstep(SUBTITLE_START_AT,SUBTITLE_START_AT+1.0,elapsed)
	lettering("shift",left,roundf(lerpf(BASELINE-34.0,BASELINE,drift)),SIZE,Color(INK,fade))
	if copy<=0.0: return

	var second := roundf(left+second_offset-5.0*pushed*(1.0-slide))
	if slide<=0.0:
		lettering("shift",second,BASELINE,SIZE,Color(INK,copy))
		return

	var earth_ink := INK.lerp(EARTH,slide)
	lettering("shi",second,BASELINE,SIZE,earth_ink)
	lettering("t",roundf(second+stem+f_width*(1.0-slide)),BASELINE,SIZE,earth_ink)
	var f_x := roundf(second+lerpf(stem,flower_offset,slide))
	lettering("f",f_x,BASELINE,SIZE,INK.lerp(PETAL,slide))
	var reveal := smoothstep(FLOWER_WORD_AT,TITLE_DONE_AT,elapsed)
	lettering("lower",f_x+f_width,BASELINE,SIZE,Color(PETAL,reveal))
	lettering("into",second+into_offset,BASELINE,SIZE,Color(INK,reveal))

func visible_road_rows() -> int:
	if elapsed<BOARD_AT: return 0
	return PATCH_SIZE if elapsed<SECOND_BOARD_AT else 2*PATCH_SIZE

func draw_road(start: Vector2,stride: Vector2,count: int) -> void:
	var side_size := PixelGround.LEFT.get_size()*2
	for lane in range(-1,2):
		var edge := start+HALF_TILE*lane-Vector2(HALF_TILE.x,0)
		draw_texture_rect(PixelGround.LEFT,Rect2(edge,side_size),false)
	for step in range(count):
		var edge := start+stride*step+HALF_TILE
		draw_texture_rect(PixelGround.RIGHT,Rect2(edge,side_size),false)
	for step in range(count-1,-1,-1):
		for lane in range(-1,2):
			var centre := start+stride*step+HALF_TILE*lane
			PixelGround.draw_tile(self,centre,HALF_TILE,step+lane+1)

func draw_push_scene(rows: int) -> void:
	var start := Vector2(526,586)
	var stride := Vector2(HALF_TILE.x,-HALF_TILE.y)
	draw_road(start,stride,rows)
	# Row 1 is the middle of the first patch, row 4 the middle of the second.
	var flower := start+stride*(PATCH_SIZE+1)
	if elapsed>CONTACT_AT:
		var source := Vector2(flower.x-flower.y*36.0/102.0,0)
		PixelSunbeam.draw(self,source,flower,2.0,smoothstep(CONTACT_AT,BLOOM_AT,elapsed))
	if rows>PATCH_SIZE: PlantBloom.draw(self,flower,2.0,elapsed-BLOOM_AT)

	var walk := smoothstep(WALK_AT,PUSH_AT,elapsed)
	var travel := 0.0
	var rolling := false
	for step in range(PATCH_SIZE):
		var begin := PUSH_AT+step*(PUSH_SECONDS+PUSH_PAUSE)
		travel+=smoothstep(begin,begin+PUSH_SECONDS,elapsed)
		if elapsed>begin and elapsed<begin+PUSH_SECONDS: rolling=true
	if elapsed<CONTACT_AT:
		var ball := start+stride*(1.0+travel)
		DungBall.draw(self,ball,travel*stride.length()/33.0,1.0,1.0,rolling)
	else:
		DungBall.draw_crumble(self,flower,2.0,elapsed-CONTACT_AT)
	var beetle := start-HALF_TILE*(1.0-walk)+stride*travel
	var facing := D_ROW if elapsed<PUSH_AT else E_ROW
	BeetleAnimation.draw(self,beetle,facing,false,(walk>0.0 and walk<1.0) or rolling,elapsed-BOARD_AT)

func _draw() -> void:
	draw_rect(Rect2(0,0,960,820),BG)
	var rows := visible_road_rows()
	if rows>0: draw_push_scene(rows)
	draw_title()
	var reveal := smoothstep(POSTER_AT,POSTER_READY_AT,elapsed)
	poster.modulate.a=reveal
	if reveal>0:
		draw_rect(Rect2(0,0,960,820),Color(BG,reveal))
	draw_rect(SKIP,Color(BG,0.85))
	draw_string(UI_FONT,SKIP.position+Vector2(12,24),"跳过 / ESC" if reveal<1 else "继续 / ENTER",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(INK,smoothstep(TITLE_START_AT,TITLE_SETTLED_AT,elapsed)))
