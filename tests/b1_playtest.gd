extends SceneTree
var editor: Control

func item(kind: String,cell: Vector2i,facing := Vector2i.RIGHT) -> Dictionary:
	return {"kind":kind,"cell":cell,"facing":facing}

func _initialize() -> void:
	var home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	home.open_b1_editor()
	await process_frame
	editor=home.active_world
	editor.start_test()
	assert(editor.test_view==null and editor.status.text.contains("蚯蚓"))
	var layout := [item("worm",Vector2i(3,2)),item("water",Vector2i(1,2)),item("outlet",Vector2i(5,2),Vector2i.DOWN),item("root_straight",Vector2i(2,2)),item("root_straight",Vector2i(4,2)),item("root_straight",Vector2i(3,3)),item("fixed_block",Vector2i(2,3)),item("dung",Vector2i(4,3)),item("rock",Vector2i(2,1)),item("fixed_root",Vector2i(3,1),Vector2i.DOWN)]
	editor.items.assign(layout.duplicate(true))
	editor.refresh()
	editor.start_test()
	await process_frame
	var w=editor.test_view
	assert(w!=null,editor.status.text)
	w.set_process(false)
	assert(not editor.visible and w.state.layer==2 and w.level.active_layers==[2])
	assert(w.level.root_region==Rect2i(2,2,3,2) and w.level.root_empty_cells==1)
	assert(w.state.pipes.size()==9 and not w.state.watered)
	assert(w.state.pipes[Vector3i(3,1,2)].ports==[1,2])
	assert(w.state.pipes[w.level.root_outlet].ports==[0])
	if DisplayServer.get_name()!="headless":
		w.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/b1-playtest-before.png")
	var before=w.state.capture()
	assert(w.can_move(Vector2i.DOWN))
	w.move_actor(Vector2i.DOWN)
	w._process(w.SLIDE_SECONDS)
	assert(w.state.worm==Vector2i(3,3) and not w.state.pipes.has(Vector3i(3,3,2)))
	assert(w.state.watered and w.ending_time<0)
	assert(not w.can_move(Vector2i.LEFT))
	assert(w.state.pipes[Vector3i(2,3,2)].fixed)
	w.undo_move()
	w.advance_view(w.SHIFT_SECONDS)
	assert(w.state.worm==before.worm and w.state.pipes==before.pipes and not w.state.watered)
	w.move_actor(Vector2i.DOWN)
	w._process(w.SLIDE_SECONDS)
	w.move_actor(Vector2i.RIGHT)
	w._process(w.SLIDE_SECONDS)
	assert(w.state.pipes[Vector3i(3,3,2)].editor_kind=="dung" and w.state.worm==Vector2i(4,3))
	assert(w.state.pipes[w.level.water_source]==before.pipes[w.level.water_source] and w.state.pipes[w.level.root_outlet]==before.pipes[w.level.root_outlet])
	if DisplayServer.get_name()!="headless":
		w.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/b1-playtest-watered.png")
	w.reset_garden()
	assert(w.state.pipes==before.pipes and w.state.worm==before.worm and not w.state.watered)
	var esc=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	w._unhandled_input(esc)
	await process_frame
	assert(editor.visible and editor.items==layout and editor.test_view==null)
	editor.items.remove_at(6)
	editor.start_test()
	await process_frame
	w=editor.test_view
	assert(w!=null and w.level.root_empty_cells==2)
	w.set_process(false)
	w.move_actor(Vector2i.DOWN)
	w._process(w.SLIDE_SECONDS)
	assert(w.can_move(Vector2i.LEFT))
	w.move_actor(Vector2i.LEFT)
	w._process(w.SLIDE_SECONDS)
	assert(w.state.worm==Vector2i(2,3) and not w.state.pipes.has(Vector3i(2,3,2)))
	editor.stop_test()
	await process_frame
	editor.items.append(item("soil_block",Vector2i(1,3)))
	editor.start_test()
	assert(editor.test_view==null and editor.status.text.contains("外侧"))
	print("B1 playtest: validation, exact placement/ports, sliding bounds/holes, water connection, fixed blocks, dung sliding, undo, restart, return with retained layout, multiple empty cells PASS")
	quit()
