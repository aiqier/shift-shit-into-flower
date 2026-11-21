extends "res://tests/shift_hands.gd"

func eat_path(first_run: int, second_run: int) -> void:
	world.select_layer(0)
	world.advance_view(world.SHIFT_SECONDS)
	world.move_actor(Vector2i.UP)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*first_run)
	world.move_actor(Vector2i.RIGHT)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*second_run)
	check(world.state.pupated and world.canopy_present(world.state.caterpillar),"The caterpillar pupates on a supported leaf")
	check(world.ground_receives_light(world.level.target),"Eating opens the slanted sunlight path")

func assemble_fruit_route() -> void:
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
	check(path.size()==5,"All four groups connect to the dropped fruit")
	for i in range(4):
		world.advance_ant(world.ANT_CUT_SECONDS)
		world.advance_ant((path.size()-1)*world.ANT_CARRY_SECONDS)
	world._process(world.SEED_REVEAL_SECONDS)
	world._process(world.ROOT_GROWTH_SECONDS)
	world._process(world.ANT_WALK_SECONDS*path.size())
	check(world.state.seed==world.level.target and world.state.root_growth==1,"Fruit reveals a rooted seed")

func deliver_and_finish() -> void:
	walk_to(Vector2i(5,2))
	step(Vector2i.LEFT)
	walk_to(Vector2i(3,3))
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	finish_butterfly()

func finish_butterfly() -> void:
	check(world.state.goal_reached,"Light, plant and pupa objectives are all satisfied")
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
	world._process(world.END_CANOPY-world.ending_time)
	check(world.state.layer==0 and not world.level_complete,"The flower blooms before the camera returns to the pupa")
	world._process(world.END_CUT-world.ending_time)
	check(world.state.layer==1,"The butterfly returns toward the ground flower")
	world._process(world.END_FINISH-world.ending_time)
	check(world.level_complete,"The butterfly settles the level")

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	for definition in world.LEVELS: check(definition.validate().is_empty(),"All nine chapter layouts validate")
	world.load_level(load("res://levels/shift_life_light.tres"))
	check(world.state.watered and not world.ground_receives_light(world.level.target),"4.1 starts watered but shaded")
	step(Vector2i.UP)
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	check(world.state.fertilizer_burned and not world.state.bloomed,"Fertilizer before sunlight kills the seed")
	world.reset_garden()
	eat_path(1,2)
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
	step(Vector2i.UP)
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	finish_butterfly()
	world.undo_move()
	check(not world.state.fertilized and not world.state.goal_reached and world.ending_time<0,"Undo restores the last dung push and exits the finale")
	world.reset_garden()
	check(not world.state.fertilized and world.state.eaten.is_empty(),"Restart resets both sky and surface")
	for name in ["fruit","together"]:
		world.load_level(load("res://levels/shift_life_%s.tres" % name))
		check(world.state.fruit_fall<0 and world.state.seed==world.GameState.ABSENT,"Fruit starts on its canopy support")
		var first_run := 2 if name=="together" else 1
		eat_path(first_run,2)
		check(world.state.fruit_fall==0,"Removing the fruit support starts its fall")
		world._process(world.FRUIT_FALL_SECONDS)
		check(world.state.fruit_fall==1,"Fruit settles on the ground before ants can collect it")
		assemble_fruit_route()
		if name=="together":
			check(not world.state.watered and not world.state.bloomed,"4.3 still needs underground water")
			slide_keys("QEDAAQQEEDA")
			check(world.state.watered,"The worm completes the root network")
			world.select_layer(1)
			world.advance_view(world.SHIFT_SECONDS)
		world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
		check(world.state.plant_growth==2,"Water and light grow the seed into a leafy bud")
		deliver_and_finish()
		world.reset_garden()
		check(world.state.fruit_fall<0 and world.state.ant_sections.size()==4 and world.state.eaten.is_empty(),"Restart restores fruit, ants and canopy")
	print("Shift Life: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
