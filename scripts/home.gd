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
	opening=load("res://scripts/opening.gd").new()
	opening.finished.connect(finish_opening)
	add_child(opening)

func finish_opening() -> void:
	if not is_instance_valid(opening): return
	opening.hide()
	opening.process_mode=Node.PROCESS_MODE_DISABLED
	opening.queue_free()
	opening=null
	if active_world==null:
		menu.show()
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
