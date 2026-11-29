extends "res://tests/shift_hands.gd"

func eat_path(first_run: int, second_run: int) -> void:
	world.select_layer(0)
	world.advance_view(world.SHIFT_SECONDS)
	world.move_actor(Vector2i.UP)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*first_run)
	world.move_actor(Vector2i.RIGHT)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*second_run)
	check(world.state.pupated and world.canopy_present(world.state.caterpillar),"The caterpillar pupates on a supported leaf")
	var shade: Vector2i=world.level.target-world.level.sunlight_offset
	check(world.ground_receives_light(world.level.target) or world.state.fallen_leaves.has(shade),"Eating removes or detaches the leaf on the slanted sunlight path")

func assemble_fruit_route() -> void:
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	if world.level.id=="shift_life_together":
		check(world.ant_path_to(world.level.ant_cheese).size()==5,"Four ant groups initially connect A3 to F3")
		push_ball("AAQQEEDDDADEEQQAQQEEDDAADEEEDDAQAQEQQQADADEE")
	else:
		check(world.ant_path_to(world.level.ant_cheese).size()==3,"Two groups initially connect D5 to G5")
		push_ball("EEDDDDAAQQQEEQQAAADEEQEDD")
	var path: Array=world.fruit_ant_path()
	var expected_length := 5 if world.level.id=="shift_life_together" else 2
	check(path.size()==expected_length,"The shifted ant trail reaches the dropped fruit")
	for i in range(4):
		world.advance_ant(world.ANT_CUT_SECONDS)
		world.advance_ant((path.size()-1)*world.ANT_CARRY_SECONDS)
	world._process(world.SEED_REVEAL_SECONDS)
	world._process(world.ROOT_GROWTH_SECONDS)
	world._process(world.ANT_WALK_SECONDS*path.size())
	check(world.state.seed==world.level.target and world.state.root_growth==1,"Fruit reveals a rooted seed")

func push_ball(keys: String) -> void:
	for key in keys:
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		walk_to(world.state.ball-direction)
		step(direction)

func deliver_and_finish() -> void:
	if world.level.id=="shift_life_together":
		push_ball("EDDE")
	else:
		push_ball("ED")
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
	check(world.state.rivals.size()==1 and world.state.rivals[0].cell==Vector2i(1,2) and world.state.rivals[0].facing==Vector2i.RIGHT,"4.1 has the specified C2 enemy facing D")
	check(world.state.beetle==Vector2i(5,6) and world.state.beetle_facing==Vector2i.RIGHT and world.state.ball==Vector2i(2,5),"The user table places the hero G6 facing D and dung F3")
	check(world.level.resin_tiles==[Vector2i(5,4)] and Vector2i(4,2) in world.level.obstacles and Vector2i(3,5) in world.level.obstacles and world.level.obstacles.size()==30,"Original E6 resin and exactly C5/F4 interior rocks match the user table")
	for y in range(8):
		for x in range(8):
			if x in [0,7] or y in [0,7]: check(Vector2i(x,y) in world.level.obstacles,"All perimeter cells are stones")
	push_ball("EEE")
	check(world.state.rival_failed,"The left route exposes the dung at C3 to the east-facing C2 enemy")
	world.undo_move()
	world.advance_view(world.SHIFT_SECONDS)
	check(not world.state.rival_failed,"Undo restores the move before the enemy spots the dung")
	world.reset_garden()
	push_ball("EDDDEEEQQ")
	check(world.state.cleared_resin==[Vector2i(5,4)],"The dung clears the original E6 resin, opening the turning position")
	world._process(world.DUNG_DELIVERY_SECONDS)
	check(world.state.fertilizer_burned and not world.state.bloomed,"Fertilizer before sunlight kills the seed")
	world.reset_garden()
	world.select_layer(0)
	world.advance_view(world.SHIFT_SECONDS)
	check(world.level.eat_limit==3,"4.1 requires exactly three full runs")
	world.move_actor(Vector2i.UP)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*2)
	check(world.state.caterpillar==Vector2i(1,2) and not world.ground_receives_light(world.level.target),"First run reaches the fork while the plant stays shaded")
	check(world.can_move(Vector2i.LEFT) and world.can_move(Vector2i.RIGHT),"The first fork offers two plausible continuations")
	world.move_actor(Vector2i.LEFT)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS)
	check(not world.state.pupated and world.can_move(Vector2i.DOWN),"The left detour has a third run rather than stopping immediately")
	world.move_actor(Vector2i.DOWN)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*2)
	world._process(world.LEAF_FALL_SECONDS)
	check(world.state.pupated and world.canopy_present(world.state.caterpillar) and not world.ground_receives_light(world.level.target),"EQA safely pupates after three runs but leaves the plant shaded")
	world.undo_move()
	world.advance_view(world.SHIFT_SECONDS)
	world.undo_move()
	world.advance_view(world.SHIFT_SECONDS)
	world.move_actor(Vector2i.RIGHT)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*2)
	check(world.state.canopy_runs_used==2 and not world.state.pupated and not world.ground_receives_light(world.level.target),"Second run turns toward the final cut without clearing shade early")
	check(world.can_move(Vector2i.DOWN) and world.can_move(Vector2i.UP),"The final fork offers two equally long leaf routes")
	world.move_actor(Vector2i.DOWN)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*2)
	world._process(world.LEAF_FALL_SECONDS)
	check(world.state.pupated and world.canopy_present(world.state.caterpillar) and not world.ground_receives_light(world.level.target),"EDA also uses all three runs safely but fails to detach the shade leaf")
	world.undo_move()
	world.advance_view(world.SHIFT_SECONDS)
	world.move_actor(Vector2i.UP)
	world.advance_canopy_run(world.CANOPY_STEP_SECONDS*2)
	check(world.state.canopy_runs_used==3 and world.state.pupated and world.canopy_present(world.state.caterpillar),"Third run ends in safe pupation")
	check(world.state.fallen_leaves.has(world.level.target-world.level.sunlight_offset),"Final cut detaches the shade leaf")
	world._process(world.LEAF_FALL_SECONDS)
	check(world.ground_receives_light(world.level.target),"Sunlight reaches the plant after the shade leaf falls")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
	push_ball("EDDDEEEQQ")
	check(world.state.cleared_resin==[Vector2i(5,4)],"The dung clears the original E6 resin, opening the turning position")
	check(not world.state.rival_failed,"The C5 rock shields the safe right-hand dung route from the enemy")
	world._process(world.DUNG_DELIVERY_SECONDS)
	finish_butterfly()
	world.undo_move()
	check(not world.state.fertilized and not world.state.goal_reached and world.ending_time<0,"Undo restores the last dung push and exits the finale")
	world.reset_garden()
	check(not world.state.fertilized and world.state.eaten.is_empty(),"Restart resets both sky and surface")
	check(world.state.cleared_resin.is_empty() and world.has_resin(Vector2i(5,4)),"Restart restores the E6 resin after the verified clearing route")
	for name in ["fruit","together"]:
		world.load_level(load("res://levels/shift_life_%s.tres" % name))
		check(world.state.fruit_fall<0 and world.state.seed==world.GameState.ABSENT,"Fruit starts on its canopy support")
		if name=="together":
			world.select_layer(0)
			world.advance_view(world.SHIFT_SECONDS)
			check(world.level.target==Vector2i(5,0) and world.level.eat_limit==6,"4.3 restores the fixed A6 apple and adds six-trip decisions")
			var pond_edges := [Vector2i(6,5),Vector2i(7,5),Vector2i(7,3),Vector2i(7,4)]
			check(world.level.obstacles==[Vector2i(3,0)],"A4 beside the ant nest stays a rock")
			check(world.level.underground_water_tiles==pond_edges and world.level.surface_water_tiles==[Vector2i(6,4)]+pond_edges,"Both layers have the same pond footprint around E7")
			check(world.level.sunlight_offset==Vector2i.ZERO and not world.ground_receives_light(world.level.target),"The apple-bearing A6 leaf directly shades the plant")
			for keys in ["QEQEDA","EQEQED","EQEDAD","QEDEQE","EQEDEQ"]:
				var choices: Array[int]=[]
				for key in keys:
					var legal := 0
					for direction in world.DIRECTIONS:
						if world.can_move(direction): legal+=1
					choices.append(legal)
					world.move_actor(world.DIRECTIONS["QEAD".find(key)])
					world.advance_canopy_run(world.CANOPY_STEP_SECONDS*8)
				check(world.state.canopy_runs_used==6 and world.state.pupated and world.canopy_present(world.state.caterpillar),"All selected 4.3 routes use six trips and safely pupate")
				if keys in ["QEQEDA","EQEQED","EQEDAD"]: check(world.state.fruit_fall<0 and not world.ground_receives_light(world.level.target),"The six-trip decoys retain the A6 apple and shade")
				else: check(world.state.fruit_fall==0 and world.state.fallen_leaves.has(world.level.target),"Both successful six-trip routes drop the A6 apple and shade")
				if keys=="EQEDEQ": check(choices==[4,2,2,2,2,2],"The selected route has six real decisions, matching Python enumeration")
				else:
					world.reset_garden()
					world.select_layer(0)
					world.advance_view(world.SHIFT_SECONDS)
		else:
			world.select_layer(0)
			world.advance_view(world.SHIFT_SECONDS)
			check(world.level.eat_limit==3 and not world.ground_receives_light(world.level.target),"4.2 starts with three segments and a directly shaded B5 apple")
			check(world.canopy_step_allowed(Vector2i(4,2),Vector2i(4,1)),"The hanging B5 apple allows walking on its leaf from C5")
			check(not world.canopy_step_allowed(Vector2i(5,1),Vector2i(5,0)),"The connected A6 stone blocks entry from B6")
			for keys in ["EQE","DED","EDE"]:
				for key in keys:
					world.move_actor(world.DIRECTIONS["QEAD".find(key)])
					world.advance_canopy_run(world.CANOPY_STEP_SECONDS*8)
					check(world.state.caterpillar!=world.level.target and world.level.target not in world.state.eaten and Vector2i(5,0) not in world.state.eaten,"Each 4.2 trip avoids the apple and stone cells")
				check(world.state.pupated and world.canopy_present(world.state.caterpillar),"Each selected 4.2 route uses three trips and safely pupates")
				if keys=="EQE": check(world.state.fruit_fall<0 and not world.ground_receives_light(world.level.target),"EQE is a late failure with the apple and shade still present")
				else: check(world.state.fruit_fall==0 and world.state.fallen_leaves.has(world.level.target) and world.state.fallen_rocks.has(Vector2i(5,0)),"Both valid routes detach the B5 apple/shade and A6 stone")
				if keys!="EDE":
					world.reset_garden()
					world.select_layer(0)
					world.advance_view(world.SHIFT_SECONDS)
		check(world.state.fruit_fall==0,"Removing the fruit support starts its fall")
		world._process(world.FRUIT_FALL_SECONDS)
		check(world.state.fruit_fall==1,"Fruit settles on the ground before ants can collect it")
		assemble_fruit_route()
		if name=="together":
			check(not world.state.watered and not world.state.bloomed,"4.3 still needs underground water")
			slide_keys("EEQQEQ")
			check(world.state.watered,"The worm completes the root network")
			world.select_layer(1)
			world.advance_view(world.SHIFT_SECONDS)
		world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
		check(world.state.plant_growth==2,"Water and light grow the seed into a leafy bud")
		deliver_and_finish()
		world.reset_garden()
		check(world.state.fruit_fall<0 and world.state.ant_sections.size()==world.level.initial_state.ant_sections.size() and world.state.eaten.is_empty(),"Restart restores fruit, ants and canopy")
	print("Shift Life: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
