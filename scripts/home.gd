extends Control

const WORLD_SCENE = preload("res://scenes/world.tscn")
const ART_SCENE = preload("res://scenes/art_study.tscn")
const ART_LEVEL = preload("res://levels/art_study.tres")
const WorldView = preload("res://scripts/world.gd")

@onready var menu: Control = $Menu
@onready var level_buttons: VBoxContainer = $Menu/LevelButtons
@onready var chapter_buttons: HBoxContainer = $Menu/ChapterButtons
@onready var chapter_label: Label = $Menu/ChapterLabel
@onready var demo_button: Button = $Menu/DemoButton
@onready var art_button: Button = $Menu/ArtButton
var active_world: Node
var selected_button: Button
const MENU_SLIDE_SECONDS := 0.75
var menu_slide: Tween
var opening: Node2D

func _ready() -> void:
	var group := ButtonGroup.new()
	for chapter in range(1,5):
		var button := Button.new()
		button.text=str(chapter)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode=true
		button.button_group=group
		button.pressed.connect(select_chapter.bind(chapter))
		chapter_buttons.add_child(button)
	for definition in WorldView.LEVELS:
		var button := Button.new()
		var parts: PackedStringArray=definition.title.split(" / ",true,1)
		button.text = definition.title.get_slice(" ",0)+"  "+parts[1]
		button.set_meta("chapter",int(definition.title.get_slice(".",0)))
		button.custom_minimum_size.y = 52.0
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(open_level.bind(definition, button))
		level_buttons.add_child(button)
	demo_button.pressed.connect(open_level.bind(WorldView.DEMO, demo_button))
	art_button.pressed.connect(open_level.bind(ART_LEVEL, art_button))
	$Menu/EditorButton.pressed.connect(open_editor)
	$Menu/B1EditorButton.pressed.connect(open_b1_editor)
	$Menu/T1EditorButton.pressed.connect(open_t1_editor)
	$Menu/PixelArtButton.pressed.connect(open_pixel_art)
	select_chapter(3)
	menu.hide()
	menu.visibility_changed.connect(sync_menu_music)
	opening=load("res://scripts/opening.gd").new()
	opening.finished.connect(func(): finish_opening(opening.elapsed >= opening.POSTER_READY_AT))
	add_child(opening)

func sync_menu_music() -> void:
	var player: AudioStreamPlayer = $MenuMusic
	if menu.visible:
		if not player.playing: player.play()
	else:
		player.stop()

func finish_opening(slide_from_poster := false) -> void:
	if not is_instance_valid(opening): return
	var poster_rect: Rect2 = opening.POSTER_RECT
	var poster_background: Color = opening.BG
	opening.hide()
	opening.process_mode=Node.PROCESS_MODE_DISABLED
	opening.queue_free()
	opening=null
	if active_world==null:
		menu.show()
		if slide_from_poster:
			slide_into_menu(poster_rect,poster_background)
		else:
			focus_first_level()

func slide_into_menu(poster_rect: Rect2, poster_background: Color) -> void:
	var cover: TextureRect = $Menu/Cover
	var background: ColorRect = $Menu/Background
	var destination := cover.get_rect()
	var menu_color := background.color
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	menu_slide = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cover.position = poster_rect.position
	cover.size = poster_rect.size
	background.color = poster_background
	var woodland_floor: TextureRect = background.get_node("WoodlandFloor")
	woodland_floor.modulate.a = 0.0
	menu_slide.tween_property(woodland_floor,"modulate:a",1.0,MENU_SLIDE_SECONDS)
	menu_slide.tween_property(cover,"position",destination.position,MENU_SLIDE_SECONDS)
	menu_slide.tween_property(cover,"size",destination.size,MENU_SLIDE_SECONDS)
	menu_slide.tween_property(background,"color",menu_color,MENU_SLIDE_SECONDS)
	for control: Control in menu.get_children():
		if control == cover or control == background: continue
		var final_x := control.position.x
		control.position.x -= destination.position.x
		menu_slide.tween_property(control,"position:x",final_x,MENU_SLIDE_SECONDS)
	menu_slide.finished.connect(func():
		menu.process_mode = Node.PROCESS_MODE_INHERIT
		if menu.visible: focus_first_level()
	)

func focus_first_level() -> void:
	for entry in level_buttons.get_children():
		if entry.visible:
			entry.grab_focus()
			break

func open_pixel_art() -> void:
	if active_world!=null: return
	finish_opening()
	var world=load("res://scenes/pixel_art_study.tscn").instantiate()
	world.home_requested.connect(show_home)
	active_world=world
	selected_button=$Menu/PixelArtButton
	menu.hide()
	add_child(world)

func select_chapter(chapter: int) -> void:
	chapter_buttons.get_child(chapter-1).button_pressed=true
	chapter_label.text=["SHIFT PLACE","SHIFT TRACK","SHIFT HANDS","SHIFT LIFE"][chapter-1]
	var first: Button
	for button in level_buttons.get_children():
		button.visible=button.get_meta("chapter")==chapter
		if button.visible and first==null: first=button
	if first!=null: first.grab_focus()

func open_level(definition: Resource, button: Button) -> void:
	if active_world != null: return
	finish_opening()
	var world = (ART_SCENE if definition.id==ART_LEVEL.id else WORLD_SCENE).instantiate()
	world.level = definition
	world.home_requested.connect(show_home)
	active_world = world
	selected_button = button
	menu.hide()
	add_child(world)

func show_home() -> void:
	active_world.hide()
	active_world.process_mode = Node.PROCESS_MODE_DISABLED
	active_world.queue_free()
	active_world = null
	menu.show()
	selected_button.grab_focus()

func open_editor() -> void:
	if active_world!=null: return
	finish_opening()
	var editor=load("res://scenes/map_editor.tscn").instantiate()
	editor.home_requested.connect(show_home)
	active_world=editor
	selected_button=$Menu/EditorButton
	menu.hide()
	add_child(editor)

func open_b1_editor() -> void:
	if active_world!=null: return
	finish_opening()
	var editor=load("res://scenes/b1_editor.tscn").instantiate()
	editor.home_requested.connect(show_home)
	active_world=editor
	selected_button=$Menu/B1EditorButton
	menu.hide()
	add_child(editor)

func open_t1_editor() -> void:
	if active_world!=null: return
	finish_opening()
	var editor=load("res://scenes/t1_editor.tscn").instantiate()
	editor.home_requested.connect(show_home)
	active_world=editor
	selected_button=$Menu/T1EditorButton
	menu.hide()
	add_child(editor)
