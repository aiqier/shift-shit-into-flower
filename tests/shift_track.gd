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
			if not world.inside(next) or parents.has(next) or next==world.state.ball or world.surface_blocks_beetle(next): continue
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
	world.load_level(load("res://levels/shift_track_clear.tres"))
	check(not world.ant_path_to(world.level.ant_cheese).is_empty(),"2.1 starts with a connected ant trail from nest to cheese")
	world._process(0.3)
	check(world.state.ant_walk.size()==3,"The original three groups are already walking their own trail")
	world.state.beetle=Vector2i(5,3)
	check(not world.can_move(Vector2i.DOWN),"The beetle cannot move the ants directly")
	world.reset_garden()
	for key in "QQEEEE":
		step(world.DIRECTIONS["QEAD".find(key)])
		world._process(world.SLIDE_SECONDS)
	check(world.state.rivals[0].cell==Vector2i(5,2),"Heading straight toward the flower attracts the guard")
	step(Vector2i.RIGHT)
	world._process(world.SLIDE_SECONDS)
	check(world.state.rivals[0].cell==Vector2i(4,2),"The guard takes the position needed to change pushing sides")
	step(Vector2i.LEFT)
	check(world.state.rival_failed,"The direct first attempt loses the dung before the flower")
	world.reset_garden()
	for key in "QQQEEEDAQADDADEEEAADDEEEQQQDAAAQQEEEDEQ":
		step(world.DIRECTIONS["QEAD".find(key)])
		if world.state.dung_delivery_age<0: world._process(world.SLIDE_SECONDS)
	check(world.state.ant_sections==[Vector2i(4,4),Vector2i(5,2),Vector2i(6,4)],"The detour moves one group from its original trail to shield the flower route")
	check(not world.state.rival_failed and world.state.rivals[0].cell==Vector2i(6,2),"The shifted ant group holds the guard back throughout delivery")
	world._process(world.DUNG_DELIVERY_SECONDS)
	check(world.state.bloomed,"2.1 blooms after the ants protect the route")
	world._process(world.END_BLOOM_DONE+0.65)
	check(world.next_level() and world.level.id=="shift_track_fruit","2.1 leads to 2.2")
	check(world.state.seed==world.GameState.ABSENT and world.state.fruit_remaining==4 and world.state.fruit_fall==1,"2.2 starts with fruit already on the ground")
	check(not world.ant_path_to(world.level.ant_cheese).is_empty() and world.fruit_ant_path().is_empty(),"The original trail goes to cheese")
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
	check(path.size()==5 and world.state.ant_sections.size()==4,"All four ant groups form the new fruit route")
	for i in range(4):
		world.advance_ant(world.ANT_CUT_SECONDS)
		world.advance_ant((path.size()-1)*world.ANT_CARRY_SECONDS)
	world._process(world.SEED_REVEAL_SECONDS)
	world._process(world.ROOT_GROWTH_SECONDS)
	world._process(world.ANT_WALK_SECONDS*path.size())
	check(world.state.fruit_remaining==0 and world.state.seed==world.level.target and world.state.root_growth==1,"Ants uncover a rooted seed")
	walk_to(Vector2i(5,2))
	step(Vector2i.LEFT)
	walk_to(Vector2i(3,3))
	step(Vector2i.UP)
	world._process(world.DUNG_DELIVERY_SECONDS)
	check(world.state.bloomed and world.state.goal_reached,"The same dung ball finishes 2.2")
	world.undo_move()
	check(not world.state.bloomed and world.inside(world.state.ball),"Undo restores the last dung push")
	world.reset_garden()
	check(world.state.ant_sections.size()==4 and world.state.fruit_remaining==4 and world.state.seed==world.GameState.ABSENT,"Restart restores fruit and the original ants")
	print("Shift Track: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
