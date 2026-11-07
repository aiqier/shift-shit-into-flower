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
	check_ant_layouts()
	check_ant_lane_geometry()
	check_root_layout()
	check_snapshot_isolation()
	print("Level loading: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func check_basic_level() -> void:
	check(w.load_level(BASIC),"Load the ground-only level")
	var initial: Dictionary=w.state.capture()
	check(w.state.layer==1 and w.level.active_layers==[1],"Basic level exposes only the surface")
	check(w.state.pipes.is_empty() and w.state.ant_turns.is_empty(),"Inactive mechanics have no live networks")
	check(w.state.seed==w.level.target and w.state.root_growth==1,"Basic level starts with a seedling")
	check(not w.state.goal_reached and not w.state.pupated,"Basic level begins unsolved without a pupa")
	w.change_view(0,false)
	check(w.state.layer==1,"Direct view changes reject disabled layers")
	press(KEY_SHIFT)
	press(KEY_1)
	press(KEY_5)
	check(w.state.layer==1,"Shift and number keys cannot select disabled layers")
	w.eat_leaf(Vector2i(2,0))
	press(KEY_F)
	check(w.state.eaten.is_empty() and w.state.moves==0,"Absent creatures cannot act")
	solve_basic()
	check(not w.state.goal_reached and w.state.dung_delivery_age==0,"The goal waits for the dung delivery")
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.fertilized and w.state.bloomed and w.state.goal_reached,"Dung alone completes the basic objective")
	check(not w.state.watered and not w.state.soil_delivered and not w.state.pupated,"Completion does not fake unrelated mechanics")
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
	w.move_actor(Vector2i.UP)
	w._process(w.BELT_SECONDS*0.5)
	w.state.layer=0
	w.eat_leaf(w.level.seed_anchor)
	w._process(w.SEED_FALL_SECONDS*0.25)
	check(not w.state.cargo_motion.is_empty() and w.state.seed_fall>0 and w.state.seed_fall<1 and not w.history.is_empty(),"Isolation fixture includes transport, a falling seed and undo history")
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
	check(w.state.cargo_motion.is_empty() and w.state.eaten.is_empty(),"Returning to the demo has no in-flight work")
	check(w.ending_time<0 and not w.level_complete and w.history.is_empty() and w.view_progress==1,"Load clears camera transition, ending and history")
	check(w.view_zoom==1 and w.view_offset==Vector2.ZERO and w.view_snapshot==null,"Load clears cinematic camera state")
	# Rotating mutable pipes must never edit the source Resource or its nested arrays.
	var key := Vector3i(3,3,2)
	var original: Array=DEMO.initial_pipes[key].ports.duplicate()
	w.state.layer=2
	w.interact(Vector2i(3,3))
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

func ant_fixture() -> Resource:
	var definition=BASIC.duplicate(true)
	definition.id="two_ant_corners_test"
	definition.mechanics=PackedStringArray(["push","ants"])
	definition.target=Vector2i(7,7)
	definition.initial_state["seed"]=definition.target
	definition.initial_state["beetle"]=Vector2i.ZERO
	definition.initial_state["soil"]=Vector2i(5,5)
	definition.obstacles.assign([Vector2i(5,3),Vector2i(7,4)])
	definition.ant_tiles={
		Vector2i(5,5):{"incoming":Vector2i.UP,"outgoing":Vector2i.UP,"turnable":false},
		Vector2i(5,4):{"incoming":Vector2i.UP,"outgoing":Vector2i.RIGHT,"turnable":true},
		Vector2i(6,4):{"incoming":Vector2i.RIGHT,"outgoing":Vector2i.DOWN,"turnable":true},
	}
	return definition

func check_ant_layouts() -> void:
	var definition=ant_fixture()
	check(w.load_level(definition),"Load a relocated ant route with two independent corners")
	var first := Vector2i(5,4)
	var second := Vector2i(6,4)
	check(w.ant_incoming(first)==Vector2i.UP and w.ant_direction(first)==Vector2i.RIGHT,"Ant path entry and exit come from configuration")
	check(w.ant_direction(second)==Vector2i.DOWN,"Second corner has its own configured direction")
	w.state.beetle=Vector2i(4,4)
	w.interact(first)
	check(w.ant_direction(first)==Vector2i.DOWN and w.ant_direction(second)==Vector2i.DOWN,"Rotating one corner leaves the other unchanged")
	check(definition.ant_tiles[first].outgoing==Vector2i.RIGHT,"Rotation leaves the authored route unchanged")
	w.undo_move()
	check(w.ant_direction(first)==Vector2i.RIGHT,"Undo restores the chosen corner")
	w.state.beetle=Vector2i(6,5)
	w.interact(second)
	check(w.ant_direction(second)==Vector2i.LEFT and w.ant_direction(first)==Vector2i.RIGHT,"The second corner rotates independently")
	w.undo_move()
	w.state.beetle=Vector2i.ZERO
	w.load_soil_cargo()
	check(w.state.soil_direction==Vector2i.UP,"Loading cargo uses the tile's actual incoming direction")
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==first,"Cargo reaches the first relocated corner")
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==second,"A baffle turns cargo using the first corner's direction")
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==Vector2i(6,5) and not w.state.soil_carried,"The second baffle turns cargo and it lands off the route")
	definition.obstacles.erase(Vector2i(5,3))
	w.load_level(definition)
	w.load_soil_cargo()
	w.tick_conveyors(w.BELT_SECONDS*2)
	check(w.state.soil==Vector2i(5,3) and not w.state.soil_carried,"Without a baffle, cargo continues straight through a corner")

func check_ant_lane_geometry() -> void:
	w.load_level(ant_fixture())
	var corner := Vector2i(5,4)
	for incoming in w.DIRECTIONS:
		w.level.ant_tiles[corner].incoming=incoming
		for outgoing in [Vector2i(-incoming.y,incoming.x),Vector2i(incoming.y,-incoming.x)]:
			for offset in [-0.22,0.0,0.22]:
				var path: PackedVector2Array=w.ant_lane_path(corner,outgoing,offset)
				check(path.size()==3,"Each right-angle ant lane has one corner")
				for i in range(path.size()-1):
					var segment := path[i+1]-path[i]
					check(is_zero_approx(segment.x) or is_zero_approx(segment.y),"All three ant rows stay orthogonal for every entry direction")
				check((path[1]-path[0]).dot(Vector2(incoming))>0 and (path[2]-path[1]).dot(Vector2(outgoing))>0,"Ant lane follows the configured entry and exit")

func check_root_layout() -> void:
	var definition=DEMO.duplicate(true)
	definition.id="relocated_roots_test"
	var shift := Vector3i(1,1,0)
	var shifted_pipes: Dictionary={}
	for key in definition.initial_pipes:
		shifted_pipes[key+shift]=definition.initial_pipes[key].duplicate(true)
	definition.initial_pipes=shifted_pipes
	var shifted_links: Dictionary={}
	for key in definition.root_links: shifted_links[key+shift]=definition.root_links[key]+shift
	definition.root_links=shifted_links
	definition.water_source+=shift
	definition.root_outlet+=shift
	definition.target+=Vector2i(1,1)
	definition.shaft+=Vector2i(1,1)
	definition.root_region.position+=Vector2i(1,1)
	definition.initial_state["worm"]+=Vector2i(1,1)
	definition.initial_state["seed"]=definition.target
	definition.initial_state["soil_delivered"]=true
	definition.initial_state["root_growth"]=1.0
	definition.initial_state["ball"]=Vector2i(7,6)
	for depth in [2,3,4]:
		definition.initial_pipes[Vector3i(4,4,depth)].ports=[1,3] if depth<4 else [0,1]
	definition.initial_pipes[Vector3i(3,4,4)].ports=[0,3]
	check(w.load_level(definition),"Load roots, cross-layer links and water source at new coordinates")
	check(w.state.watered and w.state.wet.has(definition.root_outlet),"Configured root connections carry water to the relocated outlet")
	check(w.state.seed_connected.has(definition.water_source),"The seed-side network reaches the configured source")
	check(not w.state.wet.has(Vector3i(1,3,4)),"The old source coordinate is not implicitly active")

func check_snapshot_isolation() -> void:
	w.load_level(DEMO)
	w.move_actor(Vector2i.UP)
	w._process(w.BELT_SECONDS*0.5)
	var snapshot: Dictionary=w.state.capture()
	var elapsed: float=snapshot.cargo_motion.soil.elapsed
	w.state.cargo_motion.soil.elapsed+=0.1
	w.state.pipes[Vector3i(3,3,2)].ports[0]=3
	check(snapshot.cargo_motion.soil.elapsed==elapsed,"Snapshots own nested automatic-motion state")
	check(snapshot.pipes[Vector3i(3,3,2)].ports==[0,2],"Snapshots own nested pipe-port arrays")
	w.state.restore(snapshot)
	w.state.cargo_motion.soil.elapsed+=0.05
	w.state.pipes[Vector3i(3,3,2)].ports[0]=1
	check(snapshot.cargo_motion.soil.elapsed==elapsed and snapshot.pipes[Vector3i(3,3,2)].ports==[0,2],"Restoring a snapshot does not share its mutable collections")
