extends SceneTree
func _initialize() -> void:
	var world=load("res://scenes/world.tscn").instantiate()
	world.level=load("res://levels/demo.tres")
	root.add_child(world)
	await process_frame
	for n in [1,0,2,4]:
		world.state.layer=n
		world.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://preview-layer-%d.png" % (n+1))
	world.state.layer=1
	world.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://preview.png")
	quit()
