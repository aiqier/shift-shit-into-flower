extends Node2D

signal finished

const BG := Color("192d25")
const CREAM := Color("efe1ac")
const GOLD := Color("c89c48")
const BRACKET_AT := 2.0
const TITLE_AT := 3.4
const CONTACT_AT := 5.8
const BLOOM_AT := 6.5
const POSTER_AT := 7.6
const END_AT := 10.8
const SKIP := Rect2(808,18,132,36)
const PATH := "res://assets/art_study/pixel/"
var elapsed := 0.0
var done := false
var art: Dictionary={}
var font: Font
var chinese: Font
var poster: Texture2D

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	font=ThemeDB.fallback_font
	var system_font := SystemFont.new()
	system_font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","sans-serif"])
	chinese=system_font
	for key in ["beetle_d","dung_ball","plant_bud","grass_light","grass_dark"]: art[key]=load(PATH+key+".png")
	poster=load("res://assets/ui/title_cover.png")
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
		skip=SKIP.has_point(event.position) or elapsed>=POSTER_AT+0.8
	if skip:
		get_viewport().set_input_as_handled()
		finish()

func sprite(name: String,p: Vector2,opacity := 1.0) -> void:
	var texture: Texture2D=art[name]
	var anchor := Vector2(32,84) if name=="plant_bud" else Vector2(32,52)
	draw_texture_rect(texture,Rect2(p.round()-anchor*2,texture.get_size()*2),false,Color(1,1,1,opacity))

func centered(text: String,y: float,size: int,color: Color) -> void:
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	draw_string(font,Vector2((960-width)/2,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_title() -> void:
	var size := 78
	var bracket := smoothstep(BRACKET_AT,BRACKET_AT+0.55,elapsed)
	var alpha := smoothstep(0.5,1.1,elapsed)*(1.0-smoothstep(TITLE_AT-0.35,TITLE_AT,elapsed))
	if alpha>0:
		var left_width := font.get_string_size("shi",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var f_width := font.get_string_size("f",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var t_width := font.get_string_size("t",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var gap := font.get_string_size("[",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*bracket
		var x := (960-left_width-f_width-t_width-gap*2)/2
		draw_string(font,Vector2(x,244),"shi",HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(CREAM,alpha))
		x+=left_width
		draw_string(font,Vector2(x,244),"[",HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(GOLD,alpha*bracket))
		x+=gap
		draw_string(font,Vector2(x,244-8*sin(PI*bracket)),"f",HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(CREAM.lerp(GOLD,bracket),alpha))
		x+=f_width
		draw_string(font,Vector2(x,244),"]",HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(GOLD,alpha*bracket))
		x+=gap
		draw_string(font,Vector2(x,244),"t",HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(CREAM,alpha))
	if elapsed<TITLE_AT: return
	var title := "shift shit into flower"
	var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x
	var x := (960-width)/2
	for i in range(title.length()):
		var t := smoothstep(TITLE_AT+i*0.025,TITLE_AT+i*0.025+0.28,elapsed)
		draw_string(font,Vector2(x,244+12*(1-t)),title[i],HORIZONTAL_ALIGNMENT_LEFT,-1,48,Color(CREAM,t))
		x+=font.get_string_size(title[i],HORIZONTAL_ALIGNMENT_LEFT,-1,48).x

func _draw() -> void:
	draw_rect(Rect2(0,0,960,820),BG)
	if art.is_empty(): return
	var arrival := smoothstep(0.0,CONTACT_AT,elapsed)
	var start := Vector2(180,390)
	var stride := Vector2(56,34)
	for depth in range(11):
		for x in range(9):
			var y := depth-x
			if y<0 or y>2: continue
			var p := start+Vector2((x-y)*56,(x+y)*34)
			draw_texture_rect(art.grass_light if (x+y)%2==0 else art.grass_dark,Rect2(p-Vector2(56,34),Vector2(112,68)),false)
	var flower := start+stride*8
	sprite("plant_bud",flower)
	var consume := smoothstep(CONTACT_AT,BLOOM_AT,elapsed)
	var bloom := smoothstep(BLOOM_AT,POSTER_AT-0.2,elapsed)
	if bloom>0:
		var tip := flower-Vector2(0,86)
		for i in range(8):
			var offset := (Vector2.from_angle(i*TAU/8)*14*bloom/2).round()*2
			draw_rect(Rect2(tip+offset-Vector2(6,6),Vector2(12,12)*bloom),GOLD if i%2==0 else Color("b48138"))
		draw_rect(Rect2(tip-Vector2(4,4),Vector2(8,8)),CREAM)
	var beetle := start+stride*(arrival*7)
	var effort := sin(arrival*TAU*14)*(1.0-consume)
	sprite("beetle_d",beetle+Vector2(0,-absf(effort)*2))
	if consume<1:
		var ball := beetle+stride-Vector2(0,34*consume)
		var scale_factor := 1.0-consume
		# Rotate around the ball's centre, keeping its contact point on the grass.
		draw_set_transform((ball-Vector2(0,32*scale_factor)).round(),arrival*TAU*7,Vector2.ONE*scale_factor)
		draw_texture_rect(art.dung_ball,Rect2(-64,-72,128,128),false)
		draw_set_transform(Vector2.ZERO)
	draw_title()
	var reveal := smoothstep(POSTER_AT,POSTER_AT+0.7,elapsed)
	if reveal>0:
		draw_rect(Rect2(0,0,960,820),Color(BG,reveal))
		draw_texture_rect(poster,Rect2(180,10,600,800),false,Color(1,1,1,reveal))
	draw_rect(SKIP,Color(BG,0.85))
	draw_string(chinese,SKIP.position+Vector2(12,24),"跳过 / ESC" if reveal<1 else "继续 / ENTER",HORIZONTAL_ALIGNMENT_LEFT,-1,15,CREAM)
