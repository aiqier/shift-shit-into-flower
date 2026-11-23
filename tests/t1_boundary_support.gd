extends SceneTree
const Builder=preload("res://scripts/editor/t1_test_layout.gd")
var w: Node2D

func item(kind: String,x: int,y: int,facing := Vector2i.RIGHT) -> Dictionary:
	return {"kind":kind,"cell":Vector2i(x,y),"facing":facing}

func launch(items: Array,bites := 3) -> void:
	if is_instance_valid(w):
		w.queue_free()
		await process_frame
	var result=Builder.build(items,bites)
	assert(result.errors.is_empty(),str(result.errors))
	w=load("res://scripts/editor/t1_test.gd").new()
	w.level=result.level
	w.fruit_cells.assign(result.fruit_cells)
	root.add_child(w)
	await process_frame
	w.set_process(false)

func _initialize() -> void:
	# The user's exact T1 table: F1 anchors the main component; C6/D6 are isolated.
	var layout := [item("leaf_end",2,2,Vector2i.DOWN),item("leaf_t",3,2),item("branch",5,2),item("leaf_end",2,3,Vector2i.DOWN),item("leaf_end",5,3,Vector2i.UP),item("fruit",5,3),item("leaf_end",2,4,Vector2i.DOWN),item("leaf_end",3,4,Vector2i.DOWN),item("branch",0,5),item("leaf_end",1,5),item("caterpillar",1,5),item("leaf_end",2,5),item("leaf_t",3,5),item("rock",3,5)]
	await launch(layout)
	assert(w.level.canopy_mounts.keys()==[Vector2i(0,5)])
	for cell in [Vector2i(0,5),Vector2i(1,5),Vector2i(2,5),Vector2i(3,5),Vector2i(2,4),Vector2i(3,4),Vector2i(2,3),Vector2i(2,2),Vector2i(3,2)]:
		assert(w.canopy_present(cell),"The entire component connected to F1 must stay up")
	assert(w.state.fallen_leaves.size()==2 and w.fruit_falls.has(Vector2i(5,3)))
	assert(w.canopy_step_allowed(Vector2i(1,5),Vector2i(2,5)))
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/t1-boundary-user-layout.png")
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*2)
	assert(w.state.fallen_rocks.has(Vector2i(3,5)),"Cutting the only route to F1 drops the stone")
	w.undo_move()
	assert(w.canopy_present(Vector2i(3,5)) and w.state.fallen_rocks.is_empty())
	# After cutting a chain with two boundary anchors, each half still has one anchor.
	var chain := []
	for x in range(8): chain.append(item("leaf_straight",x,3))
	chain.append(item("caterpillar",3,3))
	await launch(chain,1)
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*4)
	assert(w.state.pupated and w.state.canopy_runs_used==1 and w.state.fallen_leaves.is_empty())
	assert(w.canopy_present(Vector2i(2,3)) and w.state.caterpillar==Vector2i(7,3) and w.canopy_present(w.state.caterpillar))
	# An interior branch is not an invisible fixed anchor.
	await launch([item("branch",2,2),item("leaf_end",3,2,Vector2i.LEFT),item("caterpillar",3,2)])
	assert(w.state.fallen_leaves.size()==2)
	# A leaf's outward connection can anchor the component without a special branch tile.
	await launch([item("leaf_straight",0,3),item("leaf_end",1,3,Vector2i.LEFT),item("caterpillar",1,3)])
	assert(w.state.fallen_leaves.is_empty())
	print("T1 boundary support: exact user layout, one-sided links, any surviving boundary path, cut/drop/undo, no interior anchors, edge leaf anchoring PASS")
	quit()
