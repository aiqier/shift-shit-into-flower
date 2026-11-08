extends Node2D
## Shared board view and controls. Level resources own layouts; GameState owns simulation data.
const LevelDefinition = preload("res://scripts/level_definition.gd")
const GameState = preload("res://scripts/game_state.gd")
const LevelGoals = preload("res://scripts/level_goals.gd")
const LEVELS = [preload("res://levels/first_push.tres"), preload("res://levels/demo.tres")]
@export var level: LevelDefinition = preload("res://levels/demo.tres")
## Horizontal strip of 2:1 grass diamonds. A single diamond texture also works.
@export var grass_tiles: Texture2D
var state: GameState = GameState.new()
var loaded_definition: LevelDefinition

const SIZE := 8
const TILE := Vector2(36,18)
const LAYER_DEPTHS := [0.0,84.0,116.0,148.0,180.0]
const SOIL_THICKNESS := 32.0
const DIRECTIONS := [Vector2i(-1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(1,0)]
const KEYS := ["Q","E","A","D"]
const NAMES := ["CANOPY","SURFACE","ROOT SOIL","DEEP SOIL","WATER BED"]
# Spring Micro-Ecosystem: base colours; light, shadows and transitions may blend them.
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
const CREAM := LEAF
const MUTED := GRASS
var canopy_font: Font
const SEED_FALL_SECONDS := 0.85
const ROOT_GROWTH_SECONDS := 1.25
const LEAF_FALL_SECONDS := 0.78
const PUPA_FILL_HOLD := 0.22
const PUPA_GROW_SECONDS := 0.36
const PUPA_BREATH_SECONDS := 2.4
const SHIFT_SECONDS := 0.65
const END_BLOOM_START := SHIFT_SECONDS
const BLOOM_SECONDS := 2.2
const END_BLOOM_DONE := END_BLOOM_START+BLOOM_SECONDS
const END_CANOPY := END_BLOOM_DONE+0.65
const END_EMERGE := END_CANOPY+SHIFT_SECONDS+1.0
const END_FLIGHT := END_EMERGE+1.2
const END_CUT := END_FLIGHT+2.8
const END_APPROACH := END_CUT+SHIFT_SECONDS
const END_ARRIVE := END_APPROACH+3.4
const END_FINISH := END_ARRIVE+1.0
var view_progress := 1.0
var view_origins: Array[Vector2] = []
var view_scale_from := 1.0
var view_zoom := 1.0
var view_zoom_from := 1.0
var view_offset := Vector2.ZERO
var view_offset_from := Vector2.ZERO
var view_direction := 1.0
var view_snapshot: Texture2D
var ending_time := -1.0
var level_complete := false
var visual_clock := 0.0
var hover := Vector2i(-1,-1)
var history: Array[Dictionary] = []
var overview := false
var slide_age := 1.0
var slide_from := Vector2i.ZERO
var slide_to := Vector2i.ZERO
const SLIDE_SECONDS := 0.22
const DUNG_SHAPE_SECONDS := 0.22
const DUNG_PUSH_SECONDS := 0.25
const ANT_CUT_SECONDS := 0.72
const ANT_VISUAL_SECONDS := 1.4
const ANT_OUTSIDE := -1.35
const ANT_TIP_OFFSET := 0.4
const ANT_NO_FOOD := -2
const DUNG_DELIVERY_SECONDS := 0.95
const CANOPY_STEP_SECONDS := 0.14
var font: Font

func _ready() -> void:
	font=ThemeDB.fallback_font
	var local_font := SystemFont.new()
	local_font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC","sans-serif"])
	canopy_font=local_font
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
	# Keep an untouched restart source, and isolate both it and the live layout from shared resources.
	loaded_definition=definition.duplicate(true) as LevelDefinition
	level=loaded_definition.duplicate(true) as LevelDefinition
	state=GameState.from_level(level) as GameState
	history.clear()
	slide_age=1.0
	ending_time=-1.0
	level_complete=false
	visual_clock=0.0
	hover=Vector2i(-1,-1)
	overview=false
	view_progress=1.0
	view_origins.clear()
	view_scale_from=1.0
	view_zoom=1.0
	view_zoom_from=1.0
	view_offset=Vector2.ZERO
	view_offset_from=Vector2.ZERO
	view_direction=1.0
	view_snapshot=null
	recompute()
	queue_redraw()
	return true

func level_index() -> int:
	for i in range(LEVELS.size()):
		if LEVELS[i].id==level.id: return i
	return -1

func change_level(offset: int) -> bool:
	var index := level_index()+offset
	if index<0 or index>=LEVELS.size(): return false
	return load_level(LEVELS[index])

func next_level() -> bool:
	return change_level(1)

func next_layer() -> int:
	var index: int=level.active_layers.find(state.layer)
	return level.active_layers[(index+1)%level.active_layers.size()]

func _process(delta: float) -> void:
	visual_clock+=delta
	if state.pupated: state.pupa_age+=delta
	slide_age=minf(1.0,slide_age+delta/SLIDE_SECONDS)
	advance_view(delta)
	if ending_time>=0:
		if level.has_mechanic("canopy"): advance_canopy(delta)
		advance_ending(delta)
		queue_redraw()
		return
	if state.dung_delivery_age>=0:
		state.dung_delivery_age+=delta
		if state.dung_delivery_age>=DUNG_DELIVERY_SECONDS: deposit_dung()
	advance_ball_push(delta)
	if not level.ant_route.is_empty(): advance_ant(delta)
	if state.seed==level.target:
		state.root_growth=minf(state.root_growth+delta/ROOT_GROWTH_SECONDS,1.0)
	if level.has_mechanic("canopy"):
		advance_canopy(delta)
		advance_canopy_run(delta)
	recompute()
	if state.goal_reached and slide_age>=1.0:
		ending_time=0.0
		change_view(1,false,true)
	queue_redraw()

func advance_ending(delta: float) -> void:
	var previous := ending_time
	var finish := END_FINISH if level.ending=="butterfly" else END_BLOOM_DONE+0.65
	ending_time=minf(ending_time+delta,finish)
	if level.ending=="butterfly":
		if previous<END_CANOPY and ending_time>=END_CANOPY: change_view(0,false)
		if previous<END_CUT and ending_time>=END_CUT: change_view(1,false)
	level_complete=ending_time>=finish

func flower_progress() -> float:
	if not state.bloomed or ending_time<0: return 0.0
	return clampf((ending_time-END_BLOOM_START)/BLOOM_SECONDS,0,1)

func canopy_present(cell: Vector2i) -> bool:
	return level.canopy_nodes.has(cell) and cell not in state.eaten and not state.fallen_leaves.has(cell)

func canopy_step_allowed(from: Vector2i, to: Vector2i) -> bool:
	if not canopy_present(from) or not canopy_present(to): return false
	if level.canopy_nodes[from]!="leaf" or level.canopy_nodes[to]!="leaf": return false
	return [from,to] in level.canopy_edges or [to,from] in level.canopy_edges

func canopy_open(cell: Vector2i) -> bool:
	return cell in state.eaten or float(state.fallen_leaves.get(cell,-1.0))>=0.25

func ground_receives_light(cell: Vector2i) -> bool:
	if not inside(cell): return false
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
	for i in range(level.eat_limit-state.eaten.size()):
		if not canopy_step_allowed(cell,cell+direction): break
		cell+=direction
	return cell

func advance_canopy_run(delta: float) -> void:
	if state.caterpillar_run.is_empty(): return
	state.caterpillar_run.elapsed+=delta
	while state.caterpillar_run.elapsed>=CANOPY_STEP_SECONDS-0.00001:
		state.caterpillar_run.elapsed=maxf(0.0,state.caterpillar_run.elapsed-CANOPY_STEP_SECONDS)
		state.eaten.append(state.caterpillar)
		state.caterpillar+=state.facing
		if state.caterpillar!=state.caterpillar_run.stop: continue
		state.caterpillar_run.clear()
		settle_canopy()
		break

func settle_canopy() -> void:
	for cell in canopy_losing_support(): state.fallen_leaves[cell]=0.0
	for cell in level.canopy_rocks:
		if not canopy_present(cell) and not state.fallen_rocks.has(cell): state.fallen_rocks[cell]=0.0
	if inside(level.seed_anchor) and state.seed_fall<0 and not inside(state.seed) and not canopy_present(level.seed_anchor):
		state.seed_fall=0.0
	state.pupated=state.eaten.size()>=level.eat_limit and canopy_present(state.caterpillar)
	state.message="Ate along the branch. %d leaves until pupation." % (level.eat_limit-state.eaten.size())
	if state.pupated: state.message="Full now: the caterpillar becomes a pupa."
	if not canopy_present(state.caterpillar): state.message="The leaf under the caterpillar fell. Press Z to undo."
	finish_step()

func target_origin(n: int) -> Vector2:
	if overview: return Vector2(480,170+LAYER_DEPTHS[n]*0.8)
	var anchor_y := 240.0 if state.layer==0 else 210.0
	if state.layer==1 and level.has_mechanic("canopy"): anchor_y=294.0
	return Vector2(480,anchor_y+LAYER_DEPTHS[n]-LAYER_DEPTHS[state.layer])

func origin(n: int) -> Vector2:
	if view_progress<1 and view_origins.size()==5:
		return view_origins[n].lerp(target_origin(n),smoothstep(0.0,1.0,view_progress))
	return target_origin(n)

func grid_scale() -> float:
	return lerpf(view_scale_from,0.48 if overview else 1.0,smoothstep(0.0,1.0,view_progress))

func change_view(next_layer: int, next_overview: bool, force: bool=false) -> void:
	if next_layer not in level.active_layers: return
	if next_layer==state.layer and next_overview==overview and not force: return
	var positions: Array[Vector2]=[]
	for n in range(5): positions.append(origin(n))
	view_scale_from=grid_scale()
	view_zoom_from=view_zoom
	view_offset_from=view_offset
	view_direction=1.0 if next_layer>=state.layer else -1.0
	view_snapshot=null
	var following_butterfly := ending_time>=END_CUT and state.layer==0 and next_layer==1
	if DisplayServer.get_name()!="headless" and not following_butterfly:
		var frame := get_viewport().get_texture().get_image()
		if frame!=null and not frame.is_empty(): view_snapshot=ImageTexture.create_from_image(frame)
	view_origins=positions
	state.layer=next_layer
	overview=next_overview
	view_progress=0.0
	queue_redraw()

func advance_view(delta: float) -> void:
	view_progress=minf(view_progress+delta/SHIFT_SECONDS,1.0)
	var t := smoothstep(0.0,1.0,view_progress)
	var zoom_target := 1.8 if ending_time>=0 else 1.0
	var offset_target := Vector2.ZERO
	if ending_time>=0:
		var cell := state.caterpillar if state.layer==0 else level.target
		var focus := target_origin(state.layer)+Vector2((cell.x-cell.y)*TILE.x,(cell.x+cell.y)*TILE.y)-Vector2(0,10 if state.layer==0 else 22)
		offset_target=Vector2(480,365)-focus*zoom_target
	view_zoom=lerpf(view_zoom_from,zoom_target,t)
	view_offset=view_offset_from.lerp(offset_target,t)
	if view_progress>=1: view_snapshot=null

func draw_view_transition() -> void:
	if view_snapshot==null or view_progress>=1: return
	var t := smoothstep(0.0,1.0,view_progress)
	var slide := Vector2(0,-view_direction*48*t)
	var region := Rect2(0,110,960,615)
	draw_texture_rect_region(view_snapshot,Rect2(region.position+slide,region.size),region,Color(1,1,1,1-t))

func iso(cell: Vector2, n: int) -> Vector2:
	var scale_factor := grid_scale()
	return origin(n)+Vector2((cell.x-cell.y)*TILE.x,(cell.x+cell.y)*TILE.y)*scale_factor

func cell_at(position: Vector2, n: int) -> Vector2i:
	var scale_factor := grid_scale()
	var d: Vector2=(position-origin(n))/scale_factor
	return Vector2i(roundi((d.x/TILE.x+d.y/TILE.y)/2),roundi((d.y/TILE.y-d.x/TILE.x)/2))

func inside(c: Vector2i) -> bool:
	return c.x>=0 and c.y>=0 and c.x<SIZE and c.y<SIZE

func poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func label_at(p: Vector2, value: String, size: int=14, color: Color=CREAM) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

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
	draw_set_transform(view_offset,0,Vector2.ONE*view_zoom)
	# Inactive scenery is drawn first, behind the playable board.
	for n in range(4,-1,-1):
		if n!=state.layer and n in level.active_layers: draw_board(n,false)
	draw_board(state.layer,true)
	if state.layer==1 and not overview: draw_sunbeams()
	if state.layer in [0,1]:
		draw_falling_canopy()
		draw_canopy_seed()
		draw_falling_rocks()
	if state.layer>=2: draw_active_roots()
	if not overview and ending_time<0: draw_preview()
	if ending_time>=0 and level.ending=="butterfly": draw_ending_butterfly()
	draw_set_transform(Vector2.ZERO)
	draw_view_transition()
	if ending_time>=0: draw_ending_hud()
	else: draw_hud()

func draw_sky_backdrop() -> void:
	var width := get_viewport_rect().size.x
	var sky := FOREST_DEEP.lerp(WATER_DARK,0.42)
	draw_polygon(PackedVector2Array([Vector2(0,115),Vector2(width,115),Vector2(width,455),Vector2(0,455)]),PackedColorArray([sky,sky,FOREST_DEEP,FOREST_DEEP]))

func draw_board(n: int, active: bool) -> void:
	if n==0 and (active or state.layer==1):
		draw_canopy_board(active)
		return
	var top := iso(Vector2.ZERO,n)+Vector2(0,-TILE.y*grid_scale())
	var left := iso(Vector2(0,7),n)-Vector2(TILE.x*grid_scale(),0)
	var right := iso(Vector2(7,0),n)+Vector2(TILE.x*grid_scale(),0)
	var front := iso(Vector2(7,7),n)+Vector2(0,TILE.y*grid_scale())
	if not active and n<state.layer and not (state.layer>=2 and n>=2):
		if overview:
			draw_polyline(PackedVector2Array([top,right,front,left,top]),Color(GRASS,0.16),1)
		return
	var thickness := SOIL_THICKNESS*grid_scale()
	var side_left := (FOREST.lerp(GRASS,0.22) if n==1 else SOIL) if active else SOIL_DARK
	var side_right := (FOREST if n==1 else SOIL_DARK) if active else SOIL_DARK.lerp(FOREST_DEEP,0.15)
	poly([left,front,front+Vector2(0,thickness),left+Vector2(0,thickness)],side_left)
	poly([front,right,right+Vector2(0,thickness),front+Vector2(0,thickness)],side_right)
	var seam := Color(CLAY,0.3 if active else 0.23)
	if n==1 and active: seam=Color(GRASS,0.55)
	draw_line(left+Vector2(0,thickness),front+Vector2(0,thickness),seam,grid_scale())
	draw_line(front+Vector2(0,thickness),right+Vector2(0,thickness),seam,grid_scale())
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>=8: continue
			var cell := Vector2i(x,y)
			var p := iso(Vector2(cell),n)
			var light_tint := surface_light_tint(cell) if n==1 and active else Color.WHITE
			var col: Color
			if n==1: col=GRASS if (x+y)%2==0 else GRASS.lerp(FOREST,0.13)
			else: col=SOIL if (x+y)%2==0 else SOIL.lerp(CLAY,0.16)
			if not active: col=col.lerp(SOIL_DARK,0.82)
			diamond(p,col*light_tint,col.lerp(SOIL_DARK,0.22))
			if not active: continue
			if n==1:
				if cell!=level.target: draw_grass_tile(cell,p,light_tint)
				draw_surface(cell,p)
			else: draw_underground(cell,p,n)
	if n==1 and active:
		if not level.ant_route.is_empty(): draw_ants()
		draw_surface_dung()
		if inside(state.food): draw_food_ball(food_ball_position())
	label_at(right+Vector2(12,5),str(n+1),12,BRANCH if active else FOREST)

func draw_canopy_leaf(p: Vector2, color: Color, scale_factor: float) -> void:
	var points: Array=[]
	for point in [Vector2(-28,0),Vector2(-14,-11),Vector2(5,-12),Vector2(28,0),Vector2(11,10),Vector2(-12,9)]:
		points.append(p+point*scale_factor)
	poly(points,color)
	var veins := GRASS
	veins.a=color.a*0.75
	draw_line(p-Vector2(22,0)*scale_factor,p+Vector2(23,0)*scale_factor,veins,scale_factor)
	for side in [-1,1]:
		draw_line(p+Vector2(-8,0)*scale_factor,p+Vector2(-14,side*7)*scale_factor,veins,scale_factor)
		draw_line(p+Vector2(6,0)*scale_factor,p+Vector2(1,side*8)*scale_factor,veins,scale_factor)

func draw_canopy_actor(p: Vector2) -> void:
	if state.pupated and state.pupa_age>=PUPA_FILL_HOLD:
		draw_pupa(p)
		return
	var scale_factor := grid_scale()
	var axis := Vector2(state.facing.x-state.facing.y,(state.facing.x+state.facing.y)*0.5).normalized()
	var step := float(state.caterpillar_run.get("elapsed",0.0))/CANOPY_STEP_SECONDS
	var bite := sin(PI*step)
	var reach := axis*4.0*bite*scale_factor
	var centre := p-Vector2(0,6)*scale_factor
	var spacing := 8.0*scale_factor
	var body_start := centre-axis*(level.eat_limit*0.5)*spacing
	var head := body_start+axis*level.eat_limit*spacing+reach
	var neck := body_start+axis*(level.eat_limit-1)*spacing+reach*0.45
	draw_line(neck,head,FOREST,5*scale_factor)
	for i in range(level.eat_limit):
		var segment := body_start+axis*i*spacing+reach*(0.45*(i+1)/level.eat_limit)
		var filled := i<state.eaten.size()
		var color := FOREST if filled else SPROUT
		draw_rect(Rect2(segment-Vector2(4,5)*scale_factor,Vector2(9,11)*scale_factor),FOREST_DEEP)
		draw_rect(Rect2(segment-Vector2(3,4)*scale_factor,Vector2(7,9)*scale_factor),color)
		draw_rect(Rect2(segment-Vector2(2,3)*scale_factor,Vector2(4,2)*scale_factor),GRASS if filled else LEAF)
	draw_circle(head,6*scale_factor,FOREST_DEEP)
	draw_circle(head,4.8*scale_factor,SPROUT.lerp(SAND,0.36))
	var eye := head+(axis*2+Vector2(0,-1))*scale_factor
	draw_rect(Rect2(eye,Vector2.ONE*2*scale_factor),FOREST_DEEP)
	if bite>0.35:
		var mouth := head+(axis*4+Vector2(0,1))*scale_factor
		draw_circle(mouth,2*scale_factor,FOREST_DEEP)

func draw_canopy_board(active: bool) -> void:
	var scale_factor := grid_scale()
	var leaf_color := LEAF if active else Color(LEAF,0.62)
	var branch_color := BRANCH if active else BRANCH.lerp(FOREST_DEEP,0.44)
	if active:
		var guide_color := Color(LEAF,0.24)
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
	draw_canopy_mounts(branch_color,scale_factor)
	for edge in level.canopy_edges:
		var a: Vector2i=edge[0]
		var b: Vector2i=edge[1]
		var has_a := canopy_present(a)
		var has_b := canopy_present(b)
		if not has_a and not has_b: continue
		var from := iso(Vector2(a),0)
		var to := iso(Vector2(b),0)
		# A missing leaf leaves a short branch stub at its neighbour.
		if not has_a: from=from.lerp(to,0.62)
		if not has_b: to=to.lerp(from,0.62)
		draw_line(from,to,SOIL,9*scale_factor)
		draw_line(from,to,branch_color,5*scale_factor)
	for cell in level.canopy_nodes:
		if canopy_present(cell) and level.canopy_nodes[cell]=="leaf":
			draw_canopy_leaf(iso(Vector2(cell),0),leaf_color,scale_factor*0.82)
	for cell in level.canopy_rocks:
		if canopy_present(cell): rock(iso(Vector2(cell),0),scale_factor*0.8)
	if (active or overview) and canopy_present(state.caterpillar):
		var step := float(state.caterpillar_run.get("elapsed",0.0))/CANOPY_STEP_SECONDS
		draw_canopy_actor(iso(Vector2(state.caterpillar)+Vector2(state.facing)*step,0))

func draw_canopy_mounts(color: Color, scale_factor: float) -> void:
	for cell in level.canopy_mounts:
		var fork := iso(level.canopy_mounts[cell],0)
		var leaf := iso(Vector2(cell),0)
		var direction := (leaf-fork).normalized()*scale_factor
		var side := direction.orthogonal()
		var trunk := PackedVector2Array([fork-direction*22+side*12,fork,fork-side*20])
		draw_polyline(trunk,SOIL,13*scale_factor)
		draw_polyline(trunk,color,8*scale_factor)
		if not canopy_present(cell): leaf=fork.lerp(leaf,0.62)
		draw_line(fork,leaf,SOIL,9*scale_factor)
		draw_line(fork,leaf,color,5*scale_factor)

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
		draw_line(falling_leaf_position(a,progress),falling_leaf_position(b,progress),Color(BRANCH,opacity),5*scale_factor)
	for cell in state.fallen_leaves:
		var progress: float=state.fallen_leaves[cell]
		if progress>=1.0: continue
		var p := falling_leaf_position(cell,progress)
		var opacity := 1.0-smoothstep(0.65,1.0,progress)
		if level.canopy_nodes[cell]=="leaf": draw_canopy_leaf(p,Color(LEAF,opacity),scale_factor*0.82)
		if cell==state.caterpillar: draw_canopy_actor(p)

func draw_falling_rocks() -> void:
	for cell in state.fallen_rocks:
		var progress: float=state.fallen_rocks[cell]
		if progress<1.0:
			rock(falling_leaf_position(cell,progress),grid_scale()*lerpf(0.8,1.0,progress))

func canopy_text(p: Vector2, value: String, size: int=15, color: Color=CREAM) -> void:
	draw_string(canopy_font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_canopy_preview() -> void:
	canopy_text(Vector2(25,140),"按方向沿枝条走到底，离开一格吃一片叶。吃饱时在下一片叶上化蛹。",14,LEAF)
	if inside(hover) and 1 in level.active_layers:
		var guide := Color(SUN,0.65)
		diamond(iso(Vector2(hover),0),Color(SUN,0.0),guide)
		diamond(iso(Vector2(hover),1),Color(SUN,0.12),guide)
	if state.pupated or not state.caterpillar_run.is_empty() or not canopy_present(state.caterpillar): return
	for i in range(4):
		var direction: Vector2i=DIRECTIONS[i]
		var stop := canopy_stop(direction)
		if stop==state.caterpillar: continue
		var cell := state.caterpillar+direction
		if hover==cell:
			var eaten_cell := state.caterpillar
			while eaten_cell!=stop:
				outline_cell(eaten_cell,BRANCH)
				eaten_cell+=direction
			outline_cell(stop,SUN)
		else:
			outline_cell(cell,Color(LEAF,0.45))
		label_at(iso(Vector2(cell),0)+Vector2(-3,14),KEYS[i],10,CREAM)

func draw_canopy_seed() -> void:
	if not level.has_mechanic("canopy") or inside(state.seed) or not inside(level.seed_anchor): return
	var cell := Vector2(level.seed_anchor)
	var start := iso(cell,0)+Vector2(0,14)*grid_scale()
	if state.seed_fall<0:
		if state.layer==0:
			draw_line(iso(cell,0),start,BRANCH,2*grid_scale())
			draw_bean(start)
			canopy_text(start+Vector2(15,-8),"种子",12,BRANCH)
		return
	var landing := iso(cell,1)
	draw_bean(start.lerp(landing,state.seed_fall*state.seed_fall))

func draw_pupa(p: Vector2) -> void:
	var waking := ending_time>=END_CANOPY+SHIFT_SECONDS
	var shake := sin(ending_time*32)*1.2 if waking and ending_time<END_EMERGE else 0.0
	var breath := 0.5-0.5*cos(TAU*state.pupa_age/PUPA_BREATH_SECONDS) if not waking else 0.0
	var growth := smoothstep(PUPA_FILL_HOLD,PUPA_FILL_HOLD+PUPA_GROW_SECONDS,state.pupa_age)
	var scale_factor := grid_scale()*lerpf(0.82,1.48,growth)
	var shape_scale := Vector2(1.0+0.13*breath,1.0+0.08*breath)*scale_factor
	var centre := p+Vector2(shake,-10-2*breath)*grid_scale()
	draw_line(p-Vector2(0,33)*grid_scale(),centre-Vector2(0,10)*shape_scale,BRANCH,grid_scale())
	var opening := clampf((ending_time-END_EMERGE)/0.65,0,1)*5*scale_factor
	for side in [-1,1]:
		var base := centre+Vector2(side*opening,0)
		var shell := PackedVector2Array()
		for point in [Vector2(0,-12),Vector2(side*6,-7),Vector2(side*7,3),Vector2(side*3,11),Vector2(0,12)]:
			shell.append(base+point*shape_scale)
		draw_colored_polygon(shell,BRANCH if side==-1 else CLAY)
	if waking:
		draw_polyline(PackedVector2Array([centre+Vector2(-1,-9)*shape_scale,centre+Vector2(2,-4)*shape_scale,centre+Vector2(-2,1)*shape_scale,centre+Vector2(1,7)*shape_scale]),SOIL_DARK,scale_factor)
	else:
		for band in [-4,2,7]:
			var width := 5 if band<7 else 3
			draw_line(centre+Vector2(-width,band)*shape_scale,centre+Vector2(width,band+1)*shape_scale,SOIL,scale_factor)

func draw_butterfly(p: Vector2, growth: float=1.0) -> void:
	var flutter := 0.28+0.72*absf(sin(visual_clock*(5 if level_complete else 12)))
	for side in [-1,1]:
		var shape := [Vector2(1,-3),Vector2(8,-12),Vector2(15,-10),Vector2(17,-4),Vector2(10,1),Vector2(13,6),Vector2(9,11),Vector2(4,8),Vector2(1,3)]
		var border: Array=[]
		var fill: Array=[]
		for point in shape:
			border.append((p+Vector2(point.x*side*flutter,point.y)*growth).round())
			fill.append((p+Vector2(point.x*side*flutter,point.y)*growth*0.8).round())
		poly(border,SOIL_DARK)
		poly(fill,BLOOM if side==-1 else SALMON)
		draw_rect(Rect2((p+Vector2(side*8*flutter,-6)*growth).round(),Vector2(3,3)*growth),SUN)
	draw_line(p+Vector2(0,-5)*growth,p+Vector2(0,7)*growth,SOIL_DARK,2*growth)
	for side in [-1,1]: draw_line(p+Vector2(0,-5)*growth,p+Vector2(side*3,-9)*growth,SOIL_DARK,growth)

func draw_ending_butterfly() -> void:
	if ending_time<END_EMERGE: return
	var pupa := iso(Vector2(state.caterpillar),0)-Vector2(0,10)
	var lift := pupa-Vector2(0,37)
	var flower := iso(Vector2(level.target),1)-Vector2(0,39)
	var departure := iso(Vector2(level.target),0)+Vector2(142,-45)
	var approach := flower+Vector2(142,-56)
	if ending_time<END_FLIGHT:
		var t := (ending_time-END_EMERGE)/(END_FLIGHT-END_EMERGE)
		draw_butterfly(pupa.lerp(lift,smoothstep(0.0,1.0,t)),0.3+0.7*t)
	elif ending_time<END_CUT:
		var t := (ending_time-END_FLIGHT)/(END_CUT-END_FLIGHT)
		draw_butterfly(lift.bezier_interpolate(lift+Vector2(25,-44),departure+Vector2(-42,-24),departure,t))
	elif ending_time<END_APPROACH:
		var t := (ending_time-END_CUT)/(END_APPROACH-END_CUT)
		draw_butterfly(departure.lerp(approach,smoothstep(0.0,1.0,t)))
	else:
		var t := clampf((ending_time-END_APPROACH)/(END_ARRIVE-END_APPROACH),0,1)
		var p := approach.bezier_interpolate(flower+Vector2(130,12),flower+Vector2(45,18),flower,smoothstep(0.0,1.0,t))
		draw_butterfly(p)

func draw_ending_hud() -> void:
	draw_rect(Rect2(0,0,960,110),FOREST_DEEP)
	draw_rect(Rect2(0,720,960,100),FOREST_DEEP)
	label_at(Vector2(32,45),"SHIFT LIFE" if level.ending=="butterfly" else "SHIFT PLACE",25,BLOOM)
	draw_level_selector()
	var caption := "The fertile soil feeds a stem, a bud, then a flower."
	if level.ending=="butterfly":
		if ending_time>=END_BLOOM_DONE: caption="The flower is fully open. A new life waits above."
		if ending_time>=END_CANOPY: caption="Above the flower, the chrysalis begins to stir."
		if ending_time>=END_EMERGE: caption="From a chrysalis, a butterfly unfolds its wings."
		if ending_time>=END_FLIGHT: caption="It takes flight through the leaves."
		if ending_time>=END_CUT: caption="Drawn to the flower you helped grow."
	if level_complete: caption="LEVEL COMPLETE  |  %d moves" % state.moves
	label_at(Vector2(32,78),caption,16,CREAM)
	label_at(Vector2(32,757),"From soil to flower. From caterpillar to butterfly." if level.ending=="butterfly" else "A little dung. A little flower.",17,BRANCH)
	var controls := "Z: undo last move     R: restart this level     PAGE UP / DOWN: levels"
	if level_complete and level_index()<LEVELS.size()-1: controls+="     ENTER: next level"
	label_at(Vector2(32,790),controls,12,MUTED)

func draw_sun_patch(p: Vector2) -> void:
	var scale_factor := grid_scale()
	var shimmer := 0.95+0.05*sin(visual_clock*0.8)
	var outline := [Vector2(-30,0),Vector2(-17,-8),Vector2(0,-14),Vector2(23,-6),Vector2(31,1),Vector2(15,10),Vector2(-3,13),Vector2(-23,6)]
	for size in [1.0,0.72,0.4]:
		var points: Array=[]
		for point in outline: points.append(p+point*size*scale_factor)
		poly(points,Color(SUN,0.09*shimmer))
	for i in range(3):
		var start := p+Vector2(-15+i*12,-3+i%2*5)*scale_factor
		draw_line(start,start+Vector2(7,-3)*scale_factor,Color(SUN,0.24),scale_factor)

func draw_sunbeams() -> void:
	for cell in level.canopy_nodes:
		var opened := canopy_open(cell)
		if not opened and level.canopy_nodes[cell]!="branch": continue
		var landing_cell: Vector2i=cell+level.sunlight_offset
		if not inside(landing_cell): continue
		var landing := iso(Vector2(landing_cell),1)
		var source := iso(Vector2(cell),0)
		var across := (landing-source).normalized().orthogonal()
		var strength := (0.95+0.05*sin(visual_clock*0.8+cell.x))*(1.0 if opened else 0.30)
		for strip in range(3):
			var offset := float(strip-1)*13
			var width := 11.0 if strip==1 else 7.0
			var top := source+across*(offset*0.65)
			var bottom := landing+across*offset
			var top_half := across*(width*0.55)
			var bottom_half := across*width
			draw_polygon(PackedVector2Array([top-top_half,top+top_half,bottom+bottom_half,bottom-bottom_half]),PackedColorArray([Color(SUN,0),Color(SUN,0),Color(SUN,0.13*strength),Color(SUN,0.13*strength)]))
		for i in range(9):
			var t := fposmod(float(i)/9.0-visual_clock*0.065,1.0)
			var dust := source.lerp(landing,t)+across*(sin(i*2.4+visual_clock*0.4)*17)
			var opacity := sin(t*PI)*0.48*strength
			var size := Vector2.ONE*(2 if i%3==0 else 1)
			draw_rect(Rect2(dust.round(),size),Color(SUN,opacity))

func draw_surface(cell: Vector2i,p: Vector2) -> void:
	var opened_gap := canopy_open(cell-level.sunlight_offset)
	if opened_gap and cell!=level.target: draw_sun_patch(p)
	if ground_linked_rock(cell): draw_linked_rock(iso(sliding_cell_position(cell,2),1),grid_scale())
	elif ground_obstacle(cell): rock(p)
	if cell==level.target:
		var soil_color := SOIL if state.fertilized else CLAY if state.seed==level.target else SOIL_DARK
		diamond(p,soil_color*surface_light_tint(cell),BRANCH)
		if opened_gap: draw_sun_patch(p)
	if cell==state.seed: draw_bean(p)
	if cell==state.beetle:
		draw_beetle(beetle_push_position(p))
	if state.bloomed and cell==level.target: draw_flower(p)

func ant_lane_corner(index: int, lane: float) -> Vector2:
	var last := level.ant_route.size()-1
	var node := clampi(index,0,last)
	var centre := Vector2(level.ant_route[node])
	var before := centre-Vector2(level.ant_route[maxi(0,node-1)])
	var after := Vector2(level.ant_route[mini(last,node+1)])-centre
	if node==0: before=after
	if node==last: after=before
	# Join the lane offsets at a bend so each row turns without jumping sideways.
	var offset := (before+after).orthogonal()*(0.5 if before==after else 1.0)
	return centre+before*float(index-node)+offset*lane

func ant_lane_position(along: float, lane: float) -> Vector2:
	var index := floori(along)
	var cell := ant_lane_corner(index,lane).lerp(ant_lane_corner(index+1,lane),along-index)
	return iso(cell,1)

func draw_ants() -> void:
	var s := grid_scale()
	var end := ant_food_end(state.food)
	if end==ANT_NO_FOOD:
		for i in range(-1,level.ant_route.size()):
			var heading := (ant_lane_position(i+0.2,0.0)-ant_lane_position(i,0.0)).normalized()
			draw_small_ant(ant_lane_position(i-0.21,-0.21),heading,s,0.0)
			draw_small_ant(ant_lane_position(i+0.08,0.05),-heading,s,0.0)
			draw_small_ant(ant_lane_position(i-0.07,0.24),heading.orthogonal(),s,0.0)
		return
	var tip := float(end)+ANT_TIP_OFFSET
	var length := tip-ANT_OUTSIDE
	var count := maxi(4,ceili(length*6.0))
	for i in range(count):
		var stagger := (float(i)-0.3*(i%3))/count
		var phase := fposmod(visual_clock/ANT_VISUAL_SECONDS+stagger*length*2.0,length*2.0)
		var returning := phase>=length
		var along := phase if not returning else length*2.0-phase
		var lane := 0.22 if returning else -0.22+0.22*(i%2)
		var turn := smoothstep(0.0,0.26,length-along)
		var p := ant_lane_position(ANT_OUTSIDE+along,lane*turn)
		var heading := (ant_lane_position(ANT_OUTSIDE+along+0.02,lane*turn)-p).normalized()
		var gait := 1.0 if (int(visual_clock*5)+i)%2==0 else -1.0
		draw_small_ant(p,-heading if returning else heading,s,gait,smoothstep(0.0,0.65,along))
	if state.ant_cut_age>=0:
		var rim := food_ball_position()-Vector2(10,9)*s
		var approach := ant_lane_position(tip,0.22)
		var contact := rim-Vector2(4,0)*s
		var progress := smoothstep(0.0,0.28,state.ant_cut_age)
		draw_small_ant(approach.lerp(contact,progress),Vector2.RIGHT,s,0.0)
	if state.ant_piece_age>=0:
		var from := float(state.ant_piece_from)+ANT_TIP_OFFSET
		var along := from-state.ant_piece_age/ANT_VISUAL_SECONDS
		var p := ant_lane_position(along,0.22)
		var heading := (ant_lane_position(along-0.02,0.22)-p).normalized()
		if state.ant_piece_from==end and not state.ball_push.get("food",false):
			var contact := food_ball_position()-Vector2(14,9)*s
			p=contact.lerp(p,smoothstep(0.0,0.22,state.ant_piece_age))
		var opacity := smoothstep(ANT_OUTSIDE,ANT_OUTSIDE+0.65,along)
		draw_small_ant(p,heading,s,1.0 if int(visual_clock*5)%2==0 else -1.0,opacity)
		draw_rect(Rect2((p+heading*4*s).round(),Vector2(2,2)*s),Color(BLOOM,opacity))

func draw_small_ant(centre: Vector2, heading: Vector2, s: float, gait: float, opacity: float=1.0) -> void:
	var side := Vector2(-heading.y,heading.x)
	for leg in [-1,0,1]:
		var root: Vector2=centre+heading*leg*1.5*s
		for sign_value in [-1,1]:
			var tip: Vector2=root+(side*sign_value*2.8+heading*gait*sign_value)*s
			draw_line(root.round(),tip.round(),Color(SOIL,opacity),1)
	for part in [-1,0,1]:
		var point: Vector2=centre+heading*part*2.2*s
		var size := Vector2(3,2) if part==-1 else Vector2(2,2)
		draw_rect(Rect2((point-size*s/2).round(),(size*s).ceil()),Color(SALMON,opacity))

func food_ball_position() -> Vector2:
	var p := iso(Vector2(state.food),1)
	if state.ball_push.get("food",false):
		p=iso(Vector2(state.ball_push.from),1).lerp(p,ball_push_progress())
	return p

func draw_food_ball(p: Vector2) -> void:
	var s := grid_scale()
	var centre := p-Vector2(0,9)*s
	draw_circle(centre,11*s,SOIL_DARK)
	draw_circle(centre-Vector2(0,1)*s,9.5*s,BLOOM)
	draw_rect(Rect2(centre+Vector2(-5,-5)*s,Vector2(4,2)*s),CREAM)
	draw_rect(Rect2(centre+Vector2(0,-11)*s,Vector2(5,3)*s),FOREST)
	draw_rect(Rect2(centre+Vector2(3,2)*s,Vector2(2,2)*s),CLAY)

func draw_grass_tile(cell: Vector2i, centre: Vector2, light_tint: Color) -> void:
	if grass_tiles==null: return
	var height := float(grass_tiles.get_height())
	if height<=0.0: return
	var frame_size := Vector2(height*2.0,height)
	var variant_count := floori(grass_tiles.get_width()/frame_size.x)
	if variant_count<1: return
	var variant := (cell.x*29+cell.y*47+cell.x*cell.y*13)%variant_count
	var half_tile := TILE*grid_scale()
	var destination := Rect2(centre-half_tile,half_tile*2.0)
	var source := Rect2(Vector2(variant*frame_size.x,0),frame_size)
	draw_texture_rect_region(grass_tiles,destination,source,light_tint)
	diamond(centre,Color(FOREST,0.0),Color(FOREST,0.32))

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

func draw_bean(p: Vector2) -> void:
	poly([p+Vector2(-12,1),p+Vector2(-10,-5),p+Vector2(-4,-7),p+Vector2(4,-5),p+Vector2(11,-4),p+Vector2(13,1),p+Vector2(7,6),p+Vector2(-5,6)],CLAY)
	poly([p+Vector2(-12,-1),p+Vector2(-10,-6),p+Vector2(-4,-8),p+Vector2(3,-7),p+Vector2(5,-4),p+Vector2(11,-5),p+Vector2(12,0),p+Vector2(6,4),p+Vector2(-4,4),p+Vector2(-10,2)],BRANCH)
	draw_line(p+Vector2(-8,-4),p+Vector2(-2,-6),SAND,2)
	draw_polyline(PackedVector2Array([p+Vector2(4,-4),p+Vector2(1,-1),p+Vector2(2,2)]),SOIL,2)
	draw_rect(Rect2(p+Vector2(2,-2),Vector2(2,2)),SPROUT)
	if state.root_growth>0:
		draw_line(p+Vector2(2,-3),p+Vector2(3,-3-7*state.root_growth),SPROUT,2)

func seed_root_pulse(key: Vector3i) -> float:
	if not state.seed_connected.has(key): return 0.0
	# A slow, smooth contraction once every 1.3 seconds.
	return (0.5-0.5*cos(visual_clock*TAU/1.3))*3.0

func draw_root_surface(p: Vector2,v: Vector2,color: Color,pulse: float=0.0) -> void:
	# Original conduit silhouette, with slight taper and sparse bark texture.
	var scale_factor := grid_scale()
	draw_line(p,p+v,WATER_DARK if color==WATER else SOIL_DARK,(9+pulse)*scale_factor)
	draw_line(p,p+v*0.4,color,(7+pulse)*scale_factor)
	draw_line(p+v*0.4,p+v,color,(5+pulse)*scale_factor)
	var side := v.normalized().orthogonal()*2*scale_factor
	var grain := color.lerp(SOIL_DARK,0.4)
	draw_line((p+v*0.22+side).round(),(p+v*0.39+side).round(),grain,1)
	draw_line((p+v*0.67-side).round(),(p+v*0.80-side).round(),grain,1)

func sliding_cell_position(cell: Vector2i, n: int) -> Vector2:
	if level.sliding_roots and slide_age<1.0 and cell==slide_to and n==state.worm_layer:
		return Vector2(slide_from).lerp(Vector2(slide_to),smoothstep(0.0,1.0,slide_age))
	return Vector2(cell)

func draw_underground(cell: Vector2i,p: Vector2,n: int) -> void:
	if level.sliding_roots:
		var key := Vector3i(cell.x,cell.y,n)
		if not level.root_region.has_point(cell):
			diamond(p,SOIL_DARK,SOIL)
			if cell==level.shaft: draw_lift_hole(p)
			return
		diamond(p,SOIL_DARK,CLAY)
		if not state.pipes.has(key):
			var scale_factor := grid_scale()
			var rim := PackedVector2Array([p+Vector2(0,-17)*scale_factor,p+Vector2(34,0)*scale_factor,p+Vector2(0,17)*scale_factor,p+Vector2(-34,0)*scale_factor,p+Vector2(0,-17)*scale_factor])
			draw_polyline(rim,BRANCH,2*scale_factor)
			poly([p+Vector2(-33,0)*scale_factor,p+Vector2(0,-16)*scale_factor,p+Vector2(33,0)*scale_factor,p+Vector2(0,-7)*scale_factor],SOIL)
			label_at(p+Vector2(-16,14)*scale_factor,"EMPTY",9,BRANCH)
	if cell==level.shaft and not level.sliding_roots:
		diamond(p,SOIL_DARK,BRANCH)
		for i in range(3): draw_line(p+Vector2(-7,-5+i*5)*grid_scale(),p+Vector2(7,-5+i*5)*grid_scale(),BRANCH,grid_scale())

func draw_lift_hole(p: Vector2) -> void:
	var scale_factor := grid_scale()
	var rim := PackedVector2Array()
	for i in range(16):
		var direction := Vector2.from_angle(TAU*i/16.0)
		rim.append(p+direction*Vector2(17,10)*scale_factor)
	draw_colored_polygon(rim,SOIL_DARK.darkened(0.55))
	rim.append(rim[0])
	draw_polyline(rim,BRANCH,2*scale_factor)
	label_at(p+Vector2(-12,-14)*scale_factor,"LIFT",10,BRANCH)

func draw_active_roots() -> void:
	if state.layer<2: return
	var scale_factor := grid_scale()
	# Draw all sliding blocks after the board, so later base cells cannot paint over a moving block.
	if level.sliding_roots:
		for key in state.pipes:
			if key.z!=state.layer or not level.root_region.has_point(Vector2i(key.x,key.y)): continue
			var centre := iso(sliding_cell_position(Vector2i(key.x,key.y),state.layer),state.layer)
			var size := scale_factor*0.84
			var corners := PackedVector2Array([centre+Vector2(0,-18)*size,centre+Vector2(36,0)*size,centre+Vector2(0,18)*size,centre+Vector2(-36,0)*size,centre+Vector2(0,-18)*size])
			draw_colored_polygon(corners,CLAY)
			draw_polyline(corners,SAND,1*scale_factor)
	for key in state.pipes:
		if key.z!=state.layer: continue
		var p := iso(sliding_cell_position(Vector2i(key.x,key.y),state.layer),state.layer)
		var color := WATER if state.wet.has(key) else BRANCH
		var pulse := seed_root_pulse(key)
		var peer := vertical_peer(key)
		if state.pipes.has(peer) and peer.z>state.layer:
			draw_down_root_port(p,color,scale_factor)
		for port in state.pipes[key].ports:
			var d: Vector2i=DIRECTIONS[port]
			var v := Vector2((d.x-d.y)*TILE.x,(d.x+d.y)*TILE.y)*(0.48 if level.sliding_roots else 0.92)*scale_factor
			draw_root_surface(p,v,color,pulse)
		if state.pipes[key].elbow:
			var radius := (5+pulse*0.5)*scale_factor
			draw_rect(Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),color)
			draw_arc(p,11*scale_factor,0.2,5.2,16,BRANCH,scale_factor)
	# Raised sockets and labels sit above the roots. Buried joints were drawn below them.
	for key in state.pipes:
		if key.z!=state.layer: continue
		var p := iso(sliding_cell_position(Vector2i(key.x,key.y),state.layer),state.layer)
		var color := WATER if state.wet.has(key) else BRANCH
		var pulse := seed_root_pulse(key)
		if state.pipes[key].get("surface_rock",false):
			draw_linked_rock(p+Vector2(0,-7)*scale_factor,0.65*scale_factor)
		if key==level.water_source:
			draw_rect(Rect2(p+Vector2(-8,-16)*scale_factor,Vector2(16,10)*scale_factor),color)
			label_at(p+Vector2(14,-7)*scale_factor,"SOURCE",10,color)
		if key==level.root_outlet and state.root_growth>0:
			draw_line(p-Vector2(0,24)*scale_factor,p-Vector2(0,24*(1-state.root_growth))*scale_factor,color,(4+pulse)*scale_factor)
			label_at(p+Vector2(12,-20)*scale_factor,"TO SEED",10,color)
		var peer := vertical_peer(key)
		if state.pipes.has(peer): draw_root_port(p,peer,color,scale_factor)
	if state.worm_layer==state.layer:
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
		label_at(p+Vector2(12,12)*scale_factor,"DOWN "+str(peer.z+1),10,color)
		return
	var socket := p-Vector2(0,12)*scale_factor
	draw_line(p,socket,SOIL,7*scale_factor)
	draw_line(p,socket,color,3*scale_factor)
	draw_circle(socket,5*scale_factor,FOREST_DEEP)
	draw_arc(socket,5*scale_factor,0,TAU,12,color,scale_factor)
	draw_polyline(PackedVector2Array([socket+Vector2(-2,1)*scale_factor,socket+Vector2(0,-1)*scale_factor,socket+Vector2(2,1)*scale_factor]),color,scale_factor)
	label_at(socket+Vector2(10,2)*scale_factor,"UP "+str(peer.z+1),10,color)

func draw_hud() -> void:
	draw_rect(Rect2(0,0,960,115),FOREST_DEEP)
	label_at(Vector2(24,30),"SHIFT SHIT",21)
	draw_level_selector()
	for i in range(level.active_layers.size()):
		var n: int=level.active_layers[i]
		var p := Vector2(24+i*layer_button_width(),48)
		draw_rect(Rect2(p,Vector2(layer_button_width()-8,29)),FOREST if n==state.layer else SOIL_DARK)
		label_at(p+Vector2(9,19),str(n+1)+"  "+NAMES[n],12,CREAM if n==state.layer else MUTED)
	var facts: Dictionary=LevelGoals.facts(level,state,ground_receives_light(level.target))
	for i in range(level.plant_requirements.size()):
		var requirement: String=level.plant_requirements[i]
		var satisfied: bool=facts.get(requirement,false)
		var caption := requirement.to_upper()
		if requirement=="light": caption="DIRECT LIGHT" if level.sunlight_offset==Vector2i.ZERO else "SLANT LIGHT"
		label_at(Vector2(25+i*100,104),("[+] " if satisfied else "[ ] ")+caption,12,LEAF if satisfied else MUTED)
	label_at(Vector2(570,104),"BLOOM!" if state.bloomed else "Help the little plant bloom",13,BRANCH)
	draw_rect(Rect2(0,725,960,95),FOREST_DEEP)
	draw_line(Vector2(24,725),Vector2(936,725),FOREST)
	label_at(Vector2(24,746),state.message,13,CREAM)
	var context := "Q E A D: follow a branch in one direction  |  %d leaves until pupation" % [level.eat_limit-state.eaten.size()]
	if state.layer==0 and state.pupated: context="PUPA: Shift to help the seed below, or Z to undo."
	if state.layer==0 and state.fallen_leaves.has(state.caterpillar): context="Your leaf fell. Press Z to undo."
	if state.layer==1:
		context="Push the dung onto the seedling. Walk around the ball to push from another side."
		if not level.ant_route.is_empty(): context="Push the dung onto the seedling. The food ball can only move back along the ant route."
	elif state.layer>=2:
		context="MOVE: slide a soil block  |  RIGHT CLICK: rotate a touching elbow" if level.sliding_roots else "RIGHT CLICK: rotate adjacent root"
		if level.shaft!=GameState.ABSENT: context+="  |  On LIFT, select a layer"
		elif level.sliding_roots: context+="  |  Move the marked block to shift the rock above."
	label_at(Vector2(24,768),context,12,BRANCH)
	var layer_keys := PackedStringArray()
	for n in level.active_layers: layer_keys.append(str(n+1))
	label_at(Vector2(24,791),"SHIFT: layer   %s: select   CLICK / Q E A D: step   Z: undo   R: reset   V: overview" % "/".join(layer_keys),12,MUTED)
	label_at(Vector2(24,810),"Moves: %d   |   PAGE UP / DOWN: levels   |   R restarts the current level" % state.moves,11,MUTED)

func layer_button_width() -> float:
	return 920.0/level.active_layers.size()

func draw_level_selector() -> void:
	var index := level_index()
	var caption := "%d / %d  %s" % [index+1,LEVELS.size(),level.title] if index>=0 else level.title
	label_at(Vector2(540,29),caption,12,CREAM)
	for i in range(2):
		var enabled := index>0 if i==0 else index<LEVELS.size()-1
		var p := Vector2(874+i*36,10)
		draw_rect(Rect2(p,Vector2(28,27)),FOREST if enabled else SOIL_DARK)
		label_at(p+Vector2(9,19),"<" if i==0 else ">",15,CREAM if enabled else MUTED)

func handle_level_navigation(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_PAGEUP:
			change_level(-1)
			return true
		if event.keycode==KEY_PAGEDOWN or (level_complete and event.keycode in [KEY_ENTER,KEY_KP_ENTER]):
			next_level()
			return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for i in range(2):
			if Rect2(874+i*36,10,28,27).has_point(event.position):
				change_level(-1 if i==0 else 1)
				return true
	return false

func actor_cell() -> Vector2i:
	if state.layer==0: return state.caterpillar
	if state.layer==1: return state.beetle
	return state.worm

func draw_preview() -> void:
	if state.layer==0:
		draw_canopy_preview()
		return
	if state.layer==1 and ground_motion_active(): return
	var sliding_floor := state.layer>=2 and level.sliding_roots
	if inside(hover) and (not sliding_floor or level.root_region.has_point(hover)):
		outline_cell(hover,LEAF)
	if state.layer>=2 and state.layer!=state.worm_layer:
		label_at(Vector2(260,580),"Worm is on layer %d. Bring it to the lift first." % (state.worm_layer+1),14,MUTED)
		return
	if state.layer==0 and state.pupated: return
	for i in range(4):
		var c: Vector2i=actor_cell()+DIRECTIONS[i]
		if not inside(c): continue
		if sliding_floor and c==level.shaft:
			if can_move(DIRECTIONS[i]): label_at(iso(Vector2(c),state.layer)+Vector2(-3,4),KEYS[i],10,LEAF)
			continue
		if sliding_floor and not level.root_region.has_point(c): continue
		var color := LEAF if can_move(DIRECTIONS[i]) else SALMON
		outline_cell(c,color)
		label_at(iso(Vector2(c),state.layer)+Vector2(-3,12),KEYS[i],10,color)
		if state.layer==1 and c in [state.ball,state.food] and hover==c:
			var landing: Vector2i=c+DIRECTIONS[i]
			if inside(landing): outline_cell(landing,color)
	if state.layer>=2:
		for key in state.pipes:
			if key.z==state.layer and state.pipes[key].elbow and distance(state.worm,Vector2i(key.x,key.y))<=1:
				outline_cell(Vector2i(key.x,key.y),BRANCH)

func distance(a: Vector2i,b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

func surface_blocks_beetle(cell: Vector2i) -> bool:
	return cell==state.seed or ground_obstacle(cell) or ant_occupies(cell,state.food)

func ground_obstacle(cell: Vector2i) -> bool:
	return cell in level.obstacles or float(state.fallen_rocks.get(cell,-1.0))>=1.0 or ground_linked_rock(cell)

func ground_linked_rock(cell: Vector2i) -> bool:
	return state.pipes.get(Vector3i(cell.x,cell.y,2),{}).get("surface_rock",false)

func ground_cell_busy(cell: Vector2i) -> bool:
	return cell in [state.beetle,state.ball,state.food,state.seed,state.ball_push.get("from"),state.ball_push.get("beetle_from")] or ant_occupies(cell,state.food)

func ant_food_end(food: Vector2i) -> int:
	return level.ant_route.find(food)-1

func ant_occupies(cell: Vector2i, food: Vector2i) -> bool:
	var index := level.ant_route.find(cell)
	if index<0: return false
	var end := ant_food_end(food)
	return end==ANT_NO_FOOD or index<=end

func advance_ant(delta: float) -> void:
	var end := ant_food_end(state.food)
	if end==ANT_NO_FOOD:
		state.ant_cut_age=-1.0
		state.ant_piece_age=-1.0
		return
	if state.ant_piece_age>=0:
		state.ant_piece_age+=delta
		if state.ant_piece_age<(state.ant_piece_from-end)*ANT_VISUAL_SECONDS:
			state.ant_piece_from=end
			state.ant_piece_age=0.0
		if state.ant_piece_age>=(float(state.ant_piece_from)+ANT_TIP_OFFSET-ANT_OUTSIDE)*ANT_VISUAL_SECONDS:
			state.ant_piece_age=-1.0
		return
	if state.ball_push.get("food",false):
		state.ant_cut_age=-1.0
		return
	state.ant_cut_age=maxf(0.0,state.ant_cut_age)+delta
	if state.ant_cut_age>=ANT_CUT_SECONDS:
		state.ant_piece_from=end
		state.ant_piece_age=0.0
		state.ant_cut_age=-1.0

func can_move(delta: Vector2i) -> bool:
	if slide_age<1.0 or ending_time>=0 or state.layer not in level.active_layers: return false
	if not state.caterpillar_run.is_empty(): return false
	if state.layer==0 and not level.has_mechanic("canopy"): return false
	if state.layer==1 and not level.has_mechanic("push"): return false
	if state.layer==1 and ground_motion_active(): return false
	if state.layer>=2 and not level.has_mechanic("roots"): return false
	if distance(delta,Vector2i.ZERO)!=1: return false
	if state.layer>=2 and state.worm_layer!=state.layer: return false
	var next := actor_cell()+delta
	if not inside(next): return false
	if state.layer>=2 and level.sliding_roots:
		if state.worm==level.shaft:
			return next==level.sliding_lift_entry() and not state.pipes.has(Vector3i(next.x,next.y,state.layer))
		if next==level.shaft: return state.worm==level.sliding_lift_entry()
		if not level.root_region.has_point(next): return false
		var pipe: Dictionary=state.pipes.get(Vector3i(next.x,next.y,state.layer),{})
		if pipe.is_empty(): return false
		if pipe.get("surface_rock",false):
			var above := state.worm
			return above not in [level.target,level.seed_anchor] and not ground_obstacle(above) and not ground_cell_busy(above)
		return true
	if state.layer==0: return not state.pupated and canopy_step_allowed(state.caterpillar,next)
	if state.layer==1:
		if surface_blocks_beetle(next): return false
		if next in [state.ball,state.food]:
			var pushed := next+delta
			if not inside(pushed) or ground_obstacle(pushed): return false
			if next==state.food:
				if pushed in [state.ball,state.seed,level.target]: return false
				if level.ant_route.is_empty(): return true
				var index := level.ant_route.find(state.food)
				return index>0 and pushed==level.ant_route[index-1]
			return pushed!=state.food and not ant_occupies(pushed,state.food)
	return true

func save_step() -> void:
	history.append(state.capture())

func undo_move() -> void:
	if history.is_empty(): return
	slide_age=1.0
	var old_layer: int=state.layer
	ending_time=-1.0
	level_complete=false
	state.restore(history.pop_back())
	var restored_layer: int=state.layer
	state.layer=old_layer
	change_view(restored_layer,overview,true)
	recompute()

func move_actor(delta: Vector2i) -> void:
	if state.layer==1 and ground_motion_active(): return
	if not can_move(delta):
		if not state.caterpillar_run.is_empty(): return
		state.message="Choose a direction with a connected leaf." if state.layer==0 else "Blocked, or not an adjacent step."
		return
	save_step()
	if state.layer==0:
		state.facing=delta
		state.caterpillar_run={"stop":canopy_stop(delta),"elapsed":0.0}
		return
	elif state.layer==1:
		var next := state.beetle+delta
		state.beetle_facing=delta
		if next in [state.ball,state.food]:
			state.beetle_facing=-delta
			var pushing_food := next==state.food
			state.ball_push={"from":next,"beetle_from":state.beetle,"elapsed":0.0,"food":pushing_food,"shaping":not pushing_food and not state.ball_rolled}
			if pushing_food: state.food+=delta
			else: state.ball+=delta
		state.beetle=next
	else:
		var destination := state.worm+delta
		if level.sliding_roots and state.worm!=level.shaft and destination!=level.shaft:
			var old := Vector3i(state.worm.x,state.worm.y,state.layer)
			var next := old+Vector3i(delta.x,delta.y,0)
			state.pipes[old]=state.pipes[next]
			state.pipes.erase(next)
			slide_from=state.worm+delta
			slide_to=state.worm
			slide_age=0.0
			state.message="The root block slides into your old space. Right-click a neighbouring root to rotate."
			if ground_linked_rock(slide_to) and state.layer==2: state.message="The rock above moved with the root block."
		elif level.sliding_roots and destination==level.shaft:
			state.message="In the lift. Select another underground layer to travel."
		state.worm=destination
	finish_step()

func interact(target: Vector2i) -> void:
	if slide_age<1.0 or ending_time>=0: return
	if state.layer>=2 and level.has_mechanic("roots") and state.worm_layer==state.layer:
		var key := Vector3i(target.x,target.y,state.layer)
		if state.pipes.has(key) and state.pipes[key].elbow and distance(state.worm,target)==1 and (not level.sliding_roots or level.root_region.has_point(target)):
			save_step()
			var clockwise := [1,3,0,2]
			var ports: Array=[]
			for port in state.pipes[key].ports: ports.append(clockwise[port])
			state.pipes[key].ports=ports
			state.message="Root junction rotated 90 degrees. Only touching roots are reachable."
			finish_step()

func select_layer(next: int) -> void:
	if next not in level.active_layers or not state.caterpillar_run.is_empty(): return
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

func draw_surface_dung() -> void:
	if inside(state.ball):
		var p := iso(Vector2(state.ball),1)
		var roundness := 1.0 if state.ball_rolled else 0.0
		var angle := state.ball_spin
		if not state.ball_push.is_empty() and not state.ball_push.get("food",false):
			var progress := ball_push_progress()
			p=iso(Vector2(state.ball_push.from),1).lerp(p,progress)
			angle+=push_spin()*progress
			if state.ball_push.shaping:
				roundness=smoothstep(0.0,DUNG_SHAPE_SECONDS,float(state.ball_push.elapsed))
		draw_dung(p,roundness,angle)
	if state.dung_delivery_age>=0: draw_dung_delivery()

func ball_push_progress() -> float:
	var shaping := DUNG_SHAPE_SECONDS if state.ball_push.shaping else 0.0
	return smoothstep(shaping,shaping+DUNG_PUSH_SECONDS,float(state.ball_push.elapsed))

func ground_motion_active() -> bool:
	return not state.ball_push.is_empty() or state.dung_delivery_age>=0

func push_spin() -> float:
	var direction: Vector2i=state.ball-state.ball_push.from
	return signf(direction.x-direction.y)*3.4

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
	if state.ball_push.get("food",false):
		state.ball_push.clear()
		return
	state.ball_spin+=push_spin()
	state.ball_rolled=true
	state.ball_push.clear()
	if state.ball==level.target:
		start_dung_delivery()

func start_dung_delivery() -> void:
	state.ball=GameState.ABSENT
	state.dung_delivery_age=0.0
	state.message="The dung rolls onto the plant and breaks apart."

func deposit_dung() -> void:
	state.fertilized=true
	state.ball=GameState.ABSENT
	state.dung_delivery_age=-1.0
	state.message="Dung delivered. The soil in the pit is now fertile."

func finish_step() -> void:
	state.moves+=1
	recompute()
	queue_redraw()

func vertical_peer(k: Vector3i) -> Vector3i:
	return level.root_links.get(k,Vector3i(-1,-1,-1))

func connected_roots(source: Vector3i) -> Dictionary:
	var connected: Dictionary={}
	if not state.pipes.has(source): return connected
	var pending: Array[Vector3i]=[source]
	connected[source]=true
	var opposite := [3,2,1,0]
	while not pending.is_empty():
		var k: Vector3i=pending.pop_front()
		var neighbours: Array[Vector3i]=[]
		for port in state.pipes[k].ports:
			var d: Vector2i=DIRECTIONS[port]
			var next := k+Vector3i(d.x,d.y,0)
			if state.pipes.has(next) and opposite[port] in state.pipes[next].ports: neighbours.append(next)
		var peer := vertical_peer(k)
		if state.pipes.has(peer): neighbours.append(peer)
		for next in neighbours:
			if not connected.has(next):
				connected[next]=true
				pending.append(next)
	return connected

func recompute() -> void:
	var rooted: bool=state.seed==level.target and state.root_growth>=1.0
	state.wet=connected_roots(level.water_source) if level.has_mechanic("roots") else {}
	state.seed_connected=connected_roots(level.root_outlet) if level.has_mechanic("roots") and rooted else {}
	state.watered=rooted and state.wet.has(level.root_outlet)
	LevelGoals.evaluate(level,state,ground_receives_light(level.target))
	if state.bloomed: state.message="A little flower, grown from the nutrients you delivered."

func reset_garden() -> void:
	load_level(loaded_definition)

func _unhandled_input(event: InputEvent) -> void:
	if handle_level_navigation(event): return
	if ending_time>=0:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_Z: undo_move()
			elif event.keycode==KEY_R: reset_garden()
		return
	if event is InputEventMouseMotion:
		hover=cell_at(event.position,state.layer)
		queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if Rect2(24,48,920,29).has_point(event.position) and event.button_index==MOUSE_BUTTON_LEFT:
			select_layer(level.active_layers[clampi(int((event.position.x-24)/layer_button_width()),0,level.active_layers.size()-1)])
		elif view_progress>=1 and not overview and event.position.y>115 and event.position.y<725:
			var cell := cell_at(event.position,state.layer)
			if inside(cell):
				if event.button_index==MOUSE_BUTTON_LEFT: move_actor(cell-actor_cell())
				elif event.button_index==MOUSE_BUTTON_RIGHT: interact(cell)
		queue_redraw()
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_SHIFT,KEY_TAB: select_layer(next_layer())
		KEY_1: select_layer(0)
		KEY_2: select_layer(1)
		KEY_3: select_layer(2)
		KEY_4: select_layer(3)
		KEY_5: select_layer(4)
		KEY_Q: move_actor(DIRECTIONS[0])
		KEY_E: move_actor(DIRECTIONS[1])
		KEY_A: move_actor(DIRECTIONS[2])
		KEY_D: move_actor(DIRECTIONS[3])
		KEY_Z: undo_move()
		KEY_R: reset_garden()
		KEY_V: change_view(state.layer,not overview)
	hover=cell_at(get_global_mouse_position(),state.layer)
	queue_redraw()

func rock(p: Vector2, s: float=1.0) -> void:
	poly([p+Vector2(-13,1)*s,p+Vector2(-9,-10)*s,p+Vector2(3,-14)*s,p+Vector2(13,-4)*s,p+Vector2(10,4)*s],SLATE.lerp(SOIL_DARK,0.32))
	poly([p+Vector2(-9,-10)*s,p+Vector2(3,-14)*s,p+Vector2(13,-4)*s,p],SLATE)

func draw_linked_rock(p: Vector2, s: float) -> void:
	rock(p,s)
	draw_rect(Rect2(p+Vector2(-3,-8)*s,Vector2(6,2)*s),BRANCH)

func draw_dung(p: Vector2, roundness: float, angle: float, size: float=1.0) -> void:
	var scale_factor := grid_scale()*size
	var heap := PackedVector2Array([Vector2(-1,-32),Vector2(4,-28),Vector2(2,-24),Vector2(8,-22),Vector2(9,-17),Vector2(13,-14),Vector2(15,-8),Vector2(13,-2),Vector2(6,2),Vector2(-8,2),Vector2(-15,-2),Vector2(-15,-8),Vector2(-10,-13),Vector2(-9,-19),Vector2(-4,-23),Vector2(-5,-27)])
	var ball := PackedVector2Array([Vector2(0,-25),Vector2(6,-24),Vector2(9,-22),Vector2(12,-19),Vector2(14,-15),Vector2(14,-10),Vector2(13,-6),Vector2(10,-2),Vector2(5,1),Vector2(-5,1),Vector2(-10,-2),Vector2(-13,-6),Vector2(-14,-10),Vector2(-14,-15),Vector2(-11,-20),Vector2(-7,-23)])
	var silhouette := PackedVector2Array()
	for i in range(heap.size()): silhouette.append(p+heap[i].lerp(ball[i],roundness)*scale_factor)
	draw_colored_polygon(silhouette,SOIL_DARK)
	if roundness<1.0:
		var stripe := Color(CLAY,0.85*(1.0-roundness))
		for i in range(3):
			var width := 5.0+3*i
			var y := -22.0+7*i
			var left := p+Vector2(-width,y)*scale_factor
			var right := p+Vector2(width,y-2)*scale_factor
			draw_line(left,p+Vector2(0,y+1)*scale_factor,stripe,2*scale_factor)
			draw_line(p+Vector2(0,y+1)*scale_factor,right,stripe,2*scale_factor)
	if roundness>0.0:
		var centre := p-Vector2(0,12)*scale_factor
		for i in range(4):
			var fleck := centre+Vector2(3+i*2,0).rotated(angle+1.7*i)*scale_factor
			var color := CLAY if i==0 else SOIL.lerp(CLAY,0.5)
			draw_rect(Rect2(fleck.round(),Vector2(4,2)*scale_factor),Color(color,roundness))

func draw_dung_delivery() -> void:
	var p := iso(Vector2(level.target),1)
	var scale_factor := grid_scale()
	var progress := clampf(state.dung_delivery_age/DUNG_DELIVERY_SECONDS,0.0,1.0)
	var rise := smoothstep(0.0,0.4,progress)
	var scatter := smoothstep(0.5,1.0,progress)
	var height := 8.0+3.0*state.root_growth if state.seed==level.target else 5.0
	var top := p-Vector2(0,height)*scale_factor
	if scatter<0.92:
		var lift := p.lerp(top,rise)-Vector2(0,sin(rise*PI)*9)*scale_factor
		draw_dung(lift,1.0,state.ball_spin+rise,1.0-scatter)
	if scatter>0.0:
		for i in range(13):
			var offset := Vector2.from_angle(i*2.4)*Vector2(24,12)*scale_factor
			var particle := (top-Vector2(0,8)*scale_factor).lerp(p+offset,scatter)
			particle.y-=sin(scatter*PI)*(4+i%3)*scale_factor
			var color := CLAY if i%3==0 else SOIL
			draw_rect(Rect2(particle.round(),Vector2(3,2)*scale_factor),Color(color,1.0-scatter*0.85))

func draw_beetle(p: Vector2) -> void:
	var s := grid_scale()
	var facing := state.beetle_facing
	var forward := (iso(Vector2(facing),1)-iso(Vector2.ZERO,1)).normalized()*s
	var across := forward.orthogonal()
	var up := Vector2.UP*s
	var pushing := not state.ball_push.is_empty()
	var body := p+up*5
	var head := body+forward*9-up*(1.0 if pushing else 0.0)
	var shell := body-forward*3+up*(5.0 if pushing else 1.0)
	var step := sin(ball_push_progress()*TAU*2.0) if pushing else 0.0
	for side: int in [-1,1]:
		var outward := across*side
		var front_foot := body+forward*(6+step*side)+outward*7-up*3
		var middle_foot := body-forward*(2+step*side)+outward*9-up*3
		var rear_foot := shell-forward*7+outward*7-up*3
		if pushing: rear_foot=p-forward*16+outward*3+up*11
		draw_line(body+forward*5+outward*4,front_foot,FOREST_DEEP,3*s)
		draw_line(body-forward*2+outward*6,middle_foot,FOREST_DEEP,3*s)
		draw_line(shell-forward*8+outward*3,rear_foot,FOREST_DEEP,3*s)
		var antenna := head+forward*3+outward*3
		draw_line(antenna,antenna+forward*3+outward*2,FOREST_DEEP,2*s)
	poly([
		head-forward*5-across*3, head-forward*3-across*5, head+forward*2-across*5,
		head+forward*5-across*3, head+forward*5+across*3, head+forward*2+across*5,
		head-forward*3+across*5, head-forward*5+across*3,
	],FOREST_DEEP)
	for side: int in [-1,1]:
		var eye := head+forward*3+across*side*2+up
		draw_rect(Rect2(eye.round(),Vector2(2,2)*s),CREAM)
	poly([
		shell-forward*11-across*3, shell-forward*8-across*7, shell-forward*3-across*9,
		shell+forward*4-across*9, shell+forward*8-across*6, shell+forward*10-across*2,
		shell+forward*10+across*2, shell+forward*8+across*6, shell+forward*4+across*9,
		shell-forward*3+across*9, shell-forward*8+across*7, shell-forward*11+across*3,
	],SOIL_DARK)
	draw_line(shell-forward*8,shell+forward*8,FOREST_DEEP,s)
	var upper_edge := -across if across.y>0 else across
	draw_line(shell-forward*5+upper_edge*5,shell+forward*4+upper_edge*5,SLATE,3*s)

func draw_worm(p: Vector2) -> void:
	for i in range(5):
		draw_rect(Rect2(p+Vector2(-10+i*4,-5+(i%2)*2),Vector2(5,6)),SALMON if i%2==0 else SALMON.lerp(BRANCH,0.28))
	draw_rect(Rect2(p+Vector2(8,-4),Vector2(2,2)),FOREST_DEEP)
