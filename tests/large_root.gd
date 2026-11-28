extends "res://tests/shift_hands.gd"

func members() -> Array[Vector3i]:
	var cells: Array[Vector3i]=[]
	for key in world.state.pipes:
		if world.state.pipes[key].get("group","")=="large_root": cells.append(key)
	return cells

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	world.level=load("res://tests/fixtures/legacy_large_root.tres")
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	check(world.level.validate().is_empty(),"The enlarged layout validates")
	world.state.worm=Vector2i(4,4)
	check(not world.can_move(Vector2i.RIGHT),"One free cell cannot make a two-cell edge slide")
	var blocked: Dictionary=world.state.capture()
	world.move_actor(Vector2i.RIGHT)
	check(world.state.pipes==blocked.pipes,"An obstructed large block cannot partially move")
	world.state.pipes.erase(Vector3i(4,5,2))
	var before: Dictionary=world.state.capture()
	var old_cells := members()
	check(world.can_move(Vector2i.RIGHT),"The whole large block can slide into two adjacent free cells")
	world.move_actor(Vector2i.RIGHT)
	check(world.state.worm==Vector2i(6,4) and world.slide_cells.size()==4,"The worm reaches the vacated far edge while all four cells animate")
	for key in old_cells:
		var destination := key-Vector3i(1,0,0)
		check(world.state.pipes[destination]==before.pipes[key],"Each quarter preserves its roots and group identity")
		check(world.sliding_cell_position(Vector2i(destination.x,destination.y),2)==Vector2(key.x,key.y),"All four quarters animate from their old positions")
	check(world.state.ball==before.ball and world.state.beetle==before.beetle,"The underground block never pushes the surface")
	world.undo_move()
	check(world.state.capture()==before and world.slide_cells.is_empty(),"Undo restores the complete piece atomically")
	world.reset_garden()
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	var initial_cells := members()
	var group_moved := false
	var solution := "QQEQADEDAQQQEEEDDDAAAQQQEEEDDDAAAQQQEEEDADA"
	for i in range(solution.length()):
		check(not world.state.wet.has(world.level.root_outlet),"The shuffled network needs the complete demonstrated rearrangement")
		slide_keys(solution[i])
		if not initial_cells.all(func(key):return key in members()): group_moved=true
		var cells := members()
		var low := Vector2i(8,8)
		var high := Vector2i(-1,-1)
		for key in cells:
			low=Vector2i(mini(low.x,key.x),mini(low.y,key.y))
			high=Vector2i(maxi(high.x,key.x),maxi(high.y,key.y))
		check(cells.size()==4 and high-low==Vector2i.ONE,"The large block remains one rigid 2x2 piece through every move")
	check(group_moved and world.state.wet.has(world.level.root_outlet),"The large piece participates in the working water route")
	world.state.seed=world.level.target
	world.state.root_growth=1.0
	world.recompute()
	check(world.state.watered,"The completed larger puzzle supplies the apple seed")
	world.reset_garden()
	check(members()==initial_cells and not world.state.watered,"Restart restores the original large block and water puzzle")
	print("Large root: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
