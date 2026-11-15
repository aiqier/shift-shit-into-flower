extends Control

const WORLD_SCENE = preload("res://scenes/world.tscn")
const ART_SCENE = preload("res://scenes/art_study.tscn")
const ART_LEVEL = preload("res://levels/art_study.tres")
const WorldView = preload("res://scripts/world.gd")

@onready var menu: Control = $Menu
@onready var level_buttons: VBoxContainer = $Menu/LevelScroll/LevelButtons
@onready var demo_button: Button = $Menu/DemoButton
var active_world: Node2D
var selected_button: Button

func _ready() -> void:
	for definition in [ART_LEVEL]+WorldView.LEVELS:
		var button := Button.new()
		button.text = definition.title
		button.custom_minimum_size.y = 52.0
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(open_level.bind(definition, button))
		level_buttons.add_child(button)
	demo_button.pressed.connect(open_level.bind(WorldView.DEMO, demo_button))
	level_buttons.get_child(0).grab_focus()

func open_level(definition: Resource, button: Button) -> void:
	if active_world != null: return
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
