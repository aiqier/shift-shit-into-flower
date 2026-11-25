extends SceneTree
var editor: Control

func item(kind: String, cell: Vector2i, facing := Vector2i.RIGHT) -> Dictionary:
	return {"kind":kind,"cell":cell,"facing":facing}

func launch(layout: Array) -> Node2D:
	if is_instance_valid(editor.test_view):
		editor.stop_test()
		await process_frame
	editor.items.assign(layout.duplicate(true))
	editor.refresh()
	editor.start_test()
	await process_frame
	assert(editor.test_view!=null,editor.status.text)
	editor.test_view.set_process(false)
	return editor.test_view

func step(w: Node2D,d: Vector2i) -> void:
	assert(w.can_move(d))
	w.move_actor(d)
	w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)

func click_button(button: Button) -> void:
	var where := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position=where
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=where
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)

func _initialize() -> void:
	var home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	home.open_editor()
	await process_frame
	editor=home.active_world
	editor.start_test()
	assert(editor.test_view==null and editor.status.text.contains("主角"))
	var w=await launch([item("beetle",Vector2i(1,4)),item("dung",Vector2i(2,4)),item("plant",Vector2i(4,2)),item("rock",Vector2i(3,3)),item("rock",Vector2i(5,3)),item("resin",Vector2i(3,4))])
	var original=editor.items.duplicate(true)
	assert(not editor.visible and w.state.watered and w.state.plant_growth==2)
	if DisplayServer.get_name()!="headless":
		w.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/f-playtest-preview.png")
	for d in [Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.UP]: step(w,d)
	assert(w.state.cleared_resin==[Vector2i(3,4)])
	for i in range(100): w._process(0.1)
	assert(w.state.bloomed and w.level_complete)
	w.undo_move()
	assert(w.ending_time<0 and not w.state.bloomed)
	w.reset_garden()
	assert(w.state.ball==Vector2i(2,4) and w.state.cleared_resin.is_empty())
	var esc=InputEventKey.new()
	esc.pressed=true
	esc.keycode=KEY_ESCAPE
	w._unhandled_input(esc)
	await process_frame
	assert(editor.visible and editor.items==original and editor.test_view==null)
	w=await launch([item("beetle",Vector2i(0,3)),item("dung",Vector2i(1,3)),item("ant",Vector2i(2,3))])
	assert(not w.test_has_target and not w.inside(w.level.target))
	step(w,Vector2i.RIGHT)
	assert(w.state.ant_sections==[Vector2i(3,3)] and w.state.ball==Vector2i(2,3))
	w.undo_move()
	assert(w.state.ant_sections==[Vector2i(2,3)])
	w=await launch([item("beetle",Vector2i(1,2)),item("resin",Vector2i(2,2))])
	step(w,Vector2i.RIGHT)
	assert(w.state.resin_trap_age>=0 and w.actions_locked() and not w.defeat_dialog.visible)
	w._process(w.AMBER_SET_SECONDS)
	assert(w.defeat_dialog.visible)
	w.undo_move()
	assert(not w.defeat_dialog.visible)
	assert(not w.actions_locked())
	w=await launch([item("beetle",Vector2i(1,2)),item("dung",Vector2i(2,2)),item("rival",Vector2i(4,2),Vector2i.LEFT)])
	w._process(0.1)
	assert(w.state.rival_failed and w.actions_locked())
	w._process(5)
	assert(w.state.rival_theft.done and w.defeat_dialog.visible)
	click_button(w.defeat_dialog.get_node("%Retry"))
	assert(not w.state.rival_failed and not w.defeat_dialog.visible and w.state.rivals[0].facing==Vector2i.LEFT)
	w._process(0.1)
	w._process(5)
	await process_frame
	assert(w.defeat_dialog.visible)
	click_button(w.defeat_dialog.get_node("%Back"))
	await process_frame
	assert(editor.visible and editor.test_view==null)
	w=await launch([item("beetle",Vector2i(0,4)),item("nest",Vector2i(1,1)),item("cheese",Vector2i(1,4)),item("ant",Vector2i(2,1)),item("ant",Vector2i(3,1)),item("ant",Vector2i(4,1)),item("fruit",Vector2i(5,1))])
	assert(w.level.ant_cheese==Vector2i(1,4) and w.state.fruit_remaining>0)
	for i in range(150): w._process(0.1)
	assert(w.state.fruit_remaining==0 and w.state.seed==Vector2i(5,1) and w.state.plant_growth==2)
	w.reset_garden()
	assert(w.state.fruit_remaining==4 and w.state.seed==w.GameState.ABSENT)
	editor.stop_test()
	await process_frame
	editor.items.assign([item("beetle",Vector2i.ZERO),item("plant",Vector2i(1,1)),item("seed",Vector2i(2,2))])
	editor.start_test()
	assert(editor.test_view==null and editor.status.text.contains("合计"))
	home.show_home()
	await process_frame
	var definition=load("res://levels/shift_place_detour.tres")
	home.open_level(definition,home.level_buttons.get_child(1))
	w=home.active_world
	w.chapter_time=0.0
	w.state.beetle=Vector2i(3,2)
	step(w,Vector2i.LEFT)
	w._process(w.AMBER_SET_SECONDS)
	assert(w.defeat_dialog.visible)
	click_button(w.defeat_dialog.get_node("%Back"))
	await process_frame
	assert(home.menu.visible and home.active_world==null)
	print("F playtest: validation, layout mapping, resin clearing, bloom, ant shoving, traps, guard theft, fruit-to-seed growth, undo/retry, retained editor layout PASS")
	quit()
