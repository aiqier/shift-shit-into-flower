extends SceneTree

const BASIC = preload("res://levels/first_push.tres")
const DEMO = preload("res://levels/demo.tres")
var w: Node2D
var failures := 0

func check(value: bool, description: String) -> void:
	if not value:
		failures+=1
		printerr("FAIL: "+description)

func press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=keycode
	event.pressed=true
	w._unhandled_input(event)

func solve_basic() -> void:
	# Walk behind the ball before pushing it north onto the seedling.
	for direction in [Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.UP]:
		check(w.can_move(direction),"Basic level has a legal six-step solution")
		w.move_actor(direction)
		w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)

func _initialize() -> void:
	w=load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	w.set_process(false)
	check(BASIC.validate().is_empty() and DEMO.validate().is_empty(),"Both shipped level resources validate")
	check_basic_level()
	check_load_isolation()
	check_relocated_target()
	check_root_layout()
	check_snapshot_isolation()
	check_ant_side_cut()
	print("Level loading: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func check_basic_level() -> void:
	check(w.load_level(BASIC),"Load the ground-only level")
	var initial: Dictionary=w.state.capture()
	check(w.state.layer==1 and w.level.active_layers==[1],"Basic level exposes only the surface")
	check(w.state.pipes.is_empty(),"Inactive mechanics have no live networks")
	check(w.state.seed==w.level.target and w.state.root_growth==1,"Basic level starts with a seedling")
	check(not w.state.goal_reached and not w.state.pupated,"Basic level begins unsolved without a pupa")
	w.change_view(0,false)
	check(w.state.layer==1,"Direct view changes reject disabled layers")
	press(KEY_SHIFT)
	press(KEY_1)
	press(KEY_5)
	check(w.state.layer==1,"Shift and number keys cannot select disabled layers")
	press(KEY_J)
	press(KEY_F)
	check(w.state.eaten.is_empty() and w.state.moves==0,"Absent creatures cannot act")
	solve_basic()
	check(not w.state.goal_reached and w.state.dung_delivery_age==0,"The goal waits for the dung delivery")
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.fertilized and w.state.bloomed and w.state.goal_reached,"Dung alone completes the basic objective")
	check(not w.state.watered and not w.state.pupated,"Completion does not fake unrelated mechanics")
	check(w.ending_time==0 and w.state.layer==1,"Basic completion starts its own bloom presentation")
	w._process(w.END_BLOOM_DONE+0.65)
	check(w.level_complete and w.flower_progress()==1 and w.state.layer==1,"Basic completion finishes without a canopy sequence")
	w.undo_move()
	check(not w.state.goal_reached and not w.state.fertilized and w.ending_time<0 and not w.level_complete,"Undo exits basic completion and restores unsolved state")
	check(w.state.ball==Vector2i(4,3) and w.state.beetle==Vector2i(4,4),"Undo restores the final push")
	w.reset_garden()
	check(w.level.id==BASIC.id and w.state.capture()==initial,"Restart reloads this level's exact initial state")
	check(w.history.is_empty() and w.ending_time<0 and not w.level_complete,"Restart clears history and presentation")
	w.next_level()
	check(w.level.id==DEMO.id,"Next level loads the next configured resource")

func check_load_isolation() -> void:
	w.load_level(DEMO)
	w.state.beetle=Vector2i(2,3)
	w.move_actor(Vector2i.RIGHT)
	w.state.layer=0
	w.move_actor(Vector2i.UP)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*2)
	w._process(w.SEED_FALL_SECONDS*0.25)
	check(not w.state.ball_push.is_empty() and w.state.seed_fall>0 and w.state.seed_fall<1 and not w.history.is_empty(),"Isolation fixture includes a rolling ball, a falling seed and undo history")
	w.load_level(BASIC)
	var basic_initial: Dictionary=w.state.capture()
	w._process(10.0)
	check(w.state.capture()==basic_initial,"Loading a basic level stops all previous automatic simulation")
	check(w.history.is_empty() and w.ending_time<0 and not w.level_complete,"Switching level clears history and completion")
	w.undo_move()
	check(w.state.capture()==basic_initial,"Undo cannot reach a previous level")
	solve_basic()
	w._process(w.DUNG_DELIVERY_SECONDS)
	w._process(w.END_BLOOM_START+0.3)
	check(w.ending_time>0,"Switch away during an active ending")
	w.load_level(DEMO)
	check(w.state.layer==1 and w.state.moves==0 and w.state.seed_fall<0,"Returning to the demo restores its start")
	check(w.state.ball_push.is_empty() and w.state.eaten.is_empty(),"Returning to the demo has no in-flight work")
	check(w.ending_time<0 and not w.level_complete and w.history.is_empty() and w.view_progress==1,"Load clears camera transition, ending and history")
	check(w.view_zoom==1 and w.view_offset==Vector2.ZERO and w.view_snapshot==null,"Load clears cinematic camera state")
	# Rotating mutable pipes must never edit the source Resource or its nested arrays.
	var key := Vector3i(2,4,2)
	var original: Array=DEMO.initial_pipes[key].ports.duplicate()
	w.select_layer(2)
	w.move_actor(Vector2i.LEFT)
	w._process(w.SLIDE_SECONDS)
	w.interact(Vector2i(2,4))
	check(w.state.pipes[key].ports!=original,"Pipe rotation changes the live state")
	check(DEMO.initial_pipes[key].ports==original and w.level.initial_pipes[key].ports==original,"Pipe rotation preserves both source and loaded definitions")
	w.undo_move()
	check(w.state.pipes[key].ports==original,"Undo restores the initial pipe orientation")
	w.reset_garden()
	check(w.state.pipes[key].ports==original and w.history.is_empty(),"Restart constructs fresh pipe state")

func check_relocated_target() -> void:
	var relocated=BASIC.duplicate(true)
	relocated.id="relocated_target_test"
	relocated.target=Vector2i(6,1)
	relocated.obstacles.clear()
	relocated.initial_state["beetle"]=Vector2i(4,1)
	relocated.initial_state["ball"]=Vector2i(5,1)
	relocated.initial_state["seed"]=relocated.target
	check(w.load_level(relocated),"Load a target at a different coordinate")
	w.move_actor(Vector2i.RIGHT)
	w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.goal_reached and w.state.fertilized,"Delivery follows the configured target")
	check(BASIC.target==Vector2i(4,2) and BASIC.initial_state.ball==Vector2i(2,4),"Editing another level does not mutate the shipped resource")

func check_root_layout() -> void:
	var definition=DEMO.duplicate(true)
	definition.id="relocated_roots_test"
	var shift := Vector3i(1,1,0)
	var shifted_pipes: Dictionary={}
	for key in definition.initial_pipes:
		shifted_pipes[key+shift]=definition.initial_pipes[key].duplicate(true)
	definition.initial_pipes=shifted_pipes
	definition.water_source+=shift
	definition.root_outlet+=shift
	definition.target+=Vector2i(1,1)
	definition.root_region.position+=Vector2i(1,1)
	definition.initial_state["worm"]+=Vector2i(1,1)
	definition.initial_state["seed"]=definition.target
	definition.initial_state["root_growth"]=1.0
	definition.initial_state["ball"]=Vector2i(7,6)
	check(w.load_level(definition),"Load the root puzzle at new coordinates")
	w.select_layer(2)
	for direction in [Vector2i.LEFT,Vector2i.UP]:
		w.move_actor(direction)
		w._process(w.SLIDE_SECONDS)
	w.interact(Vector2i(4,3))
	check(w.state.watered and w.state.wet.has(definition.root_outlet),"Configured root connections carry water to the relocated outlet")
	check(w.state.seed_connected.has(definition.water_source),"The seed-side network reaches the configured source")
	check(not w.state.wet.has(DEMO.water_source),"The old source coordinate is not implicitly active")

func check_snapshot_isolation() -> void:
	w.load_level(DEMO)
	w.state.beetle=Vector2i(2,3)
	w.move_actor(Vector2i.RIGHT)
	var snapshot: Dictionary=w.state.capture()
	var elapsed: float=snapshot.ball_push.elapsed
	w.state.ball_push.elapsed+=0.1
	w.state.pipes[Vector3i(3,3,2)].ports[0]=3
	check(snapshot.ball_push.elapsed==elapsed,"Snapshots own nested automatic-motion state")
	check(snapshot.pipes[Vector3i(3,3,2)].ports==[0,3],"Snapshots own nested pipe-port arrays")
	w.state.restore(snapshot)
	w.state.ball_push.elapsed+=0.05
	w.state.pipes[Vector3i(3,3,2)].ports[0]=1
	check(snapshot.ball_push.elapsed==elapsed and snapshot.pipes[Vector3i(3,3,2)].ports==[0,3],"Restoring a snapshot does not share its mutable collections")

func check_ant_side_cut() -> void:
	w.load_level(DEMO)
	var outside: Vector2i=w.level.ant_route[0]-(w.level.ant_route[1]-w.level.ant_route[0])
	check(not w.inside(outside),"The demo ant route enters from outside the board")
	check(w.ant_lane_position(3.5,0.0).is_equal_approx(w.iso(Vector2(4.5,3),1)),"Ants follow the second leg of the bend")
	var original_food: Vector2i=w.state.food
	w.state.food=Vector2i(7,4)
	w.advance_ant(w.ANT_CUT_SECONDS)
	check(w.state.ant_cut_age<0 and w.state.ant_piece_age<0,"Ants wait while food is out of reach")
	check(w.surface_blocks_beetle(w.level.ant_route.back()),"The beetle cannot step on resting ants")
	w.state.food=original_food
	var original_dung: Vector2i=w.state.ball
	w.advance_ant(w.ANT_CUT_SECONDS*0.5)
	check(w.state.ant_cut_age>0 and w.state.ant_piece_age<0,"Ants start cutting when the food is at their endpoint")
	w.state.beetle=Vector2i(2,3)
	w.move_actor(Vector2i.RIGHT)
	w.advance_ant(0.1)
	check(w.state.ant_cut_age<0 and w.state.ant_piece_age<0,"Moving the food interrupts the cut")
	w.advance_ball_push(w.DUNG_PUSH_SECONDS)
	check(w.state.food==Vector2i(4,3) and w.state.ball==original_dung,"The food ball moves separately from the dung")
	check(not w.ant_occupies(Vector2i(4,3),w.state.food) and w.ant_occupies(Vector2i(5,3),w.state.food),"Moving the food removes only the last occupied tile")
	w.undo_move()
	w.advance_ant(w.ANT_CUT_SECONDS*0.5)
	check(w.state.food==original_food and w.state.ant_piece_age==0,"The ant cuts off a piece without moving the ball")
	w.advance_ant((w.level.ant_route.size()+2)*w.ANT_VISUAL_SECONDS)
	check(w.state.ant_piece_age<0 and w.state.food==original_food and w.state.ball==original_dung,"A piece leaves the board while both balls stay in place")
	check(not w.state.goal_reached,"Ant activity adds no completion condition")

	w.state.ball=Vector2i(6,4)
	for i in range(2):
		check(w.can_move(Vector2i.RIGHT),"The food can move toward the entrance on the first leg")
		w.move_actor(Vector2i.RIGHT)
		w.advance_ball_push(w.DUNG_PUSH_SECONDS)
	check(w.state.food==Vector2i(5,3) and not w.ground_obstacle(Vector2i(6,3)) and not w.can_move(Vector2i.RIGHT),"An open tile past the bend does not allow pushing the food off its route")
	w.state.beetle=Vector2i(6,3)
	check(not w.can_move(Vector2i.LEFT),"Pushing the food back onto the vacated segment would lengthen the route")
	w.state.beetle=Vector2i(5,4)
	for row in range(2,-1,-1):
		check(w.can_move(Vector2i.UP),"Turning at the bend continues to shorten the route")
		w.move_actor(Vector2i.UP)
		w.advance_ball_push(w.DUNG_PUSH_SECONDS)
		check(w.state.food.y==row and w.state.beetle==w.state.food+Vector2i.DOWN,"The ball advances and the beetle follows into the vacated square")
		check(not w.ant_occupies(w.state.beetle,w.state.food),"The shortened ant route stays ahead of the beetle")
	check(not w.can_move(Vector2i.UP),"The food ball stops at the board edge")
	w.undo_move()
	check(w.state.food.y==1 and w.ant_occupies(w.level.ant_route.front(),w.state.food),"Undo restores the previous length of the ant route")
