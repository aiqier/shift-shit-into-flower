extends "res://tests/shift_track.gd"

func slide_keys(keys: String) -> void:
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	for key in keys:
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		check(world.can_move(direction),"The worm can slide the next root block")
		world.move_actor(direction)
		var hold: float=0.0
		if world.worm_seam_at>=0: hold=world.WORM_STITCH_HOLD if world.state.worm_joined else world.WORM_SPLIT_HOLD
		world._process(world.SLIDE_SECONDS+hold)
		check(not world.state.pipes.has(Vector3i(world.state.worm.x,world.state.worm.y,2)),"The worm occupies the empty space")

func tutorial_water(pipes: Dictionary) -> bool:
	var pending: Array=[world.level.water_source]
	var seen: Dictionary={world.level.water_source:true}
	while not pending.is_empty():
		var cell: Vector3i=pending.pop_front()
		if cell==world.level.root_outlet: return true
		for port in pipes.get(cell,{}).get("ports",[]):
			var delta: Vector2i=world.DIRECTIONS[port]
			var next := cell+Vector3i(delta.x,delta.y,0)
			if not seen.has(next) and 3-port in pipes.get(next,{}).get("ports",[]):
				seen[next]=true
				pending.append(next)
	return false

func tutorial_key(worm: Vector2i,pipes: Dictionary) -> String:
	var result := str(worm)
	for y in range(2,4):
		for x in range(2,5):
			result+="|"+str(pipes.get(Vector3i(x,y,2),{}).get("ports",[-1]))
	return result

func shortest_tutorial_route() -> String:
	var pending: Array=[{"worm":world.state.worm,"pipes":world.state.pipes.duplicate(true),"path":""}]
	var seen: Dictionary={tutorial_key(world.state.worm,world.state.pipes):true}
	while not pending.is_empty():
		var current: Dictionary=pending.pop_front()
		if tutorial_water(current.pipes): return current.path
		for i in range(4):
			var next: Vector2i=current.worm+world.DIRECTIONS[i]
			if not world.level.root_region.has_point(next): continue
			var key := Vector3i(next.x,next.y,2)
			var tile: Dictionary=current.pipes.get(key,{})
			if tile.is_empty() or tile.get("fixed",false): continue
			var pipes: Dictionary=current.pipes.duplicate(true)
			pipes[Vector3i(current.worm.x,current.worm.y,2)]=tile
			pipes.erase(key)
			var signature := tutorial_key(next,pipes)
			if seen.has(signature): continue
			seen[signature]=true
			pending.append({"worm":next,"pipes":pipes,"path":current.path+"QEAD"[i]})
	return ""

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	for definition in world.LEVELS: check(definition.validate().is_empty(),"All chapter layouts validate")
	world.load_level(load("res://levels/shift_hands_water.tres"))
	world.chapter_visible=false
	check(not world.state.watered and world.staged_plant(),"3.1 starts with roots awaiting water")
	var before: Dictionary=world.state.capture()
	check(world.level.root_region==Rect2i(2,2,3,2),"3.1 uses a six-cell C3-D5 board")
	check(world.level.root_empty_cells==1 and world.state.worm==Vector2i(2,3),"3.1 has one small worm starting at D3")
	var roots := 0
	var soil := 0
	for y in [2,3]:
		for x in [2,3,4]:
			var key := Vector3i(x,y,2)
			if not world.state.pipes.has(key): continue
			check(not world.state.pipes[key].get("fixed",false),"The five inside tiles remain movable")
			if world.state.pipes[key].ports.is_empty(): soil+=1
			else: roots+=1
	check(roots==3 and soil==2,"The tutorial has three root pieces and two solid soil pieces")
	check(world.level.target==Vector2i(3,1) and world.level.root_outlet==Vector3i(3,1,2),"The surface seed and root outlet stay at B4")
	check(shortest_tutorial_route()=="EDAQ","Independent BFS certifies the four-step tutorial")
	for key in "EDA":
		slide_keys(key)
		check(not world.state.watered,"No water reaches the seed before the fourth move")
	slide_keys("Q")
	check(world.state.watered,"The fourth move connects the three root pieces")
	check(world.state.ball==before.ball and world.state.beetle==before.beetle,"Sliding roots leaves surface objects in place")
	world.reset_garden()
	check(world.state.pipes==before.pipes and world.state.worm==before.worm and not world.state.watered,"3.1 restart restores the six-cell tutorial and its single empty space")
	slide_keys("EDAQ")
	check(world.state.watered,"The four-step route also works after restart")
	world.undo_move()
	check(not world.state.watered,"Undo disconnects water")
	slide_keys("Q")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
	check(world.state.plant_growth==2 and not world.state.bloomed,"Water and available sunlight grow leaves and a bud")
	check(not world.can_move(Vector2i.UP),"The surface route requires a change of side")
	walk_to(Vector2i(2,3))
	step(Vector2i.RIGHT)
	check(world.state.ball==Vector2i(4,3),"The ball reaches D5")
	step(Vector2i.RIGHT)
	check(world.state.water_fall_cell==Vector2i(5,3) and world.state.ball==world.GameState.ABSENT,"The ball sinks at D6")
	world.undo_move()
	world.undo_move()
	check(world.state.ball==before.ball,"Undo restores the ball at D4")
	for key in "QADDAADDEEEEEQQQ":
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		walk_to(world.state.ball-direction)
		step(direction)
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.GROUND_END_FINISH)
	check(world.level_complete,"3.1 finishes with fertilizer and a bloom")
	check(world.next_level() and world.level.id=="shift_hands_together","3.1 advances to the reordered 3.2")
	check(world.next_level() and world.level.id=="shift_hands_fruit","3.2 advances to the reordered 3.3")
	check(world.state.beetle==Vector2i(0,3) and world.state.beetle_facing==Vector2i.RIGHT and world.state.ball==Vector2i(1,2),"3.3 uses D1 for the player and C2 for dung")
	check(world.level.target==Vector2i(4,2) and world.level.ant_nest==Vector2i(2,3) and world.level.ant_cheese==Vector2i(2,6),"3.3 matches the supplied C5 apple, D3 nest and G3 cheese")
	check(world.state.ant_sections==[Vector2i(2,4),Vector2i(2,5)] and world.level.watch_cells.is_empty() and world.level.obstacles==[Vector2i(7,2),Vector2i(7,3),Vector2i(7,4)],"3.3 keeps the ants and ordinary rocks at C8-D8-E8")
	var original_b1=load("res://levels/shift_hands_together.tres")
	check(world.level.root_region==Rect2i(3,3,3,3) and world.level.root_empty_cells==2,"3.3 now uses the prototype's 3x3 two-cell board")
	check(world.state.worm_cells.size()==2 and world.state.worm_joined,"3.3 starts with one joined two-cell worm")
	check(Vector2i(world.level.root_outlet.x,world.level.root_outlet.y)==world.level.target and not world.level.water_available,"The root outlet stays below the C5 apple")
	slide_keys("EDAQQEQQ")
	check(world.state.wet.has(world.level.root_outlet) and not world.state.watered,"3.3's new eight-step roots connect while waiting for the apple seed")
	check(world.load_level(original_b1),"Load 3.2 to check its unchanged solution")
	check(world.level.watch_cells==[Vector2i(7,5),Vector2i(7,6),Vector2i(7,7)],"3.2 has the pocket watch at F8-G8-H8")
	# Prepare the roots first, then verify that fruit still prevents watering.
	slide_keys("QEDAAQQEEDA")
	check(world.state.wet.has(world.level.root_outlet) and not world.state.watered,"Joined roots wait for the seed inside the fruit")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	step(Vector2i.RIGHT)
	for direction in [
		Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN,
		Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.UP, Vector2i.UP,
		Vector2i.LEFT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.DOWN,
		Vector2i.LEFT, Vector2i.UP, Vector2i.UP,
	]:
		walk_to(world.state.ball-direction)
		step(direction)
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
	walk_to(Vector2i(3,4))
	step(Vector2i.UP)
	walk_to(Vector2i(3,3))
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.GROUND_END_FINISH)
	check(world.level_complete and world.state.bloomed,"Ants, worm and beetle complete 3.2 together")
	world.reset_garden()
	check(not world.state.watered and world.state.root_growth==0 and world.state.plant_growth==0 and world.state.fruit_remaining==4,"Restart resets all three creatures' work")
	print("Shift Hands: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
