extends "res://tests/shift_hands.gd"
const Motion=preload("res://scripts/b1_worm_motion.gd")
func signature(body: Array,pipes: Dictionary) -> String:
	var sorted_body: Array=body.duplicate()
	sorted_body.sort_custom(func(a,b):return a.y<b.y or (a.y==b.y and a.x<b.x))
	var key := str(sorted_body)
	for y in range(2,6):
		for x in range(2,6):
			var tile: Dictionary=pipes.get(Vector3i(x,y,2),{})
			key+="|"+str(tile.get("ports",[-1]))+str(tile.get("group",""))
	return key
func solve(lock_long: bool) -> Dictionary:
	var q: Array=[{"body":world.state.worm_cells.duplicate(),"pipes":world.state.pipes.duplicate(true),"path":""}]
	var seen: Dictionary={signature(q[0].body,q[0].pipes):true}
	var index := 0
	while index<q.size():
		var s: Dictionary=q[index]
		index+=1
		if tutorial_water(s.pipes): return {"status":"solved","path":s.path,"expanded":index}
		for i in range(4):
			var plan: Dictionary=Motion.plan(world.level.root_region,s.pipes,2,s.body,Motion.adjacent(s.body),world.DIRECTIONS[i])
			if plan.is_empty(): continue
			var moves_long := false
			var staged: Dictionary={}
			for t in plan.moves:
				var tile: Dictionary=s.pipes[Vector3i(t.from.x,t.from.y,2)]
				if tile.get("group","")=="long_root": moves_long=true
				staged[Vector3i(t.to.x,t.to.y,2)]=tile
			if lock_long and moves_long: continue
			var pipes: Dictionary=s.pipes.duplicate(true)
			for t in plan.moves: pipes.erase(Vector3i(t.from.x,t.from.y,2))
			for key in staged: pipes[key]=staged[key]
			var key := signature(plan.worm_cells,pipes)
			if seen.has(key): continue
			seen[key]=true
			q.append({"body":plan.worm_cells,"pipes":pipes,"path":s.path+"QEAD"[i]})
	return {"status":"unsolvable","expanded":index}
func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.load_level(load("res://levels/shift_life_together.tres"))
	world.select_layer(2)
	world.advance_view(world.SHIFT_SECONDS)
	var initial: Dictionary=world.state.capture()
	check(world.level.validate().is_empty(),"4x4 long-root board validates")
	var best := solve(false)
	var locked := solve(true)
	print("Long worm BFS ",best,"; locked long root ",locked)
	check(best.status=="solved" and best.path=="EEQQEQ","Independent Godot BFS certifies the six-input shortest route")
	check(locked.status=="unsolvable","Exhaustive search proves the long root cannot be bypassed")
	var long_seen := false
	for key in best.path:
		var direction: Vector2i=world.DIRECTIONS["QEAD".find(key)]
		var before: Dictionary=world.state.capture()
		var plan: Dictionary=world.two_cell_worm_plan(direction)
		var members: Array=[]
		for t in plan.moves:
			if world.state.pipes[Vector3i(t.from.x,t.from.y,2)].get("group","")=="long_root": members.append(t)
		if not members.is_empty():
			long_seen=true
			check(members.size()==2 and world.state.worm_joined,"Only the joined worm moves both rigid cells together")
			check(members[0].to-members[0].from==members[1].to-members[1].from,"The long root translates without rotation")
		world.move_actor(direction)
		world._process(1.0)
		world.undo_move()
		world.advance_view(world.SHIFT_SECONDS)
		check(world.state.pipes==before.pipes and world.state.worm_cells==before.worm_cells and world.state.worm_rejoined==before.worm_rejoined,"Undo atomically restores body, rigid root and bandage")
		world.move_actor(direction)
		world._process(1.0)
	check(long_seen and world.state.wet.has(world.level.root_outlet),"Six-input replay moves the long root and reaches the A6 outlet")
	world.reset_garden()
	check(world.state.pipes==initial.pipes and world.state.worm_cells==initial.worm_cells and not world.state.worm_rejoined,"Restart restores the intact unbandaged worm and rigid piece")
	var imported=preload("res://scripts/editor/level_import.gd").underground(world.level)
	var rebuilt=preload("res://scripts/editor/b1_test_layout.gd").build(imported)
	check(rebuilt.errors.is_empty(),"Editor round-trip validates the long-root layout")
	if rebuilt.errors.is_empty():
		check(rebuilt.level.root_region==world.level.root_region and rebuilt.level.initial_state.worm_cells==world.level.initial_state.worm_cells,"Editor preserves 4x4 bounds and both body cells")
		for key in world.level.initial_pipes:
			var tile: Dictionary=rebuilt.level.initial_pipes.get(key,{})
			var original: Dictionary=world.level.initial_pipes[key]
			check(tile.get("ports",[])==original.ports and tile.get("group","")==original.get("group","") and tile.get("fixed",false)==original.get("fixed",false),"Editor preserves rigid group, fixed status and interfaces")
	print("B1 long worm: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
