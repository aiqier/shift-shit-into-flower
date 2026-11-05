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
			if w.layer==1 and (next in w.BAFFLES or next==w.ball or next==w.seed): continue
			if w.layer==0 and next in w.eaten: continue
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
			w.layer=n
			w.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://preview-layer-%d.png" % (n+1))
			if n==1: root.get_texture().get_image().save_png("res://preview.png")
		w.layer=1
	for n in range(5):
		for x in range(8):
			for y in range(8):
				var cell := Vector2i(x,y)
				check(w.cell_at(w.iso(Vector2(cell),n),n)==cell,"Five-layer grid picking")
	var shift := InputEventKey.new()
	shift.keycode=KEY_SHIFT
	shift.pressed=true
	for i in range(5): w._unhandled_input(shift)
	check(w.layer==1 and w.moves==0,"Shift wraps five layers without advancing time")
	# Load upright seed onto the trail. A stone at (4,3) makes it follow the bend.
	w.move_actor(Vector2i(0,-1))
	check(w.carried and w.seed==Vector2i(1,3),"Ant trail accepts pushed seed without an instant step")
	# No player input: elapsed time alone carries the seed across all four segments.
	w._process(w.BELT_SECONDS*0.5)
	check(w.seed==Vector2i(1,3) and w.cargo_motion.has("seed"),"Cargo slides smoothly before changing grid position")
	check(w.reserved_by_cargo(Vector2i(2,3)),"In-flight cargo reserves its landing tile")
	w.layer=0
	w._process(w.BELT_SECONDS*3.5)
	w.layer=1
	check(w.seed==w.PIT and not w.carried,"Ants turn and deliver seed to pit")
	# Solve the core push puzzle using legal walking and pushing only.
	walk_to(Vector2i(6,2))
	w.move_actor(Vector2i(-1,0))
	w.move_actor(Vector2i(-1,0))
	check(w.ball==Vector2i(3,2),"Dung can be pushed towards pit")
	walk_to(Vector2i(3,3))
	w.move_actor(Vector2i(0,-1))
	check(w.fertilized and not w.inside(w.ball),"Dung over seed deposits nutrients")
	w.undo_move()
	check(not w.fertilized and w.ball==Vector2i(3,2),"Undo restores consumed dung")
	w.move_actor(Vector2i(0,-1))
	# Caterpillar eats ahead, cannot enter the hole, and pupates after 3 leaves.
	w.layer=0
	w.eat_leaf(w.PIT)
	check(w.PIT in w.eaten and not w.can_move(Vector2i(1,0)),"Leaf hole illuminates pit and blocks movement")
	w.eat_leaf(Vector2i(2,0))
	w.eat_leaf(Vector2i(2,2))
	check(w.pupated and not w.can_move(Vector2i(-1,0)),"Eating cap locks pupa")
	w.undo_move()
	check(not w.pupated and w.eaten.size()==2,"Undo restores caterpillar from pupa")
	# One worm physically travels all three underground strata.
	for n in [2,3,4]:
		w.layer=n
		check(w.worm_layer==n,"Worm must arrive through ladder")
		walk_to(Vector2i(2,3))
		var elbow := Vector3i(3,3,n)
		var desired: Array=[1,3] if n in [2,3] else [0,1]
		var spins := 0
		while not (desired[0] in w.pipes[elbow].ports and desired[1] in w.pipes[elbow].ports) and spins<4:
			w.interact(Vector2i(3,3))
			spins+=1
		check(spins<4,"Elbow can reach intended orientation")
		if n<4:
			walk_to(w.SHAFT)
			w.travel_worm()
	check(w.watered and w.bloomed,"Three connected pipe layers + all conditions produce flower")
	if "--capture" in OS.get_cmdline_user_args():
		w.layer=1
		w.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://preview-bloom.png")
	w.undo_move()
	check(not w.watered and not w.bloomed,"Undo disconnects water and flower")
	# Non-adjacent elbows and inactive worm layers cannot be manipulated.
	w.worm=Vector2i(7,7)
	var before: Array=w.pipes[Vector3i(3,3,4)].ports.duplicate()
	w.interact(Vector2i(3,3))
	check(w.pipes[Vector3i(3,3,4)].ports==before,"Remote pipe rotation rejected")
	w.layer=2
	check(not w.can_move(Vector2i(-1,0)),"Shift does not teleport worm")
	# A different turn marker sends cargo off the trail; undo restores the direction.
	w.layer=1
	w.seed=w.BEND
	w.beetle=Vector2i(2,3)
	w.carried=true
	w.seed_direction=Vector2i(1,0)
	w.turn=3
	w.interact(w.BEND)
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.seed==Vector2i(3,4) and not w.carried,"Rotating turn changes cargo landing")
	w.undo_move()
	check(w.seed==w.BEND and w.carried and w.turn==3,"Undo restores turn and cargo")
	w.layer=0
	var count: int=w.eaten.size()
	w.eat_leaf(Vector2i(1,1))
	check(w.eaten.size()==count,"Caterpillar cannot eat behind its head")
	# A carried ball is also transported without player actions and deposits fertilizer.
	w.layer=1
	w.seed=w.PIT
	w.carried=false
	w.ball=Vector2i(3,2)
	w.fertilized=false
	w.load_cargo("ball")
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.fertilized and not w.inside(w.ball),"Belt transports dung onto seed")
	# A blocked belt resumes automatically when its obstruction moves away.
	w.seed=Vector2i(1,3)
	w.beetle=Vector2i(2,3)
	w.load_cargo("seed")
	w.tick_conveyors(2.0)
	check(w.seed==Vector2i(1,3),"Belt waits at occupied destination")
	w.beetle=Vector2i(2,4)
	w.tick_conveyors(w.BELT_SECONDS)
	check(w.seed==Vector2i(2,3),"Belt resumes without another input")
	# Verify the engine's frame loop drives transport with no synthetic player input.
	w.layer=1
	w.seed=Vector2i(1,4)
	w.ball=Vector2i(5,2)
	w.beetle=Vector2i(1,5)
	w.carried=false
	w.ball_carried=false
	w.cargo_motion.clear()
	w.history.clear()
	w.move_actor(Vector2i(0,-1))
	await create_timer(0.14).timeout
	check(w.cargo_motion.has("seed") and w.cargo_motion["seed"].elapsed>0,"Engine frames advance belt without input")
	w.undo_move()
	check(w.seed==Vector2i(1,4) and not w.carried,"Undo restores pre-loading state")
	await create_timer(0.5).timeout
	check(w.seed==Vector2i(1,4),"Undone cargo does not keep sliding")
	print("Five-layer demo: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
