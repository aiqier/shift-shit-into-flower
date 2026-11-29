extends Node2D
## Shared board view and controls. Level resources own layouts; GameState owns simulation data.
signal pause_requested
signal home_requested
signal level_cleared(index: int)

const HEAD := preload("res://art/sky_components/caterpillar_head_se_sheet.png")
const LIGHT_BODY := preload("res://art/sky_components/caterpillar_body_light_sheet.png")
const DARK_BODY := preload("res://art/sky_components/caterpillar_body_dark_sheet.png")

const CANOPY_BRANCHES := [
	preload("res://art/sky_components/canopy_branch_nw.png"),
	preload("res://art/sky_components/canopy_branch_ne.png"),
	preload("res://art/sky_components/canopy_branch_sw.png"),
	preload("res://art/sky_components/canopy_branch_se.png"),
]

const LevelDefinition = preload("res://scripts/level_definition.gd")
const GameState = preload("res://scripts/game_state.gd")
const PlantBloom = preload("res://scripts/plant_bloom.gd")
const LevelGoals = preload("res://scripts/level_goals.gd")
const FIRST_LEVEL = preload("res://levels/first_push.tres")
const LEVELS = [
	FIRST_LEVEL, preload("res://levels/shift_place_detour.tres"),
	preload("res://levels/shift_place_resin.tres"),
	preload("res://levels/shift_track_passage.tres"),
	preload("res://levels/shift_track_clear.tres"), preload("res://levels/shift_track_fruit.tres"),
	preload("res://levels/shift_hands_water.tres"), preload("res://levels/shift_hands_together.tres"),
	preload("res://levels/shift_hands_fruit.tres"),
	preload("res://levels/shift_life_light.tres"), preload("res://levels/shift_life_fruit.tres"),
	preload("res://levels/shift_life_together.tres"),
]
const DEMO = preload("res://levels/demo.tres")
const HOME_BUTTON := Rect2(22,16,84,34)
@export var level: LevelDefinition = FIRST_LEVEL
@export var show_play_hud_bands := true
@export var fullscreen_view_fade := false
const GroundProps := preload("res://scripts/ground_props.gd")
const PixelGround := preload("res://scripts/pixel_ground.gd")
const Beetles := preload("res://scripts/beetle_animation.gd")
const BallSprite := preload("res://scripts/pixel_dung_ball.gd")
var walk_started_at := -1.0
var last_step_at := -1.0
var step_from := Vector2i.ZERO
var state: GameState = GameState.new()
var loaded_definition: LevelDefinition

const B1 := preload("res://scripts/b1_sprites.gd")
const SIZE := 8
const RIVAL_THEFT_SECONDS := 1.35
const TILE := Vector2(36,18)
const PLAY_VIEW_ZOOM := 1.45
const LAYER_DEPTHS := [0.0,84.0,116.0,148.0,180.0]
const SOIL_THICKNESS := 32.0
const DIRECTIONS := [Vector2i(-1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(1,0)]
const KEYS := ["A","W","S","D"]
const NAMES := ["T","F","B","B2","B3"]
# Spring Micro-Ecosystem: base colours; light, shadows and transitions may blend them.
const PixelSunbeam := preload("res://scripts/pixel_sunbeam.gd")
const MENU_TEXT := Color("f7f6f2")
const UI_TEXT := Color("fff1ce")
const UI_INK := Color("193332")
const SUN := Color("fff7a5")
const SPROUT := Color("7ae582")
const WATER := Color("48cae4")
const WATER_DARK := Color("0077b6")
const LEAF := Color("99d98c")
const GRASS := Color("52b788")
const FOREST := Color("2d6a4f")
const FOREST_DEEP := Color("1b4332")
const SAND := Color("c9a227")
const CLAY := Color("8c5e35")
const SOIL := Color("4a2e18")
const SOIL_DARK := Color("23160d")
const BLOOM := Color("ffaa00")
const BRANCH := Color("dda15e")
const SALMON := Color("e07a5f")
const SLATE := Color("4a4e69")
const SURFACE_ANT := preload("res://assets/art_study/pixel/surface_ant_walk.png")
const CREAM := LEAF
const MUTED := GRASS
const SEED_FALL_SECONDS := 0.85
const FRUIT_FALL_SECONDS := 0.95
const SEED_REVEAL_SECONDS := 0.75
const ROOT_GROWTH_SECONDS := 1.25
const PLANT_STAGE_SECONDS := 0.9
const SEED_HEARTBEAT_SECONDS := 0.65
const BUD_HEIGHT := 42.0
const LEAF_FALL_SECONDS := 0.78
const PUPA_FILL_HOLD := 0.22
const PUPA_GROW_SECONDS := 0.36
const PUPA_BREATH_SECONDS := 2.4
const SHIFT_SECONDS := 0.65
const END_FOCUS_SECONDS := 1.6
const END_BLOOM_START := END_FOCUS_SECONDS+0.2
const BLOOM_SECONDS := PlantBloom.DURATION
const END_BLOOM_DONE := END_BLOOM_START+BLOOM_SECONDS
const GROUND_FLIGHT_SECONDS := 2.0
const GROUND_END_FINISH := END_BLOOM_DONE + GROUND_FLIGHT_SECONDS + 0.55
const END_CANOPY := END_BLOOM_DONE+0.65
const END_EMERGE := END_CANOPY+SHIFT_SECONDS+1.0
const END_FLIGHT := END_EMERGE+1.2
const END_CUT := END_FLIGHT+2.8
const END_APPROACH := END_CUT+SHIFT_SECONDS
const BALL_SPIN_PER_TILE := 3.4
const END_ARRIVE := END_APPROACH+3.4
const END_FINISH := END_ARRIVE+1.0
var view_progress := 1.0
var view_duration := SHIFT_SECONDS
var view_origins: Array[Vector2] = []
var view_scale_from := 1.0
var view_zoom := PLAY_VIEW_ZOOM
var view_zoom_from := PLAY_VIEW_ZOOM
var view_offset := Vector2.ZERO
var view_offset_from := Vector2.ZERO
var view_direction := 1.0
var view_slide_distance := 48.0
var layer_shift_effect := false
var view_snapshot: Texture2D
var ending_time := -1.0
var level_complete := false
const CHAPTER_BACKGROUNDS := {
	"SHIFT PLACE": Color("#293d2c"),
	"SHIFT TRACK": Color("#44332c"),
	"SHIFT HANDS": Color("#263d40"),
	"SHIFT LIFE": Color("#34465d"),
}
const CHAPTER_LINES := {
	"SHIFT PLACE": "Don’t let them take what’s yours.",
	"SHIFT TRACK": "Try another path.",
	"SHIFT HANDS": "Ask a friend for a hand.",
	"SHIFT LIFE": "Where is your true love?"
}
const NEXT_LEVEL_SECONDS := 1.3
const DEPARTURE_TURN := 0.4
const DEPARTURE_CONTACT := 1.05
const DEPARTURE_ROLL := 1.35
const DEPARTURE_PUSH_SECONDS := 0.50
const DEPARTURE_PAUSE_SECONDS := 0.20
var departure_steps := 0
var departure_age := -1.0
var chapter_visible := false
var chapter_elapsed := 0.0
var play_seconds := 0.0
var completion_age := 0.0
const EPILOGUE_SILENCE_SECONDS := 2.5
var final_music_finished := false
var epilogue_age := 0.0
const EPILOGUE_CAPTION_START := 4.2
const EPILOGUE_CAPTION_DONE := 5.4
const EPILOGUE_FLASH_START := 3.10
var thunder_sound := AudioStreamPlayer.new()
const EPILOGUE_ROOM := preload("res://assets/ending/bedroom.png")
const EPILOGUE_LIGHT := preload("res://assets/ending/door_light.png")
var guide_direction := Vector2i.ZERO
var guide_flash_at := 0.0
var visual_clock := 0.0
const HOVER_ACTIONS := preload("res://assets/ui/hover_actions.png")
enum HoverAction { WALK, PUSH, BLOCKED }
var hover := Vector2i(-1,-1)
var surface_walk: Array[Vector2i] = []
var surface_walk_delay := 0.0
const WALK_STEP_SECONDS := 0.20
var history: Array[Dictionary] = []
var overview := false
var slide_cells: Array[Vector3i] = []
var root_slide_origins: Dictionary = {}
var worm_seam_at := -1.0
var worm_slide_from: Array[Vector2i] = []
var slide_direction := Vector2i.ZERO
var slide_age := 1.0
var slide_from := Vector2i.ZERO
var slide_to := Vector2i.ZERO
const SLIDE_SECONDS := 0.22
const WORM_SPLIT_HOLD := 0.24
const WORM_STITCH_HOLD := 0.48
const DUNG_SHAPE_SECONDS := 0.22
const DUNG_PUSH_SECONDS := 0.25
const ANT_CUT_SECONDS := 0.25
const ANT_CARRY_SECONDS := 0.18
const ANT_WALK_SECONDS := 0.95
const ANT_COUNT := 6
const ANT_REST_PHASE := 1.0/12.0
const WATER_SPLASH_SECONDS := 0.65
const DUNG_ABSORB_AT := 0.38
const DUNG_DELIVERY_SECONDS := 1.40
const AMBER_SET_SECONDS := 0.55
const CANOPY_STEP_SECONDS := 0.62
const CHAPTER_READING_FONT := preload("res://assets/ui/fonts/chapter_reading.tres")
const HEADING_FONT := preload("res://assets/ui/fonts/heading.tres")
var font: Font = HEADING_FONT

const DEFEAT_HOLD_SECONDS := 2.0
var defeat_hold_left := 0.0
var defeat_dialog: Control
var brick_slide_sound: AudioStreamPlayer
var leaf_chew_sound: AudioStreamPlayer
var beetle_step_sound: AudioStreamPlayer
var push_sound: AudioStreamPlayer
const PUPATION_SOUND := preload("res://assets/audio/evolution_chime.wav")
const EMERGENCE_SOUND := preload("res://assets/audio/thin_shell_break.wav")
const FLIGHT_SOUND := preload("res://assets/audio/butterfly_first_flaps.wav")
var butterfly_sound := AudioStreamPlayer.new()
var sniff_sound: AudioStreamPlayer
var clear_music: AudioStreamPlayer
var ant_march_sound: AudioStreamPlayer
var ants_marched_this_frame := false

func _ready() -> void:
	defeat_dialog=preload("res://scenes/defeat_dialog.tscn").instantiate()
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(defeat_dialog)
	if pause_requested.has_connections() and level!=DEMO:
		defeat_dialog.get_node("%Back").text="Level Select"
	defeat_dialog.get_node("%Back").pressed.connect(return_from_defeat)
	defeat_dialog.get_node("%Retry").pressed.connect(reset_garden)
	thunder_sound.stream=preload("res://assets/audio/epilogue_thunder.wav")
	thunder_sound.bus=&"Effects"
	add_child(thunder_sound)
	beetle_step_sound=AudioStreamPlayer.new()
	beetle_step_sound.stream=preload("res://assets/audio/beetle_soil_step.wav")
	beetle_step_sound.bus=&"Effects"
	add_child(beetle_step_sound)
	push_sound=AudioStreamPlayer.new()
	push_sound.stream=preload("res://assets/audio/dung_ball_push.wav")
	push_sound.bus=&"Effects"
	add_child(push_sound)
	brick_slide_sound=AudioStreamPlayer.new()
	brick_slide_sound.stream=preload("res://assets/audio/brick_slide.wav")
	brick_slide_sound.bus=&"Effects"
	add_child(brick_slide_sound)
	leaf_chew_sound=AudioStreamPlayer.new()
	leaf_chew_sound.stream=preload("res://assets/audio/caterpillar_leaf_chew.wav")
	leaf_chew_sound.bus=&"Effects"
	add_child(leaf_chew_sound)
	ant_march_sound=AudioStreamPlayer.new()
	ant_march_sound.stream=preload("res://assets/audio/ant_march.wav")
	ant_march_sound.volume_db=-7.0
	ant_march_sound.bus=&"Effects"
	add_child(ant_march_sound)
	butterfly_sound.bus=&"Effects"
	add_child(butterfly_sound)
	sniff_sound=AudioStreamPlayer.new()
	sniff_sound.stream=preload("res://assets/audio/flower_sniff.wav")
	sniff_sound.bus=&"Effects"
	add_child(sniff_sound)
	clear_music=AudioStreamPlayer.new()
	clear_music.stream=preload("res://assets/audio/level_clear_ostinato_D_three_phrases.wav")
	clear_music.bus=&"Music"
	add_child(clear_music)
	clear_music.finished.connect(on_clear_music_finished)
	RenderingServer.set_default_clear_color(FOREST_DEEP)
	load_level(level)

func load_level(definition: Resource) -> bool:
	if not definition is LevelDefinition:
		push_error("Expected a level definition.")
		return false
	var errors: PackedStringArray=definition.validate()
	if not errors.is_empty():
		push_error("Invalid level: " + "; ".join(errors))
		return false
	var previous_chapter := chapter_title(loaded_definition) if loaded_definition!=null else ""
	# Keep an untouched restart source, and isolate both it and the live layout from shared resources.
	loaded_definition=definition.duplicate(true) as LevelDefinition
	level=loaded_definition.duplicate(true) as LevelDefinition
	state=GameState.from_level(level) as GameState
	defeat_hold_left=0.0
	if defeat_dialog: defeat_dialog.hide()
	butterfly_sound.stop()
	if sniff_sound: sniff_sound.stop()
	final_music_finished=false
	if clear_music: clear_music.stop()
	if beetle_step_sound: beetle_step_sound.stop()
	if push_sound: push_sound.stop()
	if brick_slide_sound: brick_slide_sound.stop()
	if leaf_chew_sound: leaf_chew_sound.stop()
	if ant_march_sound: ant_march_sound.stop()
	sync_level_music()
	history.clear()
	play_seconds=0.0
	slide_cells.clear()
	root_slide_origins.clear()
	worm_seam_at=-1.0
	worm_slide_from.clear()
	cancel_surface_walk()
	slide_age=1.0
	ending_time=-1.0
	level_complete=false
	completion_age=0.0
	thunder_sound.stop()
	epilogue_age=0.0
	chapter_visible=chapter_title(level)!=previous_chapter and level_index()>=0
	chapter_elapsed=0.0
	guide_direction=Vector2i.ZERO
	visual_clock=0.0
	last_step_at=-1.0
	hover=Vector2i(-1,-1)
	overview=false
	view_progress=1.0
	view_origins.clear()
	view_scale_from=1.0
	view_zoom=PLAY_VIEW_ZOOM
	view_zoom_from=PLAY_VIEW_ZOOM
	view_offset=play_view_offset()
	view_offset_from=view_offset
	view_direction=1.0
	view_slide_distance=48.0
	layer_shift_effect=false
	view_snapshot=null
	recompute()
	departure_age = 0.0 if level.opening_dung != GameState.ABSENT else -1.0
	departure_steps = 0
	if departure_age >= 0.0:
		var direction := (level.opening_dung-Vector2i(state.rivals[0].cell)).sign()
		var cell := level.opening_dung
		while inside(cell):
			departure_steps += 1
			cell += direction
	queue_redraw()
	return true

func on_clear_music_finished() -> void:
	final_music_finished = level.id=="shift_life_together"
	sync_level_music()

func sync_level_music() -> void:
	var music := get_node_or_null("LevelMusic") as AudioStreamPlayer
	if music == null or not music.is_inside_tree(): return
	if final_music_finished:
		music.stop()
		return
	music.stream_paused = state.layer >= 2 or (clear_music != null and clear_music.playing)
	if not music.stream_paused and not music.playing:
		music.play()

func level_index() -> int:
	for i in range(LEVELS.size()):
		if LEVELS[i].id==level.id: return i
	return -1

func change_level(offset: int) -> bool:
	var current := level_index()
	if current<0: return false
	var index := current+offset
	if index<0 or index>=LEVELS.size(): return false
	return load_level(LEVELS[index])

func next_level() -> bool:
	return change_level(1)

func chapter_title(definition: Resource) -> String:
	return definition.title.split(" / ")[0].substr(4) if definition.id!=DEMO.id else ""

func next_layer() -> int:
	var index: int=level.active_layers.find(state.layer)
	return level.active_layers[(index+1)%level.active_layers.size()]

func _process(delta: float) -> void:
	if defeat_dialog.visible: return
	if defeat_hold_left>0.0:
		defeat_hold_left=maxf(0.0,defeat_hold_left-delta)
		if defeat_hold_left==0.0:
			defeat_dialog.show()
			defeat_dialog.get_node("%Retry").grab_focus()
		return
	ants_marched_this_frame=false
	if not chapter_visible and ending_time<0:
		play_seconds+=delta
	advance_world(delta)
	if defeat_ready():
		cancel_surface_walk()
		defeat_hold_left=DEFEAT_HOLD_SECONDS
		queue_redraw()
		ants_marched_this_frame=false
	var march_audible := ants_marched_this_frame and state.layer >= 1
	if march_audible and not ant_march_sound.playing:
		ant_march_sound.play()
	elif not march_audible and ant_march_sound.playing:
		ant_march_sound.stop()

func advance_world(delta: float) -> void:
	if chapter_visible:
		chapter_elapsed+=delta
		queue_redraw()
		return
	if level_complete and final_music_finished:
		completion_age+=delta
		var previous := epilogue_age
		epilogue_age=maxf(0.0,completion_age-EPILOGUE_SILENCE_SECONDS)
		if previous<EPILOGUE_FLASH_START and epilogue_age>=EPILOGUE_FLASH_START:
			thunder_sound.play()
	if level_complete and level_index()>=0 and level_index()<LEVELS.size()-1:
		completion_age+=delta
		var cue_remaining := clear_music.stream.get_length()-(ending_time-settlement_cue_time())
		if completion_age>=maxf(NEXT_LEVEL_SECONDS,cue_remaining):
			next_level()
			return
	visual_clock+=delta
	if level.ant_burrow_retires_after_fruit: state.burrow_walk_time+=delta
	for rival in state.rivals:
		rival["age"]=minf(SLIDE_SECONDS,float(rival.get("age",SLIDE_SECONDS))+delta)
		if rival.has("amber_age"): rival.amber_age=minf(AMBER_SET_SECONDS,rival.amber_age+delta)
	if state.pupated: state.pupa_age+=delta
	if worm_seam_at>=0.0:
		var age := visual_clock-worm_seam_at
		var delay := 0.0 if state.worm_joined else WORM_SPLIT_HOLD
		slide_age=clampf((age-delay)/SLIDE_SECONDS,0.0,1.0)
		var hold := WORM_STITCH_HOLD if state.worm_joined else WORM_SPLIT_HOLD
		if age+0.000001>=SLIDE_SECONDS+hold:
			worm_seam_at=-1.0
			slide_age=1.0
	else:
		slide_age=minf(1.0,slide_age+delta/SLIDE_SECONDS)
	advance_view(delta)
	if actions_locked() or ending_time>=0 or state.layer!=1: cancel_surface_walk()
	if departure_age >= 0.0:
		departure_age += delta
		if departure_travel() >= departure_steps:
			state.rivals.remove_at(0)
			departure_age = -1.0
		queue_redraw()
		return
	if state.rival_failed or not state.rival_theft.is_empty():
		advance_rival_theft(delta)
		queue_redraw()
		return
	if state.water_fall_cell!=GameState.ABSENT:
		state.water_fall_age=minf(WALK_STEP_SECONDS+WATER_SPLASH_SECONDS,state.water_fall_age+delta)
		queue_redraw()
		return
	if state.resin_trap_age>=0.0:
		if not state.ball_push.is_empty():
			advance_ball_push(delta)
		else:
			state.resin_trap_age=minf(AMBER_SET_SECONDS,state.resin_trap_age+delta)
		state.message="Trapped in amber."
		queue_redraw()
		return
	if ending_time>=0:
		advance_ant_retreat(delta)
		if level.has_mechanic("canopy"): advance_canopy(delta)
		if ending_time==0.0 and staged_plant() and state.plant_growth<2.0:
			if view_progress>=1.0: advance_plant(delta)
			queue_redraw()
			return
		advance_ending(delta)
		queue_redraw()
		return
	if state.dung_delivery_age>=0:
		var before := state.dung_delivery_age
		state.dung_delivery_age+=delta
		if before<DUNG_ABSORB_AT and state.dung_delivery_age>=DUNG_ABSORB_AT and not state.fertilizer_burned:
			sniff_sound.play()
		if state.dung_delivery_age>=DUNG_DELIVERY_SECONDS:
			deposit_dung()
	advance_ball_push(delta)
	advance_surface_walk(delta)
	if state.water_fall_cell!=GameState.ABSENT:
		queue_redraw()
		return
	if not ground_motion_active(): advance_rivals()
	if state.rival_failed or not state.rival_theft.is_empty():
		queue_redraw()
		return
	if state.seed==level.target:
		state.root_growth=minf(state.root_growth+delta/ROOT_GROWTH_SECONDS,1.0)
	advance_seed_reveal(delta)
	if level.ant_nest!=GameState.ABSENT: advance_ant(delta)
	if level.has_mechanic("canopy"):
		advance_canopy(delta)
		advance_canopy_run(delta)
	recompute()
	if state.layer==1 and state.dung_delivery_age<0 and staged_plant(): advance_plant(delta)
	if state.goal_reached and slide_age>=1.0:
		ending_time=0.0
		change_view(1,false,true,END_FOCUS_SECONDS)
	queue_redraw()

func play_butterfly_sound(cue: AudioStream) -> void:
	if state.layer!=0: return
	butterfly_sound.stream=cue
	butterfly_sound.play()

func settlement_cue_time() -> float:
	return END_CUT if level.ending=="butterfly" else END_BLOOM_DONE

func advance_ending(delta: float) -> void:
	var previous := ending_time
	var finish := END_FINISH if level.ending=="butterfly" else GROUND_END_FINISH
	ending_time=minf(ending_time+delta,finish)
	if level.ending=="butterfly":
		if previous<END_CANOPY and ending_time>=END_CANOPY: change_view(0,false)
		if previous<END_EMERGE and ending_time>=END_EMERGE: play_butterfly_sound(EMERGENCE_SOUND)
		if previous<END_FLIGHT and ending_time>=END_FLIGHT: play_butterfly_sound(FLIGHT_SOUND)
		if previous<END_CUT and ending_time>=END_CUT: change_view(1,false)
	var cue_time := settlement_cue_time()
	if previous<cue_time and ending_time>=cue_time:
		clear_music.play()
		sync_level_music()
	level_complete=ending_time>=finish
	if level_complete and previous<finish:
		level_cleared.emit(level_index())

func flower_progress() -> float:
	if not state.bloomed or ending_time<0: return 0.0
	return clampf((ending_time-END_BLOOM_START)/BLOOM_SECONDS,0,1)

func staged_plant() -> bool:
	return true

func advance_plant(delta: float) -> void:
	if not state.watered or state.fertilizer_burned or state.plant_growth>=2.0: return
	var remaining_pulse := maxf(0.0,SEED_HEARTBEAT_SECONDS-state.seed_water_age)
	state.seed_water_age=minf(SEED_HEARTBEAT_SECONDS,state.seed_water_age+delta)
	if not ground_receives_light(level.target): return
	state.plant_growth=minf(state.plant_growth+maxf(0.0,delta-remaining_pulse)/PLANT_STAGE_SECONDS,2.0)

func plant_ready_for_fertilizer() -> bool:
	return state.seed==level.target and state.watered and ground_receives_light(level.target) and state.plant_growth>=2.0 and not state.fertilizer_burned

func advance_seed_reveal(delta: float) -> void:
	if state.seed_reveal_age<0.0: return
	state.seed_reveal_age+=delta
	if state.seed_reveal_age>=SEED_REVEAL_SECONDS:
		state.seed_reveal_age=-1.0
		state.seed=level.target
		state.message="A little red seed remains. Connect water, then let sunlight reach it."

func canopy_present(cell: Vector2i) -> bool:
	return level.canopy_nodes.has(cell) and cell not in state.eaten and not state.fallen_leaves.has(cell)

func canopy_object_blocks(cell: Vector2i) -> bool:
	return cell in level.canopy_rocks

# Apples hang below the walking surface; stones sit on top of it.
func canopy_apple_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i]=[]
	if state.fruit_remaining>0 and state.fruit_fall<0.0 and canopy_present(level.target): cells.append(level.target)
	return cells

func canopy_occluder_opacity(bounds: Rect2) -> float:
	var s := grid_scale()
	const APPLE := preload("res://art/apple_study/apple.png")
	for cell in canopy_apple_cells():
		var anchor := iso(Vector2(cell),0)+Vector2(0,44)*s
		var apple_bounds := Rect2(anchor-Vector2(20,40)*s,APPLE.get_size()*s)
		if bounds.abs().intersects(apple_bounds): return 0.38
	return 1.0

func canopy_leaf_opacity(cell: Vector2i) -> float:
	if cell in canopy_apple_cells(): return 0.38
	var size := Vector2(48,24)*grid_scale()
	return canopy_occluder_opacity(Rect2(iso(Vector2(cell),0)-size*0.5,size))

func draw_hanging_apple(p: Vector2) -> void:
	var s := grid_scale()
	var fruit := p+Vector2(0,44)*s
	draw_line(p,fruit-Vector2(0,34)*s,BRANCH,2*s)
	draw_fruit(fruit,1.0)

func canopy_step_allowed(from: Vector2i, to: Vector2i) -> bool:
	if not canopy_present(from) or not canopy_present(to): return false
	if level.canopy_nodes[from]!="leaf" or level.canopy_nodes[to]!="leaf": return false
	if canopy_object_blocks(to): return false
	return [from,to] in level.canopy_edges or [to,from] in level.canopy_edges

func canopy_open(cell: Vector2i) -> bool:
	return cell in state.eaten or float(state.fallen_leaves.get(cell,-1.0))>=0.25

func ground_receives_light(cell: Vector2i) -> bool:
	if not inside(cell): return false
	if not level.has_mechanic("canopy"): return true
	var above := cell-level.sunlight_offset
	return level.canopy_nodes.get(above)!="leaf" or canopy_open(above)

func surface_light_tint(cell: Vector2i) -> Color:
	return Color(1.04,1.0,0.95) if ground_receives_light(cell) else Color(0.66,0.77,0.82)

func canopy_losing_support() -> Array[Vector2i]:
	var supported: Dictionary={}
	var pending: Array[Vector2i]=[]
	for cell in level.canopy_mounts:
		if canopy_present(cell):
			supported[cell]=true
			pending.append(cell)
	while not pending.is_empty():
		var cell: Vector2i=pending.pop_back()
		for edge in level.canopy_edges:
			if cell not in edge: continue
			var neighbour: Vector2i=edge[1] if edge[0]==cell else edge[0]
			if canopy_present(neighbour) and not supported.has(neighbour):
				supported[neighbour]=true
				pending.append(neighbour)
	var detached: Array[Vector2i]=[]
	for cell in level.canopy_nodes:
		if canopy_present(cell) and not supported.has(cell): detached.append(cell)
	return detached

func advance_canopy(delta: float) -> void:
	if state.fruit_fall>=0.0 and state.fruit_fall<1.0:
		state.fruit_fall=minf(state.fruit_fall+delta/FRUIT_FALL_SECONDS,1.0)
		if state.fruit_fall==1.0: state.message="The fruit landed. Connect an ant trail to its pit."
	for cell in state.fallen_leaves:
		state.fallen_leaves[cell]=minf(float(state.fallen_leaves[cell])+delta/LEAF_FALL_SECONDS,1.0)
	for cell in state.fallen_rocks:
		if state.fallen_rocks[cell]>=1.0: continue
		var limit := 1.0
		if ground_cell_busy(cell) or ground_linked_rock(cell):
			limit=0.85
		state.fallen_rocks[cell]=minf(float(state.fallen_rocks[cell])+delta/LEAF_FALL_SECONDS,limit)
	if state.seed_fall<0 or state.seed_fall>=1: return
	state.seed_fall=minf(state.seed_fall+delta/SEED_FALL_SECONDS,1.0)
	if state.seed_fall>=1:
		state.seed=level.seed_anchor
		if not state.fallen_leaves.has(state.caterpillar):
			state.message="The seed landed and starts growing roots." if state.seed==level.target else "The seed fell straight down through the missing leaf."

func canopy_stop(direction: Vector2i) -> Vector2i:
	var cell := state.caterpillar
	while canopy_step_allowed(cell, cell + direction):
		cell+=direction
	return cell

func canopy_click_direction(cell: Vector2i) -> Vector2i:
	var delta := cell-state.caterpillar
	var direction := Vector2i(signi(delta.x),signi(delta.y))
	if direction not in DIRECTIONS: return Vector2i.ZERO
	if distance(cell,state.caterpillar)>distance(canopy_stop(direction),state.caterpillar):
		return Vector2i.ZERO
	return direction

func advance_canopy_run(delta: float) -> void:
	if state.caterpillar_run.is_empty(): return
	state.caterpillar_run.elapsed+=delta
	while state.caterpillar_run.elapsed>=CANOPY_STEP_SECONDS-0.00001:
		state.caterpillar_run.elapsed=maxf(0.0,state.caterpillar_run.elapsed-CANOPY_STEP_SECONDS)
		state.eaten.append(state.caterpillar)
		state.caterpillar+=state.facing
		if state.caterpillar!=state.caterpillar_run.stop:
			if state.caterpillar_run.elapsed<CANOPY_STEP_SECONDS-0.00001:
				leaf_chew_sound.play()
			continue
		state.caterpillar_run.clear()
		state.canopy_runs_used += 1
		settle_canopy()
		break

func settle_canopy() -> void:
	for cell in canopy_losing_support(): state.fallen_leaves[cell]=0.0
	for cell in level.canopy_rocks:
		if not canopy_present(cell) and not state.fallen_rocks.has(cell): state.fallen_rocks[cell]=0.0
	if state.fruit_fall<0.0 and not canopy_present(level.target): state.fruit_fall=0.0
	if inside(level.seed_anchor) and state.seed_fall<0 and not inside(state.seed) and not canopy_present(level.seed_anchor):
		state.seed_fall=0.0
	state.pupated=state.canopy_runs_used>=level.eat_limit and canopy_present(state.caterpillar)
	state.message="Ate along the branch. %d runs until pupation." % (level.eat_limit-state.canopy_runs_used)
	if state.pupated:
		play_butterfly_sound(PUPATION_SOUND)
		state.message="Full now: the caterpillar becomes a pupa."
	if not canopy_present(state.caterpillar): state.message="The leaf under the caterpillar fell."
	finish_step()

func target_origin(n: int) -> Vector2:
	if overview: return Vector2(480,170+LAYER_DEPTHS[n]*0.8)
	var anchor_y := 240.0 if state.layer==0 else 210.0
	if state.layer>=1 and level.has_mechanic("canopy"): anchor_y=294.0
	return Vector2(480,anchor_y+LAYER_DEPTHS[n]-LAYER_DEPTHS[state.layer])

func play_view_offset() -> Vector2:
	var deepest: int = level.active_layers.max()
	var top := target_origin(state.layer) - Vector2(0,TILE.y)
	var bottom := target_origin(deepest) + Vector2(0,(2*SIZE-1)*TILE.y)
	if deepest > 0: bottom.y += SOIL_THICKNESS
	return (get_viewport_rect().size * 0.5 - (top + bottom) * 0.5 * PLAY_VIEW_ZOOM).round()

func origin(n: int) -> Vector2:
	if view_progress<1 and view_origins.size()==5:
		return view_origins[n].lerp(target_origin(n),smoothstep(0.0,1.0,view_progress))
	return target_origin(n)

func grid_scale() -> float:
	return lerpf(view_scale_from,0.48 if overview else 1.0,smoothstep(0.0,1.0,view_progress))

func change_view(next_layer: int, next_overview: bool, force: bool=false, duration := SHIFT_SECONDS) -> void:
	if next_layer not in level.active_layers: return
	if next_layer==state.layer and next_overview==overview and not force: return
	if next_layer!=0: butterfly_sound.stop()
	else: ant_march_sound.stop()
	cancel_surface_walk()
	var positions: Array[Vector2]=[]
	for n in range(5): positions.append(origin(n))
	view_scale_from=grid_scale()
	view_zoom_from=view_zoom
	view_offset_from=view_offset
	view_direction=1.0 if next_layer>=state.layer else -1.0
	layer_shift_effect=next_layer!=state.layer and overview==next_overview and ending_time<0.0
	var ground_to_roots := state.layer in [1,2] and next_layer in [1,2] and next_layer!=state.layer and overview==next_overview
	view_slide_distance=0.0 if ground_to_roots else 48.0
	view_snapshot=null
	var following_butterfly := ending_time>=END_CUT and state.layer==0 and next_layer==1
	var same_view_focus := ending_time>=0 and next_layer==state.layer and next_overview==overview
	if DisplayServer.get_name()!="headless" and not following_butterfly and not same_view_focus:
		var frame := get_viewport().get_texture().get_image()
		if frame!=null and not frame.is_empty(): view_snapshot=ImageTexture.create_from_image(frame)
	view_origins=positions
	state.layer=next_layer
	sync_level_music()
	overview=next_overview
	view_duration=duration
	view_progress=0.0
	queue_redraw()

func advance_view(delta: float) -> void:
	var transitioning := view_progress<1.0
	view_progress=minf(view_progress+delta/view_duration,1.0)
	var t := smoothstep(0.0,1.0,view_progress)
	var zoom_target := 1.0 if overview else PLAY_VIEW_ZOOM
	var offset_target := Vector2.ZERO if overview else play_view_offset()
	if ending_time>=0:
		zoom_target=1.8
		var cell := state.caterpillar if state.layer==0 else level.target
		var focus := target_origin(state.layer)+Vector2((cell.x-cell.y)*TILE.x,(cell.x+cell.y)*TILE.y)-Vector2(0,10 if state.layer==0 else 22)
		offset_target=Vector2(480,365)-focus*zoom_target
	view_zoom=lerpf(view_zoom_from,zoom_target,t)
	view_offset=view_offset_from.lerp(offset_target,t)
	if view_progress>=1:
		view_snapshot=null
		if transitioning: hover=cell_at(get_local_mouse_position(),state.layer)

func draw_view_transition() -> void:
	if view_snapshot==null or view_progress>=1: return
	var t := smoothstep(0.0,1.0,view_progress)
	if fullscreen_view_fade:
		draw_texture_rect(view_snapshot,get_viewport_rect(),false,Color(1,1,1,1-t))
		return
	var slide := Vector2(0,-view_direction*view_slide_distance*t)
	var region := Rect2(96,110,864,615)
	draw_texture_rect_region(view_snapshot,Rect2(region.position+slide,region.size),region,Color(1,1,1,1-t))

func draw_layer_shift_effect() -> void:
	if not layer_shift_effect or view_progress>=0.4: return
	var pulse := sin(PI*view_progress/0.4)
	draw_rect(Rect2(0,115,960,610),Color(WATER,0.025*pulse))
	for side in [-1,1]:
		for i in range(6):
			var at := Vector2(480+side*(350+i%2*34),182+i*84-view_direction*view_progress*44)
			var length := Vector2(side*(12+i%3*7),-view_direction*10)*pulse
			draw_line(at,at+length,Color(SUN,0.22*pulse),2.0)

func iso(cell: Vector2, n: int) -> Vector2:
	var scale_factor := grid_scale()
	return origin(n)+Vector2((cell.x-cell.y)*TILE.x,(cell.x+cell.y)*TILE.y)*scale_factor

func board_transform() -> Transform2D:
	return Transform2D(0.0,Vector2.ONE*view_zoom,0.0,view_offset)

func cell_at(position: Vector2, n: int) -> Vector2i:
	var scale_factor := grid_scale()
	var board_position := board_transform().affine_inverse()*position
	var d: Vector2=(board_position-origin(n))/scale_factor
	return Vector2i(roundi((d.x/TILE.x+d.y/TILE.y)/2),roundi((d.y/TILE.y-d.x/TILE.x)/2))

func inside(c: Vector2i) -> bool:
	return c.x>=0 and c.y>=0 and c.x<SIZE and c.y<SIZE

func poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

# Five-column bitmap glyphs shared by the board axes and movement guides.
const GLYPHS := {
	"Z":[31,1,2,4,8,16,31], "s":[0,0,15,16,14,1,30], "a":[0,0,14,1,15,17,15],
	"O":[14,17,17,17,17,17,14], "R":[30,17,17,30,20,18,17],
	"U":[17,17,17,17,17,17,14], "h":[16,16,22,25,17,17,17],
	"i":[4,0,12,4,4,4,14], "f":[6,8,8,28,8,8,8],
	"t":[8,8,28,8,8,9,6], "k":[16,16,18,20,24,20,18],
	"y":[0,0,17,17,15,1,14], "r":[0,0,22,25,16,16,16],
	"o":[0,0,14,17,17,17,14], "u":[0,0,17,17,17,19,13],
	"n":[0,0,22,25,17,17,17], "d":[1,1,13,19,17,17,15],
	"e":[0,0,14,17,31,16,14], "g":[0,0,15,17,15,1,14],
	" ":[0,0,0,0,0,0,0],
	"T":[31,4,4,4,4,4,4],
	"A":[14,17,17,31,17,17,17], "B":[30,17,17,30,17,17,30],
	"C":[14,17,16,16,16,17,14], "D":[30,17,17,17,17,17,30],
	"E":[31,16,16,30,16,16,31], "F":[31,16,16,30,16,16,16],
	"G":[14,17,16,23,17,17,15], "H":[17,17,17,31,17,17,17],
	"1":[4,12,4,4,4,4,14], "2":[14,17,1,2,4,8,31],
	"3":[30,1,1,14,1,1,30], "4":[2,6,10,18,31,2,2],
	"5":[31,16,16,30,1,1,30], "6":[14,16,16,30,17,17,14],
	"7":[31,1,2,4,8,8,8], "8":[14,17,17,14,17,17,14],
	"S":[15,16,16,14,1,1,30], "W":[17,17,17,21,21,27,17],
}

func draw_glyph(letter: String, center: Vector2, pixel: int, ink: Color) -> void:
	var rows: Array = GLYPHS[letter]
	var origin := (center - Vector2(5,7) * pixel * 0.5).round()
	for y in rows.size():
		for x in 5:
			if int(rows[y]) & (16 >> x):
				draw_rect(Rect2(origin + Vector2(x,y)*pixel,Vector2.ONE*pixel),ink)

func label_at(p: Vector2, value: String, size: int=14, color: Color=UI_TEXT, typeface: Font= null) -> void:
	draw_string(typeface if typeface else font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func diamond(p: Vector2, color: Color, outline: Color) -> void:
	var s := grid_scale()
	var a := TILE*s
	var pts := PackedVector2Array([p+Vector2(0,-a.y),p+Vector2(a.x,0),p+Vector2(0,a.y),p+Vector2(-a.x,0),p+Vector2(0,-a.y)])
	draw_colored_polygon(pts,color)
	draw_polyline(pts,outline,1)

func outline_cell(c: Vector2i, color: Color) -> void:
	var p := iso(Vector2(c),state.layer)
	draw_polyline(PackedVector2Array([p+Vector2(0,-17),p+Vector2(35,0),p+Vector2(0,17),p+Vector2(-35,0),p+Vector2(0,-17)]),color,2)

func _draw() -> void:
	if state.layer<=1 and level.has_mechanic("canopy"): draw_sky_backdrop()
	draw_set_transform_matrix(board_transform())
	# Inactive scenery is drawn first, behind the playable board.
	for n in range(4,-1,-1):
		if n!=state.layer and n in level.active_layers: draw_board(n,false)
	draw_board(state.layer,true)
	if state.layer==1 and not overview: draw_sunbeams()
	if state.layer==0: draw_falling_canopy()
	if state.layer in [0,1]:
		draw_canopy_seed()
		draw_falling_rocks()
		draw_canopy_fruit()
	if state.layer>=2:
		draw_ant_burrow()
		draw_active_roots()
	if state.layer!=1 and not overview and ending_time<0: draw_preview()
	if ending_time<0: draw_map_coordinates(state.layer)
	draw_hover_action()
	if level.ending=="butterfly": draw_ending_butterfly()
	else: draw_ground_butterfly()
	draw_set_transform(Vector2.ZERO)
	if not fullscreen_view_fade:
		draw_view_transition()
		draw_layer_shift_effect()
	if ending_time>=0: draw_ending_hud()
	else: draw_hud()
	if fullscreen_view_fade: draw_view_transition()
	if chapter_visible: draw_chapter_title()
	if epilogue_age>0: draw_epilogue()

func draw_map_coordinates(n: int) -> void:
	var s := grid_scale()
	var axis_font_size := maxi(10,roundi(14*s))
	for i in range(SIZE):
		draw_string(font,iso(Vector2(i,0),n)+Vector2(17,-22)*s,str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,axis_font_size,SUN)
		draw_string(font,iso(Vector2(0,i),n)+Vector2(-31,-20)*s,String.chr(65+i),HORIZONTAL_ALIGNMENT_LEFT,-1,axis_font_size,SUN)

func epilogue_return_ready() -> bool:
	return epilogue_age>=EPILOGUE_CAPTION_DONE+0.4 and not thunder_sound.playing

func epilogue_return_rect() -> Rect2:
	var size := get_viewport_rect().size
	return Rect2(roundf((size.x-200)/2),size.y-64,200,44)

func draw_epilogue() -> void:
	var page := get_viewport_rect()
	var opacity := smoothstep(0.0,1.5,epilogue_age)
	draw_texture_rect(EPILOGUE_ROOM,page,false,Color(1,1,1,opacity))
	# The doorway, floor and lit bedding share one mask, cut around both silhouettes.
	var flash := smoothstep(EPILOGUE_FLASH_START,3.17,epilogue_age) * (1.0-smoothstep(3.17,3.55,epilogue_age))
	if flash > 0:
		draw_texture_rect(EPILOGUE_LIGHT,page,false,Color(1,1,1,flash))
	var caption := smoothstep(EPILOGUE_CAPTION_START,EPILOGUE_CAPTION_DONE,epilogue_age)
	if caption > 0:
		draw_string(CHAPTER_READING_FONT,(page.size*Vector2(0.085,0.52)).round(),"tobe continue",HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color(UI_TEXT,caption))
	if epilogue_return_ready():
		var prompt := epilogue_return_rect()
		draw_string(CHAPTER_READING_FONT,prompt.position+Vector2(0,28),"Return to Main Menu",HORIZONTAL_ALIGNMENT_CENTER,prompt.size.x,18,Color(UI_TEXT,caption))

func draw_chapter_title() -> void:
	var elapsed := chapter_elapsed
	var opacity := smoothstep(0.0,0.3,elapsed)
	var chapter := chapter_title(level)
	draw_rect(get_viewport_rect(),Color(CHAPTER_BACKGROUNDS[chapter],opacity))
	var number := level.title.get_slice(".",0)
	var page := get_viewport_rect().size
	var margin := roundf(page.x * 0.12)
	var column_width := page.x - 2 * margin
	var title_baseline := roundf(page.y * 0.5)
	var tint := Color(SUN,opacity)
	var label_color := Color(MENU_TEXT,opacity)
	draw_string(HEADING_FONT,Vector2(margin,title_baseline-95),"Chapter "+number,HORIZONTAL_ALIGNMENT_LEFT,-1,24,label_color)
	draw_string(HEADING_FONT,Vector2(margin,title_baseline),chapter,HORIZONTAL_ALIGNMENT_LEFT,-1,92,tint)
	var line_opacity := opacity*smoothstep(0.25,0.7,elapsed)
	draw_string(CHAPTER_READING_FONT,Vector2(margin,title_baseline+57),CHAPTER_LINES[chapter],HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color(tint,line_opacity))
	draw_string(HEADING_FONT,Vector2(margin,page.y-58),"Enter / click to continue",HORIZONTAL_ALIGNMENT_RIGHT,column_width,20,label_color)

func draw_sky_backdrop() -> void:
	var width := get_viewport_rect().size.x
	var sky := FOREST_DEEP.lerp(WATER_DARK,0.42)
	draw_polygon(PackedVector2Array([Vector2(0,115),Vector2(width,115),Vector2(width,455),Vector2(0,455)]),PackedColorArray([sky,sky,FOREST_DEEP,FOREST_DEEP]))

func draw_board(n: int, active: bool) -> void:
	if n==0:
		if active:
			draw_canopy_board()
			var sky_edge := iso(Vector2(SIZE-1,0),n)+Vector2(TILE.x*grid_scale(),0)
			draw_board_layer_label(sky_edge,n,true)
		return
	var top := iso(Vector2.ZERO,n)+Vector2(0,-TILE.y*grid_scale())
	var left := iso(Vector2(0,7),n)-Vector2(TILE.x*grid_scale(),0)
	var right := iso(Vector2(7,0),n)+Vector2(TILE.x*grid_scale(),0)
	var front := iso(Vector2(7,7),n)+Vector2(0,TILE.y*grid_scale())
	if not active and n<state.layer and not (state.layer>=2 and n>=2):
		if overview:
			draw_polyline(PackedVector2Array([top,right,front,left,top]),Color(GRASS,0.16),1)
		return
	if active and n==1:
		PixelGround.draw_sides(self,iso(Vector2.ZERO,n),TILE*grid_scale())
	else:
		var thickness := SOIL_THICKNESS*grid_scale()
		var side_left := (FOREST.lerp(GRASS,0.22) if n==1 else SOIL) if active else SOIL_DARK
		var side_right := (FOREST if n==1 else SOIL_DARK) if active else SOIL_DARK.lerp(FOREST_DEEP,0.15)
		poly([left,front,front+Vector2(0,thickness),left+Vector2(0,thickness)],side_left)
		poly([front,right,right+Vector2(0,thickness),front+Vector2(0,thickness)],side_right)
		var seam := Color(CLAY,0.3 if active else 0.23)
		draw_line(left+Vector2(0,thickness),front+Vector2(0,thickness),seam,grid_scale())
		draw_line(front+Vector2(0,thickness),right+Vector2(0,thickness),seam,grid_scale())
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>=8: continue
			var cell := Vector2i(x,y)
			var p := iso(Vector2(cell),n)
			var sunlit := n==1 and ground_receives_light(cell)
			var grass_variant := 1 if n==1 and not sunlit else depth%2
			var light_tint := surface_light_tint(cell) if n==1 and active else Color.WHITE
			var col: Color
			if n==1: col=GRASS if grass_variant==0 else GRASS.lerp(FOREST,0.13)
			else: col=SOIL if (x+y)%2==0 else SOIL.lerp(CLAY,0.16)
			if not active: col=col.lerp(SOIL_DARK,0.82)
			diamond(p,col*light_tint,col.lerp(SOIL_DARK,0.22))
			if not active: continue
			if n==1 and level.is_gilded_cell(cell):
				PixelGround.draw_border(self,p,TILE*grid_scale(),cell,light_tint)
				continue
			if n==1:
				if cell in level.surface_water_tiles: draw_surface_water(p,TILE*grid_scale(),light_tint)
				elif cell!=level.target or state.fruit_remaining>0: PixelGround.draw_tile(self,p,TILE*grid_scale(),grass_variant,Color.WHITE if sunlit else light_tint,not sunlit)
				if cell in level.mycelium_tiles: draw_mycelium(p,light_tint)
			else: draw_underground(cell,p,n)
	if n==1 and active:
		# These keepsakes lie flat. Actors in the next row can overlap their near edges.
		if level.cane_cells.size()==3: draw_walking_cane()
		if level.key_cells.size()==2: draw_antique_key()
		if level.watch_cells.size()==3: draw_pocket_watch()
		if not overview and ending_time<0 and inside(state.beetle): draw_preview()
		draw_surface_objects()
	draw_board_layer_label(right,n,active)

func draw_board_layer_label(right: Vector2, n: int, active: bool) -> void:
	label_at(right+Vector2(12,5),NAMES[n],12,SUN if active else UI_TEXT)

func canopy_step_progress() -> float:
	return clampf(float(state.caterpillar_run.get("elapsed",0.0))/CANOPY_STEP_SECONDS,0.0,1.0)

func canopy_facing_axis() -> Vector2:
	return Vector2(state.facing.x-state.facing.y,(state.facing.x+state.facing.y)*0.5).normalized()

func draw_canopy_leaf(p: Vector2, scale_factor: float, bite := 0.0, opacity := 1.0) -> void:
	const LEAF_TEXTURE := preload("res://art/sky_components/canopy_leaf_thin_shadow.png")
	var size := LEAF_TEXTURE.get_size()
	var dest := Rect2((p-size*scale_factor*0.5).round(),size*scale_factor)
	var tint := Color(Color.WHITE,minf(opacity,canopy_occluder_opacity(dest)))
	if bite <= 0.0:
		draw_texture_rect(LEAF_TEXTURE,dest,false,tint)
		return
	if bite >= 1.0: return
	# Clip in texture space so the artwork stays aligned as the bite grows.
	var corners := PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)])
	var centre := size*0.5+canopy_facing_axis()*23.0+Vector2(0,-2)
	var notch := PackedVector2Array()
	for i in range(8):
		notch.append((centre+Vector2.from_angle(i*TAU/8.0)*lerpf(9.0,55.0,bite)).round())
	for polygon in Geometry2D.clip_polygons(corners,notch):
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for point in polygon:
			points.append(dest.position+point*scale_factor)
			uvs.append(point/size)
		draw_colored_polygon(points,tint,uvs,LEAF_TEXTURE)

func draw_canopy_actor(p: Vector2) -> void:
	if state.pupated and state.pupa_age>=PUPA_FILL_HOLD:
		draw_pupa(p)
		return
	var scale_factor := grid_scale()
	var axis := canopy_facing_axis()
	var step := canopy_step_progress()
	var bite := sin(PI*smoothstep(0.0,0.26,step))+sin(PI*smoothstep(0.26,0.51,step))
	var travel := iso(Vector2(state.caterpillar+state.facing),0)-iso(Vector2(state.caterpillar),0)
	var centre := p-Vector2(0,6)*scale_factor
	var spacing := 8.5*scale_factor
	var body_start := centre-axis*(level.eat_limit*0.5)*spacing
	var rest_head := body_start+axis*level.eat_limit*spacing
	var stride := smoothstep(0.42,0.97,step)
	var arch := sin(PI*stride)
	var advance := travel*stride
	var reach := (axis+Vector2(0,1))*bite*scale_factor
	var head := rest_head+advance+reach
	var body := PackedVector2Array()
	for i in range(level.eat_limit):
		var along := float(i)/level.eat_limit
		var segment := body_start+axis*i*spacing+advance+reach*along
		segment.y -= 2.0*sin(PI*along)*arch*scale_factor
		body.append(segment)
	body.append(head)
	draw_canopy_parts(body,axis,scale_factor*1.2)
	for start: float in [0.12,0.37]:
		var scatter := (step-start)/0.29
		if scatter<=0.0 or scatter>=1.0: continue
		for i in range(4):
			var offset := (axis*(6.0+i*4.0)+axis.orthogonal()*(i-1.5)*6.0)*scatter
			offset.y-=sin(PI*scatter)*(5+i%2*3)
			var crumb := rest_head+(axis*5.0+Vector2(0,4)+offset)*scale_factor
			var size := Vector2(3,2)*scale_factor
			draw_rect(Rect2(crumb.round(),size),Color(LEAF if i%2==0 else SPROUT,1.0-scatter))

func draw_canopy_parts(body: PackedVector2Array, axis: Vector2, scale_factor: float) -> void:
	var body_frame := int(fposmod(visual_clock,1.30) >= 0.80)
	var head_frame := body_frame
	if not state.caterpillar_run.is_empty() and level.canopy_nodes.get(state.caterpillar) == "leaf":
		head_frame = 2 if canopy_step_progress() < 0.53 else 3
	var size := Vector2(16,16)*scale_factor
	for layer in range(body.size()):
		var i := layer if axis.y > 0 else body.size()-1-layer
		var sheet := DARK_BODY if i < state.canopy_runs_used else LIGHT_BODY
		var frame := body_frame
		if i == body.size()-1:
			sheet = HEAD
			frame = head_frame
		var target := Rect2((body[i]-size*0.5).round(),size)
		if axis.x < 0:
			target.size.x = -target.size.x
		var tint := Color("9fac92") if sheet==DARK_BODY else Color.WHITE
		draw_texture_rect_region(sheet,target,Rect2(frame*16,0,16,16),tint)

func canopy_grid_color() -> Color:
	return Color(LEAF,0.24)

func draw_canopy_board() -> void:
	var scale_factor := grid_scale()
	var guide_color := canopy_grid_color()
	var grid_max := SIZE-0.5
	for i in range(SIZE+1):
		var line := i-0.5
		draw_line(iso(Vector2(line,-0.5),0),iso(Vector2(line,grid_max),0),guide_color)
		draw_line(iso(Vector2(-0.5,line),0),iso(Vector2(grid_max,line),0),guide_color)
	for cell in level.canopy_nodes:
		if level.canopy_nodes[cell]!="leaf": continue
		var p := iso(Vector2(cell),0)
		if canopy_present(cell):
			diamond(p,Color(FOREST,0.25),FOREST)
		elif canopy_open(cell):
			diamond(p,Color(SOIL_DARK,0.35),Color(LEAF,0.3))
	draw_canopy_mounts(scale_factor)
	for edge in level.canopy_edges:
		var a: Vector2i=edge[0]
		var b: Vector2i=edge[1]
		var has_a := canopy_present(a)
		var has_b := canopy_present(b)
		if not has_a and not has_b: continue
		var first := iso(Vector2(a),0)
		var last := iso(Vector2(b),0)
		var middle := first.lerp(last,0.5)
		if has_a: draw_branch_segment(first,middle)
		if has_b: draw_branch_segment(last,middle)
	for cell in canopy_apple_cells(): draw_hanging_apple(iso(Vector2(cell),0))
	var chew := canopy_step_progress()
	for cell in level.canopy_nodes:
		if canopy_present(cell) and level.canopy_nodes[cell]=="leaf":
			var bite := 0.0
			if cell==state.caterpillar:
				bite=0.43*smoothstep(0.11,0.25,chew)+0.57*smoothstep(0.35,0.53,chew)
			draw_canopy_leaf(iso(Vector2(cell),0),scale_factor,bite,canopy_leaf_opacity(cell))
	for cell in level.canopy_rocks:
		if canopy_present(cell): draw_canopy_rock(iso(Vector2(cell),0),scale_factor*0.8)
	if canopy_present(state.caterpillar):
		draw_canopy_actor(iso(Vector2(state.caterpillar),0))

func draw_canopy_mounts(scale_factor: float) -> void:
	for cell in level.canopy_mounts:
		var fork := iso(level.canopy_mounts[cell],0)
		var leaf := iso(Vector2(cell),0)
		draw_canopy_fork(fork,leaf,canopy_present(cell),scale_factor)

func draw_branch_segment(base: Vector2, tip: Vector2, opacity := 1.0) -> void:
	var delta := tip-base
	var direction := int(delta.x>0)+2*int(delta.y>0)
	var texture: Texture2D = CANOPY_BRANCHES[direction]
	var size := delta.abs()*4.0
	var rect := Rect2((base-size*0.5).round(),size)
	draw_texture_rect(texture,rect,false,Color(Color.WHITE,minf(opacity,canopy_occluder_opacity(rect))))

func draw_canopy_fork(fork: Vector2, leaf: Vector2, connected: bool, s: float) -> void:
	const FORK := preload("res://art/sky_components/canopy_edge_fork.png")
	# Leave a visible neck between the leaf edge and the thicker fork.
	var outward := (fork-leaf).normalized()
	fork+=outward*20.0*s
	var end := leaf if connected else fork.lerp(leaf,0.40)
	var count := maxi(1,roundi(fork.distance_to(end)/(Vector2(18,9).length()*s)))
	for i in range(count):
		draw_branch_segment(fork.lerp(end,float(i)/count),fork.lerp(end,float(i+1)/count))
	var size := FORK.get_size()*s
	var dest := Rect2((fork-size*0.5).round(),size)
	var opacity := canopy_occluder_opacity(dest)
	# The long arm of the sprite points down-left from its centre.
	# Mirror it onto the actual diagonal leading back to the leaf.
	if leaf.x>fork.x: dest.size.x=-dest.size.x
	if leaf.y<fork.y: dest.size.y=-dest.size.y
	draw_texture_rect(FORK,dest,false,Color(Color.WHITE,opacity))

func falling_leaf_position(cell: Vector2i, progress: float) -> Vector2:
	return iso(Vector2(cell),0).lerp(iso(Vector2(cell),1),progress*progress)

func draw_falling_canopy() -> void:
	if state.fallen_leaves.is_empty(): return
	var scale_factor := grid_scale()
	for edge in level.canopy_edges:
		var a: Vector2i=edge[0]
		var b: Vector2i=edge[1]
		var progress := float(state.fallen_leaves.get(a,1.0))
		if progress>=1.0 or float(state.fallen_leaves.get(b,1.0))>=1.0: continue
		var opacity := 1.0-smoothstep(0.65,1.0,progress)
		var first := falling_leaf_position(a,progress)
		var last := falling_leaf_position(b,progress)
		var middle := first.lerp(last,0.5)
		draw_branch_segment(first,middle,opacity)
		draw_branch_segment(last,middle,opacity)
	for cell in state.fallen_leaves:
		var progress: float=state.fallen_leaves[cell]
		if progress>=1.0: continue
		var p := falling_leaf_position(cell,progress)
		var opacity := 1.0-smoothstep(0.65,1.0,progress)
		if level.canopy_nodes[cell]=="leaf":
			draw_canopy_leaf(p,scale_factor,0.0,opacity)
		if cell==state.caterpillar: draw_canopy_actor(p)

func draw_falling_rocks() -> void:
	for cell in state.fallen_rocks:
		var progress: float=state.fallen_rocks[cell]
		if progress<1.0:
			draw_canopy_rock(falling_leaf_position(cell,progress),grid_scale()*lerpf(0.8,1.0,progress))

func draw_canopy_rock(p: Vector2, s: float) -> void:
	var pixel := s*TILE.x/28.0
	var rect := Rect2(p-GroundProps.ANCHOR*pixel,GroundProps.ROCK.get_size()*pixel)
	GroundProps.draw(self,GroundProps.ROCK,p,pixel,canopy_occluder_opacity(rect))

func canopy_text(p: Vector2, value: String, size: int=15, color: Color=UI_TEXT) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_canopy_preview() -> void:
	if inside(hover) and 1 in level.active_layers:
		var guide := Color(SUN if click_cell_available(hover) else SALMON,0.65)
		diamond(iso(Vector2(hover),0),Color(SUN,0.0),guide)
		diamond(iso(Vector2(hover),1),Color(SUN,0.12),guide)
	if state.pupated or not state.caterpillar_run.is_empty() or not canopy_present(state.caterpillar): return
	if not inside(hover): return
	var direction := canopy_click_direction(hover)
	if direction==Vector2i.ZERO: return
	var stop := canopy_stop(direction)
	var cell := state.caterpillar+direction
	while cell!=stop+direction:
		outline_cell(cell,SUN if cell==stop else BRANCH)
		cell+=direction

func draw_canopy_seed() -> void:
	if not level.has_mechanic("canopy") or inside(state.seed) or not inside(level.seed_anchor): return
	var cell := Vector2(level.seed_anchor)
	var start := iso(cell,0)+Vector2(0,14)*grid_scale()
	if state.seed_fall<0:
		if state.layer==0:
			draw_line(iso(cell,0),start,BRANCH,2*grid_scale())
			draw_bean(start)
			canopy_text(start+Vector2(15,-8),"Seed",12,UI_INK if state.layer==0 else UI_TEXT)
		return
	var landing := iso(cell,1)
	draw_bean(start.lerp(landing,state.seed_fall*state.seed_fall))

func draw_pupa(p: Vector2) -> void:
	var waking := ending_time>=END_CANOPY+SHIFT_SECONDS
	var shake := sin(ending_time*32)*1.2 if waking and ending_time<END_EMERGE else 0.0
	const SHEET := preload("res://art/sky_components/chrysalis_leaf_amber_sheet.png")
	var growth := smoothstep(PUPA_FILL_HOLD,PUPA_FILL_HOLD+PUPA_GROW_SECONDS,state.pupa_age)
	var scale_factor := grid_scale()*lerpf(0.6,1.0,growth)
	var centre := p+Vector2(shake,-10)*grid_scale()
	var frame := int(not waking and fposmod(state.pupa_age,1.03)>=0.79)
	var opening := smoothstep(END_EMERGE,END_EMERGE+0.65,ending_time)*7.0
	for half in range(2):
		var shift := Vector2(half*24-24+(2*half-1)*opening,-24)*scale_factor
		draw_texture_rect_region(SHEET,Rect2((centre+shift).round(),Vector2(24,48)*scale_factor),Rect2(frame*48+half*24,0,24,48))

func draw_butterfly(p: Vector2, growth: float=1.0) -> void:
	const SHEET := preload("res://art/sky_components/butterfly_ember_large_sheet.png")
	var time := fposmod(visual_clock,0.425)
	var frame := int(time>=0.140)+int(time>=0.225)+int(time>=0.340)
	var size := Vector2(48,32)*growth
	draw_texture_rect_region(SHEET,Rect2((p-size*0.5).round(),size),Rect2(frame*48,0,48,32))

func flower_approach_side() -> float:
	return -1.0 if level.target.x<level.target.y else 1.0

func butterfly_edge(side: float, screen_y: float) -> Vector2:
	var screen_x := get_viewport_rect().end.x if side>0 else 0.0
	return board_transform().affine_inverse()*Vector2(screen_x+side*36.0*view_zoom,screen_y)

func draw_butterfly_approach(flower: Vector2, side: float, t: float) -> void:
	var start := butterfly_edge(side,280.0)
	var span := absf(start.x-flower.x)
	var path := start.bezier_interpolate(start+Vector2(-side*span*0.35,48),
		flower+Vector2(side*span*0.22,-62),flower,1.0-pow(1.0-t,1.5))
	draw_butterfly(path,grid_scale())

func draw_ground_butterfly() -> void:
	if ending_time < END_BLOOM_DONE: return
	var flower := iso(Vector2(level.target),1)+Vector2(8,-48)*grid_scale()
	var t := clampf((ending_time-END_BLOOM_DONE)/GROUND_FLIGHT_SECONDS,0,1)
	draw_butterfly_approach(flower,flower_approach_side(),t)

func draw_ending_butterfly() -> void:
	if ending_time<END_EMERGE: return
	var pupa := iso(Vector2(state.caterpillar),0)-Vector2(0,10)
	var lift := pupa-Vector2(0,37)
	var flower := iso(Vector2(level.target),1)-Vector2(0,BUD_HEIGHT if staged_plant() else 39)*grid_scale()
	var side := flower_approach_side()
	if ending_time<END_FLIGHT:
		var t := (ending_time-END_EMERGE)/(END_FLIGHT-END_EMERGE)
		draw_butterfly(pupa.lerp(lift,smoothstep(0.0,1.0,t)),0.3+0.7*t)
	elif ending_time<END_CUT:
		var t := (ending_time-END_FLIGHT)/(END_CUT-END_FLIGHT)
		var departure := butterfly_edge(side,210.0)
		var path := lift.bezier_interpolate(lift+Vector2(32*side,-58),
			departure+Vector2(-72*side,-30),departure,t)
		draw_butterfly(path)
	elif ending_time>=END_APPROACH:
		var t := clampf((ending_time-END_APPROACH)/(END_ARRIVE-END_APPROACH),0,1)
		draw_butterfly_approach(flower,side,t)

func draw_ending_hud() -> void:
	draw_level_selector()

func draw_sunbeams() -> void:
	if inside(state.seed):
		draw_ground_sunbeam(state.seed)
	var landed_apple := state.fruit_remaining>0 and state.fruit_fall>=1.0
	if state.seed!=level.target and (landed_apple or state.seed_reveal_age>=0.0 or state.bloomed):
		draw_ground_sunbeam(level.target)

func draw_ground_sunbeam(cell: Vector2i) -> void:
	if not ground_receives_light(cell): return
	var source_cell := cell-level.sunlight_offset
	var source := iso(Vector2(source_cell),0)
	if level.sunlight_offset==Vector2i.ZERO:
		source.x-=TILE.x*0.85*grid_scale()
	var landing := iso(Vector2(cell),1)
	var toward_sky := source-landing
	if toward_sky.y>=0.0: return
	var screen_top := board_transform().affine_inverse()*get_viewport_rect().position
	var start_y := minf(source.y,screen_top.y-2.0*grid_scale())
	var start := landing+toward_sky*((start_y-landing.y)/toward_sky.y)
	PixelSunbeam.draw(self,start,landing,grid_scale(),1.0,Vector2(14,33))

func draw_surface(cell: Vector2i,p: Vector2) -> void:
	if has_resin(cell): draw_resin_puddle(p)
	if ground_linked_rock(cell): draw_linked_rock(iso(sliding_cell_position(cell,2),1),grid_scale())
	elif cell==level.ant_cheese: draw_ant_cheese(p)
	elif cell in state.mushrooms: draw_mushroom(p)
	elif float(state.fallen_rocks.get(cell,-1.0))>=1.0: draw_canopy_rock(p,grid_scale())
	elif cell in level.obstacles and not level.is_gilded_cell(cell) and cell not in level.cane_cells and cell not in level.key_cells and cell not in level.watch_cells: rock(p,grid_scale())
	if cell==level.target and state.fruit_remaining==0:
		const PLANTING_SOIL := preload("res://art/grass_texture_study/planting_soil.png")
		const FERTILIZED_SOIL := preload("res://art/grass_texture_study/fertilized_soil.png")
		var soil := FERTILIZED_SOIL if state.fertilized else PLANTING_SOIL
		var tint := surface_light_tint(cell)
		if not state.fertilized and state.seed!=level.target and state.seed_reveal_age<0.0: tint=tint.darkened(0.17)
		var half_tile := TILE*grid_scale()
		draw_texture_rect(soil,Rect2(p-half_tile,half_tile*2),false,tint)
	if cell==level.target:
		if state.fruit_remaining>0 and state.fruit_fall>=1.0:
			var on_ground := state.fruit_remaining - int(state.ant_piece_age>=0.0)
			draw_fruit(p,float(on_ground)/level.fruit_pieces)
		if state.seed_reveal_age>=0.0: draw_seed_reveal(p)
	if cell==state.seed:
		if cell==level.target and staged_plant(): draw_plant(p)
		else: draw_bean(p)
	if state.bloomed and cell==level.target and not staged_plant(): draw_flower(p)

# Merge moving sprites into the same back-to-front rows as the scenery.
# Sort by the ground contact point, including while travelling between cells.
func draw_surface_objects() -> void:
	var sprites: Array[Dictionary]=[]
	var falling_beetle := state.water_fall_cell!=GameState.ABSENT and state.water_fall_cell==state.beetle
	if state.water_fall_cell!=GameState.ABSENT:
		var age := state.water_fall_age-(WALK_STEP_SECONDS if falling_beetle else 0.0)
		if age>=0.0 and age<WATER_SPLASH_SECONDS:
			var at := iso(Vector2(state.water_fall_cell),1)
			sprites.append({"y":at.y,"draw":draw_water_fall.bind(at,age,falling_beetle)})
	if inside(state.beetle) and (not falling_beetle or state.water_fall_age<WALK_STEP_SECONDS):
		var p := iso(Vector2(state.beetle),1)
		if state.resin_trap_age>=0:
			sprites.append({"y":p.y,"draw":draw_beetle_in_amber.bind(p,Vector2i.ZERO,state.resin_trap_age)})
		else:
			var at := beetle_push_position(p)
			if state.ball_push.is_empty() and last_step_at>=0:
				at=iso(Vector2(step_from),1).lerp(p,smoothstep(0.0,WALK_STEP_SECONDS,visual_clock-last_step_at))
			sprites.append({"y":at.y,"draw":draw_beetle.bind(at)})
	for index in range(state.rivals.size()):
		if departure_age>=0 and index==0: continue
		if state.rival_theft.get("index",-1)==index: continue
		var rival: Dictionary=state.rivals[index]
		var p := iso(Vector2(rival.cell),1)
		if rival.get("trapped",false):
			sprites.append({"y":p.y,"draw":draw_beetle_in_amber.bind(p,rival.facing,rival.get("amber_age",AMBER_SET_SECONDS))})
		else:
			var at := iso(Vector2(rival.get("from",rival.cell)),1).lerp(p,smoothstep(0.0,SLIDE_SECONDS,float(rival.get("age",SLIDE_SECONDS))))
			sprites.append({"y":at.y,"draw":draw_beetle.bind(at,rival.facing,true)})
	if level.ant_nest!=GameState.ABSENT: queue_ants(sprites)
	queue_surface_dung(sprites)
	sprites.sort_custom(func(a: Dictionary,b: Dictionary): return a.y<b.y)
	var next := 0
	for depth in range(15):
		var row_y := iso(Vector2(depth,0),1).y
		while next<sprites.size() and sprites[next].y<row_y:
			sprites[next].draw.call()
			next+=1
		for x in range(maxi(0,depth-7),mini(7,depth)+1):
			var cell := Vector2i(x,depth-x)
			draw_surface(cell,iso(Vector2(cell),1))
	while next<sprites.size():
		sprites[next].draw.call()
		next+=1

const CANE_TEXTURE := preload("res://art/keepsakes/fathers_walking_cane.png")
const KEY_TEXTURE := preload("res://art/keepsakes/old_room_key.png")
const WATCH_TEXTURE := preload("res://art/keepsakes/chained_pocket_watch.png")

func keepsake_tint(texture: Texture2D) -> Color:
	# Lift the gold against grass and soil while retaining the pixel shading.
	if texture==KEY_TEXTURE: return Color(1.95,1.80,1.40,1.0)
	if texture==WATCH_TEXTURE: return Color(1.35,1.30,1.12,1.0)
	return Color.WHITE


func draw_keepsake(texture: Texture2D, cells: Array[Vector2i], faces_left := false) -> void:
	var first := iso(Vector2(cells.front()),1)
	var last := iso(Vector2(cells.back()),1)
	var size := texture.get_size()*grid_scale()
	var rect := Rect2(((first+last-size)*0.5).round(),size)
	if (last.x<first.x)!=faces_left: rect.size.x=-size.x
	if last.y<first.y: rect.size.y=-size.y
	draw_texture_rect(texture,rect,false,keepsake_tint(texture))

func draw_walking_cane() -> void:
	draw_keepsake(CANE_TEXTURE,level.cane_cells)

func draw_antique_key() -> void:
	draw_keepsake(KEY_TEXTURE,level.key_cells)

func draw_pocket_watch() -> void:
	draw_keepsake(WATCH_TEXTURE,level.watch_cells,true)

func draw_mycelium(p: Vector2, light_tint: Color) -> void:
	var s := grid_scale()
	var shape := Transform2D(Vector2(s,0),Vector2(0,s),p.round())
	var thread := Color(LEAF.lerp(SUN,0.32)*light_tint,0.58)
	for strand in [
		[Vector2(-16,3),Vector2(-11,1),Vector2(-7,2),Vector2(-3,0)],
		[Vector2(-11,1),Vector2(-10,-2),Vector2(-7,-3)],
		[Vector2(3,6),Vector2(7,4),Vector2(12,4),Vector2(16,2)],
		[Vector2(7,4),Vector2(9,1)],
	]:
		draw_polyline(shape*PackedVector2Array(strand),thread,s)

func draw_mushroom(p: Vector2) -> void:
	var s := grid_scale()
	var shape := Transform2D(Vector2(s,0),Vector2(0,s),p.round())
	draw_colored_polygon(shape*PackedVector2Array([Vector2(-11,1),Vector2(0,-3),Vector2(12,0),Vector2(6,5),Vector2(-6,5)]),SOIL_DARK)
	draw_rect(Rect2(shape*Vector2(-5,-18),Vector2(11,21)*s),CLAY)
	draw_rect(Rect2(shape*Vector2(-3,-17),Vector2(7,18)*s),SUN.lerp(BRANCH,0.38))
	var cap := PackedVector2Array([Vector2(-18,-13),Vector2(-16,-20),Vector2(-11,-27),Vector2(-4,-31),Vector2(6,-31),Vector2(14,-26),Vector2(18,-18),Vector2(18,-13),Vector2(10,-10),Vector2(-9,-10)])
	draw_colored_polygon(shape*cap,SOIL_DARK)
	draw_colored_polygon(shape*PackedVector2Array([Vector2(-15,-15),Vector2(-12,-23),Vector2(-4,-29),Vector2(6,-29),Vector2(12,-24),Vector2(15,-16),Vector2(8,-13),Vector2(-8,-13)]),SALMON)
	for point in [Vector2(-8,-23),Vector2(2,-26),Vector2(8,-19),Vector2(-3,-18)]:
		draw_rect(Rect2(shape*point,Vector2(3,2)*s),SUN)

func draw_surface_water(p: Vector2, half_tile: Vector2, tint := Color.WHITE) -> void:
	const WATER_TILE := preload("res://assets/art_study/pixel/surface_water.png")
	draw_texture_rect(WATER_TILE,Rect2((p-half_tile).round(),half_tile*2),false,tint)

func start_water_fall(cell: Vector2i) -> void:
	state.water_fall_cell=cell
	state.water_fall_age=0.0
	state.message="The beetle fell into the water." if cell==state.beetle else "The dung sank into the water."
	cancel_surface_walk()

func draw_water_fall(p: Vector2, age: float, beetle: bool) -> void:
	var s := beetle_pixel_scale()
	var sink := smoothstep(0.0,0.30,age)
	if sink<1.0:
		var texture := Beetles.HERO_SHEET if beetle else BallSprite.TEXTURE
		var size := Beetles.FRAME_SIZE if beetle else BallSprite.FRAME_SIZE
		var frame := Vector2(2,DIRECTIONS.find(state.beetle_facing))*size if beetle else Vector2.ZERO
		var feet := Beetles.BEETLE_ANCHOR if beetle else BallSprite.CONTACT-Vector2(0,4)
		var top := (p-feet*s+Vector2.DOWN*sink*size.y*s).round()
		var visible := Vector2(size.x,clampf((p.y+6*s-top.y)/s,0.0,size.y))
		if visible.y>0:
			draw_texture_rect_region(texture,Rect2(top,visible*s),Rect2(frame,visible))
	var t := clampf(age/WATER_SPLASH_SECONDS,0.0,1.0)
	var ripple := PackedVector2Array()
	for i in range(13):
		var radial := Vector2.from_angle(TAU*i/12.0)
		ripple.append((p+radial*Vector2(19,7)*s*lerpf(0.15,1.0,t)).round())
	draw_polyline(ripple,Color(WATER,1.0-t),maxf(1,s))
	for i in range(7):
		var radial := Vector2.from_angle(TAU*i/7.0)
		var offset := radial*Vector2(17,5)*t-Vector2.DOWN*sin(PI*t)*(12+i%3*3)
		draw_rect(Rect2((p+offset*s).round(),Vector2(2,3)*s),Color(Color.WHITE,1.0-t))

func draw_resin_puddle(p: Vector2) -> void:
	var s := grid_scale()
	var shape := Transform2D(Vector2(s,0),Vector2(0,s),p.round())
	var edge := PackedVector2Array([
		Vector2(-23,1),Vector2(-19,-4),Vector2(-9,-8),Vector2(-1,-6),Vector2(8,-8),
		Vector2(16,-5),Vector2(24,0),Vector2(19,5),Vector2(10,8),Vector2(1,7),
		Vector2(-8,9),Vector2(-18,6)
	])
	draw_colored_polygon(shape*edge,CLAY)
	var inner := Transform2D(Vector2(s*0.91,0),Vector2(0,s*0.75),p-Vector2(0,s))
	draw_colored_polygon(inner*edge,BLOOM)
	draw_line(shape*Vector2(-15,-2),shape*Vector2(-8,-4),SUN,2*s)
	draw_rect(Rect2(shape*Vector2(-5,-4),Vector2(3,1)*s),SUN)
	var glint := 0.45+0.25*sin(visual_clock*2.2+p.x)
	draw_rect(Rect2(shape*Vector2(9,-4),Vector2(4,2)*s),Color(SUN,glint))
	draw_rect(Rect2(shape*Vector2(5,3),Vector2(3,2)*s),SAND)

# Shell profile in beetle sprite pixels, measured from the foot anchor.
const AMBER_SHELL := [
	Vector2(-23,0),Vector2(-23,-19),Vector2(-21,-25),Vector2(-14,-31),
	Vector2(-6,-32),Vector2(12,-31),Vector2(19,-28),Vector2(23,-22),
	Vector2(23,1),Vector2(21,6),Vector2(15,11),Vector2(7,13),
	Vector2(-7,13),Vector2(-16,10),Vector2(-21,6)
]

func beetle_pixel_scale() -> float:
	return TILE.x*grid_scale()/28.0

func draw_beetle_in_amber(p: Vector2, rival_facing: Vector2i, amber_age: float) -> void:
	var rise := smoothstep(0.0,AMBER_SET_SECONDS,amber_age)
	var s := beetle_pixel_scale()
	var shape := Transform2D(Vector2(s,0),Vector2(0,s*rise),p)
	var shell := shape*PackedVector2Array(AMBER_SHELL)
	if rise>0.0: draw_colored_polygon(shell,Color(BLOOM,0.74))
	var rival := rival_facing!=Vector2i.ZERO
	var facing := rival_facing if rival else state.beetle_facing
	Beetles.draw(self,p,DIRECTIONS.find(facing),rival,false,0.0,1.0,s*lerpf(1.0,0.94,rise))
	if rise<=0.0: return
	draw_colored_polygon(shell,Color(BLOOM,0.30))
	var rim := PackedVector2Array([Vector2(-23,0),Vector2(-21,6),Vector2(-16,10),Vector2(-7,13),Vector2(7,13),Vector2(15,11),Vector2(21,6),Vector2(23,1),Vector2(13,7),Vector2(1,9),Vector2(-12,7)])
	draw_colored_polygon(shape*rim,Color(CLAY,0.55))
	shell.append(shell[0])
	draw_polyline(shell,SAND,s)
	draw_polyline(shape*PackedVector2Array([Vector2(-19,-20),Vector2(-15,-25),Vector2(-8,-28)]),SUN,2*s)
	draw_line(shape*Vector2(18,-5),shape*Vector2(20,-10),Color(SUN,0.72),s)

func queue_ants(sprites: Array[Dictionary]) -> void:
	var s := grid_scale()
	var nest := iso(Vector2(level.ant_nest),1)
	sprites.append({"y":nest.y,"draw":draw_ant_nest.bind(nest,s)})
	var path: Array[Vector2i]=[]
	if state.fruit_remaining>0: path=fruit_ant_path()
	if path.is_empty(): path=ant_path_to(level.ant_cheese)
	var moving_to: Variant=state.ball_push.get("ant_to")
	var absorbed: bool=state.ball_push.get("ant_absorbed",false)
	for cell in state.ant_sections:
		if cell==moving_to and not absorbed: continue
		var carrying := cell in path
		sprites.append({"y":iso(Vector2(cell),1).y,"draw":draw_ant_section.bind(Vector2(cell),state.ant_walk.get(cell,{}),carrying,s,not carrying)})
	if moving_to!=null:
		var progress := ball_push_progress()
		var at := Vector2(state.ball_push.ant_from).lerp(Vector2(moving_to),progress)
		var opacity := 1.0-smoothstep(0.55,1.0,progress) if absorbed else 1.0
		sprites.append({"y":iso(at,1).y,"draw":draw_ant_section.bind(at,state.ball_push.ant_walk,false,s,false,opacity)})
	if not state.ant_retreat.is_empty(): queue_ant_retreat(sprites,s)

func draw_ant_cheese(p: Vector2) -> void:
	const CHEESE := preload("res://art/cheese_study/cheese.png")
	var s := grid_scale()
	var top_left := (p-Vector2(18,17)*s).round()
	draw_texture_rect(CHEESE,Rect2(top_left,CHEESE.get_size()*s),false)

func draw_ant_nest(p: Vector2, s: float) -> void:
	var shape := Transform2D(Vector2(s,0),Vector2(0,s),p.round())
	var mound := PackedVector2Array([
		Vector2(-23,3),Vector2(-23,0),Vector2(-18,-3),Vector2(-14,-4),
		Vector2(-11,-9),Vector2(-8,-13),Vector2(-2,-15),Vector2(6,-15),
		Vector2(12,-12),Vector2(17,-6),Vector2(23,-1),Vector2(23,4),
		Vector2(16,8),Vector2(5,11),Vector2(-10,10),Vector2(-20,7)
	])
	draw_colored_polygon(shape*mound,SOIL)
	draw_colored_polygon(shape*PackedVector2Array([
		Vector2(-22,0),Vector2(-14,-4),Vector2(-8,-13),Vector2(-2,-15),
		Vector2(6,-15),Vector2(12,-12),Vector2(17,-6),Vector2(22,-1),
		Vector2(15,4),Vector2(7,1),Vector2(-7,2),Vector2(-14,5)
	]),CLAY)
	draw_colored_polygon(shape*PackedVector2Array([
		Vector2(-13,-4),Vector2(-8,-13),Vector2(-2,-15),Vector2(6,-15),
		Vector2(11,-12),Vector2(2,-11),Vector2(-5,-9),Vector2(-8,-4)
	]),BRANCH)
	var rim := PackedVector2Array([
		Vector2(-10,4),Vector2(-10,-3),Vector2(-7,-8),Vector2(-3,-11),Vector2(4,-11),
		Vector2(8,-8),Vector2(11,-3),Vector2(11,4),Vector2(5,7),Vector2(-5,7)
	])
	draw_colored_polygon(shape*rim,BRANCH)
	draw_colored_polygon(shape*PackedVector2Array([
		Vector2(-8,3),Vector2(-8,-3),Vector2(-5,-7),Vector2(-2,-9),Vector2(3,-9),
		Vector2(6,-7),Vector2(9,-3),Vector2(9,3),Vector2(4,5),Vector2(-4,5)
	]),SOIL_DARK)
	for grain: Vector2 in [Vector2(-17,1),Vector2(-13,6),Vector2(13,-4),Vector2(17,2),Vector2(12,7)]:
		draw_rect(Rect2(shape*grain,Vector2(3,2)*s),BRANCH)

func queue_ant_retreat(sprites: Array[Dictionary],s: float) -> void:
	var last := state.ant_retreat.size()-1
	var travelled := state.ant_retreat_age/ANT_WALK_SECONDS
	for index in range(state.ant_retreat_phases.size()):
		for slot in range(ANT_COUNT):
			var start_phase := fposmod(state.ant_retreat_phases[index]+float(slot)/ANT_COUNT,1.0)
			var progress := index+start_phase+travelled
			if progress>=last+0.5: continue
			var step := floori(progress)
			var phase := progress-step
			var p := iso(Vector2(state.ant_retreat[step]),1)
			var next := iso(Vector2(state.ant_retreat[mini(step+1,last)]),1)
			var previous := level.target if step==0 else state.ant_retreat[step-1]
			var entry := iso(Vector2(previous),1)-p
			var exit := next-p if step<last else -entry
			var opacity := 1.0-smoothstep(0.31,0.5,phase) if step==last else 1.0
			sprites.append({"y":p.y,"draw":draw_ant_step.bind(p,entry,exit,phase,slot%2,s,SALMON,opacity)})

func draw_ant_section(at: Vector2, walk: Dictionary, carrying: bool, s: float, idle := false, opacity := 1.0) -> void:
	var p := iso(at,1)
	var entry := iso(at+walk.get("from",Vector2.LEFT),1)-p
	var exit := iso(at+walk.get("to",Vector2.RIGHT),1)-p
	var cheese: bool=walk.get("cheese",false)
	for slot in range(ANT_COUNT):
		var phase := fposmod(walk.get("phase",ANT_REST_PHASE)+float(slot)/ANT_COUNT,1.0)
		var fidget := visual_clock*3.0+at.x*1.9+at.y*0.8+slot*1.15 if idle else -1.0
		if cheese and slot%2==1:
			draw_ant_step(p,exit,entry,phase,0,s,Color.TRANSPARENT,opacity,fidget)
		else:
			var cargo := (SUN if cheese else SALMON) if carrying else Color.TRANSPARENT
			draw_ant_step(p,entry,exit,phase,slot%2,s,cargo,opacity,fidget)

func draw_ant_step(p: Vector2, entry: Vector2, exit: Vector2, phase: float, lane: int, s: float, cargo: Color, opacity: float, fidget := -1.0) -> void:
	var leg := entry if phase<0.5 else exit
	var heading := (-entry.normalized()).slerp(exit.normalized(),smoothstep(0.38,0.62,phase))
	var side := Vector2(-heading.y,heading.x)
	var offset := leg*absf(phase-0.5)+side*(lane-0.5)*6.0*s
	var gait := 1.0 if int(phase*12)%2==0 else -1.0
	if fidget>=0.0:
		offset+=heading*maxf(0.0,sin(fidget))*1.4*s
		gait=sin(fidget*2.0)*0.65
	draw_small_ant(p+offset,heading,s,gait,cargo,opacity)

func draw_small_ant(centre: Vector2, heading: Vector2, s: float, gait: float, cargo: Color, opacity: float) -> void:
	var size := Vector2(8,8)*s
	var dest := Rect2((centre-size*0.5).round(),size)
	if heading.x<0: dest.size.x=-dest.size.x
	if heading.y<0: dest.size.y=-dest.size.y
	var frame_x := 0 if gait>=0 else 8
	draw_texture_rect_region(SURFACE_ANT,dest,Rect2(frame_x,0,8,8),Color(1,1,1,opacity))
	if cargo.a>0.0:
		var piece := (centre-heading*2*s-Vector2(1,3)*s).round()
		draw_rect(Rect2(piece,Vector2(3,3)*s),Color(cargo,opacity))
		draw_rect(Rect2(piece,Vector2(1,1)*s),Color(SUN,opacity))

func draw_fruit(p: Vector2, fullness: float) -> void:
	const APPLE := preload("res://art/apple_study/apple.png")
	if fullness<=0.0: return
	var s := grid_scale()
	var origin_px := (p-Vector2(20,40)*s).round()
	if fullness>=1.0:
		draw_texture_rect(APPLE,Rect2(origin_px,APPLE.get_size()*s),false)
		return

	# Expose a stepped edge of flesh as chunks leave the existing right-hand bite.
	var cut_x := 28.75 if fullness>0.5 else 22.5
	for y in range(APPLE.get_height()):
		var bite := maxi(0,7-absi(y-24)/2) + maxi(0,3-absi(y-33))
		var edge := clampi(roundi(cut_x)-bite,1,APPLE.get_width())
		if y<13 and cut_x>=22.0: edge=APPLE.get_width()
		var strip := Rect2(0,y,edge,1)
		draw_texture_rect_region(APPLE,Rect2(origin_px+strip.position*s,strip.size*s),strip)
		# The cut face stays inside the red body, clear of the leaf and stem.
		if y>=14 and y<=33 and edge>=7:
			var depth := mini(3,1+mini(y-14,33-y))
			var flesh := Color("f2ce87") if y<29 else Color("d8a463")
			draw_rect(Rect2(origin_px+Vector2(edge-depth,y)*s,Vector2(depth,1)*s),flesh)

func draw_canopy_fruit() -> void:
	if state.fruit_remaining<=0 or state.fruit_fall>=1.0: return
	var s := grid_scale()
	var cell := Vector2(level.target)
	var support := iso(cell,0)
	var start := support+Vector2(0,44)*s
	# Stationary apples are drawn below the translucent leaves by draw_canopy_board.
	if state.fruit_fall<0.0: return
	var landing := iso(cell,1)
	var fall := minf(state.fruit_fall/0.78,1.0)
	var impact := clampf((state.fruit_fall-0.78)/0.22,0.0,1.0)
	var above_soil := Vector2(0,4)*s
	var at := start.lerp(landing-above_soil,fall*fall)+above_soil*smoothstep(0.0,1.0,impact)
	draw_fruit(at,1.0)
	if impact>0.0:
		for i in range(6):
			var offset := Vector2.from_angle(i*TAU/6.0)*Vector2(23,9)*impact*s
			draw_rect(Rect2((landing+offset).round(),Vector2(3,2)*s),Color(CLAY,1.0-impact))

func draw_seed_reveal(p: Vector2) -> void:
	var s := grid_scale()
	var t := clampf(state.seed_reveal_age/SEED_REVEAL_SECONDS,0.0,1.0)
	var peel := smoothstep(0.0,0.72,t)
	draw_bean(p+Vector2(0,-sin(t*PI)*5)*s,s*lerpf(0.76,1.0,peel),false)
	for side in [-1,1]:
		var rim := p+Vector2(side*lerpf(4,20,peel),-7-6*sin(peel*PI))*s
		poly([rim+Vector2(0,6)*s,rim+Vector2(side*6,3)*s,rim+Vector2(side*5,-5)*s,rim+Vector2(-side*3,-6)*s],Color(SALMON,1.0-peel))
		for i in range(3):
			var crumb := p+Vector2(side*(7+i*5)*peel,-8+(6+i*2)*peel)*s
			draw_rect(Rect2(crumb.round(),Vector2(2,2)*s),Color(BRANCH,1.0-peel))

func draw_flower(p: Vector2) -> void:
	var progress := flower_progress()
	if progress<=0: return
	var stem := smoothstep(0.0,0.48,progress)
	var tip := p-Vector2(0,7+27*stem)
	draw_line(p,tip,SPROUT,3)
	var leaves := smoothstep(0.15,0.6,progress)
	if leaves>0.05:
		for side in [-1,1]:
			var base := p-Vector2(0,12+side*3)
			poly([base,base+Vector2(side*10,-7)*leaves,base+Vector2(side*9,-1)*leaves],GRASS)
	var unfurl := smoothstep(0.48,1.0,progress)
	if progress<0.48:
		draw_rect(Rect2(tip-Vector2(3,4),Vector2(6,7)),LEAF)
	else:
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var size := Vector2.ONE*lerpf(2,8,unfurl)
			draw_rect(Rect2((tip+direction*6*unfurl-size*0.5).round(),size.ceil()),BLOOM)
		draw_rect(Rect2(tip-Vector2(3,3),Vector2(6,6)),SUN)

func draw_bean(p: Vector2, s := 1.0, germinate := true) -> void:
	var beat := 1.0
	if state.watered and not state.fertilizer_burned and state.plant_growth<1.0:
		var phase := fposmod(visual_clock,0.85)
		beat+=0.13*exp(-pow((phase-0.12)/0.065,2))+0.07*exp(-pow((phase-0.30)/0.075,2))
	const SEED := preload("res://art/plant_bloom_study/heart_seed.png")
	const WILTED := preload("res://art/plant_bloom_study/heart_seed_wilted.png")
	var texture := WILTED if state.fertilizer_burned else SEED
	var size := texture.get_size()*s*beat
	draw_texture_rect(texture,Rect2((p-size*0.5).round(),size),false)

func plant_height() -> float:
	var watered := smoothstep(0.0,1.0,state.plant_growth)
	var lit := smoothstep(1.0,2.0,state.plant_growth)
	return 26.0*watered+(BUD_HEIGHT-26.0)*lit

func draw_plant(p: Vector2) -> void:
	var s := grid_scale()
	if state.plant_growth>=2.0 and not state.fertilizer_burned:
		PlantBloom.draw(self,p,s,flower_progress()*BLOOM_SECONDS)
		return
	if state.plant_growth>0.0 and not state.fertilizer_burned:
		var seed_size := 1.0-smoothstep(0.0,1.0,state.plant_growth)
		if seed_size>0.1: draw_bean(p,s*seed_size,false)
		PlantBloom.draw_growth(self,p,s,state.plant_growth)
		return
	var water_growth := smoothstep(0.0,1.0,state.plant_growth)
	var light_growth := smoothstep(1.0,2.0,state.plant_growth)
	draw_bean(p+Vector2(0,2*water_growth)*s,s*lerpf(1.0,0.58,water_growth),false)
	if state.plant_growth<=0.0: return
	var height := plant_height()
	var base := p+Vector2(2,-2)*s
	var joint := p+Vector2(-2*water_growth,-height*0.52)*s
	var tip := p-Vector2(0,height)*s
	var stem := PackedVector2Array([base.round(),joint.round(),tip.round()])
	draw_polyline(stem,CLAY if state.fertilizer_burned else FOREST_DEEP,4*s)
	draw_polyline(stem,SAND if state.fertilizer_burned else SPROUT,2*s)
	var leaf_size := (16.0*water_growth+6.0*light_growth)*s
	if leaf_size>0.5:
		draw_plant_leaf(joint,-1,leaf_size)
		draw_plant_leaf(joint.lerp(tip,0.22),1,leaf_size*0.93)
	if light_growth>0.12:
		draw_plant_leaf(joint.lerp(tip,0.65),-1,leaf_size*light_growth*0.58)
		draw_plant_leaf(joint.lerp(tip,0.76),1,leaf_size*light_growth*0.54)
	var bud := smoothstep(1.35,2.0,state.plant_growth)
	if bud>0.0 and not state.fertilizer_burned: draw_plant_bud(tip,bud*s)

func draw_plant_leaf(base: Vector2, side: int, size: float) -> void:
	if size<2.0: return
	var point := base+Vector2(side,-0.58)*size
	var blade := PackedVector2Array([
		base.round(),(base+Vector2(side*0.3,-0.58)*size).round(),
		(base+Vector2(side*0.64,-0.72)*size).round(),point.round(),
		(base+Vector2(side*0.78,-0.06)*size).round(),(base+Vector2(side*0.36,0.16)*size).round()
	])
	draw_colored_polygon(blade,SAND if state.fertilizer_burned else LEAF)
	blade.append(blade[0])
	draw_polyline(blade,CLAY if state.fertilizer_burned else FOREST,maxf(1.0,size*0.08))
	draw_line(base.round(),(base.lerp(point,0.8)).round(),CLAY if state.fertilizer_burned else FOREST,maxf(1.0,size*0.07))

func draw_plant_bud(tip: Vector2, s: float) -> void:
	poly([tip+Vector2(-6,-2)*s,tip+Vector2(-4,-7)*s,tip+Vector2(2,-8)*s,tip+Vector2(6,-4)*s,tip+Vector2(6,2)*s,tip+Vector2(1,5)*s,tip+Vector2(-4,3)*s],BLOOM)
	draw_rect(Rect2((tip+Vector2(-3,-5)*s).round(),Vector2(3,2)*s),SUN)
	poly([tip+Vector2(-6,0)*s,tip+Vector2(0,2)*s,tip+Vector2(6,0)*s,tip+Vector2(2,6)*s,tip+Vector2(-2,6)*s],FOREST)

func seed_root_pulse(key: Vector3i) -> float:
	if not state.seed_connected.has(key): return 0.0
	# A slow, smooth contraction once every 1.3 seconds.
	return 0.5-0.5*cos(visual_clock*TAU/1.3)

func root_port_vector(port: int) -> Vector2:
	var d: Vector2i=DIRECTIONS[port]
	return Vector2((d.x-d.y)*TILE.x,(d.x+d.y)*TILE.y)*(0.48 if level.sliding_roots else 0.92)*grid_scale()

func draw_root_water(from: Vector2, to: Vector2, offset: float, pulse: float) -> void:
	var s := grid_scale()
	var width := (1.5+pulse)*s
	draw_line(from.round(),to.round(),WATER_DARK.lerp(WATER,0.3),width)
	if not state.watered: return
	# Neighbouring half segments share one phase so a glint crosses the join.
	var head := fposmod(visual_clock*3.1-offset,2.4)
	var front := minf(head,1.0)
	var back := clampf(head-0.42,0.0,1.0)
	if front>back:
		draw_line(from.lerp(to,back).round(),from.lerp(to,front).round(),WATER,width)
		var highlight := maxf(back,front-0.12)
		draw_line(from.lerp(to,highlight).round(),from.lerp(to,front).round(),WATER.lerp(SUN,0.4),s)

func sliding_cell_position(cell: Vector2i, n: int) -> Vector2:
	if slide_age<1.0 and root_slide_origins.has(Vector3i(cell.x,cell.y,n)):
		return Vector2(root_slide_origins[Vector3i(cell.x,cell.y,n)]).lerp(Vector2(cell),smoothstep(0.0,1.0,slide_age))
	if slide_age<1.0 and Vector3i(cell.x,cell.y,n) in slide_cells:
		return Vector2(cell)-Vector2(slide_direction)*(1.0-smoothstep(0.0,1.0,slide_age))
	if level.sliding_roots and slide_age<1.0 and cell==slide_to and n==state.worm_layer:
		return Vector2(slide_from).lerp(Vector2(slide_to),smoothstep(0.0,1.0,slide_age))
	return Vector2(cell)

func draw_underground(cell: Vector2i,p: Vector2,n: int) -> void:
	var s := grid_scale()
	var key := Vector3i(cell.x,cell.y,n)
	B1.tile(self,B1.SOILS[(cell.x+cell.y)%2],p,s)
	if key==level.water_source or (n==2 and cell in level.underground_water_tiles):
		draw_water_tile(p)
		return
	if level.sliding_roots and level.root_region.has_point(cell):
		if not state.pipes.has(key): B1.tile(self,B1.SLOT,p,s)
	elif cell==level.shaft and level.sliding_roots:
		draw_lift_hole(p)
	if cell==level.shaft and not level.sliding_roots:
		diamond(p,SOIL_DARK,BRANCH)
		for i in range(3): draw_line(p+Vector2(-7,-5+i*5)*grid_scale(),p+Vector2(7,-5+i*5)*grid_scale(),BRANCH,grid_scale())

func draw_water_tile(p: Vector2, size := 1.0) -> void:
	B1.tile(self,B1.WATER,p,grid_scale()*size)

func draw_ant_burrow() -> void:
	if state.layer!=2 or level.ant_burrow.size()<2: return
	var s := grid_scale()
	var entrance := iso(Vector2(level.ant_burrow[0]),2)
	var sink := iso(Vector2(level.ant_burrow[-1]),2)
	var points: Array[Vector2]=[entrance-Vector2(0,22)*s]
	for cell in level.ant_burrow: points.append(iso(Vector2(cell),2))
	for i in level.ant_burrow.size():
		var cell: Vector2i=level.ant_burrow[i]
		var p := iso(Vector2(cell),2)
		var last := level.ant_burrow.size()-1
		var port := DIRECTIONS.find(level.ant_burrow[i+1 if i<last else i-1]-cell)
		if port<0: continue
		if i==0 or i==last:
			var tunnel: Texture2D=B1.TUNNELS[(1<<port)|(1<<(3-port))]
			var left_side := port in [0,2]
			var region := Rect2(0 if left_side else 36,0,36,36)
			draw_texture_rect_region(tunnel,Rect2(p+Vector2(-36 if left_side else 0,-18)*s,region.size*s),region)
		else:
			var previous_port := DIRECTIONS.find(level.ant_burrow[i-1]-cell)
			var texture: Texture2D=B1.TUNNELS.get((1<<port)|(1<<previous_port))
			if texture: B1.tile(self,texture,p,s)
	B1.tile(self,B1.HOLE_BACK,sink,s)
	B1.tile(self,B1.ASCENT_SHAFT,entrance-Vector2(0,11)*s,s)
	B1.tile(self,B1.HOLE_BACK,points[0],s)
	if level.ant_burrow_occupied: draw_burrow_ants(points,s)
	B1.tile(self,B1.HOLE_FRONT,points[0],s)
	B1.tile(self,B1.HOLE_FRONT,sink,s)

func draw_burrow_ants(points: Array[Vector2],s: float) -> void:
	var curve := Curve2D.new()
	curve.bake_interval=2.0*s
	for i in range(points.size()):
		var previous := points[maxi(0,i-1)]
		var next := points[mini(points.size()-1,i+1)]
		var tangent := (next-previous).normalized()
		var handle := minf(points[i].distance_to(previous),points[i].distance_to(next))*0.3
		var incoming := -tangent*handle
		if i==points.size()-1: incoming=Vector2(0,-17)*s
		curve.add_point(points[i],incoming,tangent*handle)
	var length := curve.get_baked_length()
	var count := maxi(1,floori(length/(30*s)))
	var clock := state.burrow_walk_time if level.ant_burrow_retires_after_fruit else visual_clock
	var departure_time := clock if state.burrow_last_departure<0 else state.burrow_last_departure
	var hauling := level.ant_burrow_retires_after_fruit and (state.fruit_remaining==0 or not fruit_ant_path().is_empty())
	for lane in [-1,1]:
		for i in range(count):
			var travel := fposmod(departure_time*12*s+i*length/count,length)+(clock-departure_time)*12*s
			if travel>=length: continue
			var at := travel if lane<0 else length-travel
			var centre := curve.sample_baked(at)
			var heading := (curve.sample_baked(minf(length,at+2*s))-curve.sample_baked(maxf(0,at-2*s))).normalized()
			centre+=heading.orthogonal()*lane*2.4*s
			var opacity := smoothstep(0,10*s,at)*(1.0-smoothstep(length-14*s,length,at))
			var facing := heading if lane<0 else -heading
			var gait := 1.0 if int(visual_clock/0.17+i)%2==0 else -1.0
			var cargo := SALMON if hauling and lane<0 else Color.TRANSPARENT
			draw_small_ant(centre,facing,s,gait,cargo,opacity)

func draw_lift_hole(p: Vector2) -> void:
	var scale_factor := grid_scale()
	var rim := PackedVector2Array()
	for i in range(16):
		var direction := Vector2.from_angle(TAU*i/16.0)
		rim.append(p+direction*Vector2(17,10)*scale_factor)
	draw_colored_polygon(rim,SOIL_DARK.darkened(0.55))
	rim.append(rim[0])
	draw_polyline(rim,BRANCH,2*scale_factor)
	label_at(p+Vector2(-12,-14)*scale_factor,"LIFT",10,UI_TEXT)

func draw_linked_root_block(group: String) -> void:
	var low := Vector2i(8,8)
	var high := Vector2i(-1,-1)
	for key in state.pipes:
		if key.z!=state.layer or state.pipes[key].get("group","")!=group: continue
		low=Vector2i(mini(low.x,key.x),mini(low.y,key.y))
		high=Vector2i(maxi(high.x,key.x),maxi(high.y,key.y))
	var offset := sliding_cell_position(low,state.layer)-Vector2(low)
	var centre := iso((Vector2(low)+Vector2(high))*0.5+offset,state.layer)
	if high-low in [Vector2i(0,1),Vector2i(1,0)]:
		var points := PackedVector2Array()
		for corner in [Vector2(low)-Vector2(0.5,0.5),Vector2(high.x+0.5,low.y-0.5),Vector2(high)+Vector2(0.5,0.5),Vector2(low.x-0.5,high.y+0.5)]:
			points.append(iso(corner+offset,state.layer))
		draw_colored_polygon(points,SOIL_DARK)
		points.append(points[0])
		draw_polyline(points,BRANCH,2*grid_scale())
	else:
		B1.tile(self,B1.QUAD,centre,grid_scale())

func draw_active_roots() -> void:
	if state.layer<2: return
	var scale_factor := grid_scale()
	var has_seed := state.seed==level.target and state.fruit_remaining==0
	var outlet_joined := has_seed and state.root_growth>=1.0
	# Draw all sliding blocks after the board, so later base cells cannot paint over a moving block.
	if level.sliding_roots:
		var drawn_groups: Dictionary={}
		for key in state.pipes:
			if key.z!=state.layer or not level.root_region.has_point(Vector2i(key.x,key.y)): continue
			if key==level.water_source or (key==level.root_outlet and not outlet_joined): continue
			var group: String=state.pipes[key].get("group","")
			if not group.is_empty():
				if not drawn_groups.has(group):
					draw_linked_root_block(group)
					drawn_groups[group]=true
				continue
			var centre := iso(sliding_cell_position(Vector2i(key.x,key.y),state.layer),state.layer)
			B1.tile(self,B1.FIXED if state.pipes[key].get("fixed",false) else B1.MOVABLE,centre,scale_factor)
	for key in state.pipes:
		if key.z!=state.layer: continue
		if key==level.water_source or (key==level.root_outlet and not outlet_joined): continue
		var p := iso(sliding_cell_position(Vector2i(key.x,key.y),state.layer),state.layer)
		var wet := state.wet.has(key)
		var color := BRANCH.lerp(CLAY,0.35) if wet else BRANCH
		var pulse := seed_root_pulse(key)
		var peer := vertical_peer(key)
		if state.pipes.has(peer) and peer.z>state.layer:
			draw_down_root_port(p,color,scale_factor)
		B1.root(self,p,state.pipes[key].ports,scale_factor*(1.0 if level.sliding_roots else 1.9),pulse)
	# The narrow streams sit above the bark and below raised sockets and labels.
	for key in state.pipes:
		if key.z!=state.layer or (key==level.root_outlet and not has_seed): continue
		var p := iso(sliding_cell_position(Vector2i(key.x,key.y),state.layer),state.layer)
		var wet := state.wet.has(key)
		var color := BRANCH.lerp(CLAY,0.35) if wet else BRANCH
		var pulse := seed_root_pulse(key)
		var flow_offset := 2.0*int(state.wet.get(key,0))
		if wet and (key!=level.root_outlet or outlet_joined):
			for port: int in state.pipes[key].ports:
				var d: Vector2i=DIRECTIONS[port]
				var next: Vector3i=key+Vector3i(d.x,d.y,0)
				var joined: bool=(next!=level.root_outlet or outlet_joined) and 3-port in state.pipes.get(next,{}).get("ports",[])
				var end := p+root_port_vector(port)*(1.0 if joined else 0.84)
				if joined and int(state.wet.get(next,state.wet[key]+1))<state.wet[key]:
					draw_root_water(end,p,flow_offset-1.0,pulse)
				else:
					draw_root_water(p,end,flow_offset,pulse)
		if state.pipes[key].get("surface_rock",false):
			draw_linked_rock(p+Vector2(0,-7)*scale_factor,0.65*scale_factor)
		if key==level.root_outlet:
			var start := p-Vector2(0,24)*scale_factor
			var tip := p-Vector2(0,24*(1-state.root_growth))*scale_factor
			B1.outlet(self,p,scale_factor,state.root_growth,pulse)
			if wet and state.root_growth>=1.0:
				draw_root_water(tip,start,flow_offset,pulse)
		var peer := vertical_peer(key)
		if state.pipes.has(peer): draw_root_port(p,peer,color,scale_factor)
	if state.worm_layer==state.layer:
		if state.worm_cells.size()==2:
			var positions: Array[Vector2]=[]
			for i in range(2):
				var at := Vector2(state.worm_cells[i])
				if slide_age<1.0 and worm_slide_from.size()==2: at=Vector2(worm_slide_from[i]).lerp(at,smoothstep(0.0,1.0,slide_age))
				positions.append(iso(at,state.layer))
			var joining := worm_seam_at>=0.0 and state.worm_joined
			var still_whole := worm_seam_at>=0.0 and not state.worm_joined and slide_age==0.0
			var show_joined := (state.worm_joined and (not joining or slide_age>=1.0)) or still_whole
			var body_clock := visual_clock
			if still_whole: body_clock=worm_seam_at
			elif joining and slide_age>=1.0: body_clock=worm_seam_at+SLIDE_SECONDS
			var age := visual_clock-worm_seam_at
			var wrap_progress := clampf((age-SLIDE_SECONDS)/WORM_STITCH_HOLD,0,1) if joining and show_joined else -1.0
			B1.worm(self,positions,show_joined,state.worm_rejoined,body_clock,grid_scale(),wrap_progress)
			if worm_seam_at>=0.0 and not joining:
				var first := iso(Vector2(worm_slide_from[0]),state.layer)
				var second := iso(Vector2(worm_slide_from[1]),state.layer)
				B1.cut_effect(self,first,second,scale_factor,age/(WORM_SPLIT_HOLD+0.12))
		else:
			var at := Vector2(state.worm)
			if level.sliding_roots and slide_age<1.0: at=Vector2(slide_to).lerp(Vector2(slide_from),smoothstep(0.0,1.0,slide_age))
			draw_worm(iso(at,state.layer))

func draw_down_root_port(p: Vector2, color: Color, scale_factor: float) -> void:
	var opening := p+Vector2(0,7)*scale_factor
	var inner := PackedVector2Array()
	var rim := PackedVector2Array()
	var front_lip := PackedVector2Array()
	for i in range(16):
		var radial := Vector2.from_angle(TAU*i/16.0)*scale_factor
		inner.append(opening+radial*Vector2(7.5,3.5))
		rim.append(opening+radial*Vector2(9.0,5.0))
		if i<=8: front_lip.append(opening+radial*Vector2(8.0,4.0))
	draw_colored_polygon(rim,CLAY)
	draw_colored_polygon(inner,SOIL_DARK)
	var bend := PackedVector2Array([p,p+Vector2(1,3)*scale_factor,opening+Vector2(1,1)*scale_factor])
	draw_polyline(bend,SOIL,7*scale_factor)
	draw_polyline(bend,color,4*scale_factor)
	draw_polyline(front_lip,CLAY,3*scale_factor)

func draw_root_port(p: Vector2, peer: Vector3i, color: Color, scale_factor: float) -> void:
	if peer.z>state.layer:
		label_at(p+Vector2(12,12)*scale_factor,"DOWN "+str(peer.z+1),10,UI_TEXT)
		return
	var socket := p-Vector2(0,12)*scale_factor
	draw_line(p,socket,SOIL,7*scale_factor)
	draw_line(p,socket,color,3*scale_factor)
	draw_circle(socket,5*scale_factor,FOREST_DEEP)
	draw_arc(socket,5*scale_factor,0,TAU,12,color,scale_factor)
	draw_polyline(PackedVector2Array([socket+Vector2(-2,1)*scale_factor,socket+Vector2(0,-1)*scale_factor,socket+Vector2(2,1)*scale_factor]),color,scale_factor)
	label_at(socket+Vector2(10,2)*scale_factor,"UP "+str(peer.z+1),10,UI_TEXT)

func direction_buttons_visible() -> bool:
	return not overview and ending_time<0 and view_progress>=1.0 and not chapter_visible

func direction_button_rect(direction: Vector2i) -> Rect2:
	var middle := Vector2.ONE*(SIZE-1)*0.5
	var transform := board_transform()
	var center := transform*iso(middle,state.layer)
	var step := transform*iso(middle+Vector2(direction),state.layer)-center
	var at := (center+step*(SIZE*0.8)).round()
	if step.y>0: at.y+=SOIL_THICKNESS
	return Rect2(at-Vector2(40,31),Vector2(80,62))

func click_direction_button(position: Vector2) -> bool:
	if not direction_buttons_visible(): return false
	for direction: Vector2i in DIRECTIONS:
		if direction_button_rect(direction).has_point(position):
			cancel_surface_walk()
			move_actor(direction)
			queue_redraw()
			return true
	return false

func draw_direction_guides(tint: Color) -> void:
	if not direction_buttons_visible(): return
	var mouse := get_local_mouse_position()
	for i in DIRECTIONS.size():
		var direction: Vector2i=DIRECTIONS[i]
		var rect := direction_button_rect(direction)
		var hot := rect.has_point(mouse)
		var zoom := 1.16 if hot else 1.0
		var color := tint
		var age := visual_clock-guide_flash_at
		if direction==guide_direction and age<0.24:
			if age<0.08:
				color=Color.WHITE
			else:
				color.a=lerpf(0.35,1.0,(age-0.08)/0.16)
		var center := rect.get_center()
		draw_string(font,Vector2(rect.position.x,center.y-5*zoom).round(),KEYS[i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,roundi(25*zoom),color)
		var at := center+Vector2(0,13)*zoom
		var forward := (iso(Vector2(direction),state.layer)-iso(Vector2.ZERO,state.layer)).normalized()
		var side := forward.orthogonal()
		var tip := at+forward*25*zoom
		var neck := tip-forward*15*zoom
		draw_line(at-forward*25*zoom,neck+forward*2*zoom,color,5*zoom)
		draw_colored_polygon(PackedVector2Array([tip,neck+side*9*zoom,neck-side*9*zoom]),color)

func draw_hud() -> void:
	draw_direction_guides(SUN)
	if show_play_hud_bands:
		draw_rect(Rect2(0,0,960,115),FOREST_DEEP)
		draw_rect(Rect2(0,725,960,95),FOREST_DEEP)
	draw_level_selector()
	if level.active_layers.size()>1: draw_layer_shortcut()

func layer_shortcut_rect() -> Rect2:
	return Rect2(22,get_viewport_rect().size.y-59,200,40)

func draw_layer_shortcut() -> void:
	var row := layer_shortcut_rect()
	var target := next_layer()
	var destination := ["Sky","Ground","Underground","Underground B2","Underground B3"]
	var ink := UI_INK if state.layer==0 else UI_TEXT
	var cap := Rect2(row.position+Vector2(3,8),Vector2(48,24))
	draw_rect(cap,ink,false,1)
	draw_string(HEADING_FONT,cap.position+Vector2(0,18),"Shift",HORIZONTAL_ALIGNMENT_CENTER,cap.size.x,16,ink)
	var arrow := Vector2.DOWN if target>state.layer else Vector2.UP
	var center := row.position+Vector2(66,20)
	var tip := center+arrow*7
	draw_line(center-arrow*7,tip,ink,2)
	draw_polyline(PackedVector2Array([tip-arrow*5+Vector2.LEFT*5,tip,tip-arrow*5+Vector2.RIGHT*5]),ink,2)
	draw_string(HEADING_FONT,row.position+Vector2(81,27),destination[target],HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)

func draw_level_selector() -> void:
	if home_requested.has_connections():
		draw_style_box(preload("res://assets/ui/menu_theme.tres").get_stylebox("normal","Button"),HOME_BUTTON)
		draw_string(HEADING_FONT,HOME_BUTTON.position+Vector2(0,23),"Menu",HORIZONTAL_ALIGNMENT_CENTER,HOME_BUTTON.size.x,18,MENU_TEXT)
	var seconds := floori(play_seconds)
	var ink := UI_INK if state.layer==0 and ending_time<0 else UI_TEXT
	var edge := get_viewport_rect().size.x-22
	draw_string(HEADING_FONT,Vector2(edge-240,40),"Time  %02d:%02d" % [floori(seconds/60.0),seconds%60],HORIZONTAL_ALIGNMENT_RIGHT,124,18,ink)
	draw_string(HEADING_FONT,Vector2(edge-106,40),"Moves  %d" % state.moves,HORIZONTAL_ALIGNMENT_RIGHT,106,18,ink)

func handle_level_navigation(event: InputEvent) -> bool:
	var menu_pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE
	var menu_clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and HOME_BUTTON.has_point(event.position) and not chapter_visible
	if (menu_pressed or menu_clicked) and home_requested.has_connections():
		if pause_requested.has_connections(): pause_requested.emit()
		else: home_requested.emit()
		return true
	if level_complete and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		return next_level()
	return false

func actor_cell() -> Vector2i:
	if state.layer==0: return state.caterpillar
	if state.layer==1: return state.beetle
	return state.worm

# UI targets come from the same atomic plan used by keyboard movement.
var exchange_hover_position := Vector2.INF

func two_cell_worm_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary]=[]
	if state.layer<2 or state.layer!=state.worm_layer or not level.sliding_roots or state.worm_cells.size()!=2: return targets
	for direction in DIRECTIONS:
		var plan := two_cell_worm_plan(direction)
		if plan.is_empty(): continue
		for transfer in plan.moves:
			targets.append({"cell":transfer.from,"other":transfer.to,"direction":direction})
	return targets

func underground_click_direction(cell: Vector2i) -> Vector2i:
	if state.worm_cells.size()==2:
		for target in two_cell_worm_targets():
			if target.cell==cell: return target.direction
		return Vector2i.ZERO
	return (cell-state.worm).sign()

func underground_exchange_targets() -> Array[Dictionary]:
	if state.worm_cells.size()==2: return two_cell_worm_targets()
	var targets: Array[Dictionary]=[]
	if state.layer<2 or state.layer!=state.worm_layer or not level.sliding_roots: return targets
	for direction in DIRECTIONS:
		var cell: Vector2i=state.worm+direction
		if can_move(direction) and state.pipes.has(Vector3i(cell.x,cell.y,state.layer)):
			targets.append({"cell":cell,"other":state.worm,"direction":direction})
	return targets

func exchange_arrow_center(target: Dictionary) -> Vector2:
	return (iso(Vector2(target.cell),state.layer)+iso(Vector2(target.other),state.layer))*0.5

func underground_direction_at(position: Vector2) -> Vector2i:
	var local := board_transform().affine_inverse()*position
	var closest := 13.0*grid_scale()
	var direction := Vector2i.ZERO
	for target in underground_exchange_targets():
		var d := local.distance_to(exchange_arrow_center(target))
		if d<closest:
			closest=d
			direction=target.direction
	if direction!=Vector2i.ZERO: return direction
	var cell := cell_at(position,state.layer)
	for target in underground_exchange_targets():
		if target.cell==cell: return target.direction
	return Vector2i.ZERO

func underground_exchange_hints(direction: Vector2i) -> Array[Dictionary]:
	var hints: Array[Dictionary]=[]
	if direction==Vector2i.ZERO: return hints
	for target in underground_exchange_targets():
		if target.direction==direction: hints.append(target)
	return hints

func draw_preview() -> void:
	if actions_locked(): return
	if state.layer==0:
		draw_canopy_preview()
		return
	if state.layer==1 and ground_motion_active(): return
	var sliding_floor := state.layer>=2 and level.sliding_roots
	if state.layer>=2 and state.layer!=state.worm_layer:
		label_at(Vector2(260,580),"Worm is on layer %d. Bring it to the lift first." % (state.worm_layer+1),14,UI_TEXT)
		return
	if sliding_floor: return
	if inside(hover): outline_cell(hover,LEAF if click_cell_available(hover) else SALMON)

func hover_action(cell: Vector2i) -> HoverAction:
	if not click_cell_available(cell): return HoverAction.BLOCKED
	if state.layer==1 and cell==state.ball: return HoverAction.PUSH
	if state.layer>=2 and level.sliding_roots:
		var neighbour := state.worm+(cell-state.worm).sign()
		if state.pipes.has(Vector3i(neighbour.x,neighbour.y,state.layer)): return HoverAction.PUSH
	return HoverAction.WALK

func draw_hover_action() -> void:
	if not inside(hover) or overview or view_progress<1.0 or ending_time>=0 or chapter_visible or actions_locked(): return
	if state.layer>=2 and level.sliding_roots:
		if not exchange_hover_position.is_finite(): return
		var direction := underground_direction_at(exchange_hover_position)
		for target in underground_exchange_hints(direction):
			var centre := exchange_arrow_center(target)
			var forward := (iso(Vector2(target.cell),state.layer)-iso(Vector2(target.other),state.layer)).normalized()
			draw_exchange_arrow(centre,forward,maxf(1.0,grid_scale()))
		return
	var frame := int(visual_clock/0.16)%4
	var action := hover_action(hover)
	var target := hover
	if action!=HoverAction.BLOCKED:
		if state.layer==0: target=canopy_stop(canopy_click_direction(hover))
		elif state.layer>=2: target=state.worm+(hover-state.worm).sign()
	var centre := iso(Vector2(target),state.layer)
	var half_tile_width := iso(Vector2(target)+Vector2.RIGHT,state.layer).x-centre.x
	var scale_factor := maxf(1.0,roundf(half_tile_width/18.0))
	if action==HoverAction.PUSH:
		var step := target-state.beetle if state.layer==1 else state.worm-target
		var forward := (iso(Vector2(target+step),state.layer)-centre).normalized()
		draw_push_arrow(centre,forward,scale_factor)
		return
	var frame_size := Vector2(28,20)
	var dest := Rect2((centre-frame_size*scale_factor*0.5).round(),frame_size*scale_factor)
	draw_texture_rect_region(HOVER_ACTIONS,dest,Rect2(Vector2(28*action,20*frame),frame_size))

func draw_exchange_arrow(centre: Vector2, forward: Vector2, pixel: float) -> void:
	var side := forward.orthogonal()
	var points := PackedVector2Array()
	for vertex: Vector2 in [Vector2(-12,0),Vector2(-5,-5),Vector2(-5,-2),Vector2(5,-2),Vector2(5,-5),Vector2(12,0),Vector2(5,5),Vector2(5,2),Vector2(-5,2),Vector2(-5,5)]:
		points.append((centre+(forward*vertex.x+side*vertex.y)*pixel).round())
	draw_colored_polygon(points,SUN)
	points.append(points[0])
	draw_polyline(points,SOIL_DARK,pixel)

func draw_push_arrow(centre: Vector2, forward: Vector2, pixel: float) -> void:
	var advanced := int(visual_clock/0.28)%2==1
	var origin := centre+forward*(2.0 if advanced else -2.0)*pixel
	var side := forward.orthogonal()
	var points := PackedVector2Array()
	for vertex: Vector2 in [Vector2(-8,-2),Vector2(1,-2),Vector2(1,-5),Vector2(9,0),Vector2(1,5),Vector2(1,2),Vector2(-8,2)]:
		points.append((origin+(forward*vertex.x+side*vertex.y)*pixel).round())
	draw_colored_polygon(points,SUN if advanced else BRANCH)
	points.append(points[0])
	draw_polyline(points,SOIL_DARK,pixel)

func click_cell_available(cell: Vector2i) -> bool:
	if not inside(cell) or actions_locked() or ending_time>=0 or overview or view_progress<1.0: return false
	if state.layer==1:
		if not inside(state.beetle) or not level.has_mechanic("push") or ground_motion_active(): return false
		if cell==state.beetle or cell in level.surface_water_tiles: return false
		if cell==state.ball:
			return distance(cell,state.beetle)==1 and can_move(cell-state.beetle)
		return not surface_route_to(cell).is_empty()
	var delta := cell-actor_cell()
	var direction := canopy_click_direction(cell) if state.layer==0 else underground_click_direction(cell) if state.layer>=2 else Vector2i(signi(delta.x),signi(delta.y))
	return direction!=Vector2i.ZERO and can_move(direction)

func distance(a: Vector2i,b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

func surface_blocks_beetle(cell: Vector2i) -> bool:
	return cell==state.seed or ground_obstacle(cell) or fruit_occupies(cell) or ant_occupies(cell)

func ground_obstacle(cell: Vector2i) -> bool:
	return rival_at(cell) or cell==level.ant_cheese or cell in level.obstacles or cell in state.mushrooms or float(state.fallen_rocks.get(cell,-1.0))>=1.0 or ground_linked_rock(cell)

func rival_at(cell: Vector2i) -> bool:
	for rival in state.rivals:
		if rival.cell==cell: return true
	return false

func has_resin(cell: Vector2i) -> bool:
	return cell in level.resin_tiles and cell not in state.cleared_resin

func advance_rivals() -> void:
	if state.water_fall_cell!=GameState.ABSENT or state.resin_trap_age>=0.0 or state.rival_failed or not state.rival_theft.is_empty() or not inside(state.ball): return
	for index in range(state.rivals.size()):
		var rival: Dictionary=state.rivals[index]
		if rival.get("trapped",false): continue
		var ray: Vector2i=rival.cell+rival.facing
		var resin := GameState.ABSENT
		while inside(ray) and ray not in level.surface_water_tiles and not ground_obstacle(ray) and not fruit_occupies(ray) and not ant_occupies(ray) and ray not in [state.seed,state.beetle]:
			if resin==GameState.ABSENT and has_resin(ray): resin=ray
			if ray==state.ball:
				start_rival_theft(index,resin)
				return
			ray+=rival.facing

func start_rival_theft(thief: int, resin: Vector2i) -> void:
	var rival: Dictionary=state.rivals[thief]
	var trapped := resin!=GameState.ABSENT
	var stop: Vector2i=resin if trapped else state.ball-rival.facing
	var duration := maxf(1.0,float(distance(rival.cell,stop)))*SLIDE_SECONDS
	state.rival_theft={"index":thief,"age":0.0,"facing":-rival.facing,"done":false,"from":rival.cell,"stop":stop,"approach":duration,"trap":trapped}
	state.rival_failed=not trapped
	state.message="The gray beetle is approaching the resin." if trapped else "The gray beetle spotted the dung."

func advance_rival_theft(delta: float) -> void:
	if state.rival_theft.is_empty() or state.rival_theft.done: return
	var theft := state.rival_theft
	theft.age=minf(float(theft.approach)+RIVAL_THEFT_SECONDS,float(theft.age)+delta)
	if theft.age<theft.approach: return
	var rival: Dictionary=state.rivals[theft.index]
	rival.cell=theft.stop
	rival["from"]=rival.cell
	rival["age"]=SLIDE_SECONDS
	if theft.trap:
		rival.trapped=true
		rival.amber_age=minf(AMBER_SET_SECONDS,theft.age-theft.approach)
		state.rival_theft.clear()
		state.message="The gray beetle is trapped in amber."
		return
	state.ball_rolled=true
	theft.done=theft.age>=theft.approach+RIVAL_THEFT_SECONDS
	state.message="The gray beetle stole the dung."

func queue_rival_theft(sprites: Array[Dictionary]) -> void:
	if state.rival_theft.is_empty(): return
	var theft := state.rival_theft
	if theft.age<theft.approach:
		var travel: float=clampf(theft.age/theft.approach,0.0,1.0)
		var at := Vector2(theft.from).lerp(Vector2(theft.stop),travel)
		var p := iso(at,1)
		sprites.append({"y":p.y,"draw":draw_beetle_sprite.bind(p,-theft.facing,true,false,0.0,1.0,true)})
		var ball := iso(Vector2(state.ball),1)
		sprites.append({"y":ball.y,"draw":draw_dung.bind(ball,1.0 if state.ball_rolled else 0.0,state.ball_spin)})
		return
	var progress: float=clampf((theft.age-theft.approach)/RIVAL_THEFT_SECONDS,0.0,1.0)
	var facing: Vector2i=theft.facing
	var direction := (iso(Vector2(-facing),1)-iso(Vector2.ZERO,1)).normalized()
	# Legs push and the ball rolls, but neither leaves its capture cell.
	var effort := sin(progress*TAU*3.0)*sin(progress*PI)
	var ball := iso(Vector2(state.ball),1)+direction*effort*2.5*grid_scale()
	var beetle := iso(Vector2(state.ball)+Vector2(facing)*0.65,1)+direction*effort*grid_scale()
	sprites.append({"y":beetle.y,"draw":draw_beetle_sprite.bind(beetle,facing,true,true,progress*3.0,1.0,not theft.done)})
	sprites.append({"y":ball.y,"draw":draw_dung.bind(ball,1.0,state.ball_spin+signf(direction.x)*progress*TAU,1.0,1.0,progress>0.0 and progress<1.0)})

func defeat_in_progress() -> bool:
	return state.rival_failed or state.water_fall_cell!=GameState.ABSENT or state.resin_trap_age>=0.0 or state.fertilizer_burned or (not state.mushrooms.is_empty() and not inside(state.ball)) or ("pupa" in level.goal_requirements and state.fallen_leaves.has(state.caterpillar))

func defeat_ready() -> bool:
	if state.rival_failed: return state.rival_theft.get("done",false)
	if state.water_fall_cell!=GameState.ABSENT:
		var walk := WALK_STEP_SECONDS if state.water_fall_cell==state.beetle else 0.0
		return state.water_fall_age>=walk+WATER_SPLASH_SECONDS
	if state.resin_trap_age>=0.0: return state.resin_trap_age>=AMBER_SET_SECONDS
	if state.fertilizer_burned: return state.dung_delivery_age<0.0
	if not state.mushrooms.is_empty() and not inside(state.ball): return true
	return "pupa" in level.goal_requirements and float(state.fallen_leaves.get(state.caterpillar,-1.0))>=1.0

func return_from_defeat() -> void:
	if home_requested.has_connections():
		home_requested.emit()
	else:
		var home=load("res://scenes/home.tscn").instantiate()
		home.ready.connect(home.finish_opening,CONNECT_DEFERRED|CONNECT_ONE_SHOT)
		get_tree().change_scene_to_node(home)

func ground_linked_rock(cell: Vector2i) -> bool:
	return state.pipes.get(Vector3i(cell.x,cell.y,2),{}).get("surface_rock",false)

func fruit_occupies(cell: Vector2i) -> bool:
	return cell==level.target and (state.fruit_remaining>0 or state.seed_reveal_age>=0.0)

func ground_cell_busy(cell: Vector2i) -> bool:
	return cell in [state.beetle,state.ball,state.seed,state.ball_push.get("from"),state.ball_push.get("beetle_from")] or fruit_occupies(cell) or ant_occupies(cell)

func fruit_ant_path() -> Array[Vector2i]:
	if state.fruit_fall<1.0 or not ant_path_to(level.ant_cheese).is_empty(): return []
	return ant_path_to(level.target)

func ant_path_to(food: Vector2i) -> Array[Vector2i]:
	# Routes are made from the current ant cells, including after a shove.
	if level.ant_nest==GameState.ABSENT or food==GameState.ABSENT: return []
	var nest := level.ant_nest
	var parents := {nest:nest}
	var pending: Array[Vector2i]=[nest]
	var moving_section: Variant
	if not state.ball_push.get("ant_absorbed",false):
		moving_section=state.ball_push.get("ant_to")
	while not pending.is_empty():
		var cell: Vector2i=pending.pop_front()
		if cell!=nest and distance(cell,food)==1:
			var path: Array[Vector2i]=[cell]
			while cell!=nest:
				cell=parents[cell]
				path.append(cell)
			return path
		for direction: Vector2i in DIRECTIONS:
			var next := cell+direction
			if next in state.ant_sections and next!=moving_section and not parents.has(next):
				parents[next]=cell
				pending.append(next)
	return []

func actions_locked() -> bool:
	return state.water_fall_cell!=GameState.ABSENT or departure_age >= 0.0 or state.fertilizer_burned or state.resin_trap_age>=0.0 or state.rival_failed or not state.rival_theft.is_empty() or (state.fruit_remaining>0 and not fruit_ant_path().is_empty())

func ant_occupies(cell: Vector2i) -> bool:
	return cell==level.ant_nest or cell in state.ant_sections or cell==state.ball_push.get("ant_to") or (
		not state.ant_retreat.is_empty() and state.ant_retreat.find(cell)>=floori(ant_retreat_tail())
	)

func ant_retreat_tail() -> float:
	# The six staggered ants are spaced 1/6 of a tile apart.
	return fposmod(state.ant_retreat_phases[0],1.0/ANT_COUNT)+state.ant_retreat_age/ANT_WALK_SECONDS

func advance_ant_walk(path: Array[Vector2i], food: Vector2i, delta: float) -> void:
	if path.size()>1 and delta>0.0: ants_marched_this_frame=true
	for index in range(path.size()-1):
		var cell := path[index]
		var walk: Dictionary=state.ant_walk.get(cell,{"phase":ANT_REST_PHASE})
		var to := Vector2(path[index+1]-cell)
		walk["to"]=to
		walk["from"]=Vector2((path[index-1] if index>0 else food)-cell)
		walk["cheese"]=food==level.ant_cheese
		walk.phase=fposmod(walk.phase+delta/ANT_WALK_SECONDS,1.0)
		state.ant_walk[cell]=walk

func advance_ant_retreat(delta: float) -> void:
	if state.ant_retreat.is_empty(): return
	state.ant_retreat_age+=delta
	if ant_retreat_tail()>=state.ant_retreat.size()-0.5:
		if level.ant_burrow_retires_after_fruit: state.burrow_last_departure=state.burrow_walk_time
		state.ant_retreat.clear()
		state.ant_retreat_phases.clear()
	elif delta>0.0:
		ants_marched_this_frame=true

func advance_ant(delta: float) -> void:
	advance_ant_retreat(delta)
	var path: Array[Vector2i]=[]
	if state.fruit_remaining>0: path=fruit_ant_path()
	if path.is_empty():
		advance_ant_walk(ant_path_to(level.ant_cheese),level.ant_cheese,delta)
		state.ant_cut_age=-1.0
		state.ant_piece_age=-1.0
		return
	advance_ant_walk(path,level.target,delta)
	if state.ant_piece_age>=0:
		state.ant_piece_age+=delta
		if state.ant_piece_age<(path.size()-1)*ANT_CARRY_SECONDS: return
		state.ant_piece_age=-1.0
		state.fruit_remaining-=1
		if state.fruit_remaining==0:
			state.ant_retreat=path
			state.ant_retreat_age=0.0
			for index in range(path.size()-1):
				var cell := path[index]
				state.ant_retreat_phases.append(state.ant_walk[cell].phase)
				state.ant_sections.erase(cell)
				state.ant_walk.erase(cell)
			state.seed_reveal_age=0.0
			state.message="The last fruit piece is gone. A seed is inside."
		return
	state.ant_cut_age=maxf(0.0,state.ant_cut_age)+delta
	if state.ant_cut_age>=ANT_CUT_SECONDS:
		state.ant_piece_age=0.0
		state.ant_cut_age=-1.0

func linked_root_slide(cell: Vector2i,direction: Vector2i) -> Dictionary:
	var key := Vector3i(cell.x,cell.y,state.layer)
	var group: String=state.pipes.get(key,{}).get("group","")
	if group.is_empty(): return {}
	var cells: Array[Vector3i]=[]
	for member in state.pipes:
		if member.z==key.z and state.pipes[member].get("group","")==group: cells.append(member)
	var offset := Vector3i(direction.x,direction.y,0)
	for member in cells:
		var next: Vector3i=member-offset
		if state.pipes[member].get("fixed",false) or state.pipes[member].get("surface_rock",false): return {}
		if not level.root_region.has_point(Vector2i(next.x,next.y)) or (state.pipes.has(next) and next not in cells): return {}
	var far := key
	while far+offset in cells: far+=offset
	return {"cells":cells,"worm":Vector2i(far.x,far.y)}

func two_cell_worm_plan(delta: Vector2i) -> Dictionary:
	return preload("res://scripts/b1_worm_motion.gd").plan(level.root_region,state.pipes,state.layer,state.worm_cells,state.worm_joined,delta)

func apply_two_cell_worm(delta: Vector2i) -> void:
	var plan := two_cell_worm_plan(delta)
	var old_joined: bool=state.worm_joined
	slide_cells.clear()
	root_slide_origins.clear()
	worm_slide_from.assign(state.worm_cells)
	var moved: Dictionary={}
	for transfer in plan.moves:
		var source := Vector3i(transfer.from.x,transfer.from.y,state.layer)
		var destination := Vector3i(transfer.to.x,transfer.to.y,state.layer)
		moved[destination]=state.pipes[source]
		root_slide_origins[destination]=transfer.from
	for transfer in plan.moves: state.pipes.erase(Vector3i(transfer.from.x,transfer.from.y,state.layer))
	for key in moved:
		state.pipes[key]=moved[key]
		slide_cells.append(key)
	state.worm_cells.assign(plan.worm_cells)
	state.worm_joined=plan.joined
	worm_seam_at=visual_clock if old_joined!=state.worm_joined else -1.0
	if not old_joined and state.worm_joined: state.worm_rejoined=true
	state.worm=state.worm_cells[0]
	slide_age=0.0
	brick_slide_sound.play()
	state.message="The worm split automatically around the obstacle." if old_joined and not state.worm_joined else "The two halves joined automatically." if not old_joined and state.worm_joined else "Slide the roots into the worm's empty cells."

func can_move(delta: Vector2i) -> bool:
	if worm_seam_at>=0 or slide_age<1.0 or ending_time>=0 or state.layer not in level.active_layers: return false
	if actions_locked(): return false
	if not state.caterpillar_run.is_empty(): return false
	if state.layer==0 and not level.has_mechanic("canopy"): return false
	if state.layer==1 and not level.has_mechanic("push"): return false
	if state.layer==1 and ground_motion_active(): return false
	if state.layer>=2 and not level.has_mechanic("roots"): return false
	if distance(delta,Vector2i.ZERO)!=1: return false
	if state.layer>=2 and state.worm_layer!=state.layer: return false
	if state.layer>=2 and level.sliding_roots and state.worm_cells.size()==2:
		return not two_cell_worm_plan(delta).is_empty()
	var next := actor_cell()+delta
	if not inside(next): return false
	if state.layer>=2 and level.sliding_roots:
		if state.worm==level.shaft:
			return next==level.sliding_lift_entry() and not state.pipes.has(Vector3i(next.x,next.y,state.layer))
		if next==level.shaft: return state.worm==level.sliding_lift_entry()
		if not level.root_region.has_point(next): return false
		var pipe: Dictionary=state.pipes.get(Vector3i(next.x,next.y,state.layer),{})
		if pipe.is_empty(): return level.root_empty_cells>1
		if pipe.get("fixed",false): return false
		if not pipe.get("group","").is_empty(): return not linked_root_slide(next,delta).is_empty()
		if pipe.get("surface_rock",false):
			var above := state.worm
			return above not in level.surface_water_tiles and above not in [level.target,level.seed_anchor] and not ground_obstacle(above) and not ground_cell_busy(above)
		return true
	if state.layer==0: return not state.pupated and canopy_step_allowed(state.caterpillar,next)
	if state.layer==1:
		if surface_blocks_beetle(next): return false
		if next==state.ball:
			var pushed := next+delta
			if not inside(pushed) or ground_obstacle(pushed) or fruit_occupies(pushed): return false
			if pushed in state.ant_sections:
				var beyond := pushed+delta
				if not inside(beyond) or beyond in level.surface_water_tiles or ground_obstacle(beyond) or fruit_occupies(beyond) or beyond==state.seed:
					return false
				return beyond==level.ant_nest or not ant_occupies(beyond)
			return not ant_occupies(pushed)
	return true

func save_step() -> void:
	history.append(state.capture())

func cancel_surface_walk() -> void:
	surface_walk.clear()
	surface_walk_delay=0.0

func click_surface(cell: Vector2i) -> void:
	cancel_surface_walk()
	if state.layer!=1 or view_progress<1.0 or overview or ending_time>=0 or actions_locked() or ground_motion_active(): return
	var delta := cell-state.beetle
	if cell==state.ball and distance(cell,state.beetle)==1:
		move_actor(delta)
		return
	if cell==state.beetle: return
	if not inside(cell) or cell==state.ball or surface_blocks_beetle(cell):
		state.message="That tile is occupied. Click the adjacent dung tile to push."
		return
	surface_walk=surface_route_to(cell)
	if surface_walk.is_empty():
		state.message="No walking route. Move the blocking dung yourself."
		return
	advance_surface_walk(0.0)

func surface_route_to(cell: Vector2i) -> Array[Vector2i]:
	var route: Array[Vector2i]=[]
	if not inside(cell) or cell==state.ball or surface_blocks_beetle(cell): return route
	var start := state.beetle
	var parents := {start:start}
	var pending: Array[Vector2i]=[start]
	while not pending.is_empty() and not parents.has(cell):
		var at: Vector2i=pending.pop_front()
		for direction: Vector2i in DIRECTIONS:
			var next := at+direction
			if not inside(next) or parents.has(next) or next==state.ball or surface_blocks_beetle(next): continue
			if next!=cell and (has_resin(next) or next in level.surface_water_tiles): continue
			parents[next]=at
			pending.append(next)
	if not parents.has(cell):
		return route
	var at := cell
	while at!=start:
		route.push_front(at)
		at=parents[at]
	return route

func advance_surface_walk(delta: float) -> void:
	if surface_walk.is_empty(): return
	if state.layer!=1 or overview or view_progress<1.0 or ending_time>=0 or actions_locked():
		cancel_surface_walk()
		return
	if ground_motion_active(): return
	surface_walk_delay-=delta
	if surface_walk_delay>0.0: return
	var next := surface_walk[0]
	var direction := next-state.beetle
	# A route can become blocked while walking. It must never turn into a shove.
	if next==state.ball or distance(next,state.beetle)!=1 or not can_move(direction):
		cancel_surface_walk()
		return
	surface_walk.pop_front()
	move_actor(direction)
	surface_walk_delay=WALK_STEP_SECONDS
	if actions_locked(): cancel_surface_walk()

func undo_move() -> void:
	root_slide_origins.clear()
	worm_seam_at=-1.0
	worm_slide_from.clear()
	slide_cells.clear()
	cancel_surface_walk()
	if history.is_empty(): return
	defeat_hold_left=0.0
	defeat_dialog.hide()
	slide_age=1.0
	last_step_at=-1.0
	var old_layer: int=state.layer
	butterfly_sound.stop()
	if sniff_sound: sniff_sound.stop()
	final_music_finished=false
	if clear_music: clear_music.stop()
	if beetle_step_sound: beetle_step_sound.stop()
	if push_sound: push_sound.stop()
	if brick_slide_sound: brick_slide_sound.stop()
	if leaf_chew_sound: leaf_chew_sound.stop()
	ending_time=-1.0
	level_complete=false
	completion_age=0.0
	chapter_visible=false
	thunder_sound.stop()
	epilogue_age=0.0
	state.restore(history.pop_back())
	var restored_layer: int=state.layer
	state.layer=old_layer
	change_view(restored_layer,overview,true)
	recompute()

func move_actor(delta: Vector2i) -> void:
	guide_direction=delta
	guide_flash_at=visual_clock
	queue_redraw()
	if state.layer==1 and ground_motion_active(): return
	if actions_locked(): return
	if not can_move(delta):
		if not state.caterpillar_run.is_empty(): return
		state.message="Choose a direction with a connected leaf." if state.layer==0 else "Blocked, or not an adjacent step."
		if state.layer>=2 and level.sliding_roots and distance(delta,Vector2i.ZERO)==1 and slide_age>=1.0:
			var cell := state.worm+delta
			var pipe: Dictionary=state.pipes.get(Vector3i(cell.x,cell.y,state.layer),{})
			if pipe.get("fixed",false):
				state.message="This soil block is fixed in place."
			elif pipe.get("surface_rock",false):
				state.message="The rock needs a clear tile directly above the worm."
		return
	save_step()
	if state.layer==0:
		state.facing=delta
		state.caterpillar_run={"stop":canopy_stop(delta),"elapsed":0.0}
		leaf_chew_sound.play()
		return
	elif state.layer==1:
		var next := state.beetle+delta
		step_from=state.beetle
		if last_step_at<0 or visual_clock-last_step_at>=2*Beetles.WALK_FRAME_SECONDS:
			walk_started_at=visual_clock
		last_step_at=visual_clock
		state.beetle_facing=delta
		if next==state.ball:
			push_sound.play()
			state.ball_push={"from":next,"beetle_from":state.beetle,"elapsed":0.0,"shaping":not state.ball_rolled}
			state.ball+=delta
			var section := state.ant_sections.find(state.ball)
			if section>=0:
				var destination := state.ball+delta
				var absorbed := destination==level.ant_nest
				var walk: Dictionary=state.ant_walk.get(state.ball,{})
				if absorbed:
					state.ant_sections.remove_at(section)
				else:
					state.ant_sections[section]=destination
					if not walk.is_empty(): state.ant_walk[destination]=walk
				state.ant_walk.erase(state.ball)
				state.ball_push["ant_from"]=state.ball
				state.ball_push["ant_to"]=destination
				state.ball_push["ant_walk"]=walk
				state.ball_push["ant_absorbed"]=absorbed
		elif next not in level.surface_water_tiles:
			beetle_step_sound.play()
		state.beetle=next
		if next in level.surface_water_tiles:
			start_water_fall(next)
		elif has_resin(next):
			state.resin_trap_age=0.0
			state.message="Trapped in amber."
	else:
		if level.sliding_roots and state.worm_cells.size()==2:
			apply_two_cell_worm(delta)
			finish_step()
			return
		var destination := state.worm+delta
		if level.sliding_roots and state.worm!=level.shaft and destination!=level.shaft:
			var old := Vector3i(state.worm.x,state.worm.y,state.layer)
			var next := old+Vector3i(delta.x,delta.y,0)
			slide_cells.clear()
			var piece: Dictionary=state.pipes.get(next,{})
			if not piece.get("group","").is_empty():
				var plan := linked_root_slide(destination,delta)
				var moved: Dictionary={}
				for key in plan.cells: moved[key-Vector3i(delta.x,delta.y,0)]=state.pipes[key]
				for key in plan.cells: state.pipes.erase(key)
				for key in moved:
					state.pipes[key]=moved[key]
					slide_cells.append(key)
				slide_direction=-delta
				destination=plan.worm
			elif not piece.is_empty():
				state.pipes[old]=piece
				state.pipes.erase(next)
			if not piece.is_empty(): brick_slide_sound.play()
			slide_from=destination
			slide_to=state.worm
			slide_age=0.0
			state.message="The root block slides into your old space." if not piece.is_empty() else "The worm moves into the empty space."
			if ground_linked_rock(slide_to) and state.layer==2: state.message="The rock above moved with the root block."

		elif level.sliding_roots and destination==level.shaft:
			state.message="In the lift. Select another underground layer to travel."
		state.worm=destination
	finish_step()

func select_layer(next: int) -> void:
	if state.water_fall_cell!=GameState.ABSENT or next not in level.active_layers or not state.caterpillar_run.is_empty(): return
	var rides_lift := level.has_mechanic("roots") \
		and state.worm==level.shaft and state.worm_layer in level.worm_layers \
		and next in level.worm_layers and next!=state.worm_layer
	if rides_lift:
		save_step()
		slide_age=1.0
		state.worm_layer=next
		state.message="The lift carried the worm to layer %d." % (next+1)
	change_view(next,overview)
	if rides_lift: finish_step()

func departure_travel() -> float:
	var elapsed := maxf(0.0,departure_age-DEPARTURE_ROLL)
	var cycle := DEPARTURE_PUSH_SECONDS+DEPARTURE_PAUSE_SECONDS
	var steps := floori(elapsed/cycle)
	var within_step := elapsed-steps*cycle
	return minf(departure_steps,steps+smoothstep(0.0,DEPARTURE_PUSH_SECONDS,within_step))

func queue_opening_departure(sprites: Array[Dictionary]) -> void:
	var rival: Dictionary = state.rivals[0]
	var start := Vector2(rival.cell)
	var ball := Vector2(level.opening_dung)
	var direction := (level.opening_dung-Vector2i(rival.cell)).sign()
	var axis := Vector2(direction)
	var contact := ball-axis*0.65
	var approach := smoothstep(DEPARTURE_TURN,DEPARTURE_CONTACT,departure_age)
	var beetle := start.lerp(contact,approach)
	var facing: Vector2i = rival.facing if departure_age < DEPARTURE_TURN else direction
	var pushing := departure_age >= DEPARTURE_CONTACT
	var tiles := departure_travel()
	var travel := axis*tiles
	var opacity := 1.0-smoothstep(departure_steps-0.5,departure_steps,tiles)
	if pushing: facing = -direction
	var moving := (approach>0 and approach<1) or not is_equal_approx(tiles,roundf(tiles))
	var feet := iso(beetle+travel,1)
	sprites.append({"y":feet.y,"draw":draw_beetle_sprite.bind(feet,facing,true,pushing,tiles*0.5,opacity,moving)})
	var base := iso(ball+travel,1)
	sprites.append({"y":base.y,"draw":draw_dung.bind(base,1.0,signf(axis.x-axis.y)*tiles*BALL_SPIN_PER_TILE,1.0,opacity,not is_equal_approx(tiles,roundf(tiles)))})

func queue_surface_dung(sprites: Array[Dictionary]) -> void:
	if departure_age >= 0.0: queue_opening_departure(sprites)
	if not state.rival_theft.is_empty():
		queue_rival_theft(sprites)
	elif inside(state.ball):
		var p := iso(Vector2(state.ball),1)
		var roundness := 1.0 if state.ball_rolled else 0.0
		var angle := state.ball_spin
		var rolling := false
		if not state.ball_push.is_empty():
			var progress := ball_push_progress()
			p=iso(Vector2(state.ball_push.from),1).lerp(p,progress)
			angle+=push_spin()*progress
			rolling = progress>0.0 and progress<1.0
			if state.ball_push.shaping:
				roundness=smoothstep(0.0,DUNG_SHAPE_SECONDS,float(state.ball_push.elapsed))
		sprites.append({"y":p.y,"draw":draw_dung.bind(p,roundness,angle,1.0,1.0,rolling)})
	if state.dung_delivery_age>=0:
		sprites.append({"y":iso(Vector2(level.target),1).y,"draw":draw_dung_delivery})

func ball_push_progress() -> float:
	var shaping := DUNG_SHAPE_SECONDS if state.ball_push.shaping else 0.0
	return smoothstep(shaping,shaping+DUNG_PUSH_SECONDS,float(state.ball_push.elapsed))

func ground_motion_active() -> bool:
	for rival in state.rivals:
		if float(rival.get("age",SLIDE_SECONDS))<SLIDE_SECONDS: return true
	return not state.ball_push.is_empty() or state.dung_delivery_age>=0

func push_spin() -> float:
	var direction: Vector2i=state.ball-state.ball_push.from
	return signf(direction.x-direction.y)*BALL_SPIN_PER_TILE

func beetle_push_position(p: Vector2) -> Vector2:
	if state.ball_push.is_empty(): return p
	var start := iso(Vector2(state.ball_push.beetle_from),1)
	var progress := ball_push_progress()
	var press := smoothstep(0.0,0.08,float(state.ball_push.elapsed))
	var release := smoothstep(0.72,1.0,progress)
	var lean := press*(1.0-release)*15.0*grid_scale()
	return start.lerp(p,progress)+(p-start).normalized()*lean

func advance_ball_push(delta: float) -> void:
	if state.ball_push.is_empty(): return
	state.ball_push.elapsed+=delta
	var duration := DUNG_PUSH_SECONDS+(DUNG_SHAPE_SECONDS if state.ball_push.shaping else 0.0)
	if state.ball_push.elapsed<duration: return
	var shifted_ants := state.ball_push.has("ant_to")
	state.ball_spin+=push_spin()
	state.ball_rolled=true
	state.ball_push.clear()
	if state.ball in level.surface_water_tiles:
		start_water_fall(state.ball)
		state.ball=GameState.ABSENT
		return
	if has_resin(state.ball):
		state.cleared_resin.append(state.ball)
		state.message="The rolling dung clears the resin. This ground is safe now."
	advance_rivals()
	if state.rival_failed: return
	if shifted_ants and state.fruit_remaining>0:
		var path := fruit_ant_path()
		if path.is_empty():
			state.message="Keep joining the ants from the nest to the fruit."
		else:
			state.message="The fruit is connected to the nest."
	if state.ball in level.mycelium_tiles:
		state.mushrooms.append(state.ball)
		state.ball=GameState.ABSENT
		state.message="The mycelium turned the dung into a mushroom."
	elif state.ball==level.target:
		start_dung_delivery()

func start_dung_delivery() -> void:
	recompute()
	state.fertilizer_burned=state.fertilizer_burned or not plant_ready_for_fertilizer()
	state.ball=GameState.ABSENT
	state.dung_delivery_age=0.0
	state.message="Fertilizer came too early. The plant died." if state.fertilizer_burned else "The dung rolls onto the plant and breaks apart."

func deposit_dung() -> void:
	state.fertilized=not state.fertilizer_burned
	state.ball=GameState.ABSENT
	state.dung_delivery_age=-1.0
	state.message="The plant died." if state.fertilizer_burned else "Dung delivered. The soil in the pit is now fertile."

func finish_step() -> void:
	state.moves+=1
	if state.layer==1 and state.ball_push.is_empty(): advance_rivals()
	recompute()
	queue_redraw()

func vertical_peer(k: Vector3i) -> Vector3i:
	return level.root_links.get(k,Vector3i(-1,-1,-1))

func connected_roots(source: Vector3i) -> Dictionary:
	var connected: Dictionary={}
	if not state.pipes.has(source): return connected
	var pending: Array[Vector3i]=[source]
	connected[source]=0
	while not pending.is_empty():
		var k: Vector3i=pending.pop_front()
		var neighbours: Array[Vector3i]=[]
		for port in state.pipes[k].ports:
			var d: Vector2i=DIRECTIONS[port]
			var next := k+Vector3i(d.x,d.y,0)
			if state.pipes.has(next) and 3-port in state.pipes[next].ports: neighbours.append(next)
		var peer := vertical_peer(k)
		if state.pipes.has(peer): neighbours.append(peer)
		for next in neighbours:
			if not connected.has(next):
				connected[next]=connected[k]+1
				pending.append(next)
	return connected

func recompute() -> void:
	var rooted: bool=state.seed==level.target and state.root_growth>=1.0
	state.wet=connected_roots(level.water_source) if level.has_mechanic("roots") else {}
	state.seed_connected=connected_roots(level.root_outlet) if level.has_mechanic("roots") and rooted else {}
	state.watered=rooted and (not level.has_mechanic("roots") or level.water_available or state.wet.has(level.root_outlet))
	LevelGoals.evaluate(level,state,ground_receives_light(level.target))
	if state.rival_failed or state.water_fall_cell!=GameState.ABSENT: state.goal_reached=false
	if state.bloomed: state.message="A little flower, grown from the nutrients you delivered."

func reset_garden() -> void:
	load_level(loaded_definition)

func settlement_controls_locked() -> bool:
	return state.dung_delivery_age>=0.0 or state.goal_reached or ending_time>=0 or level_complete

func in_final_epilogue() -> bool:
	return level_complete and final_music_finished

func _input(event: InputEvent) -> void:
	if not in_final_epilogue(): return
	get_viewport().set_input_as_handled()
	if not epilogue_return_ready(): return
	if event is InputEventKey and event.pressed and not event.echo:
		home_requested.emit()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
		home_requested.emit()

func _unhandled_input(event: InputEvent) -> void:
	if defeat_hold_left>0.0 or defeat_dialog.visible or defeat_in_progress():
		if defeat_dialog.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			return_from_defeat()
		get_viewport().set_input_as_handled()
		return
	if handle_level_navigation(event): return
	if chapter_visible:
		if (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
			chapter_visible=false
		queue_redraw()
		return
	if settlement_controls_locked():
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		exchange_hover_position=event.position
		hover=cell_at(event.position,state.layer)
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if click_direction_button(event.position): return
		if level.active_layers.size()>1 and layer_shortcut_rect().has_point(event.position):
			select_layer(next_layer())
			return
		if view_progress>=1 and not overview:
			var cell := cell_at(event.position,state.layer)
			if inside(cell):
				if state.layer==1:
					click_surface(cell)
				else:
					var delta := cell-actor_cell()
					var direction := canopy_click_direction(cell) if state.layer==0 else underground_direction_at(event.position) if state.layer>=2 and level.sliding_roots else underground_click_direction(cell) if state.layer>=2 else Vector2i(signi(delta.x),signi(delta.y))
					if direction!=Vector2i.ZERO: move_actor(direction)
		queue_redraw()
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_ESCAPE]: cancel_surface_walk()
	match event.keycode:
		KEY_SHIFT,KEY_TAB: select_layer(next_layer())
		KEY_1: select_layer(0)
		KEY_2: select_layer(1)
		KEY_3: select_layer(2)
		KEY_4: select_layer(3)
		KEY_5: select_layer(4)
		KEY_A,KEY_LEFT: move_actor(DIRECTIONS[0])
		KEY_W,KEY_UP: move_actor(DIRECTIONS[1])
		KEY_S,KEY_DOWN: move_actor(DIRECTIONS[2])
		KEY_D,KEY_RIGHT: move_actor(DIRECTIONS[3])
		KEY_Z: undo_move()
		KEY_R: reset_garden()
		KEY_V: change_view(state.layer,not overview)
	hover=cell_at(get_global_mouse_position(),state.layer)
	queue_redraw()

func rock(p: Vector2, s: float=1.0) -> void:
	var pixel := s*TILE.x/28.0
	var rect := Rect2(p-GroundProps.ANCHOR*pixel,GroundProps.ROCK.get_size()*pixel)
	GroundProps.draw(self,GroundProps.ROCK,p,pixel,canopy_occluder_opacity(rect))

func draw_linked_rock(p: Vector2, s: float) -> void:
	rock(p,s)
	draw_rect(Rect2(p+Vector2(-3,-8)*s,Vector2(6,2)*s),BRANCH)

func draw_dung(p: Vector2, roundness: float, angle: float, size: float=1.0, opacity: float=1.0, rolling := false) -> void:
	var pixel_scale := grid_scale()*TILE.x/28.0*size
	if roundness<1.0:
		GroundProps.draw(self,GroundProps.HEAP,p,pixel_scale,opacity*(1.0-roundness))
	if roundness>0.0:
		BallSprite.draw(self,p+Vector2(0,4)*pixel_scale,angle,pixel_scale/2,opacity*roundness,rolling)

func draw_dung_delivery() -> void:
	var ground := iso(Vector2(level.target),1)
	if state.dung_delivery_age < DUNG_ABSORB_AT:
		draw_dung(ground,1.0,state.ball_spin)
		return
	var pixel_scale := grid_scale()*TILE.x/28.0
	BallSprite.draw_crumble(self,ground+Vector2(0,4)*pixel_scale,pixel_scale,state.dung_delivery_age-DUNG_ABSORB_AT)

func draw_beetle(p: Vector2, rival_facing := Vector2i.ZERO, rival := false) -> void:
	draw_beetle_sprite(p,rival_facing,rival)

func draw_beetle_sprite(p: Vector2, rival_facing: Vector2i, rival: bool, _rival_pushing := false, _stride := 0.0, opacity := 1.0, rival_moving := false) -> void:
	var facing := rival_facing if rival else state.beetle_facing
	var moving := rival_moving if rival else not state.ball_push.is_empty() or (last_step_at>=0 and visual_clock-last_step_at<2*Beetles.WALK_FRAME_SECONDS)
	var clock := visual_clock-walk_started_at if moving and not rival else visual_clock
	Beetles.draw(self,p,DIRECTIONS.find(facing),rival,moving,clock,opacity,beetle_pixel_scale())

func draw_worm(p: Vector2) -> void:
	var positions: Array[Vector2]=[p]
	B1.worm(self,positions,false,false,visual_clock,grid_scale())
