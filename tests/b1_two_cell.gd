extends "res://tests/shift_hands.gd"
const Motion=preload("res://scripts/b1_worm_motion.gd")
func invariant() -> void:
	check(world.state.worm_cells.size()==2 and world.state.worm_cells[0]!=world.state.worm_cells[1],"Two distinct worm cells survive each action")
	check(world.state.worm_joined==Motion.adjacent(world.state.worm_cells),"Joined state follows adjacency")
	for cell in world.state.worm_cells:
		check(world.level.root_region.has_point(cell) and not world.state.pipes.has(Vector3i(cell.x,cell.y,2)),"Both body cells are true empty cells inside the region")

func body_key(body: Array,pipes: Dictionary) -> String:
	var sorted: Array=[str(body[0]),str(body[1])]
	sorted.sort()
	var signature := str(sorted)
	for y in range(world.level.root_region.position.y,world.level.root_region.end.y):
		for x in range(world.level.root_region.position.x,world.level.root_region.end.x): signature+="|"+str(pipes.get(Vector3i(x,y,2),{}).get("ports",[-1]))
	return signature

func shortest_body_route() -> String:
	var pending: Array=[{"body":world.state.worm_cells.duplicate(),"joined":world.state.worm_joined,"pipes":world.state.pipes.duplicate(true),"path":""}]
	var seen: Dictionary={body_key(world.state.worm_cells,world.state.pipes):true}
	while not pending.is_empty():
		var current: Dictionary=pending.pop_front()
		if tutorial_water(current.pipes): return current.path
		for i in range(4):
			var plan: Dictionary=Motion.plan(world.level.root_region,current.pipes,2,current.body,current.joined,world.DIRECTIONS[i])
			if plan.is_empty(): continue
			var pipes: Dictionary=current.pipes.duplicate(true)
			var moved: Dictionary={}
			for transfer in plan.moves: moved[Vector3i(transfer.to.x,transfer.to.y,2)]=pipes[Vector3i(transfer.from.x,transfer.from.y,2)]
			for transfer in plan.moves: pipes.erase(Vector3i(transfer.from.x,transfer.from.y,2))
			for key in moved: pipes[key]=moved[key]
			var signature := body_key(plan.worm_cells,pipes)
			if seen.has(signature): continue
			seen[signature]=true
			pending.append({"body":plan.worm_cells,"joined":plan.joined,"pipes":pipes,"path":current.path+"QEAD"[i]})
	return ""

func split_arrow_clicks() -> void:
	var saved: Dictionary=world.state.capture()
	world.chapter_time=0.0
	world.state.worm_cells.assign([Vector2i(3,3),Vector2i(5,3)])
	world.state.worm=Vector2i(3,3)
	world.state.worm_joined=false
	for cell in world.state.worm_cells: world.state.pipes.erase(Vector3i(cell.x,cell.y,2))
	for cell in [Vector2i(3,4),Vector2i(5,4)]: world.state.pipes[Vector3i(cell.x,cell.y,2)]={"ports":[0,3],"fixed":false}
	var arrows: Array=world.two_cell_worm_targets().filter(func(target): return target.direction==Vector2i.DOWN)
	check(arrows.size()==2,"Two separated moving halves each expose a synchronized arrow")
	check(world.underground_exchange_hints(Vector2i.ZERO).is_empty(),"No selected direction means no exchange hints")
	check(world.underground_exchange_hints(Vector2i.DOWN).size()==2,"Hovering either target exposes both matching exchange arrows")
	var outcome: Dictionary={}
	for target in arrows:
		check(world.click_cell_available(target.cell) and world.underground_click_direction(target.cell)==Vector2i.DOWN,"Either arrow resolves to the shared direction")
		var click := InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=true
		var midpoint: Vector2=(world.iso(Vector2(target.cell),2)+world.iso(Vector2(target.other),2))*0.5
		check(world.exchange_arrow_center(target)==midpoint,"Exchange arrow lies halfway between the swapped cells")
		click.position=world.board_transform()*midpoint
		check(world.underground_direction_at(click.position)==Vector2i.DOWN,"The midpoint arrow itself accepts the shared action")
		world._unhandled_input(click)
		world._process(world.SLIDE_SECONDS)
		check(world.state.worm_cells==[Vector2i(3,4),Vector2i(5,4)],"Clicking either arrow moves both halves")
		if outcome.is_empty(): outcome=world.state.capture()
		else: check(world.state.worm_cells==outcome.worm_cells and world.state.pipes==outcome.pipes and world.state.moves==outcome.moves,"Both clicks produce the same atomic move and step count")
		world.undo_move()
		world.advance_view(world.SHIFT_SECONDS)
	world.state.restore(saved)

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	var definition=load("res://levels/shift_hands_fruit.tres")
	check(definition.validate().is_empty(),"The new 3.3 resource validates")
	world.load_level(definition)
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	check(shortest_body_route()=="EDAQQEQQ","Godot BFS independently certifies the eight-direction shortest solution")
	split_arrow_clicks()
	var initial: Dictionary=world.state.capture()
	check(not world.state.worm_rejoined,"The initial whole worm has no bandage")
	if DisplayServer.get_name()!="headless":
		world.chapter_time=0.0
		world.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/private/tmp/b1-33-two-cell.png")
	var fixed: Dictionary={}
	for key in world.state.pipes:
		if world.state.pipes[key].get("fixed",false): fixed[key]=world.state.pipes[key].duplicate(true)
	var split_seen := false
	var merge_seen := false
	var before_last: Dictionary={}
	var index := 0
	for key in "EDAQQEQQ":
		check(not world.state.wet.has(world.level.root_outlet),"Water is disconnected before the final input")
		before_last=world.state.capture()
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		var plan: Dictionary=world.two_cell_worm_plan(direction)
		check(not plan.is_empty() and world.can_move(direction),"Prototype direction is legal in Godot")
		var joined: bool=world.state.worm_joined
		world.move_actor(direction)
		check(world.state.worm_rejoined==(before_last.worm_rejoined or (not joined and world.state.worm_joined)),"Bandage appears only after a split worm rejoins")
		for transfer in plan.moves:
			var destination := Vector3i(transfer.to.x,transfer.to.y,2)
			check(world.sliding_cell_position(transfer.to,2)==Vector2(transfer.from),"Each moving root starts its own correct animation origin")
			check(world.state.pipes[destination]==before_last.pipes[Vector3i(transfer.from.x,transfer.from.y,2)],"Root interfaces and metadata are preserved")
		split_seen=split_seen or (joined and not world.state.worm_joined)
		merge_seen=merge_seen or (not joined and world.state.worm_joined)
		if joined and not world.state.worm_joined:
			world._process(world.WORM_SPLIT_HOLD*0.5)
			check(world.slide_age==0.0,"The intact worm holds at the break before separating")
			world._process(world.WORM_SPLIT_HOLD*0.5)
		world._process(world.SLIDE_SECONDS)
		if not joined and world.state.worm_joined:
			check(is_equal_approx(world.slide_age,1.0) and not world.can_move(-direction),"The joined body holds at contact while stitches appear")
			world._process(world.WORM_STITCH_HOLD)
		invariant()
		check(world.state.moves==before_last.moves+1,"A synchronized input is counted once")
		for cell in fixed: check(world.state.pipes[cell]==fixed[cell],"Fixed endpoints and roots never move")
		index+=1
	check(index==8 and split_seen and merge_seen and world.state.wet.has(world.level.root_outlet),"Eight inputs split, rejoin and connect the water")
	check(world.state.beetle==initial.beetle and world.state.ball==initial.ball,"Surface actors remain in place")
	check(not world.state.watered,"The connected route still awaits the apple seed")
	world.undo_move()
	check(world.state.worm_rejoined==before_last.worm_rejoined,"Undo restores bandage history")
	check(world.state.worm_cells==before_last.worm_cells and world.state.worm_joined==before_last.worm_joined and world.state.pipes==before_last.pipes,"Undo restores both bodies and the full atomic root move")
	world.advance_view(world.SHIFT_SECONDS)
	slide_keys("Q")
	world.state.fruit_remaining=0
	world.state.seed_reveal_age=0.0
	world.advance_seed_reveal(world.SEED_REVEAL_SECONDS)
	world._process(world.ROOT_GROWTH_SECONDS)
	check(world.state.seed==world.level.target and world.state.watered,"The C5 seed roots into the new water route")
	world.select_layer(1)
	world.advance_view(world.SHIFT_SECONDS)
	world._process(world.SEED_HEARTBEAT_SECONDS+world.PLANT_STAGE_SECONDS*2)
	world.state.beetle=Vector2i(4,4)
	world.state.ball=Vector2i(4,3)
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.GROUND_END_FINISH)
	check(world.level_complete and world.state.bloomed,"Seed reveal, watering and ground fertilizer still complete 3.3")
	world.reset_garden()
	check(not world.state.worm_rejoined,"Restart removes the rejoin bandage")
	check(world.state.worm_cells==initial.worm_cells and world.state.worm_joined==initial.worm_joined and world.state.pipes==initial.pipes,"Restart restores both body cells and the new board")
	var items=preload("res://scripts/editor/level_import.gd").underground(definition)
	var rebuilt=preload("res://scripts/editor/b1_test_layout.gd").build(items)
	check(rebuilt.errors.is_empty(),"The B1 editor can import and test the new body layout")
	check(rebuilt.level.initial_state.worm_cells==definition.initial_state.worm_cells and rebuilt.level.root_region==definition.root_region,"Editor import preserves both body cells and bounds")
	var invalid=definition.duplicate(true)
	invalid.initial_state.worm_cells=[initial.worm_cells[0],initial.worm_cells[0]]
	check(not invalid.validate().is_empty(),"Duplicate body cells are rejected")
	print("B1 two-cell: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
