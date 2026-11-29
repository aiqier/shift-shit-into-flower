extends Control

const WORLD_SCENE = preload("res://scenes/world.tscn")
const WorldView = preload("res://scripts/world.gd")

@onready var menu: Control = $Menu
@onready var level_buttons: VBoxContainer = $Menu/ChapterButtons/LevelIndent/LevelButtons
@onready var chapter_buttons: VBoxContainer = $Menu/ChapterButtons
var chapter_rows: Array[Button] = []
var last_unlocked_index := 0
const SELECT_ROW_HEIGHT := 42
var active_world: Node
var selected_button: Button
const MENU_SLIDE_SECONDS := 0.75
var menu_slide: Tween
var opening: Node2D

var page := "main"
var main_buttons := VBoxContainer.new()
var help_button: Button
var about_button: Button
var back_button := Button.new()
var settings := preload("res://scripts/menu_settings.gd").new()
var pause_layer := CanvasLayer.new()
var leave_dialog := preload("res://scenes/menu_dialog.tscn").instantiate() as Control
var leave_button: Button
var pause_title := Label.new()
var pause_box := VBoxContainer.new()
var paused_settings := false
var play_button: Button
var restart_button: Button
var resume_button: Button
var quit_button: Button
@onready var quit_dialog: Control = $QuitDialog

func action(parent: Container, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text=title
	button.custom_minimum_size.y=46
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func build_pages() -> void:
	menu.add_child(main_buttons)
	main_buttons.position=Vector2(86,324)
	main_buttons.size.x=232
	main_buttons.add_theme_constant_override("separation",10)
	play_button=action(main_buttons,"PLAY",show_page.bind("levels"))
	action(main_buttons,"SETTINGS",show_page.bind("settings"))
	help_button=action(main_buttons,"HELP",show_page.bind("help"))
	about_button=action(main_buttons,"ABOUT",show_page.bind("about"))
	quit_button=action(main_buttons,"QUIT",show_quit_confirmation)
	quit_dialog.get_node("%Back").pressed.connect(cancel_quit)
	quit_dialog.get_node("%Retry").pressed.connect(get_tree().quit)
	menu.add_child(back_button)
	back_button.position=Vector2(50,680)
	back_button.size=Vector2(144,46)
	var kickoff := preload("res://levels/first_push.tres")
	var roots := preload("res://levels/shift_hands_water.tres")
	$Menu/Help/Movement.set_guide(kickoff.id,WorldView.GLYPHS)
	$Menu/Help/Kickoff.text=$Menu/Help/Movement.TITLES[kickoff.id]
	$Menu/Help/Push.text=kickoff.intro
	$Menu/Help/Layers.set_guide(roots.id,WorldView.GLYPHS)
	$Menu/Help/Roots.text=$Menu/Help/Layers.TITLES[roots.id]
	$Menu/Help/Water.text=roots.intro
	back_button.text="BACK"
	back_button.pressed.connect(func():
		if paused_settings: close_pause_settings()
		else: show_page("main")
	)
	menu.add_child(settings)
	settings.position=Vector2(50,388)
	settings.size.x=304
	add_child(pause_layer)
	pause_layer.layer=8
	var shade := ColorRect.new()
	shade.color=Color(0.04,0.09,0.07,0.92)
	pause_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.theme=menu.theme
	center.add_child(pause_box)
	pause_box.custom_minimum_size.x=300
	pause_box.add_theme_constant_override("separation",10)
	pause_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size",24)
	pause_box.add_child(pause_title)
	resume_button=action(pause_box,"RESUME",resume_world)
	restart_button=action(pause_box,"RESTART",func(): resume_world(); active_world.reset_garden())
	action(pause_box,"SETTINGS",pause_settings)
	leave_button=action(pause_box,"Exit to Main Menu",confirm_leave)
	pause_layer.add_child(leave_dialog)
	leave_dialog.get_node("%Title").text="Leave this level?"
	leave_dialog.get_node("%Title").add_theme_font_size_override("font_size",36)
	leave_dialog.get_node("%Back").text="Cancel"
	leave_dialog.get_node("%Retry").text="Leave"
	leave_dialog.get_node("%Back").pressed.connect(cancel_leave)
	leave_dialog.get_node("%Retry").pressed.connect(leave_level)
	pause_layer.hide()

func confirm_leave() -> void:
	pause_box.hide()
	leave_dialog.show()
	leave_dialog.get_node("%Back").grab_focus()

func cancel_leave() -> void:
	leave_dialog.hide()
	pause_box.show()
	leave_button.grab_focus()

func leave_level() -> void:
	cancel_leave()
	resume_world()
	show_home()
	show_page("main")

func show_quit_confirmation() -> void:
	menu.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	quit_dialog.show()
	quit_dialog.get_node("%Back").grab_focus()

func cancel_quit() -> void:
	quit_dialog.hide()
	menu.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	quit_button.grab_focus()

func show_page(next: String) -> void:
	var previous := page
	page=next
	$Menu/Title.position.y = 182 if page=="main" else 203
	$Menu/Title.size.y = 120 if page=="main" else 64
	$Menu/Title.add_theme_font_size_override("normal_font_size",82 if page=="main" else 42)
	main_buttons.visible=page=="main"
	$Menu/Title.visible=page not in ["help","about"]
	$Menu/Help.visible=page=="help"
	$Menu/About.visible=page=="about"
	back_button.visible=page!="main"
	settings.visible=page=="settings"
	for control in [chapter_buttons,level_buttons,$Menu/Controls]:
		control.visible=page=="levels"
	$Menu/SelectLabel.visible=page=="settings"
	$Menu/SelectLabel.text="SETTINGS"
	if menu.is_visible_in_tree():
		if page=="main" and previous=="help": help_button.grab_focus()
		elif page=="main" and previous=="about": about_button.grab_focus()
		else: focus_page()

func focus_page() -> void:
	match page:
		"main": play_button.grab_focus()
		"levels":
			if selected_button and selected_button.get_parent()==level_buttons and selected_button.is_visible_in_tree(): selected_button.grab_focus()
			else: focus_first_level()
		"settings": settings.music.grab_focus()
		"help","about": back_button.grab_focus()

func pause_world() -> void:
	restart_button.disabled=active_world.settlement_controls_locked()
	pause_title.text=active_world.level.display_title()
	active_world.process_mode=Node.PROCESS_MODE_DISABLED
	pause_layer.show()
	resume_button.grab_focus()
	get_viewport().set_input_as_handled()

func resume_world() -> void:
	pause_layer.hide()
	active_world.process_mode=Node.PROCESS_MODE_INHERIT

func pause_settings() -> void:
	paused_settings=true
	for child in pause_box.get_children(): child.hide()
	settings.reparent(pause_box,false)
	settings.show()
	back_button.reparent(pause_box,false)
	back_button.show()
	settings.music.grab_focus()

func close_pause_settings() -> void:
	paused_settings=false
	settings.reparent(menu,false)
	settings.position=Vector2(50,388)
	settings.size.x=304
	back_button.reparent(menu,false)
	back_button.position=Vector2(50,680)
	back_button.size=Vector2(144,46)
	for child in pause_box.get_children(): child.show()
	show_page(page)
	pause_box.get_child(-1).grab_focus()

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"): return
	if quit_dialog.visible: cancel_quit()
	elif leave_dialog.is_visible_in_tree(): cancel_leave()
	elif paused_settings: close_pause_settings()
	elif pause_layer.visible: resume_world()
	elif menu.visible and page!="main": show_page("main")
	else: return
	get_viewport().set_input_as_handled()

func _ready() -> void:
	var group := ButtonGroup.new()
	for chapter in range(1,5):
		var button := Button.new()
		var chapter_name: String=["SHIFT PLACE","SHIFT TRACK","SHIFT HANDS","SHIFT LIFE"][chapter-1]
		button.text="%d.  %s" % [chapter,chapter_name]
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		chapter_rows.append(button)
		button.custom_minimum_size.y=SELECT_ROW_HEIGHT
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode=true
		button.button_group=group
		button.pressed.connect(select_chapter.bind(chapter))
		chapter_buttons.add_child(button)
	for definition in WorldView.LEVELS:
		var button := Button.new()
		button.text = definition.display_title()
		button.disabled=level_buttons.get_child_count()>last_unlocked_index
		button.add_theme_color_override("font_disabled_color",Color.TRANSPARENT)
		button.set_meta("chapter",int(definition.title.get_slice(".",0)))
		button.custom_minimum_size.y = SELECT_ROW_HEIGHT
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(open_level.bind(definition, button))
		level_buttons.add_child(button)
		button.add_theme_stylebox_override("disabled",button.get_theme_stylebox("normal"))
	build_pages()
	select_chapter(1)
	show_page("main")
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
			focus_page()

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
		if menu.visible: focus_page()
	)

func focus_first_level() -> void:
	for entry in level_buttons.get_children():
		if entry.visible and not entry.disabled:
			entry.grab_focus()
			break

func select_chapter(chapter: int) -> void:
	var row := chapter_rows[chapter-1]
	row.button_pressed=true
	var children_group := level_buttons.get_parent()
	var position_after := row.get_index() + (1 if children_group.get_index()>row.get_index() else 0)
	chapter_buttons.move_child(children_group,position_after)
	var first: Button
	for button in level_buttons.get_children():
		button.visible=button.get_meta("chapter")==chapter
		if button.visible and not button.disabled and first==null: first=button
	if first!=null: first.grab_focus()
	else: row.grab_focus()

func unlock_next_level(cleared_index: int) -> void:
	if cleared_index!=last_unlocked_index or cleared_index+1>=WorldView.LEVELS.size(): return
	last_unlocked_index+=1
	level_buttons.get_child(last_unlocked_index).disabled=false

func open_level(definition: Resource, button: Button, scene: PackedScene = WORLD_SCENE) -> void:
	if active_world != null or WorldView.LEVELS.find(definition)>last_unlocked_index: return
	finish_opening()
	var world = scene.instantiate()
	if definition != null: world.level = definition
	world.home_requested.connect(show_home)
	if world is WorldView: world.level_cleared.connect(unlock_next_level)
	if world.has_signal("pause_requested"): world.pause_requested.connect(pause_world)
	active_world = world
	selected_button = button
	menu.hide()
	add_child(world)

func show_home() -> void:
	var from_epilogue: bool = active_world is WorldView and active_world.in_final_epilogue()
	if from_epilogue:
		show_page("main")
	elif active_world is WorldView and active_world.level_index()>=0:
		var index: int=active_world.level_index()
		selected_button=level_buttons.get_child(index)
		select_chapter(selected_button.get_meta("chapter"))
		show_page("levels")
	active_world.hide()
	active_world.process_mode = Node.PROCESS_MODE_DISABLED
	active_world.queue_free()
	active_world = null
	menu.show()
	if from_epilogue: focus_page()
	else: selected_button.grab_focus()
