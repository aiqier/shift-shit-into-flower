extends "res://tests/shift_track.gd"

const CHALLENGE = preload("res://levels/shift_place_resin.tres")
const SOLUTION = "DEEQEDDDADEEEQQQQEEDDDDAAAAQADDQAADDEEEEE"

func replay(route: String) -> void:
	for key in route:
		step(world.DIRECTIONS["QEAD".find(key)])
		if world.state.dung_delivery_age<0: world._process(world.SLIDE_SECONDS)

func _initialize() -> void:
	world=load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	check(CHALLENGE.validate().is_empty(),"1.3 has a valid surface-only layout")
	check(world.load_level(CHALLENGE),"Load 1.3")
	world.chapter_visible=false
	world._process(0.0)
	var initial: Dictionary=world.state.capture()
	replay("DEEE")
	check(world.state.rival_failed,"Pushing straight ahead exposes dung to the side sentry")
	world.undo_move()
	check(not world.state.rival_failed and world.state.ball==Vector2i(1,4),"Undo returns to the last safe turn before theft")
	world.reset_garden()
	world._process(0.0)
	check(world.state.capture()==initial,"Restart restores every guard and resin patch")
	replay(SOLUTION)
	check(world.state.moves==41 and world.state.dung_delivery_age==0,"The full route delivers dung across the board in 41 moves")
	check(world.state.rivals[0].trapped and world.state.rivals[1].trapped and not world.state.rivals[2].trapped,"The route lures both gatekeepers and avoids the side sentry")
	check(world.state.cleared_resin==[Vector2i(4,4),Vector2i(6,4)],"The route clears the two walking passages with dung")
	check(world.has_resin(Vector2i(3,3)) and world.has_resin(Vector2i(5,2)),"The lure patches remain intact under the trapped guards")
	world._process(world.DUNG_DELIVERY_SECONDS)
	world._process(world.GROUND_END_FINISH)
	check(world.state.bloomed and world.level_complete,"1.3 completes with a bloom")
	world._process(world.NEXT_LEVEL_SECONDS)
	check(world.level.id==CHALLENGE.id,"Automatic advance lets the clear cue finish")
	world._process(world.clear_music.stream.get_length())
	check(world.level.id=="shift_track_passage" and world.chapter_visible,"1.3 automatically leads to the Shift Track title")
	print("Shift Place 1.3: ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
