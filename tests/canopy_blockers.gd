extends SceneTree

func _initialize() -> void:
	var w=load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	w.set_process(false)
	w.level=w.level.duplicate(true)
	w.level.active_layers.assign([0,1])
	w.level.mechanics=PackedStringArray(["canopy"])
	w.level.canopy_nodes.clear()
	w.level.canopy_edges.clear()
	w.level.canopy_mounts={Vector2i(0,2):Vector2(-0.75,2),Vector2i(7,2):Vector2(7.75,2)}
	for x in range(8):
		w.level.canopy_nodes[Vector2i(x,2)]="branch" if x in [0,7] else "leaf"
		if x>0: w.level.canopy_edges.append([Vector2i(x-1,2),Vector2i(x,2)])
	w.level.target=Vector2i(4,2)
	w.level.eat_limit=3
	w.state=load("res://scripts/game_state.gd").new()
	w.state.layer=0
	w.state.caterpillar=Vector2i(1,2)
	w.state.eaten.clear()
	w.state.fallen_leaves.clear()
	w.state.fruit_remaining=1
	w.state.fruit_fall=-1.0
	w.level.canopy_rocks.clear()
	w.state.pupated=false
	w.state.canopy_runs_used=0
	w.state.caterpillar_run.clear()
	w.departure_age=-1.0
	w.chapter_time=0.0
	w.ending_time=-1.0
	w.overview=false
	w.view_progress=1.0
	assert(w.canopy_stop(Vector2i.RIGHT)==Vector2i(3,2))
	assert(w.canopy_click_direction(Vector2i(5,2))==Vector2i.ZERO)
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*2)
	assert(w.state.caterpillar==Vector2i(3,2) and w.state.canopy_runs_used==1)
	assert(Vector2i(4,2) not in w.state.eaten)
	w.move_actor(Vector2i.RIGHT)
	assert(w.state.caterpillar_run.is_empty() and w.state.canopy_runs_used==1)
	w.undo_move()
	w.advance_view(w.SHIFT_SECONDS)
	assert(w.state.caterpillar==Vector2i(1,2) and w.state.canopy_runs_used==0)
	w.state.fruit_remaining=0
	w.state.fruit_fall=1.0
	w.level.canopy_rocks.assign([Vector2i(4,2)])
	assert(w.canopy_stop(Vector2i.RIGHT)==Vector2i(3,2))
	w.state.caterpillar=Vector2i(3,2)
	assert(not w.can_move(Vector2i.RIGHT))
	w.level.canopy_rocks.clear()
	assert(w.canopy_stop(Vector2i.RIGHT)==Vector2i(6,2))
	print("Canopy blockers: apple/stone stop, preview, full-trip settlement, invalid input, undo, cleared obstacle PASS")
	quit()
