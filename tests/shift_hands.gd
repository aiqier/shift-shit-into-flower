extends "res://tests/shift_track.gd"

func slide_keys(keys: String) -> void:
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	for key in keys:
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		check(world.can_move(direction),"The worm can slide the next root block")
		world.move_actor(direction)
		world._process(world.SLIDE_SECONDS)
		check(not world.state.pipes.has(Vector3i(world.state.worm.x,world.state.worm.y,2)),"The worm occupies the empty space")

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	for definition in world.LEVELS: check(definition.validate().is_empty(),"All chapter layouts validate")
	world.load_level(load("res://levels/shift_hands_water.tres"))
	check(not world.state.watered and world.staged_plant(),"3.1 starts with roots awaiting water")
	var before: Dictionary=world.state.capture()
	slide_keys("QE")
	check(world.state.watered,"Two slides connect 3.1 water")
	check(world.state.ball==before.ball and world.state.beetle==before.beetle,"Sliding roots leaves surface objects in place")
	world.undo_move()
	check(not world.state.watered,"Undo disconnects water")
	slide_keys("E")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.PLANT_STAGE_SECONDS*2)
	check(world.state.plant_growth==2 and not world.state.bloomed,"Water and available sunlight grow leaves and a bud")
	step(Vector2i.UP)
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.END_BLOOM_DONE+0.65)
	check(world.level_complete,"3.1 finishes with fertilizer and a bloom")
	check(world.next_level() and world.level.id=="shift_hands_together","3.1 advances to 3.2")
	# Prepare the roots first, then verify that fruit still prevents watering.
	slide_keys("QEDAAQQEEDA")
	check(world.state.wet.has(world.level.root_outlet) and not world.state.watered,"Joined roots wait for the seed inside the fruit")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	step(Vector2i.RIGHT)
	for push in [
		[Vector2i(1,3),Vector2i.RIGHT],[Vector2i(2,3),Vector2i.RIGHT],
		[Vector2i(4,2),Vector2i.DOWN],[Vector2i(4,3),Vector2i.DOWN],
		[Vector2i(3,5),Vector2i.RIGHT],[Vector2i(5,6),Vector2i.UP],
		[Vector2i(5,5),Vector2i.UP],[Vector2i(4,3),Vector2i.RIGHT],
		[Vector2i(6,4),Vector2i.UP],[Vector2i(7,2),Vector2i.LEFT],
		[Vector2i(6,2),Vector2i.LEFT],
	]:
		walk_to(push[0])
		step(push[1])
	var path: Array=world.fruit_ant_path()
	check(path.size()==5,"All four groups reach the fruit")
	for i in range(4):
		world.advance_ant(world.ANT_CUT_SECONDS)
		world.advance_ant((path.size()-1)*world.ANT_CARRY_SECONDS)
	world._process(world.SEED_REVEAL_SECONDS)
	world._process(world.ROOT_GROWTH_SECONDS)
	world._process(world.ANT_WALK_SECONDS*path.size())
	check(world.state.seed==world.level.target and world.state.watered,"The revealed seed roots into the prepared water network")
	world._process(world.PLANT_STAGE_SECONDS*2)
	check(world.state.plant_growth==2 and not world.state.bloomed,"A watered seed grows before fertilizer blooms it")
	walk_to(Vector2i(5,2))
	step(Vector2i.LEFT)
	walk_to(Vector2i(3,3))
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.END_BLOOM_DONE+0.65)
	check(world.level_complete and world.state.bloomed,"Ants, worm and beetle complete 3.2 together")
	world.reset_garden()
	check(not world.state.watered and world.state.root_growth==0 and world.state.plant_growth==0 and world.state.fruit_remaining==4,"Restart resets all three creatures' work")
	print("Shift Hands: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
