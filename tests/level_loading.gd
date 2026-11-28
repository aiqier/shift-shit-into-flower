extends SceneTree

const BASIC = preload("res://levels/first_push.tres")
const DETOUR = preload("res://levels/shift_place_detour.tres")
const DEMO = preload("res://levels/demo.tres")
var w: Node2D
var failures := 0

func check(value: bool, description: String) -> void:
	if not value:
		failures+=1
		printerr("FAIL: "+description)

func press(keycode: Key) -> void:
	if w.chapter_time>0: w._process(w.CHAPTER_SECONDS)
	var event := InputEventKey.new()
	event.keycode=keycode
	event.pressed=true
	w._unhandled_input(event)

func solve_basic() -> void:
	# Roll across row G, push through E7, then approach the flower from D5.
	w._process(w.chapter_time+6.0)
	for key in "QEEQQQAADDDADEEEDEQQAQE":
		var direction: Vector2i=w.DIRECTIONS["QEAD".find(key)]
		check(w.can_move(direction),"The introductory route stays safe around resin")
		w.move_actor(direction)
		w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)

func _initialize() -> void:
	w=load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	w.set_process(false)
	check(BASIC.validate().is_empty() and DETOUR.validate().is_empty() and DEMO.validate().is_empty(),"All shipped level resources validate")
	check(w.level.id==BASIC.id,"The main scene opens on Shift Place 1.1")
	check_basic_level()
	check_detour_level()
	check_load_isolation()
	check_relocated_target()
	check_root_layout()
	check_snapshot_isolation()
	check_ant_routes()
	check_ant_push_limits()
	print("Level loading: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func check_basic_level() -> void:
	check(w.load_level(BASIC),"Load the ground-only level")
	var initial: Dictionary=w.state.capture()
	check(w.state.layer==1 and w.level.active_layers==[1],"Basic level exposes only the surface")
	check(w.state.pipes.is_empty(),"Inactive mechanics have no live networks")
	check(w.state.seed==w.level.target and w.state.root_growth==1 and w.state.plant_growth==2,"Basic level starts with an established bud ready for dung")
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
	check(w.state.cleared_resin==[Vector2i(6,4)] and not w.has_resin(Vector2i(6,4)),"Rolling dung clears the resin at E7")
	check(not w.state.goal_reached and w.state.dung_delivery_age==0,"The goal waits for the dung delivery")
	w._process(w.DUNG_ABSORB_AT)
	check(w.sniff_sound.playing and w.flower_progress()==0 and not w.clear_music.playing,"Contact plays the sniff while the flower is closed")
	w._process(w.DUNG_DELIVERY_SECONDS-w.DUNG_ABSORB_AT)
	check(w.state.fertilized and w.state.bloomed and w.state.goal_reached,"Dung alone completes the basic objective")
	check(w.state.watered and not w.state.pupated,"The basic level supplies water without involving the canopy")
	check(w.ending_time==0 and w.state.layer==1,"Basic completion starts its own bloom presentation")
	w._process(w.END_BLOOM_START+w.BLOOM_SECONDS*0.5)
	check(not w.clear_music.playing and w.flower_progress()>0,"The flower opens before the clear cue")
	w._process(w.END_BLOOM_DONE-w.ending_time)
	check(w.clear_music.playing and not w.butterfly_sound.playing,"Ground flight uses settlement music only")
	check(not w.level_complete and w.flower_progress()==1,"Ground flight follows the open flower before advancing")
	w._process(w.GROUND_END_FINISH-w.ending_time)
	check(w.clear_music.playing and not w.butterfly_sound.playing and w.get_node("LevelMusic").stream_paused,"Settlement music continues through ground flight")
	check(w.level_complete and w.flower_progress()==1 and w.state.layer==1,"Basic completion finishes without a canopy sequence")
	w.undo_move()
	check(not w.clear_music.playing and not w.get_node("LevelMusic").stream_paused,"Undo restores the gameplay audio")
	check(not w.state.goal_reached and not w.state.fertilized and w.ending_time<0 and not w.level_complete,"Undo exits basic completion and restores unsolved state")
	check(w.state.ball==Vector2i(4,3) and w.state.beetle==Vector2i(4,4),"Undo restores the final push")
	for i in range(8): w.undo_move()
	check(w.has_resin(Vector2i(6,4)) and w.state.ball==Vector2i(6,5),"Undo restores E7 resin and the ball at F7")
	w.move_actor(Vector2i.UP)
	w.advance_ball_push(w.DUNG_PUSH_SECONDS)
	check(not w.has_resin(Vector2i(6,4)), "Repeating the push clears E7 again")
	w.reset_garden()
	check(w.level.id==BASIC.id and w.state.capture()==initial,"Restart reloads this level's exact initial state")
	check(w.history.is_empty() and w.ending_time<0 and not w.level_complete,"Restart clears history and presentation")
	solve_basic()
	w._process(w.DUNG_DELIVERY_SECONDS)
	w._process(w.GROUND_END_FINISH)
	press(KEY_ENTER)
	check(w.level.id==DETOUR.id,"Finishing 1.1 advances to 1.2")

func check_detour_level() -> void:
	check(w.level.active_layers==[1] and w.state.plant_growth==2,"The detour has one layer and starts with a bud")
	check(w.state.rivals.size()==4 and w.level.obstacles==[Vector2i(2,0),Vector2i(4,2),Vector2i(6,6)],"Four guards share the board with the A3, C5 and G7 rocks")
	for approach in [{"keys_sequence":"QQQQAAAQ","guard":1},{"keys_sequence":"QQQQQQQAAADDD","guard":2}]:
		for key in approach.keys_sequence:
			press([KEY_A,KEY_W,KEY_S,KEY_D]["QEAD".find(key)])
			w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
			w._process(w.SLIDE_SECONDS)
		check(w.state.rival_failed and w.state.rival_theft.get("index")==approach.guard,"The guard intercepts the exposed approach "+str(approach.keys_sequence))
		w.reset_garden()
	var detour := "QQQQQQQAAADDQQEEEDDDAAAAQADDADEEAQQEEDDADEEEDEQQQQQDAAQAQQEEEEDAA"
	for key in detour:
		var index := "QEAD".find(key)
		check(w.can_move(w.DIRECTIONS[index]),"Each step of the detour is playable")
		press([KEY_A,KEY_W,KEY_S,KEY_D][index])
		w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
		if w.state.dung_delivery_age<0: w._process(w.SLIDE_SECONDS)
	check(w.state.moves==detour.length() and w.state.dung_delivery_age==0 and not w.state.rival_failed,"The dung reaches the bud around both sightlines")
	w._process(w.DUNG_DELIVERY_SECONDS)
	w._process(w.GROUND_END_FINISH)
	check(w.state.bloomed and w.level_complete,"The detour finishes with a bloom")
	press(KEY_ENTER)
	check(w.level.id=="shift_place_resin","1.2 advances to the new 1.3 challenge")
	check(w.next_level() and w.level.id=="shift_track_passage","1.3 leads to Shift Track")
	var click := InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=w.DEMO_BUTTON.get_center()
	w._unhandled_input(click)
	check(w.level.id==DEMO.id and w.level.active_layers==[0,1,2],"The Demo button opens the original three-layer layout")
	w._unhandled_input(click)
	check(w.level.id==BASIC.id and w.state.moves==0,"The Chapters button returns to the first level")

func check_load_isolation() -> void:
	load_shortcut_fixture()
	take_ant_shortcut()
	check(w.fruit_ant_path().is_empty() and w.state.fruit_fall<0.0,"Even an assembled line waits for the fruit to land")
	drop_demo_fruit()
	w.advance_ant(w.ANT_CUT_SECONDS)
	w.advance_ant(w.ANT_CARRY_SECONDS*0.5)
	check(w.state.ant_piece_age>0 and not w.history.is_empty(),"Isolation fixture includes moving fruit cargo and undo history")
	w.load_level(BASIC)
	w._process(w.chapter_time+6.0)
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
	check(w.state.ball_push.is_empty() and w.state.eaten.is_empty() and w.state.ant_piece_age<0 and w.state.fruit_remaining==DEMO.fruit_pieces,"Returning to the demo has no in-flight work")
	check(w.ending_time<0 and not w.level_complete and w.history.is_empty() and w.view_progress==1,"Load clears camera transition, ending and history")
	check(w.view_zoom==w.PLAY_VIEW_ZOOM and w.view_offset==w.PLAY_VIEW_OFFSET and w.view_snapshot==null,"Load restores the play camera")
	# A moved block keeps its ports and owns a copy of the source data.
	var key := Vector3i(3,4,2)
	var original: Array=DEMO.initial_pipes[key].ports.duplicate()
	w.state.ball=Vector2i(7,6)
	w.select_layer(2)
	w.move_actor(Vector2i.LEFT)
	w._process(w.SLIDE_SECONDS)
	var moved := Vector3i(4,4,2)
	check(not w.state.pipes.has(key) and w.state.pipes[moved].ports==original,"Sliding changes only the position of the root block")
	w.advance_view(w.SHIFT_SECONDS)
	var after_slide: Dictionary=w.state.capture()
	var right_click := InputEventMouseButton.new()
	right_click.button_index=MOUSE_BUTTON_RIGHT
	right_click.position=w.board_transform()*w.iso(Vector2(2,4),2)
	right_click.pressed=true
	w._unhandled_input(right_click)
	check(w.state.capture()==after_slide,"Right-click leaves adjacent roots unchanged")
	w.state.pipes[moved].ports[0]=1
	check(DEMO.initial_pipes[key].ports==original and w.level.initial_pipes[key].ports==original,"Live root data does not alter the level resource")
	w.undo_move()
	check(w.state.pipes[key].ports==original and not w.state.pipes.has(moved),"Undo restores the initial root block position and ports")
	w.reset_garden()
	check(w.state.pipes[key].ports==original and w.history.is_empty(),"Restart constructs fresh pipe state")

func check_relocated_target() -> void:
	var relocated=BASIC.duplicate(true)
	relocated.id="relocated_target_test"
	relocated.opening_dung=Vector2i(-9,-9)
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
	check(BASIC.target==Vector2i(4,2) and BASIC.initial_state.ball==Vector2i(3,6),"Editing another level does not mutate the shipped resource")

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
	definition.obstacles.clear()
	definition.root_region.position+=Vector2i(1,1)
	definition.initial_state["worm"]+=Vector2i(1,1)
	definition.ant_nest=Vector2i(-9,-9)
	definition.ant_cheese=Vector2i(-9,-9)
	definition.initial_state.erase("ant_sections")
	definition.fruit_pieces=0
	definition.initial_state["seed"]=definition.target
	definition.initial_state["root_growth"]=1.0
	definition.initial_state["ball"]=Vector2i(7,6)
	definition.initial_state["beetle"]=Vector2i(1,5)
	check(w.load_level(definition),"Load the root puzzle at new coordinates")
	w.select_layer(2)
	for direction in [Vector2i.LEFT,Vector2i.UP]:
		w.move_actor(direction)
		w._process(w.SLIDE_SECONDS)
	check(w.state.watered and w.state.wet.has(definition.root_outlet),"Configured root connections carry water to the relocated outlet")
	check(w.state.seed_connected.has(definition.water_source),"The seed-side network reaches the configured source")
	check(not w.state.wet.has(DEMO.water_source),"The old source coordinate is not implicitly active")

func check_snapshot_isolation() -> void:
	load_shortcut_fixture()
	w.move_actor(Vector2i.LEFT)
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

func load_shortcut_fixture() -> void:
	var definition=DEMO.duplicate(true)
	definition.ant_cheese=Vector2i(-9,-9)
	definition.ant_nest=Vector2i(2,3)
	definition.obstacles.assign([Vector2i(6,3),Vector2i(5,6)])
	definition.initial_state.beetle=Vector2i(7,4)
	definition.initial_state.ball=Vector2i(6,4)
	definition.initial_state.ant_sections=[Vector2i(5,4),Vector2i(4,2),Vector2i(4,1),Vector2i(3,3)]
	w.load_level(definition)

func take_ant_shortcut() -> void:
	for direction in [
		Vector2i.LEFT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.UP,
		Vector2i.DOWN, Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.UP, Vector2i.UP,
		Vector2i.LEFT, Vector2i.LEFT
	]:
		check(w.can_move(direction),"The short route can be assembled with ordinary moves")
		w.move_actor(direction)
		w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)

func drop_demo_fruit() -> void:
	w.select_layer(0)
	w.move_actor(Vector2i.UP)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*3)
	w.advance_canopy(w.FRUIT_FALL_SECONDS)
	w.select_layer(1)

func check_ant_routes() -> void:
	load_shortcut_fixture()
	drop_demo_fruit()
	var start: Dictionary=w.state.capture()
	w.advance_ant(2.0)
	check(w.fruit_ant_path().is_empty() and w.state.capture()==start,"Resting ants don't start a march or change cells")
	w.state.beetle=Vector2i(4,3)
	check(not w.can_move(Vector2i.UP),"The beetle cannot push an ant section directly")
	w.state.beetle=start.beetle
	w.state.fallen_rocks[Vector2i(4,4)]=1.0
	check(not w.can_move(Vector2i.LEFT),"A dung shove needs an open destination for the ants")
	w.state.fallen_rocks.erase(Vector2i(4,4))
	w.move_actor(Vector2i.LEFT)
	check(w.fruit_ant_path().is_empty(),"The route waits for the pushed ants to arrive")
	w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	var shifted: Array=start.ant_sections.duplicate()
	shifted[0]=Vector2i(4,4)
	check(w.state.ant_sections==shifted,"Only the pushed group changes position")
	w.undo_move()
	check(w.state.capture()==start,"Undo restores all ant and dung positions")
	take_ant_shortcut()
	var path: Array=w.fruit_ant_path()
	check(path==[Vector2i(3,2),Vector2i(3,3),Vector2i(2,3)],"The short route uses two ant groups and ends at the fruit")
	check(w.actions_locked(),"A completed line commits the delivery before the player can rearrange it")
	var remaining: int=w.state.fruit_remaining
	w.advance_ant(w.ANT_CUT_SECONDS)
	check(w.state.ant_sections.size()==start.ant_sections.size() and w.state.ant_walk.size()==path.size()-1,"Only the two groups on the short route start walking")
	check(w.state.ant_piece_age>=0 and w.state.fruit_remaining==remaining,"A piece starts its trip before being delivered")
	w.advance_ant((path.size()-1)*w.ANT_CARRY_SECONDS)
	check(w.state.fruit_remaining==remaining-1 and w.state.ball==Vector2i(4,2),"Each trip removes one fruit piece while the dung stays in place")
	w.advance_ant(w.ANT_CUT_SECONDS)
	w.advance_ant((path.size()-1)*w.ANT_CARRY_SECONDS)
	check(w.state.fruit_remaining==remaining-2 and w.state.ant_retreat.is_empty() and w.state.ant_sections.size()==4,"A short connected crew keeps working instead of leaving fruit behind")
	for i in range(remaining-2):
		w.advance_ant(w.ANT_CUT_SECONDS)
		w.advance_ant((path.size()-1)*w.ANT_CARRY_SECONDS)
	check(w.state.fruit_remaining==0 and w.state.ant_retreat==path and w.state.ant_sections.size()==2,"The short crew finishes all fruit and only its participating groups leave")
	w.advance_ant(w.ANT_WALK_SECONDS*path.size())
	w.advance_seed_reveal(w.SEED_REVEAL_SECONDS)
	check(w.state.ant_retreat.is_empty() and w.state.seed==w.level.target,"The crew disappears after returning home and leaves the seed")
	check(not w.actions_locked(),"A shorter working trail does not cause failure")
	w.undo_move()
	check(w.state.fruit_remaining==remaining and w.state.ant_sections==shifted and w.fruit_ant_path().is_empty(),"Undo restores the fruit, the departed ants and the gap")
	w.state.ant_sections.assign([Vector2i(3,3),Vector2i(3,2),Vector2i(4,2),Vector2i(5,2)])
	check(w.fruit_ant_path()==path,"Groups extending sideways past the fruit contact are excluded")

func check_ant_push_limits() -> void:
	load_shortcut_fixture()
	w.state.ant_sections[2]=Vector2i(4,4)
	var start: Dictionary=w.state.capture()
	check(not w.can_move(Vector2i.LEFT),"Two consecutive ant groups block the push")
	check(not w.click_cell_available(w.state.ball),"The blocked push is unavailable to the mouse")
	w.move_actor(Vector2i.LEFT)
	check(w.state.ball==start.ball and w.state.beetle==start.beetle and w.state.ant_sections==start.ant_sections,
		"A blocked shove leaves the ball, beetle and both groups in place")
	check(w.state.ball_push.is_empty() and w.state.moves==start.moves and w.history.is_empty(),"A blocked shove starts no move")

	load_shortcut_fixture()
	w.state.ant_sections.assign([Vector2i(3,3)])
	w.state.beetle=Vector2i(5,3)
	w.state.ball=Vector2i(4,3)
	var before_nest: Dictionary=w.state.capture()
	w.move_actor(Vector2i.LEFT)
	w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	check(w.state.ball==Vector2i(3,3) and not w.ant_occupies(Vector2i(3,3)) and w.level.ant_nest not in w.state.ant_sections,
		"Pushing a section into the nest clears the source without leaving a visible group in the nest")
	check(not w.can_move(Vector2i.LEFT),"Dung still cannot enter an empty nest directly")
	w.undo_move()
	check(w.state.capture()==before_nest,"Undo restores a group pushed into the nest")
