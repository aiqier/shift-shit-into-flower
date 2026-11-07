extends SceneTree
const DEMO_BEND := Vector2i(3,3)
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
			if w.state.layer==1 and (w.surface_blocks_beetle(next) or next in w.level.obstacles or next==w.state.ball or next==w.state.soil): continue
			if w.state.layer==0 and not w.canopy_step_allowed(at,next): continue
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
	for n in range(5):
		for x in range(8):
			for y in range(8):
				var cell := Vector2i(x,y)
				check(w.cell_at(w.iso(Vector2(cell),n),n)==cell,"Five-layer grid picking")
	var shift := InputEventKey.new()
	shift.keycode=KEY_SHIFT
	shift.pressed=true
	for i in range(5): w._unhandled_input(shift)
	check(w.state.layer==1 and w.state.moves==0,"Shift wraps five layers without advancing time")
	w.advance_view(w.SHIFT_SECONDS)
	var before_shift: Vector2=w.origin(4)
	w._unhandled_input(shift)
	check(w.state.layer==2 and w.view_progress==0 and w.origin(4).is_equal_approx(before_shift),"Shift begins at previous layer positions")
	w.advance_view(w.SHIFT_SECONDS*0.5)
	check(w.view_progress>0 and w.view_progress<1 and not w.origin(4).is_equal_approx(before_shift) and not w.origin(4).is_equal_approx(w.target_origin(4)),"Shift interpolates layer positions over time")
	var midway: Vector2=w.origin(4)
	w._unhandled_input(shift)
	check(w.origin(4).is_equal_approx(midway),"Rapid Shift retargeting preserves visual continuity")
	w.change_view(1,false)
	w.advance_view(w.SHIFT_SECONDS)
	check(w.state.layer==1 and w.view_progress==1 and w.origin(4).is_equal_approx(w.target_origin(4)),"Shift finishes at target layer")
	check(not w.inside(w.state.seed) and w.state.seed_fall<0 and w.state.root_growth==0,"Bean starts on a canopy leaf")
	check(w.ground_receives_light(Vector2i.ZERO) and not w.ground_receives_light(w.level.target),"Only tiles under intact leaves are shaded before any bite")
	w.state.layer=0
	prepare_seed_bite(w)
	check(w.state.eaten.size()==2 and not w.state.pupated and w.state.seed_fall<0,"Two ordinary leaves feed the caterpillar without releasing the seed")
	var bite_click := InputEventMouseButton.new()
	bite_click.position=w.iso(Vector2(w.level.seed_anchor),0)
	bite_click.button_index=MOUSE_BUTTON_RIGHT
	bite_click.pressed=true
	w._unhandled_input(bite_click)
	check(w.state.facing==Vector2i.LEFT and w.state.bite_age==0,"Right-clicking the leaf behind the caterpillar turns it and starts the bite")
	check(w.state.pupated and w.state.eaten.size()==3 and w.state.seed_fall==0,"Eating the supporting leaf releases the seed and fills the caterpillar")
	check(w.canopy_open(w.level.target) and not w.canopy_present(w.level.target),"The eaten leaf opens a light gap and removes its landing surface")
	check(w.ground_receives_light(w.level.target),"Direct sunlight lands below the opening")
	w.level.sunlight_offset=Vector2i.RIGHT
	check(w.ground_receives_light(w.level.target+Vector2i.RIGHT) and not w.ground_receives_light(w.level.target),"Slanted sunlight reaches the projected cell instead")
	w.level.sunlight_offset=Vector2i.ZERO
	w._process(w.SEED_FALL_SECONDS*0.5)
	check(not w.inside(w.state.seed) and is_equal_approx(w.state.seed_fall,0.5),"Seed falls gradually in the same column")
	w._process(w.SEED_FALL_SECONDS*0.5)
	check(w.state.seed==w.level.target and w.state.root_growth==0,"Seed lands without growing until soil arrives")
	w.undo_move()
	check(not w.state.pupated and w.state.eaten.size()==2 and not w.inside(w.state.seed) and w.state.seed_fall<0 and w.canopy_present(w.level.seed_anchor),"Undo restores the supporting leaf and seed")
	check(w.state.facing==Vector2i.RIGHT,"Undo also restores the prior facing")
	w.eat_leaf(w.level.seed_anchor)
	w._process(w.SEED_FALL_SECONDS)
	w.state.layer=1
	walk_to(Vector2i(0,4))
	w.move_actor(Vector2i.RIGHT)
	check(w.state.soil==Vector2i(2,4) and w.state.soil_pushed,"The soil tablet tips over on the first push")
	check(not w.can_move(Vector2i.RIGHT),"A tipped tablet cannot be pushed again")
	w.undo_move()
	check(w.state.soil==Vector2i(1,4) and not w.state.soil_pushed,"Undo restores an upright, pushable tablet")
	walk_to(Vector2i(1,5))
	# Load soil onto the trail. A stone at (4,3) makes it follow the bend.
	check(w.state.seed==w.level.target and w.state.root_growth==0 and w.state.seed_connected.is_empty(),"Bean starts in pit without roots before soil arrives")
	w.move_actor(Vector2i(0,-1))
	check(w.state.soil_carried and w.state.soil_crumbled and w.state.soil==Vector2i(1,3),"Ant trail crumbles pushed soil without an instant step")
	check(not w.can_move(Vector2i.UP),"The beetle cannot enter the ant trail after pushing soil onto it")
	# No player input: elapsed time alone carries the soil across all four segments.
	w._process(w.BELT_SECONDS*0.5)
	check(w.state.soil==Vector2i(1,3) and w.state.cargo_motion.has("soil"),"Cargo slides smoothly before changing grid position")
	check(w.reserved_by_cargo(Vector2i(2,3)),"In-flight cargo reserves its landing tile")
	w.state.layer=0
	w.tick_conveyors(w.BELT_SECONDS*1.5)
	check(w.state.soil==DEMO_BEND and w.state.soil+Vector2i.RIGHT in w.level.obstacles,"Soil reaches the first bend with a stone ahead")
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==Vector2i(3,2) and w.state.soil_direction==Vector2i.UP,"The stone redirects soil to the second bend")
	check(w.ant_direction(w.state.soil)==Vector2i.LEFT and w.level.target not in w.ant_track(),"Ants turn toward the north exit while soil continues straight into the pit")
	w.tick_conveyors(w.BELT_SECONDS)
	w.state.layer=1
	check(w.state.soil_delivered and not w.inside(w.state.soil) and not w.state.soil_carried and w.state.seed==w.level.target,"Ants turn and scatter soil onto stationary bean")
	check(w.state.root_growth==0 and w.state.soil_scatter_age==0 and w.state.seed_connected.is_empty(),"Arrival starts scattering before root connection")
	w._process(0.625)
	check(is_equal_approx(w.state.root_growth,0.5) and w.state.seed_connected.is_empty(),"Roots grow gradually before reaching underground network")
	w._process(0.625)
	check(w.state.root_growth==1 and w.state.soil_scatter_age==1,"Scattering and root growth finish")
	w.undo_move()
	check(w.state.soil==Vector2i(1,4) and not w.state.soil_crumbled and not w.state.soil_delivered and w.state.root_growth==0 and w.state.seed_connected.is_empty(),"Undo restores soil block and ungrown bean")
	w.move_actor(Vector2i(0,-1))
	w.tick_conveyors(w.BELT_SECONDS*4)
	w._process(1.25)
	check(not w.state.watered and not w.state.seed_connected.is_empty(),"Seed-side roots connect and pulse before receiving water")
	w.belt_clock=0.65
	check(w.seed_root_pulse(Vector3i(3,1,2))>0 and w.seed_root_pulse(Vector3i(1,3,4))==0,"Only seed-connected roots pulse; isolated wet roots do not")
	# Solve the core push puzzle using legal walking and pushing only.
	walk_to(Vector2i(5,4))
	w.move_actor(Vector2i(-1,0))
	check(not w.state.ball_rolled and w.state.ball_push.shaping,"The first push starts by shaping the heap")
	w._process(w.DUNG_SHAPE_SECONDS+w.DUNG_PUSH_SECONDS)
	check(w.state.ball==Vector2i(3,4),"Dung can be pushed along the beetle's side of the trail")
	check(w.state.ball_rolled and not is_zero_approx(w.state.ball_spin),"The shaped ball rolls to the next tile")
	walk_to(Vector2i(3,5))
	check(not w.can_move(Vector2i.UP),"The dung ball cannot be pushed onto the ant trail")
	walk_to(Vector2i(2,4))
	for i in range(2):
		w.move_actor(Vector2i.RIGHT)
		w._process(w.DUNG_PUSH_SECONDS)
	walk_to(Vector2i(5,5))
	for i in range(3):
		w.move_actor(Vector2i.UP)
		w._process(w.DUNG_PUSH_SECONDS)
	walk_to(Vector2i(6,1))
	w.move_actor(Vector2i.LEFT)
	w._process(w.DUNG_PUSH_SECONDS)
	w.move_actor(Vector2i.LEFT)
	w._process(w.DUNG_PUSH_SECONDS)
	check(w.state.dung_delivery_age==0 and not w.state.fertilized,"Delivery animates before applying fertilizer")
	w._process(w.DUNG_DELIVERY_SECONDS)
	check(w.state.fertilized and not w.inside(w.state.ball),"The beetle pushes dung directly onto the seed")
	w.undo_move()
	check(not w.state.fertilized and w.state.ball==Vector2i(4,1),"Undo restores consumed dung")
	w.move_actor(Vector2i.LEFT)
	w._process(w.DUNG_PUSH_SECONDS)
	w._process(w.DUNG_DELIVERY_SECONDS)
	# Selecting a shaft layer moves the worm, including direct jumps.
	w.change_view(2,false)
	var entry: Vector2i=w.level.sliding_lift_entry()
	walk_to(entry)
	var before_lift: Dictionary=w.state.pipes.duplicate(true)
	w.move_actor(w.level.shaft-entry)
	check(w.state.worm==w.level.shaft and not w.level.root_region.has_point(w.state.worm),"The lift is a separate space beside the sliding board")
	check(w.state.pipes==before_lift,"Entering the lift leaves the sliding board unchanged")
	var direct_layer := InputEventKey.new()
	direct_layer.keycode=KEY_5
	direct_layer.pressed=true
	w._unhandled_input(direct_layer)
	check(w.state.worm_layer==4 and w.state.layer==4,"Number key takes the lift directly to the selected layer")
	w.undo_move()
	check(w.state.worm_layer==2 and w.state.layer==2,"Undo restores worm and view before the lift ride")
	w.select_layer(1)
	check(w.state.worm_layer==2,"Surface selection leaves the worm underground")
	w.select_layer(2)
	# One worm physically travels all three underground strata.
	for n in [2,3,4]:
		check(w.state.layer==n and w.state.worm_layer==n,"Worm must arrive through the lift")
		if n==4:
			var entry_key := Vector3i(entry.x,entry.y,4)
			var east_key := Vector3i(3,2,4)
			var before_exit: Dictionary=w.state.pipes.duplicate(true)
			w.move_actor(entry-w.level.shaft)
			check(w.state.worm==entry and w.state.pipes==before_exit,"The worm exits into the board's existing empty space")
			var before_slide: Dictionary=w.state.capture()
			w.move_actor(Vector2i.RIGHT)
			check(w.state.worm==Vector2i(3,2) and not w.state.pipes.has(east_key),"The worm enters the hole left by the moving root block")
			check(w.state.pipes[entry_key]==before_slide.pipes[east_key],"The moved root block fills the previous hole")
			w.undo_move()
			check(w.state.capture()==before_slide and w.slide_age==1.0,"Undo restores the hole and block layout")
			for direction in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
				w.move_actor(direction)
				w._process(w.SLIDE_SECONDS)
			check(w.state.worm==entry and not w.state.watered,"Sliding puts the root pieces in place but leaves one turned away")
			w.interact(Vector2i(2,3))
			continue
		walk_to(Vector2i(2,3))
		var elbow := Vector3i(3,3,n)
		var desired: Array=[1,3]
		var spins := 0
		while not (desired[0] in w.state.pipes[elbow].ports and desired[1] in w.state.pipes[elbow].ports) and spins<4:
			w.interact(Vector2i(3,3))
			spins+=1
		check(spins<4,"Elbow can reach intended orientation")
		if n<4:
			walk_to(w.level.shaft)
			if n==2:
				w._unhandled_input(shift)
			else:
				var layer_click := InputEventMouseButton.new()
				layer_click.position=Vector2(24+4*w.layer_button_width()+10,60)
				layer_click.button_index=MOUSE_BUTTON_LEFT
				layer_click.pressed=true
				w._unhandled_input(layer_click)
	check(w.state.watered and w.state.bloomed,"Three connected pipe layers + all conditions produce flower")
	check(w.state.seed_connected.has(Vector3i(1,3,4)) and w.state.wet.has(Vector3i(3,1,2)),"Joined network has both water colour and seed pulse")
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
	check(not w.state.watered and not w.state.bloomed and w.ending_time<0 and not w.level_complete and w.state.layer==4,"Undo exits finale and restores the unsolved water connection")
	check(not w.state.seed_connected.has(Vector3i(1,3,4)) and w.state.seed_connected.has(Vector3i(3,1,2)),"Undo separates the two feedback regions")
	# Non-adjacent elbows and inactive worm layers cannot be manipulated.
	w.state.worm=Vector2i(7,7)
	var before: Array=w.state.pipes[Vector3i(3,3,4)].ports.duplicate()
	w.interact(Vector2i(3,3))
	check(w.state.pipes[Vector3i(3,3,4)].ports==before,"Remote pipe rotation rejected")
	w.select_layer(2)
	check(w.state.worm_layer==4 and not w.can_move(Vector2i(-1,0)),"Selecting a layer away from the lift only changes the view")
	# A different turn marker sends cargo off the trail; undo restores the direction.
	w.state.layer=1
	w.state.soil=DEMO_BEND
	w.state.beetle=Vector2i(3,4)
	w.state.soil_carried=true
	w.state.soil_direction=Vector2i(1,0)
	w.state.ant_turns[DEMO_BEND]=3
	w.interact(DEMO_BEND)
	w.state.beetle=Vector2i(2,4)
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==Vector2i(3,4) and not w.state.soil_carried,"Rotating turn changes cargo landing")
	w.undo_move()
	check(w.state.soil==DEMO_BEND and w.state.soil_carried and w.state.ant_turns[DEMO_BEND]==3,"Undo restores turn and cargo")
	w.state.layer=0
	var count: int=w.state.eaten.size()
	w.eat_leaf(Vector2i(1,1))
	check(w.state.eaten.size()==count,"A pupa cannot eat additional leaves")
	# Soil waits if the beetle is on its off-trail landing tile.
	w.state.layer=1
	w.state.seed=w.level.target
	w.state.soil=DEMO_BEND
	w.state.beetle=Vector2i(3,4)
	w.state.ant_turns[DEMO_BEND]=2
	w.load_soil_cargo()
	w.tick_conveyors(2.0)
	check(w.state.soil==DEMO_BEND,"Belt waits at occupied destination")
	w.state.beetle=Vector2i(2,4)
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==Vector2i(3,4),"Belt resumes without another input")
	w.state.ant_turns[DEMO_BEND]=1
	# Verify the engine's frame loop drives transport with no synthetic player input.
	w.state.layer=1
	w.state.soil=Vector2i(1,4)
	w.state.soil_delivered=false
	w.state.soil_crumbled=false
	w.state.soil_pushed=false
	w.state.root_growth=0.0
	w.state.ball=w.level.initial_state.ball
	w.state.beetle=Vector2i(1,5)
	w.state.soil_carried=false
	w.state.cargo_motion.clear()
	w.history.clear()
	w.move_actor(Vector2i(0,-1))
	await create_timer(0.14).timeout
	check(w.state.cargo_motion.has("soil") and w.state.cargo_motion["soil"].elapsed>0,"Engine frames advance belt without input")
	w.undo_move()
	check(w.state.soil==Vector2i(1,4) and not w.state.soil_carried,"Undo restores pre-loading state")
	await create_timer(0.5).timeout
	check(w.state.soil==Vector2i(1,4),"Undone cargo does not keep sliding")
	check_canopy_edge_cases()
	check_leaf_paths()
	print("Five-layer demo: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func prepare_seed_bite(garden) -> void:
	garden.eat_leaf(Vector2i(2,0))
	garden.move_actor(Vector2i.DOWN)
	garden.move_actor(Vector2i.RIGHT)
	garden.move_actor(Vector2i.RIGHT)
	garden.move_actor(Vector2i.UP)
	garden.eat_leaf(Vector2i(5,1))

func check_canopy_edge_cases() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
	garden.level=load("res://levels/demo.tres")
	root.add_child(garden)
	garden.set_process(false)
	# Ground work can precede the canopy puzzle without losing soil or nutrients.
	garden.move_actor(Vector2i(0,-1))
	garden.tick_conveyors(garden.BELT_SECONDS*4)
	garden.state.ball=garden.level.target
	garden.deposit_dung()
	garden._process(2.0)
	check(garden.state.soil_delivered and garden.state.fertilized and garden.state.root_growth==0 and garden.state.seed_connected.is_empty(),"Soil and dung wait for suspended seed; no premature roots")
	garden.state.layer=0
	prepare_seed_bite(garden)
	check(garden.canopy_present(garden.level.seed_anchor) and garden.state.seed_fall<0,"Seed stays on its own leaf after two other bites")
	garden.eat_leaf(garden.level.target)
	garden._process(garden.SEED_FALL_SECONDS*0.5)
	check(garden.state.root_growth==0,"Falling seed cannot grow roots")
	garden._process(2.0)
	check(garden.state.seed==garden.level.target and garden.state.root_growth==1 and not garden.state.seed_connected.is_empty(),"Seed landing activates soil prepared earlier")
	garden.undo_move()
	check(garden.state.soil_delivered and garden.state.fertilized and garden.state.root_growth==0 and garden.state.seed_fall<0 and not garden.state.pupated,"Undo landing restores leaf without losing earlier ground work")
	# Dung as the final condition must start the flower before showing the butterfly.
	garden.state.fertilized=false
	garden.eat_leaf(garden.level.target)
	garden.state.pipes[Vector3i(3,3,2)].ports=[1,3]
	garden.state.pipes[Vector3i(3,3,3)].ports=[1,3]
	garden.state.pipes[Vector3i(3,3,4)].ports=[0,1]
	garden.state.pipes[Vector3i(2,3,4)].ports=[0,3]
	garden._process(2.5)
	check(garden.state.watered and not garden.state.bloomed and garden.ending_time<0,"Prepared seed waits for final dung delivery")
	garden.state.layer=1
	garden.state.beetle=Vector2i(5,1)
	garden.state.ball=Vector2i(4,1)
	garden.move_actor(Vector2i.LEFT)
	garden.advance_ball_push(garden.DUNG_SHAPE_SECONDS+garden.DUNG_PUSH_SECONDS)
	garden._process(garden.DUNG_DELIVERY_SECONDS)
	check(garden.state.fertilized and garden.state.layer==1 and garden.ending_time==0 and garden.flower_progress()==0,"Final dung delivery starts on ground with unopened flower")
	garden._process(garden.END_BLOOM_DONE)
	check(garden.flower_progress()==1 and garden.state.layer==1,"Dung-triggered bloom fully unfolds before canopy cut")
	garden.free()
	garden=load("res://scenes/world.tscn").instantiate()
	garden.level=load("res://levels/demo.tres")
	root.add_child(garden)
	garden.set_process(false)
	garden.state.layer=0
	prepare_seed_bite(garden)
	garden.eat_leaf(Vector2i(4,2))
	garden.eat_leaf(garden.level.seed_anchor)
	garden._process(2.0)
	check(garden.state.pupated and garden.state.eaten.size()==3 and garden.state.seed_fall<0 and not garden.inside(garden.state.seed),"Eating three ordinary leaves causes pupation and leaves the seed in place")
	garden.undo_move()
	check(not garden.state.pupated and garden.state.eaten.size()==2,"Early pupation can be undone")
	garden.free()

func check_leaf_paths() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
	garden.level=load("res://levels/demo.tres")
	root.add_child(garden)
	garden.set_process(false)
	garden.state.layer=0
	var start := Vector2i(2,1)
	var seed_leaf := Vector2i(3,1)
	check(garden.canopy_present(seed_leaf) and not garden.canopy_step_allowed(start,seed_leaf),"The seed blocks its canopy leaf")
	check(garden.canopy_step_allowed(start,Vector2i(2,2)),"The connected detour leaf is walkable")
	garden.eat_leaf(seed_leaf)
	check(garden.state.seed_fall==0 and not garden.canopy_step_allowed(start,seed_leaf),"Eating the bridge leaf releases the seed and cuts off crossing")
	check(garden.canopy_present(Vector2i(4,1)),"The right leaves stay while their detour branch still connects to a fixed branch")
	garden.move_actor(Vector2i.DOWN)
	garden.move_actor(Vector2i.RIGHT)
	garden.eat_leaf(Vector2i(4,2))
	check(garden.state.fallen_leaves.has(Vector2i(4,1)) and garden.state.fallen_leaves.has(Vector2i(5,1)),"The disconnected right cluster falls together")
	check(garden.state.eaten.size()==2 and garden.canopy_present(garden.state.caterpillar),"Falling leaves cost no bites and the anchored side stays put")
	garden._process(garden.LEAF_FALL_SECONDS)
	check(garden.canopy_open(Vector2i(4,1)),"A fallen leaf leaves an opening for sunlight")
	garden.undo_move()
	check(garden.state.fallen_leaves.is_empty() and garden.canopy_present(Vector2i(4,1)),"Undo restores the right cluster and its connection")
	garden.undo_move()
	garden.undo_move()
	garden.undo_move()
	check(garden.canopy_present(seed_leaf) and garden.state.seed_fall<0 and not garden.canopy_step_allowed(start,seed_leaf),"Undo restores the leaf with the seed on it")
	garden.level.canopy_edges.erase([start,Vector2i(2,2)])
	check(not garden.canopy_step_allowed(start,Vector2i(2,2)),"Adjacent leaves need a branch for walking")
	garden.state.layer=1
	garden.state.seed=garden.level.target
	garden.state.beetle=garden.level.target+Vector2i.RIGHT
	check(not garden.can_move(Vector2i.LEFT),"The seed blocks its ground cell after landing")
	garden.free()
