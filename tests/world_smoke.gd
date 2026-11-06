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
			if w.state.layer==1 and (next in w.level.obstacles or next==w.state.ball or next==w.state.soil): continue
			if w.state.layer==0 and not w.canopy_step_allowed(at,next): continue
			parents[next]=at
			pending.append(next)
	check(parents.has(target),"Walking route must exist: "+str(target))
	if not parents.has(target): return
	var route: Array[Vector2i]=[]
	var at := target
	while at!=start:
		route.push_front(at)
		at=parents[at]
	for cell in route: w.move_actor(cell-w.actor_cell())

func _initialize() -> void:
	w=load("res://scenes/world.tscn").instantiate()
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
	check(not w.inside(w.state.seed) and w.state.seed_fall<0 and w.state.root_growth==0,"Bean starts suspended in canopy")
	w.state.layer=0
	w.eat_leaf(w.level.target)
	check(w.level.target in w.state.eaten and not w.can_move(Vector2i(1,0)) and w.state.seed_fall<0,"Sun hole blocks walking but does not release attached bean")
	w.eat_leaf(Vector2i(2,0))
	check(w.state.seed_release_age<0 and not w.state.pupated and w.state.fallen_canopy.is_empty(),"Remaining support holds the entire branch and seed")
	var falling_preview: Array=w.preview_canopy_drop(Vector2i(2,2))
	check(falling_preview.size()>3 and w.level.seed_anchor in falling_preview and w.state.caterpillar not in falling_preview,"Last support preview highlights detached cluster and seed, preserving safe perch")
	w.eat_leaf(Vector2i(2,2))
	check(w.state.pupated and w.state.eaten.size()==3 and w.state.seed_release_age==0 and w.state.seed_fall<0 and not w.can_move(Vector2i(-1,0)),"Third bite starts shaking before seed fall and locks pupa")
	check(w.state.fallen_canopy.size()==falling_preview.size(),"Actual falling component matches preview without consuming extra bites")
	w._process(w.CANOPY_SHAKE_SECONDS*0.5)
	check(w.state.seed_fall<0 and not w.canopy_open(w.level.seed_anchor),"Detached branch shakes before falling and admitting sunlight")
	w._process(w.CANOPY_SHAKE_SECONDS*0.5)
	w._process(w.SEED_FALL_SECONDS*0.5)
	check(not w.inside(w.state.seed) and is_equal_approx(w.state.seed_fall,0.5),"Seed falls gradually")
	w._process(w.SEED_FALL_SECONDS*0.5)
	check(w.state.seed==w.level.target and w.state.root_growth==0,"Seed lands without growing until soil arrives")
	w.undo_move()
	check(not w.state.pupated and w.state.eaten.size()==2 and not w.inside(w.state.seed) and w.state.seed_release_age<0 and w.state.fallen_canopy.is_empty(),"Undo restores entire branch, stem, hanging seed and caterpillar")
	w.eat_leaf(Vector2i(2,2))
	w._process(w.CANOPY_SHAKE_SECONDS+w.SEED_FALL_SECONDS)
	w.state.layer=1
	# Load soil onto the trail. A stone at (4,3) makes it follow the bend.
	check(w.state.seed==w.level.target and w.state.root_growth==0 and w.state.seed_connected.is_empty(),"Bean starts in pit without roots before soil arrives")
	w.move_actor(Vector2i(0,-1))
	check(w.state.soil_carried and w.state.soil_crumbled and w.state.soil==Vector2i(1,3),"Ant trail crumbles pushed soil without an instant step")
	# No player input: elapsed time alone carries the soil across all four segments.
	w._process(w.BELT_SECONDS*0.5)
	check(w.state.soil==Vector2i(1,3) and w.state.cargo_motion.has("soil"),"Cargo slides smoothly before changing grid position")
	check(w.reserved_by_cargo(Vector2i(2,3)),"In-flight cargo reserves its landing tile")
	w.state.layer=0
	w.tick_conveyors(w.BELT_SECONDS*3.5)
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
	walk_to(Vector2i(6,2))
	w.move_actor(Vector2i(-1,0))
	w.move_actor(Vector2i(-1,0))
	check(w.state.ball==Vector2i(3,2),"Dung can be pushed towards pit")
	walk_to(Vector2i(3,3))
	w.move_actor(Vector2i(0,-1))
	check(w.state.fertilized and not w.inside(w.state.ball),"Dung over seed deposits nutrients")
	w.undo_move()
	check(not w.state.fertilized and w.state.ball==Vector2i(3,2),"Undo restores consumed dung")
	w.move_actor(Vector2i(0,-1))
	# One worm physically travels all three underground strata.
	for n in [2,3,4]:
		w.state.layer=n
		check(w.state.worm_layer==n,"Worm must arrive through ladder")
		walk_to(Vector2i(2,3))
		var elbow := Vector3i(3,3,n)
		var desired: Array=[1,3] if n in [2,3] else [0,1]
		var spins := 0
		while not (desired[0] in w.state.pipes[elbow].ports and desired[1] in w.state.pipes[elbow].ports) and spins<4:
			w.interact(Vector2i(3,3))
			spins+=1
		check(spins<4,"Elbow can reach intended orientation")
		if n<4:
			walk_to(w.level.shaft)
			w.travel_worm()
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
	w.state.layer=2
	check(not w.can_move(Vector2i(-1,0)),"Shift does not teleport worm")
	# A different turn marker sends cargo off the trail; undo restores the direction.
	w.state.layer=1
	w.state.soil=DEMO_BEND
	w.state.beetle=Vector2i(2,3)
	w.state.soil_carried=true
	w.state.soil_direction=Vector2i(1,0)
	w.state.ant_turns[DEMO_BEND]=3
	w.interact(DEMO_BEND)
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==Vector2i(3,4) and not w.state.soil_carried,"Rotating turn changes cargo landing")
	w.undo_move()
	check(w.state.soil==DEMO_BEND and w.state.soil_carried and w.state.ant_turns[DEMO_BEND]==3,"Undo restores turn and cargo")
	w.state.layer=0
	var count: int=w.state.eaten.size()
	w.eat_leaf(Vector2i(1,1))
	check(w.state.eaten.size()==count,"Caterpillar cannot eat behind its head")
	# A carried ball is also transported without player actions and deposits fertilizer.
	w.state.layer=1
	w.state.seed=w.level.target
	w.state.soil=Vector2i(-9,-9)
	w.state.cargo_motion.clear()
	w.state.soil_carried=false
	w.state.ball=Vector2i(3,2)
	w.state.fertilized=false
	w.load_cargo("ball")
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.fertilized and not w.inside(w.state.ball),"Belt transports dung onto seed")
	# A blocked belt resumes automatically when its obstruction moves away.
	w.state.soil=Vector2i(1,3)
	w.state.beetle=Vector2i(2,3)
	w.load_cargo("soil")
	w.tick_conveyors(2.0)
	check(w.state.soil==Vector2i(1,3),"Belt waits at occupied destination")
	w.state.beetle=Vector2i(2,4)
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.state.soil==Vector2i(2,3),"Belt resumes without another input")
	# Verify the engine's frame loop drives transport with no synthetic player input.
	w.state.layer=1
	w.state.soil=Vector2i(1,4)
	w.state.soil_delivered=false
	w.state.soil_crumbled=false
	w.state.root_growth=0.0
	w.state.ball=Vector2i(5,2)
	w.state.beetle=Vector2i(1,5)
	w.state.soil_carried=false
	w.state.ball_carried=false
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
	check_support_graph()
	print("Five-layer demo: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)

func check_canopy_edge_cases() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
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
	garden.eat_leaf(Vector2i(2,0))
	garden.eat_leaf(Vector2i(2,2))
	check(garden.canopy_supported().has(garden.level.seed_anchor) and garden.state.seed_release_age<0,"Third support keeps branch and bean attached after two cuts")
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
	garden._process(2.5)
	check(garden.state.watered and not garden.state.bloomed and garden.ending_time<0,"Prepared seed waits for final dung delivery")
	garden.state.ball=Vector2i(3,2)
	garden.load_cargo("ball")
	garden.tick_conveyors(garden.BELT_SECONDS)
	garden._process(0)
	check(garden.state.fertilized and garden.state.layer==1 and garden.ending_time==0 and garden.flower_progress()==0,"Final dung delivery starts on ground with unopened flower")
	garden._process(garden.END_BLOOM_DONE)
	check(garden.flower_progress()==1 and garden.state.layer==1,"Dung-triggered bloom fully unfolds before canopy cut")
	garden.free()
	garden=load("res://scenes/world.tscn").instantiate()
	root.add_child(garden)
	garden.set_process(false)
	garden.state.layer=0
	garden.move_actor(Vector2i(-1,0))
	garden.eat_leaf(Vector2i(0,1))
	garden.move_actor(Vector2i(1,0))
	garden.eat_leaf(garden.level.target)
	garden.eat_leaf(Vector2i(2,0))
	garden.eat_leaf(Vector2i(2,2))
	garden._process(2.0)
	check(garden.state.pupated and garden.state.eaten.size()==3 and garden.state.seed_fall<0 and not garden.inside(garden.state.seed),"Wasted bite causes early pupation and rejects a fourth bite")
	garden.undo_move()
	check(not garden.state.pupated and garden.state.eaten.size()==2,"Early pupation can be undone")
	garden.free()

func check_support_graph() -> void:
	var garden=load("res://scenes/world.tscn").instantiate()
	root.add_child(garden)
	garden.set_process(false)
	garden.state.layer=0
	check(not garden.canopy_step_allowed(Vector2i(1,0),Vector2i(2,0)) and garden.canopy_step_allowed(Vector2i(2,1),Vector2i(2,0)),"Movement follows visible branches, not mere cell adjacency")
	# An extra physical support prevents falling even after all three demo stems are cut.
	garden.level.canopy_edges.append([Vector2i(1,0),Vector2i(4,0)])
	for cell in [Vector2i(2,0),Vector2i(3,1),Vector2i(2,2)]: garden.eat_leaf(cell)
	check(garden.state.fallen_canopy.is_empty() and garden.state.seed_release_age<0,"Connectivity, not three preset flags, decides whether the branch falls")
	garden.free()
	garden=load("res://scenes/world.tscn").instantiate()
	root.add_child(garden)
	garden.set_process(false)
	garden.state.layer=0
	# With only one supporting route, one cut drops the entire component.
	garden.level.canopy_edges.erase([Vector2i(2,1),Vector2i(3,1)])
	garden.level.canopy_edges.erase([Vector2i(2,1),Vector2i(2,2)])
	var before: int=garden.state.moves
	var preview: Array=garden.preview_canopy_drop(Vector2i(2,0))
	check(preview.size()>5 and garden.state.moves==before and garden.state.eaten.is_empty(),"Preview is read-only and traverses all unsupported descendants")
	garden.eat_leaf(Vector2i(2,0))
	check(garden.state.eaten.size()==1 and garden.state.fallen_canopy.size()==preview.size() and not garden.state.pupated,"Falling many leaves consumes only the one actual bite")
	garden._process(garden.CANOPY_SHAKE_SECONDS+garden.CANOPY_FALL_SECONDS)
	check(garden.state.seed==garden.level.target and garden.canopy_open(garden.level.target),"A detached unbitten stem opens sunlight and releases its seed")
	garden.undo_move()
	check(garden.state.fallen_canopy.is_empty() and garden.state.seed_release_age<0 and garden.state.eaten.is_empty(),"Undo restores the entire detached component")
	garden.state.caterpillar=Vector2i(3,0)
	garden.state.facing=Vector2i(-1,0)
	check(garden.state.caterpillar in garden.preview_canopy_drop(Vector2i(2,0)),"Preview detects cutting away the caterpillar's own support")
	garden.eat_leaf(Vector2i(2,0))
	check(garden.state.canopy_stranded and not garden.can_move(Vector2i(1,0)),"Unsupported caterpillar cannot walk on floating leaves")
	garden.undo_move()
	check(not garden.state.canopy_stranded and garden.canopy_present(garden.state.caterpillar),"Undo recovers lost footing")
	garden.free()
