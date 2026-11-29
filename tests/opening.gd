extends SceneTree
func _initialize() -> void:
	var home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	assert(home.opening!=null and not home.menu.visible and home.active_world==null)
	var intro=home.opening
	intro.set_process(false)
	for phase in [[0.0,0],[intro.TITLE_DONE_AT,0],[intro.BOARD_AT,3],[intro.PUSH_AT,3],[intro.SECOND_BOARD_AT,6],[intro.CONTACT_AT,6]]:
		intro.elapsed=phase[0]
		assert(intro.visible_road_rows()==phase[1])
	for sample in [[0.0,"shift"],[0.4,"subtitle_fade"],[1.25,"subtitle_move"],[2.0,"subtitle_settled"],[lerpf(intro.COPY_START_AT,intro.COPY_SETTLED_AT,0.5),"copy_sliding"],[intro.COPY_SETTLED_AT,"two_words"],[lerpf(intro.SLIDE_F_AT,intro.F_SETTLED_AT,0.5),"slide"],[intro.F_SETTLED_AT,"f_settled"],[intro.FLOWER_WORD_AT+0.5,"flower_word"],[intro.TITLE_DONE_AT,"title"],[intro.BOARD_AT,"first_patch"],[intro.PUSH_AT+0.3,"first_push"],[intro.SECOND_BOARD_AT,"second_patch"],[intro.CONTACT_AT+0.2,"contact"],[intro.BLOOM_AT+0.7,"bloom"],[intro.BLOOM_DONE_AT+1,"flower_hold"],[intro.POSTER_READY_AT,"poster"]]:
		intro.elapsed=sample[0]
		intro.queue_redraw()
		await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/opening-"+sample[1]+".png")
	var cover: TextureRect = home.get_node("Menu/Cover")
	var destination := cover.get_rect()
	var menu_x: float = home.chapter_buttons.position.x
	intro._process(intro.END_AT)
	assert(cover.get_rect()==intro.POSTER_RECT and home.chapter_buttons.position.x<0)
	home.menu_slide.custom_step(home.MENU_SLIDE_SECONDS*0.5)
	assert(cover.position.x>intro.POSTER_RECT.position.x and cover.position.x<destination.position.x)
	assert(home.chapter_buttons.position.x>menu_x-destination.position.x and home.chapter_buttons.position.x<menu_x)
	home.menu_slide.custom_step(home.MENU_SLIDE_SECONDS)
	assert(cover.get_rect()==destination and is_equal_approx(home.chapter_buttons.position.x,menu_x))
	assert(home.menu.process_mode==Node.PROCESS_MODE_INHERIT)
	await process_frame
	assert(home.opening==null and home.menu.visible and home.active_world==null)
	home.open_level(home.WorldView.FIRST_LEVEL,home.level_buttons.get_child(0))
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
	home.open_level(home.WorldView.FIRST_LEVEL,home.level_buttons.get_child(0))
	await process_frame
	assert(home.opening==null and home.active_world!=null and not home.menu.visible)
	print("Opening: ordered stages, poster-to-menu, keyboard/button skipping, no replay on return, level access PASS")
	quit()
