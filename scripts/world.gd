extends Node2D
## Shared board view and controls. Level resources own layouts; GameState owns simulation data.
const LevelDefinition = preload("res://scripts/level_definition.gd")
const GameState = preload("res://scripts/game_state.gd")
const LevelGoals = preload("res://scripts/level_goals.gd")
const LEVELS = [preload("res://levels/first_push.tres"), preload("res://levels/demo.tres")]
@export var level: LevelDefinition = preload("res://levels/demo.tres")
var state: GameState = GameState.new()
var loaded_definition: LevelDefinition

const SIZE := 8
const TILE := Vector2(36,18)
const LAYER_DEPTHS := [0.0,144.0,176.0,208.0,240.0]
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
const CANOPY_SHAKE_SECONDS := 0.4
const CANOPY_FALL_SECONDS := 0.85
var canopy_font: Font
const SEED_FALL_SECONDS := 0.85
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
const BELT_SECONDS := 0.42
const ANT_VISUAL_SECONDS := 1.4
var belt_clock := 0.0
var hover := Vector2i(-1,-1)
var history: Array[Dictionary] = []
var overview := false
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
	ending_time=-1.0
	level_complete=false
	belt_clock=0.0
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
	belt_clock+=delta
	advance_view(delta)
	if ending_time>=0:
		advance_ending(delta)
		queue_redraw()
		return
	if level.has_mechanic("ants"): tick_conveyors(delta)
	if level.has_mechanic("canopy"): advance_canopy(delta)
	if state.soil_delivered:
		state.soil_scatter_age=minf(state.soil_scatter_age+delta,1.0)
		if state.seed==level.target: state.root_growth=minf(state.root_growth+delta/1.25,1.0)
	recompute()
	if state.goal_reached:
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
	return level.canopy_nodes.has(cell) and cell not in state.eaten and not state.fallen_canopy.has(cell)

func canopy_step_allowed(from: Vector2i, to: Vector2i) -> bool:
	if not canopy_present(from) or not canopy_present(to): return false
	return [from,to] in level.canopy_edges or [to,from] in level.canopy_edges

func canopy_biteable(cell: Vector2i) -> bool:
	return canopy_present(cell) and level.canopy_nodes[cell] in ["stem","leaf"]

func canopy_supported(excluded: Vector2i=Vector2i(-9,-9)) -> Dictionary:
	var supported: Dictionary={}
	if not canopy_present(level.canopy_root) or excluded==level.canopy_root: return supported
	var pending: Array[Vector2i]=[level.canopy_root]
	supported[level.canopy_root]=true
	while not pending.is_empty():
		var at: Vector2i=pending.pop_front()
		for edge in level.canopy_edges:
			if at not in edge: continue
			var next: Vector2i=edge[1] if edge[0]==at else edge[0]
			if next==excluded or not canopy_present(next) or supported.has(next): continue
			supported[next]=true
			pending.append(next)
	return supported

func preview_canopy_drop(target: Vector2i) -> Array[Vector2i]:
	var dropped: Array[Vector2i]=[]
	if not canopy_biteable(target): return dropped
	var supported := canopy_supported(target)
	for cell in level.canopy_nodes:
		if cell!=target and canopy_present(cell) and not supported.has(cell): dropped.append(cell)
	return dropped

func canopy_open(cell: Vector2i) -> bool:
	return cell in state.eaten or (state.fallen_canopy.has(cell) and float(state.fallen_canopy[cell])>=CANOPY_SHAKE_SECONDS+0.2)

func canopy_open_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i]=state.eaten.duplicate()
	for cell in state.fallen_canopy:
		if canopy_open(cell): cells.append(cell)
	return cells

func advance_canopy(delta: float) -> void:
	for cell in state.fallen_canopy:
		state.fallen_canopy[cell]=minf(float(state.fallen_canopy[cell])+delta,CANOPY_SHAKE_SECONDS+CANOPY_FALL_SECONDS)
	if state.seed_release_age<0 or state.seed==level.target: return
	state.seed_release_age+=delta
	if state.seed_release_age<CANOPY_SHAKE_SECONDS: return
	state.seed_fall=clampf((state.seed_release_age-CANOPY_SHAKE_SECONDS)/SEED_FALL_SECONDS,0,1)
	if state.seed_fall>=1:
		state.seed=level.target
		state.message="The unsupported branch fell. The bean landed in the pit."

func target_origin(n: int) -> Vector2:
	if overview: return Vector2(480,170+LAYER_DEPTHS[n]*0.8)
	var anchor_y := 180.0 if state.layer==0 else 210.0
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
	if DisplayServer.get_name()!="headless":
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
	draw_set_transform(view_offset,0,Vector2.ONE*view_zoom)
	# Inactive strata are only soil silhouettes. The selected board stays unobstructed.
	for n in range(4,-1,-1):
		if n!=state.layer and n in level.active_layers: draw_board(n,false)
	draw_board(state.layer,true)
	if state.layer==1 and not overview: draw_sunbeams()
	if state.layer>=2: draw_active_roots()
	if not overview and ending_time<0: draw_preview()
	if ending_time>=0 and level.ending=="butterfly": draw_ending_butterfly()
	draw_set_transform(Vector2.ZERO)
	draw_view_transition()
	if ending_time>=0: draw_ending_hud()
	else: draw_hud()

func draw_board(n: int, active: bool) -> void:
	var top := iso(Vector2.ZERO,n)+Vector2(0,-TILE.y*grid_scale())
	var left := iso(Vector2(0,7),n)-Vector2(TILE.x*grid_scale(),0)
	var right := iso(Vector2(7,0),n)+Vector2(TILE.x*grid_scale(),0)
	var front := iso(Vector2(7,7),n)+Vector2(0,TILE.y*grid_scale())
	if not active and n<state.layer and not (state.layer>=2 and n>=2):
		if overview:
			draw_polyline(PackedVector2Array([top,right,front,left,top]),Color(GRASS,0.16),1)
		return
	if n==0:
		draw_canopy_board(active)
		return
	var thickness := SOIL_THICKNESS*grid_scale()
	var side_left := (FOREST if n==1 else SOIL) if active else SOIL_DARK
	var side_right := (FOREST_DEEP if n==1 else SOIL_DARK) if active else SOIL_DARK.lerp(FOREST_DEEP,0.15)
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
			var col: Color
			if n==1: col=GRASS if (x+y)%2==0 else GRASS.lerp(FOREST,0.13)
			else: col=SOIL if (x+y)%2==0 else SOIL.lerp(CLAY,0.16)
			if not active: col=col.lerp(SOIL_DARK,0.82)
			diamond(p,col,col.lerp(SOIL_DARK,0.22))
			if not active: continue
			if n==1: draw_surface(cell,p)
			else: draw_underground(cell,p,n)
	if n==1 and active:
		draw_cargo()
		if state.seed_fall>=0 and state.seed!=level.target:
			var landing := iso(Vector2(level.target),1)
			draw_bean(landing-Vector2(0,76*(1.0-state.seed_fall*state.seed_fall)))
	label_at(right+Vector2(12,5),str(n+1),12,BRANCH if active else FOREST)

func canopy_visual_position(cell: Vector2i) -> Vector2:
	var p := iso(Vector2(cell),0)
	if not state.fallen_canopy.has(cell): return p
	var age: float=state.fallen_canopy[cell]
	if age<CANOPY_SHAKE_SECONDS: return p+Vector2(sin(age*36)*2,cos(age*27))
	var t := clampf((age-CANOPY_SHAKE_SECONDS)/CANOPY_FALL_SECONDS,0,1)
	return p+Vector2(18*t,82*t*t)*grid_scale()

func canopy_opacity(cell: Vector2i) -> float:
	if not state.fallen_canopy.has(cell): return 1.0
	return 1.0-clampf((float(state.fallen_canopy[cell])-CANOPY_SHAKE_SECONDS)/CANOPY_FALL_SECONDS,0,1)

func canopy_tint(color: Color, cell: Vector2i, active: bool) -> Color:
	var result := color if active else color.lerp(FOREST_DEEP,0.65)
	result.a*=canopy_opacity(cell)
	return result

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

func draw_canopy_actor(p: Vector2, alpha: float=1.0) -> void:
	if state.pupated:
		if not state.canopy_stranded: draw_pupa(p)
		return
	var axis := Vector2(state.facing.x-state.facing.y,(state.facing.x+state.facing.y)*0.5).normalized()
	for i in range(5):
		var segment := p+axis*(i-2)*5-Vector2(3,8)
		var color := SPROUT if i%2==0 else GRASS
		color.a=alpha
		draw_rect(Rect2(segment-Vector2.ONE,Vector2(8,10)),Color(FOREST,alpha))
		draw_rect(Rect2(segment,Vector2(6,8)),color)
	var nose := p+Vector2((state.facing.x-state.facing.y)*14,(state.facing.x+state.facing.y)*7)
	draw_circle(nose,3,Color(FOREST,alpha))

func draw_canopy_board(active: bool) -> void:
	var scale_factor := grid_scale()
	# The grid is only a guide: visible branches and leaves are the walkable support.
	for x in range(SIZE):
		for y in range(SIZE):
			diamond(iso(Vector2(x,y),0),Color(FOREST_DEEP,0.08),Color(LEAF,0.15))
	for edge in level.canopy_edges:
		var a: Vector2i=edge[0]
		var b: Vector2i=edge[1]
		if a in state.eaten or b in state.eaten: continue
		if canopy_opacity(a)<=0 or canopy_opacity(b)<=0: continue
		var from := canopy_visual_position(a)
		var to := canopy_visual_position(b)
		var thick: bool = level.canopy_nodes[a]=="wood" and level.canopy_nodes[b]=="wood"
		var thin: bool = level.canopy_nodes[a] in ["stem","leaf"] or level.canopy_nodes[b] in ["stem","leaf"]
		var width := 13.0 if thick else 4.0 if thin else 7.0
		var color := canopy_tint(BRANCH,a,active)
		color.a=minf(color.a,canopy_opacity(b))
		draw_line(from,to,Color(SOIL,color.a), (width+3)*scale_factor)
		draw_line(from,to,color,width*scale_factor)
		var highlight := SAND
		highlight.a=color.a*0.5
		draw_line(from-Vector2(0,2)*scale_factor,to-Vector2(0,2)*scale_factor,highlight,scale_factor)
	for cell in level.canopy_nodes:
		if cell in state.eaten or canopy_opacity(cell)<=0: continue
		var p := canopy_visual_position(cell)
		var kind: String=level.canopy_nodes[cell]
		if kind=="leaf":
			draw_canopy_leaf(p,canopy_tint(LEAF,cell,active),scale_factor)
		elif kind=="stem":
			# Pale notches show chewable petioles on the actual connection.
			draw_rect(Rect2(p-Vector2(5,4)*scale_factor,Vector2(10,8)*scale_factor),canopy_tint(BRANCH,cell,active))
			draw_line(p+Vector2(-3,-4)*scale_factor,p+Vector2(1,0)*scale_factor,canopy_tint(FOREST_DEEP,cell,active),2*scale_factor)
		else:
			draw_rect(Rect2(p-Vector2(3,3)*scale_factor,Vector2(6,6)*scale_factor),canopy_tint(BRANCH,cell,active))
	if active or overview:
		draw_hanging_seed()
		draw_canopy_actor(canopy_visual_position(state.caterpillar),canopy_opacity(state.caterpillar))
		if active and not overview and ending_time<0: draw_bite_counter()

func canopy_text(p: Vector2, value: String, size: int=15, color: Color=CREAM) -> void:
	draw_string(canopy_font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_bite_counter() -> void:
	var remaining := level.eat_limit-state.eaten.size()
	var p := iso(Vector2(state.caterpillar),0)+Vector2(-100,-90)
	draw_rect(Rect2(p,Vector2(206,57)),SOIL_DARK)
	var color := SALMON if remaining<=1 else LEAF
	var caption := "剩余 %d 口 · 走路不消耗" % remaining
	if remaining==1: caption="最后 1 口：吃完立即化蛹"
	elif state.pupated: caption="已化蛹 · 无法继续行动"
	if state.canopy_stranded: caption="失去支撑！按 Z 撤销"
	canopy_text(p+Vector2(10,21),caption,14,color)
	for i in range(level.eat_limit):
		var rect := Rect2(p+Vector2(11+i*62,32),Vector2(54,12))
		draw_rect(rect,color if i<remaining else FOREST_DEEP)

func canopy_preview_target() -> Vector2i:
	if canopy_biteable(hover) and hover-state.caterpillar in eat_directions(): return hover
	var ahead := state.caterpillar+state.facing
	return ahead if canopy_biteable(ahead) else Vector2i(-9,-9)

func draw_canopy_preview() -> void:
	canopy_text(Vector2(25,140),"粗树枝支撑枝叶；右键或 J / K / L 咬细叶柄、叶片。",14,MUTED)
	if state.pupated or state.canopy_stranded: return
	for i in range(4):
		var cell: Vector2i=state.caterpillar+DIRECTIONS[i]
		if canopy_step_allowed(state.caterpillar,cell):
			outline_cell(cell,Color(LEAF,0.45))
			label_at(iso(Vector2(cell),0)+Vector2(-3,14),KEYS[i],10,CREAM)
	var directions := eat_directions()
	for i in range(directions.size()):
		var cell := state.caterpillar+directions[i]
		if canopy_biteable(cell): label_at(iso(Vector2(cell),0)+Vector2(-5,-9),["J","K","L"][i],12,BRANCH)
	var target := canopy_preview_target()
	var text := "鼠标移到相邻细叶柄或叶片：预览掉落范围；右键咬。J / K / L 也可咬。"
	var warning := "走路不消耗口数；黄色轮廓表示这一口之后会失去支撑的部分。"
	var color := BRANCH
	if inside(target):
		var dropped := preview_canopy_drop(target)
		outline_cell(target,BRANCH)
		for cell in dropped: outline_cell(cell,BRANCH)
		text="右键咬这里：消耗 1 口，另有 %d 格枝叶将晃动并掉落。" % dropped.size()
		if dropped.is_empty(): warning="其余枝叶仍与主枝相连，会继续悬挂。"
		if level.seed_anchor in dropped: warning="种子随失去支撑的枝叶落下；缺口让阳光照到地面。"
		if state.caterpillar in dropped:
			warning="危险：脚下也会掉落！这口会让毛毛虫失去支撑；可按 Z 撤销。"
			color=SALMON
	if level.eat_limit-state.eaten.size()==1: text="最后一口，吃完立即化蛹！  "+text
	draw_rect(Rect2(24,622,912,74),SOIL_DARK)
	canopy_text(Vector2(36,648),text,15,color)
	canopy_text(Vector2(36,678),warning,14,MUTED)

func draw_hanging_seed() -> void:
	if state.seed==level.target: return
	var hanging := iso(Vector2(level.target),0)-Vector2(0,14)
	if state.seed_release_age<0:
		var anchor := canopy_visual_position(level.seed_anchor)
		draw_line(anchor,hanging,SAND,3)
		draw_line(anchor,hanging,BRANCH,1)
		draw_bean(hanging)
	elif state.seed_release_age<CANOPY_SHAKE_SECONDS:
		draw_bean(hanging+Vector2(sin(state.seed_release_age*36)*2,0))
	elif state.seed_fall<0.65:
		draw_bean(hanging+Vector2(0,65*state.seed_fall*state.seed_fall))

func draw_pupa(p: Vector2) -> void:
	var shake := sin(ending_time*32)*1.2 if ending_time>=END_CANOPY+SHIFT_SECONDS and ending_time<END_EMERGE else 0.0
	var centre := p+Vector2(shake,-10)
	draw_line(p-Vector2(0,29),centre-Vector2(0,10),BRANCH,1)
	var opening := clampf((ending_time-END_EMERGE)/0.65,0,1)*5
	for side in [-1,1]:
		var base := centre+Vector2(side*opening,0)
		poly([base+Vector2(0,-12),base+Vector2(side*6,-7),base+Vector2(side*7,3),base+Vector2(side*3,11),base+Vector2(0,12)],BRANCH if side==-1 else CLAY)
	if ending_time>=END_CANOPY+SHIFT_SECONDS:
		draw_polyline(PackedVector2Array([centre+Vector2(-1,-9),centre+Vector2(2,-4),centre+Vector2(-2,1),centre+Vector2(1,7)]),SOIL_DARK,1)
	else:
		draw_line(centre+Vector2(-5,-3),centre+Vector2(4,2),CLAY,2)

func draw_butterfly(p: Vector2, growth: float=1.0) -> void:
	var flutter := 0.28+0.72*absf(sin(belt_clock*(5 if level_complete else 12)))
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
	if ending_time<END_FLIGHT:
		var t := (ending_time-END_EMERGE)/(END_FLIGHT-END_EMERGE)
		draw_butterfly(pupa.lerp(lift,smoothstep(0.0,1.0,t)),0.3+0.7*t)
	elif ending_time<END_CUT:
		var t := (ending_time-END_FLIGHT)/(END_CUT-END_FLIGHT)
		var p := lift.bezier_interpolate(lift+Vector2(-50,-80),lift+Vector2(220,15),lift+Vector2(350,-160),t)
		draw_butterfly(p)
	elif ending_time>=END_APPROACH:
		var flower := iso(Vector2(level.target),1)-Vector2(0,39)
		var t := clampf((ending_time-END_APPROACH)/(END_ARRIVE-END_APPROACH),0,1)
		var p := (flower+Vector2(-350,-150)).bezier_interpolate(flower+Vector2(-150,80),flower+Vector2(100,-120),flower,smoothstep(0.0,1.0,t))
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
	var shimmer := 0.95+0.05*sin(belt_clock*0.8)
	var outline := [Vector2(-30,0),Vector2(-17,-8),Vector2(0,-14),Vector2(23,-6),Vector2(31,1),Vector2(15,10),Vector2(-3,13),Vector2(-23,6)]
	for size in [1.0,0.72,0.4]:
		var points: Array=[]
		for point in outline: points.append(p+point*size*scale_factor)
		poly(points,Color(SUN,0.09*shimmer))
	for i in range(3):
		var start := p+Vector2(-15+i*12,-3+i%2*5)*scale_factor
		draw_line(start,start+Vector2(7,-3)*scale_factor,Color(SUN,0.24),scale_factor)

func draw_sunbeams() -> void:
	# Open canopy cells project warm light onto the same ground cells.
	for cell in canopy_open_cells():
		var landing := iso(Vector2(cell),1)
		var source := landing+Vector2(-48,-144)
		var strength := 0.95+0.05*sin(belt_clock*0.8+cell.x)
		for strip in range(3):
			var offset := float(strip-1)*13
			var width := 11.0 if strip==1 else 7.0
			var top := source+Vector2(offset*0.65,0)
			var bottom := landing+Vector2(offset,0)
			draw_polygon(PackedVector2Array([top-Vector2(width*0.55,0),top+Vector2(width*0.55,0),bottom+Vector2(width,0),bottom-Vector2(width,0)]),PackedColorArray([Color(SUN,0),Color(SUN,0),Color(SUN,0.13*strength),Color(SUN,0.13*strength)]))
		for i in range(9):
			var t := fposmod(float(i)/9.0-belt_clock*0.065,1.0)
			var dust := source.lerp(landing,t)+Vector2(sin(i*2.4+belt_clock*0.4)*17,0)
			var opacity := sin(t*PI)*0.48
			var size := Vector2.ONE*(2 if i%3==0 else 1)
			draw_rect(Rect2(dust.round(),size),Color(SUN,opacity))

func draw_surface(cell: Vector2i,p: Vector2) -> void:
	if canopy_open(cell) and cell!=level.target: draw_sun_patch(p)
	if cell in ant_track():
		var dir := ant_direction(cell)
		var route := PackedVector2Array()
		for point in ant_lane_path(cell,dir,0.0): route.append(iso(Vector2(cell)+point,1))
		draw_polyline(route,SOIL.lerp(CLAY,0.25),12)
		draw_polyline(route,BRANCH if state.ant_turns.has(cell) else CLAY,2)
		var heading := (route[-1]-route[-2]).normalized()
		var tip := route[-1]-heading*5
		draw_line(tip,tip-heading.rotated(0.6)*6,FOREST,2)
		draw_line(tip,tip-heading.rotated(-0.6)*6,FOREST,2)
		draw_ant_belt(cell,dir)
	if cell in level.obstacles: rock(p)
	if cell==level.target:
		var soil_color := SOIL if state.fertilized else CLAY if state.soil_delivered else SOIL_DARK
		diamond(p,soil_color,BRANCH)
		if canopy_open(level.target): draw_sun_patch(p)
	if cell==level.target and state.soil_delivered:
		for i in range(15):
			var t := float(i)*2.4
			var radius := 6.0+(i%4)*3.0
			var grain := p+Vector2(cos(t)*radius,sin(t)*radius*0.45+4)
			grain.y-=(1.0-state.soil_scatter_age)*float(10+i%5*3)
			var grain_color := BRANCH if i%2==0 else CLAY
			if state.fertilized: grain_color=CLAY if i%2==0 else SOIL
			draw_rect(Rect2(grain.round(),Vector2(3,2)),grain_color)
	if cell==state.seed: draw_bean(p)
	if cell==state.beetle: bug(p)
	if state.bloomed and cell==level.target: draw_flower(p)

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

func draw_soil(p: Vector2) -> void:
	if state.soil_crumbled:
		for i in range(12):
			var offset := Vector2((i*7)%23-11,(i*11)%13-6)
			offset.y+=sin(belt_clock*5+i)*1.2
			draw_rect(Rect2((p+offset).round(),Vector2(3,2)),BRANCH if i%3==0 else CLAY)
		return
	poly([p+Vector2(-13,-5),p+Vector2(0,1),p+Vector2(0,9),p+Vector2(-13,3)],CLAY)
	poly([p+Vector2(0,1),p+Vector2(13,-5),p+Vector2(13,3),p+Vector2(0,9)],SOIL)
	poly([p+Vector2(-13,-5),p+Vector2(0,-12),p+Vector2(13,-5),p+Vector2(0,1)],SAND)
	draw_line(p+Vector2(-4,-9),p+Vector2(0,-4),SOIL,1)
	draw_line(p+Vector2(0,-4),p+Vector2(6,-3),SOIL,1)

func ant_lane_path(cell: Vector2i, direction: Vector2i, offset: float) -> PackedVector2Array:
	var outgoing := Vector2(direction)
	var incoming := Vector2(ant_incoming(cell))
	var entry_side := Vector2(-incoming.y,incoming.x)*offset
	var exit_side := Vector2(-outgoing.y,outgoing.x)*offset
	var entry := -incoming*0.5+entry_side
	var exit_point := outgoing*0.5+exit_side
	if incoming.dot(outgoing)==0:
		# Each row follows its own right-angle corner and meets the next tile's row.
		return PackedVector2Array([entry,entry_side+exit_side,exit_point])
	return PackedVector2Array([entry,entry_side,exit_side,exit_point])

func draw_ant_belt(cell: Vector2i, direction: Vector2i) -> void:
	var scale_factor := grid_scale()
	for row in range(3):
		var path := ant_lane_path(cell,direction,(row-1)*0.22)
		var length := 0.0
		for segment in range(path.size()-1): length+=path[segment].distance_to(path[segment+1])
		# Neighbouring rows are offset by half the spacing between ants.
		var stagger := 0.5 if row%2==1 else 0.0
		for i in range(3):
			var remaining := fposmod(belt_clock/ANT_VISUAL_SECONDS+(i+stagger)/3.0,1.0)*length
			for segment in range(path.size()-1):
				var span := path[segment].distance_to(path[segment+1])
				if span<=0: continue
				if remaining>span:
					remaining-=span
					continue
				var position := Vector2(cell)+path[segment].lerp(path[segment+1],remaining/span)
				var forward := path[segment+1]-path[segment]
				var heading := Vector2(forward.x-forward.y,(forward.x+forward.y)*0.5).normalized()
				var gait := 1.0 if (int(belt_clock*5)+i+row)%2==0 else -1.0
				draw_belt_ant(iso(position,1),heading,scale_factor,gait)
				break

func draw_belt_ant(centre: Vector2,heading: Vector2,scale_factor: float,gait: float) -> void:
	var side := Vector2(-heading.y,heading.x)
	var color := SOIL
	for leg in [-1,0,1]:
		var root: Vector2 = centre+heading*leg*1.5*scale_factor
		for sign_value in [-1,1]:
			var tip: Vector2 = root+(side*sign_value*2.8+heading*gait*sign_value)*scale_factor
			draw_line(root.round(),tip.round(),color,1)
	for part in [-1,0,1]:
		var point: Vector2 = centre+heading*part*2.2*scale_factor
		var size := Vector2(3,2) if part==-1 else Vector2(2,2)
		var body := Rect2((point-size*scale_factor/2).round(),(size*scale_factor).ceil())
		draw_rect(body,SALMON)

func seed_root_pulse(key: Vector3i) -> float:
	if not state.seed_connected.has(key): return 0.0
	# A slow, smooth contraction once every 1.3 seconds.
	return (0.5-0.5*cos(belt_clock*TAU/1.3))*3.0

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

func draw_underground(cell: Vector2i,p: Vector2,n: int) -> void:
	if cell==level.shaft:
		diamond(p,SOIL_DARK,BRANCH)
		for i in range(3): draw_line(p+Vector2(-7,-5+i*5)*grid_scale(),p+Vector2(7,-5+i*5)*grid_scale(),BRANCH,grid_scale())

func draw_active_roots() -> void:
	if state.layer<2: return
	var scale_factor := grid_scale()
	for key in state.pipes:
		if key.z!=state.layer: continue
		var p := iso(Vector2(key.x,key.y),state.layer)
		var color := WATER if state.wet.has(key) else BRANCH
		var pulse := seed_root_pulse(key)
		for port in state.pipes[key].ports:
			var d: Vector2i=DIRECTIONS[port]
			var v := Vector2((d.x-d.y)*TILE.x,(d.x+d.y)*TILE.y)*0.92*scale_factor
			draw_root_surface(p,v,color,pulse)
		if state.pipes[key].elbow:
			var radius := (5+pulse*0.5)*scale_factor
			draw_rect(Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),color)
			draw_arc(p,11*scale_factor,0.2,5.2,16,BRANCH,scale_factor)
	# Draw local sockets and labels last so neighbouring root segments cannot cover them.
	for key in state.pipes:
		if key.z!=state.layer: continue
		var p := iso(Vector2(key.x,key.y),state.layer)
		var color := WATER if state.wet.has(key) else BRANCH
		var pulse := seed_root_pulse(key)
		if key==level.water_source:
			draw_rect(Rect2(p+Vector2(-8,-16)*scale_factor,Vector2(16,10)*scale_factor),color)
			label_at(p+Vector2(-32,-21)*scale_factor,"SOURCE",10,color)
		if key==level.root_outlet and state.root_growth>0:
			draw_line(p-Vector2(0,24)*scale_factor,p-Vector2(0,24*(1-state.root_growth))*scale_factor,color,(4+pulse)*scale_factor)
			label_at(p+Vector2(12,-20)*scale_factor,"TO SEED",10,color)
		var peer := vertical_peer(key)
		if state.pipes.has(peer): draw_root_port(p,peer,color,scale_factor)
	if state.worm_layer==state.layer: draw_worm(iso(Vector2(state.worm),state.layer))

func draw_root_port(p: Vector2, peer: Vector3i, color: Color, scale_factor: float) -> void:
	# A short local socket indicates the neighbour; no root is drawn through other strata.
	var socket := p-Vector2(0,12)*scale_factor
	draw_line(p,socket,SOIL,7*scale_factor)
	draw_line(p,socket,color,3*scale_factor)
	draw_circle(socket,5*scale_factor,FOREST_DEEP)
	draw_arc(socket,5*scale_factor,0,TAU,12,color,scale_factor)
	var down := peer.z>state.layer
	var sign_y := 1.0 if down else -1.0
	draw_polyline(PackedVector2Array([socket+Vector2(-2,-sign_y)*scale_factor,socket+Vector2(0,sign_y)*scale_factor,socket+Vector2(2,-sign_y)*scale_factor]),color,scale_factor)
	label_at(socket+Vector2(10,2)*scale_factor,("DOWN " if down else "UP ")+str(peer.z+1),10,color)

func draw_hud() -> void:
	draw_rect(Rect2(0,0,960,115),FOREST_DEEP)
	label_at(Vector2(24,30),"SHIFT SHIT",21)
	draw_level_selector()
	for i in range(level.active_layers.size()):
		var n: int=level.active_layers[i]
		var p := Vector2(24+i*layer_button_width(),48)
		draw_rect(Rect2(p,Vector2(layer_button_width()-8,29)),FOREST if n==state.layer else SOIL_DARK)
		label_at(p+Vector2(9,19),str(n+1)+"  "+NAMES[n],12,CREAM if n==state.layer else MUTED)
	var facts: Dictionary=LevelGoals.facts(level,state,canopy_open(level.target))
	for i in range(level.plant_requirements.size()):
		var requirement: String=level.plant_requirements[i]
		var satisfied: bool=facts.get(requirement,false)
		label_at(Vector2(25+i*100,104),("[+] " if satisfied else "[ ] ")+requirement.to_upper(),12,LEAF if satisfied else MUTED)
	label_at(Vector2(570,104),"BLOOM!" if state.bloomed else "Help the little plant bloom",13,BRANCH)
	draw_rect(Rect2(0,725,960,95),FOREST_DEEP)
	draw_line(Vector2(24,725),Vector2(936,725),FOREST)
	label_at(Vector2(24,746),state.message,13,CREAM)
	var context := "RIGHT CLICK / J K L: bite  |  %d bites LEFT  |  Walking costs no bites" % [level.eat_limit-state.eaten.size()]
	if state.layer==0 and state.pupated: context="PUPA: no bites or movement left. Shift to help the seed below, or Z to undo."
	if state.layer==0 and state.canopy_stranded: context="Lost your footing! Z restores the last bite and its fallen branches."
	if state.layer==1:
		context="RIGHT CLICK adjacent bend: rotate ant turn  |  Ant belt runs automatically" if level.has_mechanic("ants") else "Push the dung onto the seedling. Walk around the ball to push from another side."
	elif state.layer>=2: context="RIGHT CLICK adjacent root knot: rotate  |  F at ladder: change worm depth"
	label_at(Vector2(24,768),context,12,BRANCH)
	label_at(Vector2(24,791),"SHIFT: layer   1-5: select   CLICK / Q E A D: step   Z: undo   R: reset   V: overview",12,MUTED)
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
	if inside(hover):
		outline_cell(hover,LEAF)
	if state.layer>=2 and state.layer!=state.worm_layer:
		label_at(Vector2(260,580),"Worm is on layer %d. Use its ladder [F] to travel." % (state.worm_layer+1),14,MUTED)
		return
	if state.layer==0 and state.pupated: return
	for i in range(4):
		var c: Vector2i=actor_cell()+DIRECTIONS[i]
		if not inside(c): continue
		var color := LEAF if can_move(DIRECTIONS[i]) else SALMON
		outline_cell(c,color)
		label_at(iso(Vector2(c),state.layer)+Vector2(-3,12),KEYS[i],10,color)
		if state.layer==1 and (c==state.ball or c==state.soil) and hover==c:
			var landing: Vector2i=c+DIRECTIONS[i]
			if inside(landing): outline_cell(landing,color)
	if state.layer>=2:
		for key in state.pipes:
			if key.z==state.layer and state.pipes[key].elbow and distance(state.worm,Vector2i(key.x,key.y))<=1:
				outline_cell(Vector2i(key.x,key.y),BRANCH)

func distance(a: Vector2i,b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

func ant_track() -> Array[Vector2i]:
	var cells: Array[Vector2i]=[]
	if level.has_mechanic("ants"): cells.assign(level.ant_tiles.keys())
	return cells

func ant_incoming(cell: Vector2i) -> Vector2i:
	return level.ant_tiles[cell].incoming if level.ant_tiles.has(cell) else Vector2i.ZERO

func ant_direction(cell: Vector2i) -> Vector2i:
	if state.ant_turns.has(cell): return DIRECTIONS[state.ant_turns[cell]]
	return level.ant_tiles[cell].outgoing if level.ant_tiles.has(cell) else Vector2i.ZERO

func eat_directions() -> Array[Vector2i]:
	return [Vector2i(state.facing.y,-state.facing.x),state.facing,Vector2i(-state.facing.y,state.facing.x)]

func can_move(delta: Vector2i) -> bool:
	if ending_time>=0 or state.layer not in level.active_layers: return false
	if state.layer==0 and not level.has_mechanic("canopy"): return false
	if state.layer==1 and not level.has_mechanic("push"): return false
	if state.layer>=2 and not level.has_mechanic("roots"): return false
	if distance(delta,Vector2i.ZERO)!=1: return false
	if state.layer>=2 and state.worm_layer!=state.layer: return false
	var next := actor_cell()+delta
	if not inside(next): return false
	if state.layer==0: return not state.pupated and not state.canopy_stranded and canopy_step_allowed(state.caterpillar,next)
	if state.layer==1:
		if next in level.obstacles or reserved_by_cargo(next): return false
		if (next==state.soil and state.cargo_motion.has("soil")) or (next==state.ball and state.cargo_motion.has("ball")): return false
		if next==state.ball or next==state.soil:
			var pushed := next+delta
			if not inside(pushed) or pushed in level.obstacles or reserved_by_cargo(pushed): return false
			if pushed==state.ball: return false
			if pushed==state.soil: return false
			if next==state.soil and pushed==level.target and not state.soil_crumbled: return false
	return true

func save_step() -> void:
	history.append(state.capture())

func undo_move() -> void:
	if history.is_empty(): return
	var old_layer: int=state.layer
	ending_time=-1.0
	level_complete=false
	state.restore(history.pop_back())
	var restored_layer: int=state.layer
	state.layer=old_layer
	change_view(restored_layer,overview,true)
	recompute()

func move_actor(delta: Vector2i) -> void:
	if not can_move(delta):
		state.message="Blocked. Click a neighbouring tile; holes cannot be crossed." if state.layer==0 else "Blocked, or not an adjacent step."
		return
	save_step()
	if state.layer==0:
		state.caterpillar+=delta
		state.facing=delta
	elif state.layer==1:
		var next := state.beetle+delta
		if next==state.ball:
			state.ball+=delta
			load_cargo("ball")
			if state.ball==level.target: deposit_dung()
		elif next==state.soil:
			state.soil+=delta
			load_cargo("soil")
			if state.soil==level.target and state.soil_crumbled: deposit_soil()
		state.beetle=next
	else: state.worm+=delta
	finish_step()

func eat_leaf(target: Vector2i) -> void:
	if ending_time>=0 or not level.has_mechanic("canopy") or state.layer!=0 or state.pupated or state.canopy_stranded: return
	if target-state.caterpillar not in eat_directions() or not canopy_biteable(target):
		state.message="Bite a nearby leaf or thin stem. Thick branches support your path."
		return
	var dropped := preview_canopy_drop(target)
	save_step()
	state.eaten.append(target)
	for cell in dropped: state.fallen_canopy[cell]=0.0
	var supported := canopy_supported()
	if not supported.has(level.seed_anchor) and state.seed_release_age<0 and state.seed!=level.target: state.seed_release_age=0.0
	state.canopy_stranded=not supported.has(state.caterpillar)
	state.pupated=state.eaten.size()>=level.eat_limit
	state.message="Bite used: %d left. %d unsupported branch / leaf tiles will fall." % [level.eat_limit-state.eaten.size(),dropped.size()]
	if state.canopy_stranded: state.message="Your branch lost its support. Z to undo the bite."
	elif state.pupated: state.message="Bite limit reached: now a pupa. Shift to the ground, or Z to undo."
	finish_step()

func interact(target: Vector2i) -> void:
	if ending_time>=0: return
	if state.layer==0:
		eat_leaf(target)
		return
	if state.layer==1 and level.has_mechanic("ants") and state.ant_turns.has(target) and distance(state.beetle,target)<=1:
		save_step()
		state.ant_turns[target]=[1,3,0,2][state.ant_turns[target]]
		state.message="Turn marker rotated. A baffle makes the cargo follow this direction."
		finish_step()
	elif state.layer>=2 and level.has_mechanic("roots") and state.worm_layer==state.layer:
		var key := Vector3i(target.x,target.y,state.layer)
		if state.pipes.has(key) and state.pipes[key].elbow and distance(state.worm,target)<=1:
			save_step()
			var clockwise := [1,3,0,2]
			var ports: Array=[]
			for port in state.pipes[key].ports: ports.append(clockwise[port])
			state.pipes[key].ports=ports
			state.message="Root junction rotated 90 degrees. Only touching roots are reachable."
			finish_step()

func travel_worm() -> void:
	if ending_time>=0 or not level.has_mechanic("roots"): return
	if state.layer<2 or state.worm_layer!=state.layer or state.worm!=level.shaft:
		state.message="Move the worm onto the ladder, then press F."
		return
	if level.worm_layers.size()<2: return
	save_step()
	var index: int=level.worm_layers.find(state.worm_layer)
	state.worm_layer=level.worm_layers[(index+1)%level.worm_layers.size()]
	change_view(state.worm_layer,overview)
	state.message="Worm travelled through the fixed shaft. Shift changes view only."
	finish_step()

func cargo_position(kind: String) -> Vector2i:
	return state.soil if kind=="soil" else state.ball

func load_cargo(kind: String) -> void:
	state.cargo_motion.erase(kind)
	var c := cargo_position(kind)
	var on_belt := c in ant_track() and c!=level.target
	var direction := ant_incoming(c)
	if kind=="soil":
		state.soil_carried=on_belt
		state.soil_direction=direction
		if on_belt:
			state.soil_crumbled=true
			state.message="The ants break the soil into grains and carry them to the bean."
	else:
		state.ball_carried=on_belt
		state.ball_direction=direction

func reserved_by_cargo(cell: Vector2i, except_kind: String="") -> bool:
	for kind in state.cargo_motion:
		if kind!=except_kind and state.cargo_motion[kind].target==cell: return true
	return false

func cargo_next(kind: String) -> Vector2i:
	var at := cargo_position(kind)
	var direction := state.soil_direction if kind=="soil" else state.ball_direction
	var other := state.ball if kind=="soil" else state.soil
	var next := at+direction
	if state.ant_turns.has(at) and (next in level.obstacles or next==other):
		direction=ant_direction(at)
		next=at+direction
	if kind=="soil": state.soil_direction=direction
	else: state.ball_direction=direction
	if not inside(next) or next in level.obstacles or next==state.beetle or next==other or reserved_by_cargo(next,kind):
		return at
	return next

func tick_conveyors(delta: float) -> void:
	if not level.has_mechanic("ants"): return
	for kind in ["soil","ball"]:
		if not (state.soil_carried if kind=="soil" else state.ball_carried): continue
		var remaining := delta
		# Frame-rate independent movement, including multiple tiles after a slow frame.
		while remaining>0:
			if not state.cargo_motion.has(kind):
				var target := cargo_next(kind)
				if target==cargo_position(kind): break
				state.cargo_motion[kind]={"target":target,"elapsed":0.0}
			var motion: Dictionary=state.cargo_motion[kind]
			var elapsed: float=minf(remaining,BELT_SECONDS-float(motion.elapsed))
			motion.elapsed+=elapsed
			remaining-=elapsed
			if motion.elapsed<BELT_SECONDS-0.00001: break
			var target: Vector2i=motion.target
			state.cargo_motion.erase(kind)
			if kind=="soil": state.soil=target
			else: state.ball=target
			if target==level.target:
				if kind=="soil":
					deposit_soil()
				else:
					deposit_dung()
				break
			if target not in ant_track():
				if kind=="soil": state.soil_carried=false
				else: state.ball_carried=false
				state.message="Cargo slid off the trail and landed. Push it back or undo."
				break
	recompute()

func draw_cargo() -> void:
	for kind in ["soil","ball"]:
		var at := cargo_position(kind)
		if not inside(at): continue
		var p := iso(Vector2(at),1)
		if state.cargo_motion.has(kind):
			var motion: Dictionary=state.cargo_motion[kind]
			p=p.lerp(iso(Vector2(motion.target),1),clampf(float(motion.elapsed)/BELT_SECONDS,0,1))
		if kind=="ball": dung(p)
		else: draw_soil(p)

func deposit_soil() -> void:
	state.soil_carried=false
	state.cargo_motion.erase("soil")
	state.soil=Vector2i(-9,-9)
	state.soil_delivered=true
	state.soil_scatter_age=0.0
	state.message="Soil scattered over the bean. Its first root begins to grow." if state.seed==level.target else "Soil is ready in the pit. Release the bean from the canopy."

func deposit_dung() -> void:
	state.fertilized=true
	state.ball=Vector2i(-9,-9)
	state.ball_carried=false
	state.cargo_motion.erase("ball")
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
	var rooted: bool=state.seed==level.target and state.soil_delivered and state.root_growth>=1.0
	state.wet=connected_roots(level.water_source) if level.has_mechanic("roots") else {}
	state.seed_connected=connected_roots(level.root_outlet) if level.has_mechanic("roots") and rooted else {}
	state.watered=rooted and state.wet.has(level.root_outlet)
	LevelGoals.evaluate(level,state,canopy_open(level.target))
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
			change_view(level.active_layers[clampi(int((event.position.x-24)/layer_button_width()),0,level.active_layers.size()-1)],overview)
		elif view_progress>=1 and not overview and event.position.y>115 and event.position.y<725:
			var cell := cell_at(event.position,state.layer)
			if inside(cell):
				if event.button_index==MOUSE_BUTTON_LEFT: move_actor(cell-actor_cell())
				elif event.button_index==MOUSE_BUTTON_RIGHT: interact(cell)
		queue_redraw()
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_SHIFT,KEY_TAB: change_view(next_layer(),overview)
		KEY_1: change_view(0,overview)
		KEY_2: change_view(1,overview)
		KEY_3: change_view(2,overview)
		KEY_4: change_view(3,overview)
		KEY_5: change_view(4,overview)
		KEY_Q: move_actor(DIRECTIONS[0])
		KEY_E: move_actor(DIRECTIONS[1])
		KEY_A: move_actor(DIRECTIONS[2])
		KEY_D: move_actor(DIRECTIONS[3])
		KEY_J:
			if state.layer==0: eat_leaf(state.caterpillar+eat_directions()[0])
		KEY_K:
			if state.layer==0: eat_leaf(state.caterpillar+eat_directions()[1])
		KEY_L:
			if state.layer==0: eat_leaf(state.caterpillar+eat_directions()[2])
		KEY_F: travel_worm()
		KEY_Z: undo_move()
		KEY_R: reset_garden()
		KEY_V: change_view(state.layer,not overview)
	hover=cell_at(get_global_mouse_position(),state.layer)
	queue_redraw()

func rock(p: Vector2) -> void:
	poly([p+Vector2(-13,1),p+Vector2(-9,-10),p+Vector2(3,-14),p+Vector2(13,-4),p+Vector2(10,4)],SLATE.lerp(SOIL_DARK,0.32))
	poly([p+Vector2(-9,-10),p+Vector2(3,-14),p+Vector2(13,-4),p],SLATE)

func dung(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-11,-4),Vector2(23,10)),SOIL_DARK)
	poly([p+Vector2(-11,-5),p+Vector2(-7,-16),p+Vector2(4,-19),p+Vector2(12,-11),p+Vector2(13,0),p+Vector2(5,6),p+Vector2(-6,4)],SOIL_DARK)
	draw_rect(Rect2(p+Vector2(-6,-14),Vector2(10,4)),SOIL)
	draw_rect(Rect2(p+Vector2(-2,-11),Vector2(2,1)),GRASS)
	draw_rect(Rect2(p+Vector2(5,-3),Vector2(2,1)),GRASS)
	draw_rect(Rect2(p+Vector2(4,-5),Vector2(5,6)),SOIL_DARK)

func bug(p: Vector2) -> void:
	for side in [-1,1]:
		for i in range(3):
			draw_line(p+Vector2(side*4,-5+i*4),p+Vector2(side*10,-8+i*5),FOREST_DEEP,2)
	draw_rect(Rect2(p+Vector2(-5,-11),Vector2(11,15)),FOREST_DEEP)
	draw_rect(Rect2(p+Vector2(-3,-10),Vector2(3,11)),GRASS)
	draw_rect(Rect2(p+Vector2(-4,-15),Vector2(8,5)),FOREST_DEEP)
	draw_rect(Rect2(p+Vector2(2,-15),Vector2(2,2)),GRASS)

func draw_worm(p: Vector2) -> void:
	for i in range(5):
		draw_rect(Rect2(p+Vector2(-10+i*4,-5+(i%2)*2),Vector2(5,6)),SALMON if i%2==0 else SALMON.lerp(BRANCH,0.28))
	draw_rect(Rect2(p+Vector2(8,-4),Vector2(2,2)),FOREST_DEEP)
