extends SceneTree

var world: Node2D
var failures := 0
var definition: Resource

func check(ok: bool,message: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: "+message)

func reset_board() -> void:
	world.load_level(definition)
	world.chapter_time=0.0

func click(cell: Vector2i) -> void:
	var event := InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=world.board_transform()*world.iso(Vector2(cell),1)
	world._unhandled_input(event)

func finish_walk() -> void:
	for i in range(80):
		if world.surface_walk.is_empty(): return
		world._process(world.WALK_STEP_SECONDS)
	check(false,"Walking should finish within the finite board")

func _initialize() -> void:
	definition=load("res://scripts/level_definition.gd").new()
	definition.id="click_test"
	definition.title="1.1 TEST"
	definition.target=Vector2i(7,0)
	definition.water_available=true
	definition.initial_state={"beetle":Vector2i(1,3),"ball":Vector2i(2,3),"seed":Vector2i(7,0),"root_growth":1.0,"plant_growth":2.0}
	world=load("res://scenes/world.tscn").instantiate()
	world.level=definition
	root.add_child(world)
	await process_frame
	world.set_process(false)
	reset_board()
	check(world.hover_action(Vector2i(5,3))==world.HoverAction.WALK and world.hover_action(Vector2i(2,3))==world.HoverAction.PUSH,"Hover distinguishes walking from pushing adjacent dung")
	click(Vector2i(5,3))
	check(not world.surface_walk.is_empty(),"A distant aligned click starts walking instead of shoving")
	finish_walk()
	check(world.state.beetle==Vector2i(5,3) and world.state.ball==Vector2i(2,3),"Walking goes around the dung and reaches the exact target")
	reset_board()
	click(Vector2i(5,5))
	finish_walk()
	check(world.state.beetle==Vector2i(5,5),"Diagonal destinations use a grid path")
	reset_board()
	click(Vector2i(2,3))
	check(world.state.beetle==Vector2i(2,3) and world.state.ball==Vector2i(3,3) and world.surface_walk.is_empty(),"Clicking adjacent dung explicitly pushes exactly one cell")
	reset_board()
	world.state.ball=Vector2i(4,3)
	check(world.hover_action(Vector2i(4,3))==world.HoverAction.BLOCKED,"Distant dung shows the blocked hover icon")
	click(Vector2i(4,3))
	check(world.state.beetle==Vector2i(1,3) and world.state.ball==Vector2i(4,3) and world.surface_walk.is_empty(),"Clicking distant dung does not approach and automatically push")
	reset_board()
	world.level.obstacles.assign([Vector2i(2,2),Vector2i(2,4),Vector2i(1,2),Vector2i(1,4),Vector2i(0,3),Vector2i(3,3)])
	check(not world.click_cell_available(Vector2i(4,3)) and not world.click_cell_available(Vector2i(2,2)) and not world.click_cell_available(Vector2i(2,3)),"Unreachable ground, rocks and blocked dung must all show unavailable")
	click(Vector2i(4,3))
	check(world.surface_walk.is_empty() and world.state.moves==0,"An unreachable destination must not shove through the blocking dung")
	reset_board()
	click(Vector2i(5,3))
	var blocked: Vector2i=world.surface_walk[0]
	world.state.ball=blocked
	world._process(world.WALK_STEP_SECONDS)
	check(world.surface_walk.is_empty() and world.state.ball==blocked,"A route newly blocked by dung stops without pushing it")
	reset_board()
	world.level.resin_tiles.assign([Vector2i(2,2)])
	click(Vector2i(5,3))
	finish_walk()
	check(world.state.beetle==Vector2i(5,3) and world.state.resin_trap_age<0,"Walking around a known resin trap avoids an unintended failure")
	world.state.beetle=Vector2i(1,2)
	click(Vector2i(2,2))
	check(world.state.resin_trap_age==0 and world.surface_walk.is_empty(),"Explicitly clicking resin still triggers its existing trap")
	reset_board()
	var pool := Vector2i(1,2)
	world.level.surface_water_tiles.assign([pool,Vector2i(3,3)])
	var route: Array=world.surface_route_to(Vector2i(1,1))
	check(not route.is_empty() and pool not in route,"Walking to dry ground routes around water")
	check(world.hover_action(pool)==world.HoverAction.BLOCKED,"Water is marked unsafe")
	click(pool)
	world._process(world.WALK_STEP_SECONDS+0.1)
	check(world.state.water_fall_cell==pool and world.actions_locked(),"Explicitly walking into the pool triggers the fall")
	world.undo_move()
	check(world.state.beetle==Vector2i(1,3) and not world.actions_locked(),"Undo restores the beetle to dry ground")
	world.advance_view(1.0)
	click(Vector2i(2,3))
	world.advance_ball_push(world.DUNG_SHAPE_SECONDS+world.DUNG_PUSH_SECONDS)
	check(world.state.water_fall_cell==Vector2i(3,3) and world.state.ball==world.GameState.ABSENT and world.state.beetle==Vector2i(2,3),"Pushing into water sinks the ball and leaves the beetle ashore")
	world._process(1.0)
	check(world.actions_locked() and not world.state.goal_reached,"A lost ball cannot finish the level or move again")
	world.undo_move()
	check(world.state.water_fall_cell==world.GameState.ABSENT and world.state.ball==Vector2i(2,3),"Undo restores a sunken ball")
	var layout=preload("res://scripts/editor/map_test_layout.gd").build([{"kind":"beetle","cell":Vector2i.ZERO},{"kind":"surface_water","cell":pool}])
	check(layout.errors.is_empty() and layout.level.surface_water_tiles==[pool],"The ground editor can test a water tile")
	check({"kind":"surface_water","cell":pool,"facing":Vector2i.RIGHT} in preload("res://scripts/editor/level_import.gd").surface(layout.level),"Water survives loading the test level back into the editor")
	reset_board()
	click(Vector2i(5,3))
	click(Vector2i(0,0))
	finish_walk()
	check(world.state.beetle==Vector2i(0,0),"A second click replaces the destination")
	reset_board()
	click(Vector2i(5,3))
	world.undo_move()
	check(world.surface_walk.is_empty() and world.state.beetle==Vector2i(1,3),"Undo cancels walking and restores the last step")
	reset_board()
	click(Vector2i(5,3))
	var event := InputEventKey.new()
	event.keycode=KEY_LEFT
	event.pressed=true
	world._unhandled_input(event)
	check(world.surface_walk.is_empty(),"Keyboard direction cancels the mouse route")
	reset_board()
	click(Vector2i(5,3))
	world.state.rival_failed=true
	world._process(world.WALK_STEP_SECONDS)
	check(world.surface_walk.is_empty(),"Failure cancels queued walking")
	world.load_level(load("res://levels/shift_hands_water.tres"))
	world.chapter_time=0.0
	click(Vector2i(0,0))
	world.select_layer(2)
	check(world.surface_walk.is_empty(),"Switching underground cancels surface walking")
	reset_board()
	check(world.surface_walk.is_empty(),"Loading a level clears the route")
	print("Surface click: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
