extends SceneTree
var w: Node2D
var failures := 0

func check(value: bool, description: String) -> void:
	if not value:
		failures+=1
		printerr("FAIL: "+description)

func walk_to(target: Vector2i) -> void:
	var start: Vector2i=w.actor_cell()
	var parents := {start:start}
	var pending: Array[Vector2i]=[start]
	while not pending.is_empty() and not parents.has(target):
		var at: Vector2i=pending.pop_front()
		for delta in w.DIRECTIONS:
			var next: Vector2i=at+delta
			if not w.inside(next) or parents.has(next): continue
			if w.state.layer==1 and (w.surface_blocks_beetle(next) or next==w.state.ball): continue
			if w.state.layer>=2 and w.level.sliding_roots and next!=w.level.shaft and not w.level.root_region.has_point(next): continue
			parents[next]=at
			pending.append(next)
	check(parents.has(target),"Walking route must exist: "+str(target))
	if not parents.has(target): return
	var route: Array[Vector2i]=[]
	var at := target
	while at!=start:
		route.push_front(at)
		at=parents[at]
	for cell in route:
		w.move_actor(cell-w.actor_cell())
		if w.slide_age<1.0: w._process(w.SLIDE_SECONDS)

func _initialize() -> void:
	w=load("res://scenes/world.tscn").instantiate()
	w.level=load("res://levels/demo.tres")
	root.add_child(w)
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		for n in [1,0,2]:
			w.state.layer=n
			w.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://preview-layer-%d.png" % (n+1))
			if n==1: root.get_texture().get_image().save_png("res://preview.png")
		w.state.layer=1
	for n in w.level.active_layers:
		for x in range(8):
			for y in range(8):
				var cell := Vector2i(x,y)
				var position: Vector2=w.board_transform()*w.iso(Vector2(cell),n)
				check(w.cell_at(position,n)==cell,"Three-layer grid picking at play zoom")
	var shift := InputEventKey.new()
	shift.keycode=KEY_SHIFT
	shift.pressed=true
	for i in range(3): w._unhandled_input(shift)
	check(w.state.layer==1 and w.state.moves==0,"Shift wraps three layers without advancing time")
	w.advance_view(w.SHIFT_SECONDS)
	var before_shift: Vector2=w.origin(2)
	w._unhandled_input(shift)
	check(w.state.layer==2 and w.view_progress==0 and w.origin(2).is_equal_approx(before_shift),"Shift begins at previous layer positions")
	w.advance_view(w.SHIFT_SECONDS*0.5)
	check(w.view_progress>0 and w.view_progress<1 and not w.origin(2).is_equal_approx(before_shift) and not w.origin(2).is_equal_approx(w.target_origin(2)),"Shift interpolates layer positions over time")
	var midway: Vector2=w.origin(2)
	w._unhandled_input(shift)
	check(w.origin(2).is_equal_approx(midway),"Rapid Shift retargeting preserves visual continuity")
	w.change_view(1,false)
	w.advance_view(w.SHIFT_SECONDS)
	check(w.state.layer==1 and w.view_progress==1 and w.origin(2).is_equal_approx(w.target_origin(2)),"Shift finishes at target layer")
	check(not w.inside(w.state.seed) and w.state.fruit_remaining==w.level.fruit_pieces and w.state.fruit_fall<0.0 and w.state.root_growth==0,"The seed starts inside the fruit hanging in the canopy")
	check(w.ground_receives_light(Vector2i.ZERO) and not w.ground_receives_light(w.level.target),"Only tiles under intact leaves are shaded before any bite")
	w.state.layer=0
	w.move_actor(Vector2i.UP)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.caterpillar==Vector2i(2,2) and w.state.eaten==[Vector2i(2,3)],"The caterpillar stops at the end of a short branch")
	check(not w.ground_receives_light(w.level.target),"A short run leaves the pit shaded")
	var leaf_click := InputEventMouseButton.new()
	leaf_click.button_index=MOUSE_BUTTON_LEFT
	leaf_click.pressed=true
	leaf_click.position=w.board_transform()*w.iso(Vector2(3,3),0)
	w._unhandled_input(leaf_click)
	check(w.state.caterpillar_run.is_empty(),"A diagonal click does not choose a straight branch")
	leaf_click.position=w.board_transform()*w.iso(Vector2(5,2),0)
	w._unhandled_input(leaf_click)
	check(not w.state.caterpillar_run.is_empty() and w.state.facing==Vector2i.RIGHT,"Clicking a distant leaf on the connected branch chooses its direction")
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.caterpillar==Vector2i(3,2) and not w.state.fallen_leaves.has(w.level.target),"Branches stay suspended until the run settles")
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(not w.state.pupated and w.state.canopy_runs_used==1,"The final segment lasts the entire run")
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.pupated and w.state.caterpillar==Vector2i(5,2) and w.state.canopy_runs_used==2 and w.state.eaten.size()==4,"Two runs consume four leaves and pupate at the end")
	check(w.canopy_present(w.state.caterpillar),"Pupation preserves the landing leaf")
	check(w.state.fallen_leaves.has(w.level.target-w.level.sunlight_offset) and w.state.fruit_remaining==w.level.fruit_pieces,"The shade leaf detaches while the fruit stays whole")
	check(w.state.fruit_fall==0.0,"Removing the fruit's support releases it")
	check(w.state.fallen_leaves.has(Vector2i(4,0)) and not w.ground_obstacle(Vector2i(4,0)),"The unsupported branch and rock start falling")
	w._process(w.LEAF_FALL_SECONDS)
	check(w.ground_obstacle(Vector2i(4,0)) and not w.inside(w.state.seed),"The fallen rock lands while the seed stays inside the fruit")
	check(w.state.fruit_fall>0.0 and w.state.fruit_fall<1.0,"The fruit drops before it settles in the soil")
	w.undo_move()
	check(not w.state.pupated and w.state.canopy_runs_used==1 and w.state.eaten.size()==1 and not w.ground_receives_light(w.level.target),"Undo restores the shaded canopy and prior feeding state")
	check(w.state.facing==Vector2i.UP and w.state.fallen_rocks.is_empty() and w.canopy_present(Vector2i(4,0)),"Undo restores facing and the suspended rock")
	check(w.state.fruit_fall<0.0,"Undo puts the fruit back in the tree")
	var direction_key := InputEventKey.new()
	direction_key.keycode=KEY_D
	direction_key.pressed=true
	w._unhandled_input(direction_key)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*3)
	w._process(w.FRUIT_FALL_SECONDS)
	check(w.state.fruit_fall==1.0,"The fruit lands at the target before ant transport")
	w.select_layer(1)
	var initial_sections: Array=w.state.ant_sections.duplicate()
	var cheese_path: Array=w.ant_path_to(w.level.ant_cheese)
	check(initial_sections.size()==4 and w.fruit_ant_path().is_empty() and cheese_path==[Vector2i(2,3),Vector2i(2,2),Vector2i(1,2),Vector2i(1,1),Vector2i(1,0)],"All four groups start on one cheese route")
	for section in initial_sections:
		check(w.state.ant_walk.get(section,{}).get("cheese",false),"Each starting ant group walks to the cheese")
	var before_cheese: Dictionary=w.state.capture()
	w.state.beetle=Vector2i(0,4)
	w.state.ball=Vector2i(1,4)
	check(not w.can_move(Vector2i.RIGHT),"Dung cannot push through the fixed cheese")
	w.state.restore(before_cheese)
	w.move_actor(Vector2i.RIGHT)
	check(not w.state.ball_rolled and w.state.ball_push.shaping,"The first dung push starts by shaping the heap")
	w._process(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	check(w.ant_path_to(w.level.ant_cheese).is_empty(),"Moving the end group disconnects the cheese")
	var shifted: Array=initial_sections.duplicate()
	var route := [
		[Vector2i(1,3),Vector2i.RIGHT],[Vector2i(2,3),Vector2i.RIGHT],
		[Vector2i(4,2),Vector2i.DOWN],[Vector2i(4,3),Vector2i.DOWN],
		[Vector2i(3,5),Vector2i.RIGHT],[Vector2i(5,6),Vector2i.UP],
		[Vector2i(5,5),Vector2i.UP],[Vector2i(4,3),Vector2i.RIGHT],
		[Vector2i(6,4),Vector2i.UP],[Vector2i(7,2),Vector2i.LEFT],
		[Vector2i(6,2),Vector2i.LEFT]
	]
	for push in route:
		walk_to(push[0])
		check(w.can_move(push[1]),"The dung can make the next push around the cheese trail")
		w.move_actor(push[1])
		w._process(w.DUNG_PUSH_SECONDS)
	shifted[0]=Vector2i(3,2)
	var path: Array=w.fruit_ant_path()
	check(w.ant_path_to(w.level.ant_cheese).is_empty() and w.state.ant_sections==shifted and path==[Vector2i(3,2),Vector2i(2,2),Vector2i(1,2),Vector2i(1,1),Vector2i(1,0)],"The same four groups form the fruit trail")
	for i in range(w.level.fruit_pieces):
		w.advance_ant(w.ANT_CUT_SECONDS)
		w.advance_ant((path.size()-1)*w.ANT_CARRY_SECONDS)
	check(w.state.ant_sections.is_empty() and w.state.ant_retreat==path,"All four groups carry fruit and head back into the nest")
	check(w.ant_occupies(Vector2i(3,2)),"Retreating ants still occupy the path before moving off it")
	check(not w.inside(w.state.seed) and w.state.fruit_remaining==0 and w.state.seed_reveal_age==0.0 and w.state.root_growth==0,"The last delivered piece starts the seed reveal")
	w._process(w.SEED_REVEAL_SECONDS*0.5)
	check(not w.inside(w.state.seed) and w.state.root_growth==0,"The seed is revealed before it starts to germinate")
	w._process(w.SEED_REVEAL_SECONDS*0.5)
	check(w.state.seed==w.level.target and w.state.root_growth==0 and w.ant_occupies(Vector2i(3,2)),"The seed settles before its roots grow, while the ants are still walking")
	w._process(w.ROOT_GROWTH_SECONDS*0.5)
	check(is_equal_approx(w.state.root_growth,0.5) and w.state.seed_connected.is_empty(),"A landed seed grows roots automatically")
	check(not w.ant_occupies(Vector2i(3,2)) and w.ant_occupies(Vector2i(2,2)),"The retreat clears the path one tile at a time")
	w._process(w.ROOT_GROWTH_SECONDS*0.5)
	check(w.state.root_growth==1 and not w.state.watered and not w.state.seed_connected.is_empty(),"Roots reach the underground network before receiving water")
	w._process(w.ANT_WALK_SECONDS*path.size())
	check(w.state.ant_retreat.is_empty() and w.state.ant_retreat_phases.is_empty() and not w.ant_occupies(Vector2i(1,1)),"Ants disappear after entering the nest")
	w.visual_clock=0.65
	check(w.seed_root_pulse(Vector3i(3,1,2))>0 and w.seed_root_pulse(w.level.water_source)==0,"Only seed-connected roots pulse; isolated wet roots do not")
	# The first root slide moves the linked rock out of the surface passage.
	w.select_layer(2)
	var hidden_layer := InputEventKey.new()
	hidden_layer.keycode=KEY_5
	hidden_layer.pressed=true
	w._unhandled_input(hidden_layer)
	check(w.state.layer==2 and w.state.worm_layer==2,"The demo has one directly selectable underground layer")
	var before_slide: Dictionary=w.state.capture()
	w.state.ball=Vector2i(4,4)
	w.move_actor(Vector2i.LEFT)
	check(w.state.ball==Vector2i(4,4) and w.state.worm==Vector2i(4,4) and w.ground_linked_rock(Vector2i(3,4)) and w.state.moves==before_slide.moves,"A blocked slide leaves the dung, worm and rock in place")
	w.state.restore(before_slide)
	w.state.beetle=Vector2i(4,4)
	check(not w.can_move(Vector2i.LEFT),"A sliding surface rock cannot land on the beetle")
	w.state.beetle=before_slide.beetle
	check(w.ground_obstacle(Vector2i(3,4)) and not w.ground_obstacle(Vector2i(4,4)),"The linked rock starts in the dung passage")
	w.move_actor(Vector2i.LEFT)
	check(w.state.worm==Vector2i(3,4) and not w.state.pipes.has(Vector3i(3,4,2)),"The worm occupies the vacated underground square")
	check(not w.ground_obstacle(Vector2i(3,4)) and w.ground_obstacle(Vector2i(4,4)),"Sliding the root block moves the actual surface obstacle")
	w.undo_move()
	check(w.state.capture()==before_slide and w.slide_age==1.0,"Undo restores the root block and the surface rock together")
	w.move_actor(Vector2i.LEFT)
	w._process(w.SLIDE_SECONDS)
	check(not w.can_move(Vector2i.LEFT),"The pinned soil block cannot slide into the adjacent empty tile")
	w.select_layer(1)
	check(w.state.worm==Vector2i(3,4) and w.state.worm_layer==2,"Switching to ground leaves the worm in the same underground square")
	# The same dung ball uses the cleared route to reach the seed.
	walk_to(Vector2i(5,2))
	w.move_actor(Vector2i.LEFT)
	w._process(w.DUNG_PUSH_SECONDS)
	check(w.state.ball==Vector2i(3,2) and w.state.ant_sections.is_empty(),"The dung is lined up with the seed once the ants are gone")
	walk_to(Vector2i(3,3))
	w.move_actor(Vector2i.UP)
	w._process(w.DUNG_PUSH_SECONDS)
	check(w.state.dung_delivery_age==0 and not w.state.fertilized,"Delivery animates before applying fertilizer")
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.fertilizer_burned and not w.state.fertilized and not w.inside(w.state.ball),"Dry dung burns the seedling instead of fertilizing it")
	w.undo_move()
	check(not w.state.fertilizer_burned and not w.state.fertilized and w.state.ball==Vector2i(3,2),"Undo restores the unburned seedling and consumed dung")
	# Connect water before applying the same dung ball again.
	w.select_layer(2)
	check(w.state.worm==Vector2i(3,4),"Returning underground keeps the worm at the same square")
	w.move_actor(Vector2i.UP)
	w._process(w.SLIDE_SECONDS)
	check(w.state.watered and not w.state.bloomed,"Water alone does not replace fertilizer")
	check(w.state.seed_connected.has(w.level.water_source) and w.state.wet.has(w.level.root_outlet),"Joined network has both water colour and seed pulse")
	w.select_layer(1)
	w.advance_view(w.SHIFT_SECONDS)
	w._process(w.SEED_HEARTBEAT_SECONDS)
	w._process(w.PLANT_STAGE_SECONDS)
	check(w.state.plant_growth==1.0 and w.plant_height()==26.0 and w.flower_progress()==0.0,"After the seed beats, water and sunlight grow the stem and first leaves")
	w._process(w.PLANT_STAGE_SECONDS)
	check(w.state.plant_growth==2.0 and w.plant_height()==w.BUD_HEIGHT and w.flower_progress()==0.0,"Light grows the plant into a closed bud before fertilized bloom")
	w.move_actor(Vector2i.UP)
	w._process(w.DUNG_PUSH_SECONDS)
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.fertilized and not w.state.fertilizer_burned and w.state.bloomed,"Dung after water fertilizes normally")
	if "--capture" in OS.get_cmdline_user_args():
		w.state.layer=1
		w.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://preview-bloom.png")
	w._process(0.0)
	check(w.ending_time==0 and w.state.layer==1 and w.flower_progress()==0 and not w.level_complete,"Completion first focuses ground before flower animation")
	w._unhandled_input(shift)
	check(w.state.layer==1 and not w.can_move(Vector2i(1,0)),"Finale locks ordinary controls")
	w._process(w.END_BLOOM_START+w.BLOOM_SECONDS*0.5)
	check(w.state.layer==1 and w.flower_progress()>0 and w.flower_progress()<1,"Stem and bud animate on ground without cutting to pupa")
	w._process(w.END_BLOOM_DONE-w.ending_time)
	check(w.state.layer==1 and w.flower_progress()==1,"Full flower remains on ground before canopy transition")
	w._process(w.END_CANOPY-w.ending_time)
	check(w.state.layer==0 and w.view_progress==0 and w.ending_time<w.END_EMERGE,"Canopy transition starts only after completed bloom and hold")
	w._process(w.SHIFT_SECONDS*0.5)
	check(w.view_progress>0 and w.view_progress<1,"Cinematic uses the same smooth layer shift")
	w._process(w.END_EMERGE+0.4-w.ending_time)
	check(w.butterfly_sound.playing and w.butterfly_sound.stream==w.EMERGENCE_SOUND and not w.clear_music.playing,"The shell breaks on emergence")
	check(w.ending_time>w.END_EMERGE and w.state.layer==0,"Butterfly emerges after canopy transition")
	w._process(w.END_FLIGHT+0.4-w.ending_time)
	check(w.butterfly_sound.playing and w.butterfly_sound.stream==w.FLIGHT_SOUND and not w.clear_music.playing,"Wingbeats accompany flight")
	check(w.ending_time>w.END_FLIGHT and w.state.layer==0,"Butterfly takes flight before returning to ground")
	w._process(w.END_CUT+0.01-w.ending_time)
	check(w.clear_music.playing and not w.butterfly_sound.playing,"The return to ground switches from wings to settlement music")
	check(w.state.layer==1 and w.view_progress==0 and not w.level_complete,"Camera begins shared shift to ground before approach to flower")
	w._process(w.END_FINISH-w.ending_time)
	check(w.clear_music.playing and not w.butterfly_sound.playing,"Settlement music continues through arrival")
	check(w.level_complete and w.ending_time==w.END_FINISH,"Arrival finishes level settlement")
	w._process(20.0)
	check(w.level_complete and w.ending_time==w.END_FINISH,"Completion does not replay the finale")
	w.undo_move()
	check(w.state.watered and not w.state.bloomed and not w.state.fertilized and w.ending_time<0 and not w.level_complete and w.state.layer==1,"Undo exits finale and restores the watered plant before fertilizer")
	check(w.state.seed_connected.has(w.level.water_source),"Undoing fertilizer preserves the completed water connection")
	w.state.layer=0
	var count: int=w.state.eaten.size()
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.eaten.size()==count,"A pupa cannot eat additional leaves")
	check_canopy_edge_cases()
	check_leaf_paths()
	check_resin_trap()
	check_mycelium_trap()
	print("Three-layer demo: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func check_resin_trap() -> void:
	w.reset_garden()
	walk_to(Vector2i(0,6))
	var before_trap: Dictionary=w.state.capture()
	w.move_actor(Vector2i.DOWN)
	check(w.state.beetle==Vector2i(0,7) and w.state.resin_trap_age==0.0,"Stepping onto resin triggers the trap")
	w._process(w.AMBER_SET_SECONDS)
	check(w.state.resin_trap_age==w.AMBER_SET_SECONDS and not w.can_move(Vector2i.UP),"Amber sets and the beetle cannot leave")
	w.undo_move()
	check(w.state.capture()==before_trap and w.can_move(Vector2i.DOWN),"Undo returns the beetle to the tile before the resin")
	w.move_actor(Vector2i.DOWN)
	w.reset_garden()
	check(w.state.resin_trap_age<0.0 and w.state.beetle==w.level.initial_state.beetle,"Restart clears the resin trap state")

func check_mycelium_trap() -> void:
	w.reset_garden()
	var trap := Vector2i(4,7)
	walk_to(trap+Vector2i.UP)
	w.move_actor(Vector2i.DOWN)
	check(w.state.beetle==trap and w.state.mushrooms.is_empty(),"The beetle can walk on dormant mycelium")
	w.reset_garden()
	for i in range(3):
		w.move_actor(Vector2i.RIGHT)
		w.advance_ball_push(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	walk_to(Vector2i(4,2))
	for i in range(3):
		w.move_actor(Vector2i.DOWN)
		w.advance_ball_push(w.DUNG_PUSH_SECONDS)
	check(w.state.ball==trap+Vector2i.UP and w.can_move(Vector2i.DOWN),"The dung can be pushed into the optional trap")
	var before: Dictionary=w.state.capture()
	w.move_actor(Vector2i.DOWN)
	w.advance_ball_push(w.DUNG_PUSH_SECONDS*0.5)
	check(w.state.ball==trap and w.state.mushrooms.is_empty(),"The dung rolls to the trap before transforming")
	w.advance_ball_push(w.DUNG_PUSH_SECONDS*0.5)
	check(not w.inside(w.state.ball) and w.state.mushrooms==[trap] and not w.state.fertilized,"The fungus consumes the dung and leaves one mushroom")
	check(not w.can_move(Vector2i.DOWN),"The mushroom blocks entry")
	w.undo_move()
	check(w.state.capture()==before and w.can_move(Vector2i.DOWN),"Undo restores the dung and dormant mycelium")
	w.move_actor(Vector2i.DOWN)
	w.advance_ball_push(w.DUNG_PUSH_SECONDS)
	w.reset_garden()
	check(w.state.mushrooms.is_empty() and w.state.ball==w.level.initial_state.ball,"Restart clears the mushroom and restores the dung")

func run_to_seed(garden) -> void:
	garden.move_actor(Vector2i.UP)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS)
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS*3)

func check_canopy_edge_cases() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
	garden.level=load("res://levels/demo.tres").duplicate(true)
	garden.level.fruit_pieces=0
	garden.level.seed_anchor=garden.level.target
	garden.level.initial_state.erase("ant_sections")
	root.add_child(garden)
	garden.set_process(false)
	# The suspended seed must land before receiving water and dung.
	garden._process(2.0)
	check(not garden.state.fertilized and garden.state.root_growth==0 and garden.state.seed_connected.is_empty(),"A suspended seed has no roots or fertilizer yet")
	garden.state.layer=0
	run_to_seed(garden)
	garden._process(garden.SEED_FALL_SECONDS*0.5)
	check(garden.state.root_growth==0,"Falling seed cannot grow roots")
	garden._process(garden.SEED_FALL_SECONDS*0.5)
	garden._process(garden.ROOT_GROWTH_SECONDS)
	check(garden.state.seed==garden.level.target and garden.state.root_growth==1 and not garden.state.seed_connected.is_empty(),"Seed takes root on landing before fertilizer")
	garden.undo_move()
	check(not garden.state.fertilized and garden.state.root_growth==0 and garden.state.seed_fall<0 and not garden.state.pupated,"Undo landing restores the unfertilized suspended seed")
	# Dung as the final condition must start the flower before showing the butterfly.
	garden.state.fertilized=false
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS*3)
	garden._process(garden.SEED_FALL_SECONDS)
	garden._process(garden.ROOT_GROWTH_SECONDS)
	garden.select_layer(2)
	for direction in [Vector2i.LEFT,Vector2i.UP]:
		garden.move_actor(direction)
		garden._process(garden.SLIDE_SECONDS)
	check(garden.state.watered and not garden.state.bloomed and garden.ending_time<0,"Prepared seed waits for final dung delivery")
	garden.state.layer=1
	garden._process(garden.SEED_HEARTBEAT_SECONDS+garden.PLANT_STAGE_SECONDS*2)
	check(garden.state.plant_growth==2.0 and garden.flower_progress()==0.0,"A healthy plant holds a closed bud until it receives dung")
	garden.state.beetle=Vector2i(3,3)
	garden.state.ball=Vector2i(3,2)
	garden.move_actor(Vector2i.UP)
	garden.advance_ball_push(garden.DUNG_SHAPE_SECONDS+garden.DUNG_PUSH_SECONDS)
	garden._process(garden.DUNG_DELIVERY_SECONDS)
	check(garden.state.fertilized and garden.state.layer==1 and garden.ending_time==0 and garden.flower_progress()==0,"Final dung delivery starts on ground with unopened flower")
	garden._process(garden.END_BLOOM_DONE)
	check(garden.flower_progress()==1 and garden.state.layer==1,"Dung-triggered bloom fully unfolds before canopy cut")
	garden.free()

func check_leaf_paths() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
	garden.level=load("res://levels/demo.tres")
	root.add_child(garden)
	garden.set_process(false)
	garden.state.layer=0
	var start := Vector2i(2,3)
	var next := Vector2i(2,2)
	var rock_cell := Vector2i(4,0)
	check(garden.canopy_step_allowed(start,next),"Linked neighbouring leaves can be crossed")
	garden.level.canopy_edges.erase([next,start])
	check(not garden.canopy_step_allowed(start,next),"Neighbouring leaves without a branch cannot be crossed")
	garden.level.canopy_edges.append([next,start])
	check(not garden.canopy_step_allowed(garden.level.target,Vector2i(3,0)),"A bare branch supports cargo without extending the leaf path")
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS)
	garden.undo_move()
	check(garden.state.caterpillar==start and garden.state.eaten.is_empty() and garden.state.caterpillar_run.is_empty(),"Undo during a run restores the whole action")
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS*2)
	check(garden.state.caterpillar==Vector2i(4,3) and garden.state.fallen_leaves.has(garden.state.caterpillar),"An unsupported landing leaf falls with the caterpillar")
	check(garden.state.eaten.size()==2 and not garden.state.pupated and garden.state.seed_fall<0,"Falling branches spend no bites and leave the supported seed suspended")
	garden.undo_move()
	run_to_seed(garden)
	garden.state.beetle=rock_cell
	garden._process(garden.LEAF_FALL_SECONDS)
	check(not garden.ground_obstacle(rock_cell),"A falling rock waits if its ground tile is occupied")
	garden.state.layer=1
	garden.move_actor(Vector2i.RIGHT)
	garden._process(garden.LEAF_FALL_SECONDS)
	check(garden.ground_obstacle(rock_cell) and not garden.can_move(Vector2i.LEFT),"The landed rock blocks entry after the beetle clears the tile")
	garden.undo_move()
	garden.undo_move()
	check(garden.state.caterpillar==next and garden.canopy_present(garden.level.target) and garden.canopy_present(rock_cell) and garden.state.fallen_rocks.is_empty(),"Undo restores the supported branch and cargo")
	garden.state.layer=1
	garden.state.fruit_remaining=0
	garden.state.seed=garden.level.target
	garden.state.beetle=garden.level.target+Vector2i.LEFT
	check(not garden.can_move(Vector2i.RIGHT),"The seed blocks its ground cell after landing")
	garden.free()
