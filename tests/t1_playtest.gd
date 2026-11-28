extends SceneTree
func _initialize() -> void:
	var home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	home.open_t1_editor()
	await process_frame
	var e=home.active_world
	e.start_test()
	assert(e.test_view==null and e.status.text.contains("毛毛虫"))
	for x in [0,7]: e.place_item({"kind":"branch"},Vector2i(x,2))
	for x in [1,2,3,4,5,6]: e.place_item({"kind":"leaf_t" if x in [3,4] else "leaf_straight"},Vector2i(x,2))
	for x in [3,4]: e.place_item({"kind":"leaf_end","facing":Vector2i.DOWN},Vector2i(x,1))
	e.place_item({"kind":"caterpillar"},Vector2i(2,2))
	e.place_item({"kind":"fruit"},Vector2i(3,1))
	e.place_item({"kind":"rock"},Vector2i(4,1))
	var original=e.items.duplicate(true)
	e.start_test()
	await process_frame
	var w=e.test_view
	assert(w!=null and not e.visible)
	w.set_process(false)
	assert(w.state.layer==0 and w.level.eat_limit==3)
	assert(w.canopy_losing_support().is_empty())
	assert(w.canopy_step_allowed(Vector2i(3,2),Vector2i(3,1)))
	assert(w.canopy_leaf_opacity(Vector2i(3,1))==0.38)
	assert(not w.canopy_step_allowed(Vector2i(3,1),Vector2i(4,1)))
	assert(not w.canopy_step_allowed(Vector2i(4,2),Vector2i(4,1)))
	if DisplayServer.get_name()!="headless":
		w.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/t1-test-before.png")
	w.move_actor(Vector2i.UP)
	assert(w.state.canopy_runs_used==0 and w.state.caterpillar_run.is_empty())
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*3)
	assert(w.state.canopy_runs_used==0 and not w.state.caterpillar_run.is_empty())
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	assert(w.state.caterpillar==Vector2i(6,2) and w.state.eaten.size()==4)
	assert(w.state.canopy_runs_used==1 and not w.state.pupated)
	assert(w.fruit_falls.has(Vector2i(3,1)) and w.state.fallen_rocks.has(Vector2i(4,1)))
	w._process(w.FRUIT_FALL_SECONDS)
	assert(w.fruit_falls[Vector2i(3,1)]==1 and w.state.fallen_rocks[Vector2i(4,1)]==1)
	assert(w.ending_time<0 and not w.level_complete)
	w.undo_move()
	w.advance_view(w.SHIFT_SECONDS)
	assert(w.state.canopy_runs_used==0 and w.state.eaten.is_empty() and w.fruit_falls.is_empty() and w.state.fallen_rocks.is_empty())
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*3)
	w.reset_garden()
	assert(w.state.canopy_runs_used==0 and w.state.eaten.is_empty() and w.fruit_falls.is_empty())
	var esc=InputEventKey.new()
	esc.pressed=true
	esc.keycode=KEY_ESCAPE
	w._unhandled_input(esc)
	await process_frame
	assert(e.visible and e.test_view==null and e.items==original)
	e.run_limit.value=2
	e.start_test()
	await process_frame
	assert(e.test_view.level.eat_limit==2)
	e.stop_test()
	await process_frame
	e.select_item(0)
	e.rotate_selected()
	e.select_item(1)
	e.rotate_selected()
	e.start_test()
	await process_frame
	assert(not e.test_view.state.fallen_leaves.is_empty())
	e.stop_test()
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/t1-play-editor.png")
	print("T1 playtest: validation, one-sided links and boundary support, eating, pupation, apple/rock falling, undo, restart, ESC return, unchanged layout, run limit, disconnected supports PASS")
	quit()
