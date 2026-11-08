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
			if w.state.layer==1 and (w.surface_blocks_beetle(next) or next in [w.state.ball,w.state.food]): continue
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
				check(w.cell_at(w.iso(Vector2(cell),n),n)==cell,"Three-layer grid picking")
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
	check(not w.inside(w.state.seed) and w.state.seed_fall<0 and w.state.root_growth==0,"Bean starts on a canopy leaf")
	check(w.ground_receives_light(Vector2i.ZERO) and not w.ground_receives_light(w.level.target),"Only tiles under intact leaves are shaded before any bite")
	w.state.layer=0
	w.move_actor(Vector2i.UP)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.caterpillar==Vector2i(2,1) and w.state.eaten==[Vector2i(2,2)],"The caterpillar stops at the end of a short branch")
	check(w.state.seed_fall<0 and not w.ground_receives_light(w.level.target),"A short run leaves the seed suspended and the pit shaded")
	var direction_key := InputEventKey.new()
	direction_key.keycode=KEY_D
	direction_key.pressed=true
	w._unhandled_input(direction_key)
	check(not w.state.caterpillar_run.is_empty() and w.state.facing==Vector2i.RIGHT,"One direction input starts a straight run")
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.caterpillar==w.level.seed_anchor and w.state.seed_fall<0 and w.state.fallen_leaves.is_empty(),"Crossing the seed leaf leaves the seed and branches suspended until the run settles")
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.pupated and w.state.caterpillar==Vector2i(4,1) and w.state.eaten.size()==3,"The third bite pupates on the fourth standing position, before the end of the branch")
	check(w.canopy_present(w.state.caterpillar) and w.canopy_present(Vector2i(5,1)),"Pupation preserves the landing leaf and leaves beyond it")
	check(w.state.seed_fall==0 and w.ground_receives_light(w.level.target),"The run opens the slanted sun path and releases the seed")
	check(w.state.fallen_leaves.has(Vector2i(4,0)) and not w.ground_obstacle(Vector2i(4,0)),"The unsupported branch and rock start falling")
	w._process(w.SEED_FALL_SECONDS*0.5)
	check(not w.inside(w.state.seed) and is_equal_approx(w.state.seed_fall,0.5),"Seed falls gradually in the same column")
	w._process(w.SEED_FALL_SECONDS*0.5)
	check(w.state.seed==w.level.target and w.state.root_growth==0,"Seed landing starts the root animation")
	check(w.ground_obstacle(Vector2i(4,0)),"The fallen rock becomes a ground obstacle")
	w.undo_move()
	check(not w.state.pupated and w.state.eaten.size()==1 and w.state.seed_fall<0 and w.canopy_present(w.level.seed_anchor),"Undo restores all leaves and the seed from a single run")
	check(w.state.facing==Vector2i.UP and w.state.fallen_rocks.is_empty() and w.canopy_present(Vector2i(4,0)),"Undo restores facing and the suspended rock")
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS*2)
	w._process(w.SEED_FALL_SECONDS)
	w.state.layer=1
	w._process(w.ROOT_GROWTH_SECONDS*0.5)
	check(is_equal_approx(w.state.root_growth,0.5) and w.state.seed_connected.is_empty(),"A landed seed grows roots automatically")
	w._process(w.ROOT_GROWTH_SECONDS*0.5)
	check(w.state.root_growth==1 and not w.state.watered and not w.state.seed_connected.is_empty(),"Roots reach the underground network before receiving water")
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
	w.select_layer(1)
	check(w.state.worm==Vector2i(3,4) and w.state.worm_layer==2,"Switching to ground leaves the worm in the same underground square")
	# The bend blocks the dung until the food completes both legs of its push.
	check(w.state.beetle==Vector2i(7,3) and not w.can_move(Vector2i.LEFT),"Ants block the dung ball's exit")
	check(w.ground_obstacle(Vector2i(6,2)) and w.surface_blocks_beetle(Vector2i(5,3)),"Stones and ants block the other dung pushes")
	walk_to(Vector2i(2,3))
	for i in range(2):
		check(w.can_move(Vector2i.RIGHT),"Food can be pushed along the first leg")
		w.move_actor(Vector2i.RIGHT)
		w._process(w.DUNG_PUSH_SECONDS)
	check(w.state.food==Vector2i(5,3),"The food reaches the bend")
	walk_to(Vector2i(7,3))
	check(not w.can_move(Vector2i.LEFT),"Food at the bend still blocks the dung")
	walk_to(Vector2i(5,4))
	check(w.can_move(Vector2i.UP),"The beetle changes direction at the bend")
	w.move_actor(Vector2i.UP)
	w._process(w.DUNG_PUSH_SECONDS)
	check(w.state.food==Vector2i(5,2) and not w.ant_occupies(Vector2i(5,3),w.state.food),"Turning the food frees the dung passage")
	walk_to(Vector2i(7,3))
	check(w.can_move(Vector2i.LEFT),"The freed tile now accepts the dung push")
	w.move_actor(Vector2i.LEFT)
	check(not w.state.ball_rolled and w.state.ball_push.shaping,"The first dung push starts by shaping the heap")
	w._process(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	check(w.state.ball==Vector2i(5,3) and w.state.ball_rolled and not is_zero_approx(w.state.ball_spin),"Dung rolls through the freed passage")
	for i in range(2):
		w.move_actor(Vector2i.LEFT)
		w._process(w.DUNG_PUSH_SECONDS)
	walk_to(Vector2i(3,4))
	for i in range(2):
		w.move_actor(Vector2i.UP)
		w._process(w.DUNG_PUSH_SECONDS)
	check(w.state.dung_delivery_age==0 and not w.state.fertilized,"Delivery animates before applying fertilizer")
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.fertilized and not w.inside(w.state.ball),"The beetle pushes dung directly onto the seed")
	w.undo_move()
	check(not w.state.fertilized and w.state.ball==Vector2i(3,2),"Undo restores consumed dung")
	w.move_actor(Vector2i.UP)
	w._process(w.DUNG_PUSH_SECONDS)
	w._process(w.DUNG_DELIVERY_SECONDS)
	# The second slide fills the last gap. Rotating the elbow joins water to the seed.
	w.select_layer(2)
	check(w.state.worm==Vector2i(3,4),"Returning underground keeps the worm at the same square")
	w.move_actor(Vector2i.UP)
	w._process(w.SLIDE_SECONDS)
	check(w.state.worm==Vector2i(3,3) and not w.state.watered and w.state.wet.has(Vector3i(3,2,2)),"Sliding the second block brings water to the elbow while its other port faces away")
	w.interact(Vector2i(3,2))
	check(w.state.watered and w.state.bloomed,"The connected roots on one layer give the plant water")
	check(w.state.seed_connected.has(w.level.water_source) and w.state.wet.has(w.level.root_outlet),"Joined network has both water colour and seed pulse")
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
	check(w.ending_time>w.END_EMERGE and w.state.layer==0,"Butterfly emerges after canopy transition")
	w._process(w.END_FLIGHT+0.4-w.ending_time)
	check(w.ending_time>w.END_FLIGHT and w.state.layer==0,"Butterfly takes flight before returning to ground")
	w._process(w.END_CUT+0.01-w.ending_time)
	check(w.state.layer==1 and w.view_progress==0 and not w.level_complete,"Camera begins shared shift to ground before approach to flower")
	w._process(w.END_FINISH-w.ending_time)
	check(w.level_complete and w.ending_time==w.END_FINISH,"Arrival finishes level settlement")
	w._process(20.0)
	check(w.level_complete and w.ending_time==w.END_FINISH,"Completion does not replay the finale")
	w.undo_move()
	check(not w.state.watered and not w.state.bloomed and w.ending_time<0 and not w.level_complete and w.state.layer==2,"Undo exits finale and restores the unsolved water connection")
	check(not w.state.seed_connected.has(w.level.water_source) and w.state.seed_connected.has(w.level.root_outlet),"Undo separates the two feedback regions")
	# Non-adjacent elbows cannot be manipulated.
	w.state.worm=Vector2i(7,7)
	var before: Array=w.state.pipes[Vector3i(3,2,2)].ports.duplicate()
	w.interact(Vector2i(3,2))
	check(w.state.pipes[Vector3i(3,2,2)].ports==before,"Remote pipe rotation rejected")
	w.state.layer=0
	var count: int=w.state.eaten.size()
	w.move_actor(Vector2i.RIGHT)
	w.advance_canopy_run(w.CANOPY_STEP_SECONDS)
	check(w.state.eaten.size()==count,"A pupa cannot eat additional leaves")
	check_canopy_edge_cases()
	check_leaf_paths()
	print("Three-layer demo: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func run_to_seed(garden) -> void:
	garden.move_actor(Vector2i.UP)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS)
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS*2)

func check_canopy_edge_cases() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
	garden.level=load("res://levels/demo.tres")
	root.add_child(garden)
	garden.set_process(false)
	# Fertilizing the pit before the canopy puzzle preserves the dung.
	garden.state.ball=garden.level.target
	garden.deposit_dung()
	garden._process(2.0)
	check(garden.state.fertilized and garden.state.root_growth==0 and garden.state.seed_connected.is_empty(),"Fertilizing a pit with the seed still suspended does not start root growth")
	garden.state.layer=0
	run_to_seed(garden)
	garden._process(garden.SEED_FALL_SECONDS*0.5)
	check(garden.state.root_growth==0,"Falling seed cannot grow roots")
	garden._process(garden.SEED_FALL_SECONDS*0.5)
	garden._process(garden.ROOT_GROWTH_SECONDS)
	check(garden.state.seed==garden.level.target and garden.state.root_growth==1 and not garden.state.seed_connected.is_empty(),"Seed takes root on landing even when the pit was fertilized earlier")
	garden.undo_move()
	check(garden.state.fertilized and garden.state.root_growth==0 and garden.state.seed_fall<0 and not garden.state.pupated,"Undo landing restores leaf without losing earlier ground work")
	# Dung as the final condition must start the flower before showing the butterfly.
	garden.state.fertilized=false
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS*2)
	garden._process(garden.SEED_FALL_SECONDS)
	garden._process(garden.ROOT_GROWTH_SECONDS)
	garden.select_layer(2)
	for direction in [Vector2i.LEFT,Vector2i.UP]:
		garden.move_actor(direction)
		garden._process(garden.SLIDE_SECONDS)
	garden.interact(Vector2i(3,2))
	check(garden.state.watered and not garden.state.bloomed and garden.ending_time<0,"Prepared seed waits for final dung delivery")
	garden.state.layer=1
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
	var start := Vector2i(2,2)
	var next := Vector2i(2,1)
	var rock_cell := Vector2i(4,0)
	check(garden.canopy_step_allowed(start,next),"Linked neighbouring leaves can be crossed")
	garden.level.canopy_edges.erase([next,start])
	check(not garden.canopy_step_allowed(start,next),"Neighbouring leaves without a branch cannot be crossed")
	garden.level.canopy_edges.append([next,start])
	check(not garden.canopy_step_allowed(garden.level.seed_anchor,Vector2i(3,0)),"A bare branch supports cargo without extending the leaf path")
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS)
	garden.undo_move()
	check(garden.state.caterpillar==start and garden.state.eaten.is_empty() and garden.state.caterpillar_run.is_empty(),"Undo during a run restores the whole action")
	garden.move_actor(Vector2i.RIGHT)
	garden.advance_canopy_run(garden.CANOPY_STEP_SECONDS*2)
	check(garden.state.caterpillar==Vector2i(4,2) and garden.state.fallen_leaves.has(garden.state.caterpillar),"An unsupported landing leaf falls with the caterpillar")
	check(garden.state.eaten.size()==2 and not garden.state.pupated and garden.state.seed_fall<0,"Falling branches spend no bites and leave the supported seed suspended")
	garden.undo_move()
	run_to_seed(garden)
	garden.state.beetle=rock_cell
	garden._process(garden.LEAF_FALL_SECONDS)
	check(not garden.ground_obstacle(rock_cell),"A falling rock waits if its ground tile is occupied")
	garden.state.layer=1
	garden.move_actor(Vector2i.DOWN)
	garden._process(garden.LEAF_FALL_SECONDS)
	check(garden.ground_obstacle(rock_cell) and not garden.can_move(Vector2i.UP),"The landed rock blocks entry after the beetle clears the tile")
	garden.undo_move()
	garden.undo_move()
	check(garden.state.caterpillar==next and garden.state.fallen_leaves.is_empty() and garden.state.fallen_rocks.is_empty(),"Undo restores the supported branch and cargo")
	garden.state.layer=1
	garden.state.seed=garden.level.target
	garden.state.beetle=garden.level.target+Vector2i.RIGHT
	check(not garden.can_move(Vector2i.LEFT),"The seed blocks its ground cell after landing")
	garden.free()
