extends SceneTree

var world: Node2D
var failures := 0

func check(condition: bool, message: String) -> void:
	if condition: return
	failures+=1
	printerr("FAIL: "+message)

func step(direction: Vector2i) -> void:
	check(world.can_move(direction),"A replay step is legal")
	world.move_actor(direction)
	world.advance_ball_push(world.DUNG_SHAPE_SECONDS+world.DUNG_PUSH_SECONDS)

func walk_to(target: Vector2i) -> void:
	var start: Vector2i=world.state.beetle
	var parents := {start:start}
	var pending: Array[Vector2i]=[start]
	while not pending.is_empty() and not parents.has(target):
		var at: Vector2i=pending.pop_front()
		for direction in world.DIRECTIONS:
			var next: Vector2i=at+direction
			if not world.inside(next) or parents.has(next) or next==world.state.ball or world.surface_blocks_beetle(next) or next in world.level.surface_water_tiles: continue
			parents[next]=at
			pending.append(next)
	check(parents.has(target),"The beetle can reach its next pushing position")
	if not parents.has(target): return
	var route: Array[Vector2i]=[]
	var at := target
	while at!=start:
		route.push_front(at)
		at=parents[at]
	for cell in route: step(cell-world.state.beetle)

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	for level in world.LEVELS: check(level.validate().is_empty(),"A chapter resource validates")
	world.load_level(load("res://levels/shift_track_passage.tres"))
	world.chapter_visible=false
	check(world.state.rivals.is_empty() and world.state.fruit_remaining==0,"2.1 only teaches clearing an ant-blocked passage")
	for direction in world.DIRECTIONS:
		check(world.can_move(direction),"The opening leaves all four walking directions available")
	world._process(0.3)
	check(world.ant_path_to(world.level.ant_cheese).size()==8 and world.state.ant_walk.size()==7,"All seven groups follow the pictured route from G4 to B5")
	check(world.state.beetle==Vector2i(1,5) and world.state.ball==Vector2i(1,2),"The player and dung match F2 and C2")
	check(world.level.target==Vector2i(6,6) and world.level.obstacles==[Vector2i(7,3),Vector2i(5,6)],"The plant is at G7 and rocks are at D8 and G6")
	world.state.beetle=Vector2i(1,2)
	world.state.ball=Vector2i(0,2)
	check(not world.can_move(Vector2i.RIGHT),"The beetle cannot step onto or directly shove the ants")
	world.reset_garden()
	check(world.next_level() and world.level.id=="shift_track_clear","The introduction leads to the previous 2.1, now 2.2")
	world.load_level(load("res://levels/shift_track_clear.tres"))
	check(not world.ant_path_to(world.level.ant_cheese).is_empty(),"2.2 starts with a connected ant trail from nest to cheese")
	world._process(0.3)
	check(world.state.ant_walk.size()==4 and world.ant_path_to(world.level.ant_cheese).size()==5,"All four groups walk the complete nest-to-cheese trail")
	world.state.beetle=Vector2i(5,3)
	check(not world.can_move(Vector2i.DOWN),"The beetle cannot move the ants directly")
	world.reset_garden()
	for key in "QQQEEEE":
		step(world.DIRECTIONS["QEAD".find(key)])
		world._process(world.SLIDE_SECONDS)
	check(world.state.rival_failed and not world.can_move(Vector2i.RIGHT),"The direct attempt locks as soon as the guard spots dung")
	var failed_beetle: Vector2i=world.state.beetle
	world._process(5)
	check(world.state.rival_theft.done and world.state.beetle==failed_beetle,"The guard finishes the failure animation without more input")
	world.reset_garden()
	for key in "QQQQEEEDAQADDADEEEAADDDEEEQQQQDAAAQQEEEDEQ":
		step(world.DIRECTIONS["QEAD".find(key)])
		if world.state.dung_delivery_age<0: world._process(world.SLIDE_SECONDS)
	check(world.state.ant_sections==[Vector2i(3,4),Vector2i(4,2),Vector2i(5,4),Vector2i(6,4)],"The detour moves one of four groups to shield the flower route without adding or removing groups")
	check(not world.state.rival_failed and world.state.rivals[0].cell==Vector2i(5,2),"The shifted ant group holds the guard back throughout delivery")
	world._process(world.DUNG_DELIVERY_SECONDS)
	check(world.state.bloomed,"2.2 blooms after the ants protect the route")
	world._process(world.GROUND_END_FINISH)
	check(world.next_level() and world.level.id=="shift_track_fruit","2.2 leads to 2.3")
	check(world.state.seed==world.GameState.ABSENT and world.state.fruit_remaining==4 and world.state.fruit_fall==1,"2.3 starts with fruit already on the ground")
	check(not world.ant_path_to(world.level.ant_cheese).is_empty() and world.fruit_ant_path().is_empty(),"The original trail goes to cheese")
	for key in "QQQQEEEQEDDDADEEDEQQQEQAAAQADDDQAADDEEEEDEQQEQAAAQADDEDDAAQEEEDEQQQQEQAAA":
		step(world.DIRECTIONS["QEAD".find(key)])
	var path: Array=world.fruit_ant_path()
	check(path.size()==4 and world.state.ant_sections.size()==6,"The new route connects the nest to the apple")
	for i in range(4):
		world.advance_ant(world.ANT_CUT_SECONDS)
		world.advance_ant((path.size()-1)*world.ANT_CARRY_SECONDS)
	world._process(world.SEED_REVEAL_SECONDS)
	world._process(world.ROOT_GROWTH_SECONDS)
	world._process(world.ANT_WALK_SECONDS*path.size())
	check(world.state.fruit_remaining==0 and world.state.seed==world.level.target and world.state.root_growth==1,"Ants uncover a rooted seed")
	for key in "AADAAQQEDDDADE":
		step(world.DIRECTIONS["QEAD".find(key)])
	world._process(world.DUNG_DELIVERY_SECONDS)
	check(world.state.bloomed and world.state.goal_reached,"The same dung ball finishes 2.3")
	world.undo_move()
	check(not world.state.bloomed and world.inside(world.state.ball),"Undo restores the last dung push")
	world.reset_garden()
	check(world.state.ant_sections.size()==6 and world.state.fruit_remaining==4 and world.state.seed==world.GameState.ABSENT,"Restart restores fruit and the original ants")
	print("Shift Track: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
