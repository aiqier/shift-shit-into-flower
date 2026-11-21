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
	var active_count := 0
	var block_origins: Dictionary={}
	for y in [3,4]:
		for x in [2,3,4]:
			var key := Vector3i(x,y,2)
			check(world.state.pipes.has(key) and not world.state.pipes[key].get("fixed",false),"D3-D5 and E3-E5 must all be movable root blocks")
			check(not world.state.wet.has(key),"All six active roots start disconnected from the water")
			block_origins[Vector2i(x,y)]=Vector2i(x,y)
			active_count+=1
	check(active_count==6 and world.state.worm==Vector2i(4,2),"Six active blocks use C5 as the initial empty space")
	var moved: Dictionary={}
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	for key in "AQAQEDADEQAQEDD":
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		var from: Vector2i=world.state.worm+direction
		moved[block_origins[from]]=true
		block_origins[world.state.worm]=block_origins[from]
		block_origins.erase(from)
		slide_keys(key)
		check(not world.state.watered,"The scrambled layout must remain disconnected until the last slide")
	check(moved.size()==6,"Every one of the six original blocks participates in the rearrangement")
	slide_keys("E")
	check(world.state.watered,"The six-block rearrangement connects 3.1 water")
	check(world.state.ball==before.ball and world.state.beetle==before.beetle,"Sliding roots leaves surface objects in place")
	world.undo_move()
	check(not world.state.watered,"Undo disconnects water")
	slide_keys("E")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
	check(world.state.plant_growth==2 and not world.state.bloomed,"Water and available sunlight grow leaves and a bud")
	step(Vector2i.UP)
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.END_BLOOM_DONE+0.65)
	check(world.level_complete,"3.1 finishes with fertilizer and a bloom")
	check(world.next_level() and world.level.id=="shift_hands_together","3.1 advances to the reordered 3.2")
	check(world.next_level() and world.level.id=="shift_hands_fruit","3.2 advances to the reordered 3.3")
	check(world.state.beetle==Vector2i(0,3) and world.state.beetle_facing==Vector2i.RIGHT and world.state.ball==Vector2i(1,2),"3.3 uses D1 for the player and C2 for dung")
	check(world.level.target==Vector2i(4,2) and world.level.ant_nest==Vector2i(2,3) and world.level.ant_cheese==Vector2i(2,6),"3.3 matches the supplied C5 apple, D3 nest and G3 cheese")
	check(world.state.ant_sections==[Vector2i(2,4),Vector2i(2,5)] and world.level.watch_cells==[Vector2i(7,2),Vector2i(7,3),Vector2i(7,4)] and world.level.obstacles==world.level.watch_cells,"3.3 keeps the supplied ants and adds the requested watch at C8-D8-E8")
	var original_b1=load("res://levels/shift_hands_together.tres")
	check(world.level.root_region==Rect2i(3,3,4,4) and world.level.root_empty_cells==2,"3.3 has the larger board and two empty cells")
	var joined := 0
	for pipe in world.state.pipes.values():
		if pipe.get("group","")=="large_root": joined+=1
	check(joined==4,"3.3 has one four-cell linked root block")
	check(Vector2i(world.level.root_outlet.x,world.level.root_outlet.y)==world.level.target and not world.level.water_available,"The root outlet lies below the apple and must receive underground water")
	slide_keys("QQEQADEDAQQQEEEDDDAAAQQQEEEDDDAAAQQQEEEDADA")
	check(world.state.wet.has(world.level.root_outlet) and not world.state.watered,"3.3 roots connect while waiting for the apple seed")
	check(world.load_level(original_b1),"Load 3.2 to check its unchanged solution")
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
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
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
