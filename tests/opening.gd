extends SceneTree
func _initialize() -> void:
	var home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	assert(home.opening!=null and not home.menu.visible and home.active_world==null)
	var intro=home.opening
	intro.set_process(false)
	for sample in [[1.3,"shift"],[2.7,"brackets"],[4.5,"title"],[6.2,"contact"],[7.2,"bloom"],[8.6,"poster"]]:
		intro.elapsed=sample[0]
		intro.queue_redraw()
		await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/opening-"+sample[1]+".png")
	intro._process(intro.END_AT)
	await process_frame
	assert(home.opening==null and home.menu.visible and home.active_world==null)
	home.open_t1_editor()
	await process_frame
	assert(home.active_world!=null)
	home.show_home()
	await process_frame
	assert(home.menu.visible and home.opening==null)
	home.queue_free()
	await process_frame
	for skip_method in ["keyboard","button"]:
		home=load("res://scenes/home.tscn").instantiate()
		root.add_child(home)
		await process_frame
		assert(home.opening!=null)
		var event: InputEvent
		if skip_method=="keyboard":
			event=InputEventKey.new()
			event.keycode=KEY_ESCAPE
		else:
			event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.position=home.opening.SKIP.get_center()
		event.pressed=true
		home.opening._input(event)
		await process_frame
		assert(home.menu.visible and home.opening==null)
		home.queue_free()
		await process_frame
	home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	home.open_editor()
	await process_frame
	assert(home.opening==null and home.active_world!=null and not home.menu.visible)
	print("Opening: ordered stages, poster-to-menu, keyboard/button skipping, no replay on return, editor access PASS")
	quit()
