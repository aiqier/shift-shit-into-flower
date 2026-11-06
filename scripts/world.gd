extends Node2D
## Five-layer deterministic sandbox. Shift changes focus, never simulation time.
const SIZE := 8
const TILE := Vector2(36,18)
const DIRECTIONS := [Vector2i(-1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(1,0)]
const KEYS := ["Q","E","A","D"]
const NAMES := ["CANOPY","SURFACE","ROOT SOIL","DEEP SOIL","WATER BED"]
const CREAM := Color("e7e2bc")
const MUTED := Color("87988d")
const PIT := Vector2i(3,1)
const SHAFT := Vector2i(1,1)
const BEND := Vector2i(3,3)
const BAFFLES := [Vector2i(4,3),Vector2i(6,5)]
const EAT_LIMIT := 3
var layer := 1
var beetle := Vector2i(1,5)
var ball := Vector2i(5,2)
var seed := Vector2i(1,4)
var worm := Vector2i(2,3)
var worm_layer := 2
var caterpillar := Vector2i(2,1)
var facing := Vector2i(1,0)
var eaten: Array[Vector2i] = []
var pupated := false
const BELT_SECONDS := 0.42
const ANT_VISUAL_SECONDS := 1.4
var belt_clock := 0.0
var cargo_motion: Dictionary = {}
var ball_carried := false
var ball_direction := Vector2i(1,0)
var carried := false
var seed_direction := Vector2i(1,0)
var turn := 1
var fertilized := false
var watered := false
var bloomed := false
var moves := 0
var hover := Vector2i(-1,-1)
var history: Array[Dictionary] = []
var pipes: Dictionary = {}
var wet: Dictionary = {}
var overview := false
var message := "Push the upright seed onto the ant trail."
var font: Font

func _ready() -> void:
	font=ThemeDB.fallback_font
	RenderingServer.set_default_clear_color(Color("101e25"))
	build_pipes()
	recompute()
	queue_redraw()

func _process(delta: float) -> void:
	belt_clock+=delta
	tick_conveyors(delta)
	queue_redraw()

func build_pipes() -> void:
	pipes.clear()
	# Port order: west, north, south, east. Elbows rotate clockwise.
	for z in [2,3,4]:
		pipes[Vector3i(3,3,z)]={"ports":[0,1],"elbow":true}
	for c in [Vector3i(1,3,4),Vector3i(2,3,4),Vector3i(4,3,3),Vector3i(5,3,3),Vector3i(4,3,2),Vector3i(5,3,2)]:
		pipes[c]={"ports":[0,3],"elbow":false}
	for c in [Vector3i(3,1,4),Vector3i(3,2,4),Vector3i(3,1,3),Vector3i(3,2,3),Vector3i(3,1,2),Vector3i(3,2,2)]:
		pipes[c]={"ports":[1,2],"elbow":false}
	# Each layer starts with a deliberately misaligned elbow.
	pipes[Vector3i(3,3,2)].ports=[0,2]
	pipes[Vector3i(3,3,3)].ports=[2,3]
	pipes[Vector3i(3,3,4)].ports=[1,3]

func origin(n: int) -> Vector2:
	if overview: return Vector2(480,115+n*120)
	if layer>=2:
		return Vector2(480,130+(n-2)*150)
	return Vector2(480,190+(n-layer)*58)

func iso(cell: Vector2, n: int) -> Vector2:
	var scale_factor := 0.48 if overview else 1.0
	return origin(n)+Vector2((cell.x-cell.y)*TILE.x,(cell.x+cell.y)*TILE.y)*scale_factor

func cell_at(position: Vector2, n: int) -> Vector2i:
	var scale_factor := 0.48 if overview else 1.0
	var d: Vector2=(position-origin(n))/scale_factor
	return Vector2i(roundi((d.x/TILE.x+d.y/TILE.y)/2),roundi((d.y/TILE.y-d.x/TILE.x)/2))

func inside(c: Vector2i) -> bool:
	return c.x>=0 and c.y>=0 and c.x<SIZE and c.y<SIZE

func poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func label_at(p: Vector2, value: String, size: int=14, color: Color=CREAM) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func diamond(p: Vector2, color: Color, outline: Color) -> void:
	var s := 0.48 if overview else 1.0
	var a := TILE*s
	var pts := PackedVector2Array([p+Vector2(0,-a.y),p+Vector2(a.x,0),p+Vector2(0,a.y),p+Vector2(-a.x,0),p+Vector2(0,-a.y)])
	draw_colored_polygon(pts,color)
	draw_polyline(pts,outline,1)

func outline_cell(c: Vector2i, color: Color) -> void:
	var p := iso(Vector2(c),layer)
	draw_polyline(PackedVector2Array([p+Vector2(0,-17),p+Vector2(35,0),p+Vector2(0,17),p+Vector2(-35,0),p+Vector2(0,-17)]),color,2)

func _draw() -> void:
	# Lower strata first; the active board always draws last and is never occluded.
	if overview:
		for n in range(4,-1,-1): draw_board(n,n==layer)
	else:
		for n in range(4,-1,-1):
			if n!=layer: draw_board(n,false)
		draw_board(layer,true)
		if layer>=2: draw_water_section()
		draw_preview()
	if overview: draw_risers()
	draw_hud()

func draw_board(n: int, active: bool) -> void:
	var top := iso(Vector2.ZERO,n)+Vector2(0,-TILE.y*(0.48 if overview else 1.0))
	var left := iso(Vector2(0,7),n)-Vector2(TILE.x*(0.48 if overview else 1.0),0)
	var right := iso(Vector2(7,0),n)+Vector2(TILE.x*(0.48 if overview else 1.0),0)
	var front := iso(Vector2(7,7),n)+Vector2(0,TILE.y*(0.48 if overview else 1.0))
	if not active and not overview and n<layer and not (layer>=2 and n>=2):
		# Above the selected stratum: outlines only, with no solid or input coverage.
		draw_polyline(PackedVector2Array([top,right,front,left,top]),Color(0.43,0.59,0.52,0.10),1)
		return
	var thickness := (8.0 if n==0 else 24.0)*(0.48 if overview else 1.0)
	poly([left,front,front+Vector2(0,thickness),left+Vector2(0,thickness)],Color("3d4231") if active else Color("1e2a2b"))
	poly([front,right,right+Vector2(0,thickness),front+Vector2(0,thickness)],Color("2d342b") if active else Color("182427"))
	for depth in range(15):
		for x in range(8):
			var y := depth-x
			if y<0 or y>=8: continue
			var cell := Vector2i(x,y)
			var p := iso(Vector2(cell),n)
			var col: Color
			if n==0: col=Color("56794e") if (x+y)%2==0 else Color("628651")
			elif n==1: col=Color("7c8c59") if (x+y)%2==0 else Color("718152")
			else: col=Color("6b5544") if (x+y)%2==0 else Color("755f4c")
			if not active: col=col.darkened(0.70)
			if n==0 and cell in eaten:
				if active: diamond(p,Color("182d30"),Color("9dba7a"))
				continue
			diamond(p,col,col.darkened(0.22))
			if not active and not overview: continue
			if n==0:
				if active and not overview:
					poly([p+Vector2(-27,0),p+Vector2(-11,-10),p+Vector2(18,-8),p+Vector2(27,0),p+Vector2(9,10),p+Vector2(-17,7)],Color("759354") if (x+y)%2==0 else Color("688b50"))
				draw_line(p-Vector2(19,0),p+Vector2(20,0),Color("9ab573") if active else Color("344b3c"),1)
				if cell==PIT: diamond(p,Color(0.9,0.8,0.4,0.13),Color("d5c27b"))
				if cell==caterpillar:
					if pupated:
						draw_rect(Rect2(p-Vector2(7,20),Vector2(14,22)),Color("bcad70"))
						draw_line(p-Vector2(5,12),p+Vector2(5,-4),Color("817952"),2)
					else:
						var body_axis := Vector2(facing.x-facing.y,(facing.x+facing.y)*0.5).normalized()
						for i in range(5):
							var segment := p+body_axis*(i-2)*5-Vector2(3,8)
							draw_rect(Rect2(segment,Vector2(6,8)),Color("d0d58b") if i%2==0 else Color("a9b873"))
						var nose := p+Vector2((facing.x-facing.y)*14,(facing.x+facing.y)*7)
						draw_circle(nose,3,CREAM)
			elif n==1: draw_surface(cell,p)
			else: draw_underground(cell,p,n)
	if n==1 and (active or overview): draw_cargo()
	label_at(right+Vector2(12,5),str(n+1),12,Color("d9b568") if active else Color("51625b"))

func draw_surface(cell: Vector2i,p: Vector2) -> void:
	if cell in ant_track():
		draw_line(p-Vector2(20,0),p+Vector2(20,0),Color("a99c66"),3)
		var dir: Vector2i = DIRECTIONS[turn] if cell==BEND else Vector2i(0,-1) if cell.x==3 else Vector2i(1,0)
		var v := Vector2(dir.x-dir.y,(dir.x+dir.y)*0.5)*12
		draw_line(p-v,p+v,Color("4d573c"),2)
		draw_line(p+v,p+v-v.rotated(0.7)*0.5,Color("4d573c"),2)
		draw_ant_belt(cell,dir)
	if cell==BEND:
		draw_arc(p,12,0,TAU,16,Color("dec18a"),2)
	if cell in BAFFLES: rock(p)
	if cell==PIT:
		diamond(p,Color("384338"),Color("d9bc77"))
		if PIT in eaten:
			diamond(p,Color(0.93,0.83,0.45,0.18),Color("d8ce89"))
			draw_line(p+Vector2(-15,-24),p+Vector2(-5,-4),Color("d8ce89"),2)
	if fertilized and cell==PIT:
		draw_rect(Rect2(p+Vector2(-11,1),Vector2(22,5)),Color("77533a"))
	if cell==beetle: bug(p)
	if bloomed and cell==PIT:
		draw_line(p,p+Vector2(0,-34),Color("b7ca7e"),3)
		for d in [Vector2(-6,-34),Vector2(6,-34),Vector2(0,-40),Vector2(0,-28)]:
			draw_rect(Rect2(p+d-Vector2(4,4),Vector2(8,8)),Color("efd9b5"))
		draw_rect(Rect2(p+Vector2(-3,-37),Vector2(6,6)),Color("e2b25c"))

func draw_ant_belt(cell: Vector2i, direction: Vector2i) -> void:
	var sideways := Vector2(-direction.y,direction.x)
	var forward := Vector2(direction)
	var heading := Vector2(direction.x-direction.y,(direction.x+direction.y)*0.5).normalized()
	var scale_factor := 0.48 if overview else 1.0
	for row in range(3):
		# Neighbouring rows are offset by half the spacing between ants.
		var stagger := 0.5 if row%2==1 else 0.0
		for i in range(3):
			var progress := fposmod(belt_clock/ANT_VISUAL_SECONDS+(i+stagger)/3.0,1.0)-0.5
			var position := Vector2(cell)+forward*progress+sideways*(row-1)*0.22
			var centre := iso(position,1)
			var gait := 1.0 if (int(belt_clock*5)+i+row)%2==0 else -1.0
			draw_belt_ant(centre,heading,scale_factor,gait)

func draw_belt_ant(centre: Vector2,heading: Vector2,scale_factor: float,gait: float) -> void:
	var side := Vector2(-heading.y,heading.x)
	var color := Color("27312b")
	for leg in [-1,0,1]:
		var root: Vector2 = centre+heading*leg*1.5*scale_factor
		for sign_value in [-1,1]:
			var tip: Vector2 = root+(side*sign_value*2.8+heading*gait*sign_value)*scale_factor
			draw_line(root.round(),tip.round(),color,1)
	for part in [-1,0,1]:
		var point: Vector2 = centre+heading*part*2.2*scale_factor
		var size := Vector2(3,2) if part==-1 else Vector2(2,2)
		draw_rect(Rect2((point-size*scale_factor/2).round(),(size*scale_factor).ceil()),color)

func draw_underground(cell: Vector2i,p: Vector2,n: int) -> void:
	var key := Vector3i(cell.x,cell.y,n)
	if pipes.has(key):
		var color := Color("7bc6cb") if wet.has(key) else Color("a4a492")
		for port in pipes[key].ports:
			var d: Vector2i=DIRECTIONS[port]
			var v := Vector2((d.x-d.y)*TILE.x,(d.x+d.y)*TILE.y)*0.92
			draw_line(p,p+v,Color("343e39"),9)
			draw_line(p,p+v,color,5)
		if pipes[key].elbow:
			draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),Color("dbb977"))
	if cell==SHAFT:
		diamond(p,Color("2d3430"),Color("c3ae79"))
		for i in range(3): draw_line(p+Vector2(-7,-5+i*5),p+Vector2(7,-5+i*5),Color("c3ae79"),2)

	if n==4 and cell==Vector2i(1,3):
		draw_rect(Rect2(p+Vector2(-9,-17),Vector2(18,12)),Color("75b9c7"))
	if n==2 and cell==PIT:
		draw_line(p,p+Vector2(0,-20),Color("cfb784"),2)
	if n==worm_layer and cell==worm: draw_worm(p)

func draw_water_section() -> void:
	# Soil is a cutaway: show the pipe network through inactive strata.
	for n in [4,3,2]:
		if n==layer: continue
		draw_pipe_overlay(n,false)
	draw_pipe_overlay(layer,true)
	draw_risers()
	if worm_layer==layer:
		draw_worm(iso(Vector2(worm),layer))
	label_at(Vector2(24,135),"WATER CUTAWAY",12,MUTED)
	label_at(Vector2(24,154),"A: 5 > 4    B: 4 > 3",11,MUTED)
	label_at(Vector2(24,173),"Cyan = connected to source",11,MUTED)

func draw_pipe_overlay(n: int, active: bool) -> void:
	for key in pipes:
		if key.z!=n: continue
		var p := iso(Vector2(key.x,key.y),n)
		var col := Color("75c6d1") if wet.has(key) else Color("a7a58e")
		if not active: col=col.darkened(0.36)
		for port in pipes[key].ports:
			var d: Vector2i=DIRECTIONS[port]
			var v := Vector2((d.x-d.y)*TILE.x,(d.x+d.y)*TILE.y)*0.92
			draw_line(p,p+v,Color("172a2d"),10)
			draw_line(p,p+v,col,5)
		if pipes[key].elbow:
			draw_rect(Rect2(p-Vector2(5,5),Vector2(10,10)),Color("e5bd72") if active else Color("796b4d"))
			if active: draw_arc(p,11,0.2,5.2,16,Color("e5bd72"),1)
		if key==Vector3i(1,3,4):
			label_at(p+Vector2(-35,-14),"SOURCE",10,Color("83cbd5"))
		if key==Vector3i(3,1,2):
			draw_line(p,p-Vector2(0,24),col,5)
			label_at(p+Vector2(12,-20),"TO ROOTS",10,col)

func draw_risers() -> void:
	# Two offset risers prevent projected pipes at equal x-y from hiding each other.
	var pairs := [[Vector3i(3,1,4),Vector3i(3,1,3),-13.0,"A"],
		[Vector3i(5,3,3),Vector3i(5,3,2),13.0,"B"]]
	for pair in pairs:
		var lower: Vector3i=pair[0]
		var upper: Vector3i=pair[1]
		var a := iso(Vector2(lower.x,lower.y),lower.z)
		var b := iso(Vector2(upper.x,upper.y),upper.z)
		var offset := Vector2(float(pair[2]),0)
		var col := Color("78cbd5") if wet.has(lower) and wet.has(upper) else Color("b5a381")
		var points := PackedVector2Array([a,a+offset,b+offset,b])
		draw_polyline(points,Color("17292b"),14)
		draw_polyline(points,col.darkened(0.42),10)
		draw_polyline(points,col,4)
		for endpoint in [a,b]:
			draw_arc(endpoint,8,0,TAU,12,Color("17292b"),5)
			draw_arc(endpoint,8,0,TAU,12,col,2)
		var mid: Vector2=(a+b)*0.5+offset
		for i in [-1,1]:
			var p := mid+Vector2(0,i*12)
			draw_polyline(PackedVector2Array([p+Vector2(-4,4),p,p+Vector2(4,4)]),col,2)
		var label_pos := mid+Vector2(-94 if float(pair[2])<0 else 14,0)
		draw_rect(Rect2(label_pos-Vector2(3,13),Vector2(81,19)),Color("15262a"))
		label_at(label_pos,"%s  %d > %d" % [pair[3],lower.z+1,upper.z+1],11,col)

func draw_hud() -> void:
	draw_rect(Rect2(0,0,960,115),Color("101e25"))
	label_at(Vector2(24,30),"SHIFT SHIT",21)
	label_at(Vector2(707,29),"FIVE STRATA / DEMO",12,MUTED)
	for n in range(5):
		var p := Vector2(24+n*184,48)
		draw_rect(Rect2(p,Vector2(176,29)),Color("485c45") if n==layer else Color("1b2c30"))
		label_at(p+Vector2(9,19),str(n+1)+"  "+NAMES[n],12,CREAM if n==layer else MUTED)
	var flags := [seed==PIT,PIT in eaten,fertilized,watered]
	var names := ["SEED","LIGHT","DUNG","WATER"]
	for i in range(4):
		label_at(Vector2(25+i*125,104),("[+] " if flags[i] else "[ ] ")+names[i],12,Color("c9dc95") if flags[i] else MUTED)
	label_at(Vector2(570,104),"BLOOM!" if bloomed else "Bring all four to the marked pit",13,Color("e9cd8b"))
	draw_rect(Rect2(0,725,960,95),Color("101e25"))
	draw_line(Vector2(24,725),Vector2(936,725),Color("34464b"))
	label_at(Vector2(24,746),message,13,CREAM)
	var context := "RIGHT CLICK leaf / J K L: eat left, ahead, right  |  %d/%d eaten" % [eaten.size(),EAT_LIMIT]
	if layer==1: context="RIGHT CLICK adjacent ring: rotate ant turn  |  Ant belt runs automatically"
	elif layer>=2: context="RIGHT CLICK adjacent elbow: rotate pipe  |  F at ladder: change worm depth"
	label_at(Vector2(24,768),context,12,Color("d2bd85"))
	label_at(Vector2(24,791),"SHIFT: layer   1-5: select   CLICK / Q E A D: step   Z: undo   R: reset   V: overview",12,MUTED)
	label_at(Vector2(24,810),"Moves: %d   |   Worm: layer %d   |   Hover a tile for its vertical projection" % [moves,worm_layer+1],11,MUTED)

func actor_cell() -> Vector2i:
	if layer==0: return caterpillar
	if layer==1: return beetle
	return worm

func draw_preview() -> void:
	if inside(hover):
		outline_cell(hover,Color("b5c5a0"))
		var p := iso(Vector2(hover),layer)
		for n in range(layer+1,5):
			var q := iso(Vector2(hover),n)
			draw_line(p,q,Color(0.7,0.8,0.6,0.13),1)
	if layer>=2 and layer!=worm_layer:
		label_at(Vector2(260,580),"Worm is on layer %d. Use its ladder [F] to travel." % (worm_layer+1),14,MUTED)
		return
	if layer==0 and pupated: return
	for i in range(4):
		var c: Vector2i=actor_cell()+DIRECTIONS[i]
		if not inside(c): continue
		var color := Color("c9da97") if can_move(DIRECTIONS[i]) else Color("d08778")
		outline_cell(c,color)
		label_at(iso(Vector2(c),layer)+Vector2(-3,12),KEYS[i],10,color)
		if layer==1 and (c==ball or c==seed) and hover==c:
			var landing: Vector2i=c+DIRECTIONS[i]
			if inside(landing): outline_cell(landing,color)
	if layer==0:
		for d in eat_directions():
			var c: Vector2i=caterpillar+d
			if inside(c) and c not in eaten:
				var p := iso(Vector2(c),0)
				label_at(p+Vector2(-10,-4),"EAT",10,Color("edd594"))
	elif layer>=2:
		for key in pipes:
			if key.z==layer and pipes[key].elbow and distance(worm,Vector2i(key.x,key.y))<=1:
				outline_cell(Vector2i(key.x,key.y),Color("edc578"))

func distance(a: Vector2i,b: Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

func ant_track() -> Array[Vector2i]:
	return [Vector2i(1,3),Vector2i(2,3),BEND,Vector2i(3,2),PIT]

func eat_directions() -> Array[Vector2i]:
	return [Vector2i(facing.y,-facing.x),facing,Vector2i(-facing.y,facing.x)]

func can_move(delta: Vector2i) -> bool:
	if distance(delta,Vector2i.ZERO)!=1: return false
	if layer>=2 and worm_layer!=layer: return false
	var next := actor_cell()+delta
	if not inside(next): return false
	if layer==0: return not pupated and next not in eaten
	if layer==1:
		if next in BAFFLES or reserved_by_cargo(next): return false
		if (next==seed and cargo_motion.has("seed")) or (next==ball and cargo_motion.has("ball")): return false
		if next==ball or next==seed:
			var pushed := next+delta
			if not inside(pushed) or pushed in BAFFLES or reserved_by_cargo(pushed): return false
			if pushed==ball: return false
			if pushed==seed and not (next==ball and seed==PIT): return false
	return true

func save_step() -> void:
	history.append({"layer":layer,"beetle":beetle,"ball":ball,"seed":seed,"worm":worm,
		"worm_layer":worm_layer,"caterpillar":caterpillar,"facing":facing,"eaten":eaten.duplicate(),
		"pupated":pupated,"carried":carried,"seed_direction":seed_direction,"turn":turn,
		"ball_carried":ball_carried,"ball_direction":ball_direction,"cargo_motion":cargo_motion.duplicate(true),
		"fertilized":fertilized,"moves":moves,"pipes":pipes.duplicate(true),"message":message})

func undo_move() -> void:
	if history.is_empty(): return
	var previous: Dictionary=history.pop_back()
	for key in previous:
		if key=="eaten": eaten.assign(previous[key])
		else: set(key,previous[key])
	recompute()

func move_actor(delta: Vector2i) -> void:
	if not can_move(delta):
		message="Blocked. Click a neighbouring tile; holes cannot be crossed." if layer==0 else "Blocked, or not an adjacent step."
		return
	save_step()
	if layer==0:
		caterpillar+=delta
		facing=delta
	elif layer==1:
		var next := beetle+delta
		if next==ball:
			ball+=delta
			load_cargo("ball")
			if ball==PIT and seed==PIT:
				fertilized=true
				ball=Vector2i(-9,-9)
				ball_carried=false
				message="Dung delivered. Nutrients stay in the pit."
		elif next==seed:
			seed+=delta
			load_cargo("seed")
		beetle=next
	else: worm+=delta
	finish_step()

func eat_leaf(target: Vector2i) -> void:
	if layer!=0 or pupated or not inside(target) or target in eaten: return
	if target-caterpillar not in eat_directions():
		message="Eat ahead, left or right of the head. Turn by moving first."
		return
	save_step()
	eaten.append(target)
	pupated=eaten.size()>=EAT_LIMIT
	message="A leaf hole lets sunlight reach the same ground tile."
	if pupated: message="Three leaves eaten: the caterpillar pupates and can no longer act. Z to undo."
	finish_step()

func interact(target: Vector2i) -> void:
	if layer==0:
		eat_leaf(target)
		return
	if layer==1 and target==BEND and distance(beetle,BEND)<=1:
		save_step()
		turn=[1,3,0,2][turn]
		message="Turn marker rotated. A baffle makes the cargo follow this direction."
		finish_step()
	elif layer>=2 and worm_layer==layer:
		var key := Vector3i(target.x,target.y,layer)
		if pipes.has(key) and pipes[key].elbow and distance(worm,target)<=1:
			save_step()
			var clockwise := [1,3,0,2]
			var ports: Array=[]
			for port in pipes[key].ports: ports.append(clockwise[port])
			pipes[key].ports=ports
			message="Pipe rotated 90 degrees. Only touching elbows are reachable."
			finish_step()

func travel_worm() -> void:
	if layer<2 or worm_layer!=layer or worm!=SHAFT:
		message="Move the worm onto the ladder at (1, 1), then press F."
		return
	save_step()
	worm_layer=2+(worm_layer-1)%3
	layer=worm_layer
	message="Worm travelled through the fixed shaft. Shift changes view only."
	finish_step()

func cargo_position(kind: String) -> Vector2i:
	return seed if kind=="seed" else ball

func load_cargo(kind: String) -> void:
	cargo_motion.erase(kind)
	var c := cargo_position(kind)
	var on_belt := c in ant_track() and c!=PIT
	var direction := Vector2i(1,0) if c.x<3 or c==BEND else Vector2i(0,-1)
	if kind=="seed":
		carried=on_belt
		seed_direction=direction
	else:
		ball_carried=on_belt
		ball_direction=direction

func reserved_by_cargo(cell: Vector2i, except_kind: String="") -> bool:
	for kind in cargo_motion:
		if kind!=except_kind and cargo_motion[kind].target==cell: return true
	return false

func cargo_next(kind: String) -> Vector2i:
	var at := cargo_position(kind)
	var direction := seed_direction if kind=="seed" else ball_direction
	var other := ball if kind=="seed" else seed
	var next := at+direction
	if at==BEND and (next in BAFFLES or next==other):
		direction=DIRECTIONS[turn]
		next=at+direction
	if kind=="seed": seed_direction=direction
	else: ball_direction=direction
	var feeds_seed := kind=="ball" and next==PIT and seed==PIT
	if not inside(next) or next in BAFFLES or next==beetle or (next==other and not feeds_seed) or reserved_by_cargo(next,kind):
		return at
	return next

func tick_conveyors(delta: float) -> void:
	for kind in ["seed","ball"]:
		if not (carried if kind=="seed" else ball_carried): continue
		var remaining := delta
		# Frame-rate independent movement, including multiple tiles after a slow frame.
		while remaining>0:
			if not cargo_motion.has(kind):
				var target := cargo_next(kind)
				if target==cargo_position(kind): break
				cargo_motion[kind]={"target":target,"elapsed":0.0}
			var motion: Dictionary=cargo_motion[kind]
			var elapsed: float=minf(remaining,BELT_SECONDS-float(motion.elapsed))
			motion.elapsed+=elapsed
			remaining-=elapsed
			if motion.elapsed<BELT_SECONDS-0.00001: break
			var target: Vector2i=motion.target
			cargo_motion.erase(kind)
			if kind=="seed": seed=target
			else: ball=target
			if target==PIT:
				if kind=="seed":
					carried=false
					message="Seed delivered automatically. Bring dung, sunlight and water here."
				else:
					ball_carried=false
					if seed==PIT:
						fertilized=true
						ball=Vector2i(-9,-9)
						message="The belt delivered dung to the seed."
				break
			if target not in ant_track():
				if kind=="seed": carried=false
				else: ball_carried=false
				message="Cargo slid off the trail and landed. Push it back or undo."
				break
	recompute()

func draw_cargo() -> void:
	for kind in ["seed","ball"]:
		var at := cargo_position(kind)
		if not inside(at): continue
		var p := iso(Vector2(at),1)
		if cargo_motion.has(kind):
			var motion: Dictionary=cargo_motion[kind]
			p=p.lerp(iso(Vector2(motion.target),1),clampf(float(motion.elapsed)/BELT_SECONDS,0,1))
		if kind=="ball": dung(p)
		else:
			draw_rect(Rect2(p+Vector2(-4,-13),Vector2(8,13)),Color("e2bf7d"))
			draw_rect(Rect2(p+Vector2(-2,-16),Vector2(4,4)),Color("f1d69b"))

func finish_step() -> void:
	moves+=1
	recompute()
	queue_redraw()

func vertical_peer(k: Vector3i) -> Vector3i:
	if k==Vector3i(3,1,4): return Vector3i(3,1,3)
	if k==Vector3i(3,1,3): return Vector3i(3,1,4)
	if k==Vector3i(5,3,3): return Vector3i(5,3,2)
	if k==Vector3i(5,3,2): return Vector3i(5,3,3)
	return Vector3i(-1,-1,-1)

func recompute() -> void:
	wet.clear()
	var source := Vector3i(1,3,4)
	var pending: Array[Vector3i]=[source]
	wet[source]=true
	var opposite := [3,2,1,0]
	while not pending.is_empty():
		var k: Vector3i=pending.pop_front()
		var neighbours: Array[Vector3i]=[]
		for port in pipes[k].ports:
			var d: Vector2i=DIRECTIONS[port]
			var next := k+Vector3i(d.x,d.y,0)
			if pipes.has(next) and opposite[port] in pipes[next].ports: neighbours.append(next)
		var peer := vertical_peer(k)
		if pipes.has(peer): neighbours.append(peer)
		for next in neighbours:
			if not wet.has(next):
				wet[next]=true
				pending.append(next)
	watered=wet.has(Vector3i(PIT.x,PIT.y,2))
	bloomed=seed==PIT and PIT in eaten and fertilized and watered
	if bloomed: message="A little flower, grown by five layers working together."

func reset_garden() -> void:
	get_tree().reload_current_scene()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover=cell_at(event.position,layer)
		queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if Rect2(24,48,920,29).has_point(event.position) and event.button_index==MOUSE_BUTTON_LEFT:
			layer=clampi(int((event.position.x-24)/184),0,4)
		elif not overview and event.position.y>115 and event.position.y<725:
			var cell := cell_at(event.position,layer)
			if inside(cell):
				if event.button_index==MOUSE_BUTTON_LEFT: move_actor(cell-actor_cell())
				elif event.button_index==MOUSE_BUTTON_RIGHT: interact(cell)
		queue_redraw()
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_SHIFT,KEY_TAB: layer=(layer+1)%5
		KEY_1: layer=0
		KEY_2: layer=1
		KEY_3: layer=2
		KEY_4: layer=3
		KEY_5: layer=4
		KEY_Q: move_actor(DIRECTIONS[0])
		KEY_E: move_actor(DIRECTIONS[1])
		KEY_A: move_actor(DIRECTIONS[2])
		KEY_D: move_actor(DIRECTIONS[3])
		KEY_J:
			if layer==0: eat_leaf(caterpillar+eat_directions()[0])
		KEY_K:
			if layer==0: eat_leaf(caterpillar+eat_directions()[1])
		KEY_L:
			if layer==0: eat_leaf(caterpillar+eat_directions()[2])
		KEY_F: travel_worm()
		KEY_Z: undo_move()
		KEY_R: reset_garden()
		KEY_V: overview=not overview
	hover=cell_at(get_global_mouse_position(),layer)
	queue_redraw()

func rock(p: Vector2) -> void:
	poly([p+Vector2(-13,1),p+Vector2(-9,-10),p+Vector2(3,-14),p+Vector2(13,-4),p+Vector2(10,4)],Color("536563"))
	poly([p+Vector2(-9,-10),p+Vector2(3,-14),p+Vector2(13,-4),p],Color("8c9a85"))

func dung(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-11,-4),Vector2(23,10)),Color("4d5437"))
	poly([p+Vector2(-11,-5),p+Vector2(-7,-16),p+Vector2(4,-19),p+Vector2(12,-11),p+Vector2(13,0),p+Vector2(5,6),p+Vector2(-6,4)],Color("684a34"))
	draw_rect(Rect2(p+Vector2(-6,-14),Vector2(10,4)),Color("a37d4a"))
	draw_rect(Rect2(p+Vector2(4,-5),Vector2(5,6)),Color("493b2d"))

func bug(p: Vector2) -> void:
	for side in [-1,1]:
		for i in range(3):
			draw_line(p+Vector2(side*4,-5+i*4),p+Vector2(side*10,-8+i*5),Color("192f31"),2)
	draw_rect(Rect2(p+Vector2(-5,-11),Vector2(11,15)),Color("193b40"))
	draw_rect(Rect2(p+Vector2(-3,-10),Vector2(3,11)),Color("5a9a91"))
	draw_rect(Rect2(p+Vector2(-4,-15),Vector2(8,5)),Color("26353a"))
	draw_rect(Rect2(p+Vector2(2,-15),Vector2(2,2)),CREAM)

func draw_worm(p: Vector2) -> void:
	for i in range(5):
		draw_rect(Rect2(p+Vector2(-10+i*4,-5+(i%2)*2),Vector2(5,6)),Color("d18e80") if i%2==0 else Color("b9756c"))
	draw_rect(Rect2(p+Vector2(8,-4),Vector2(2,2)),Color("332c30"))
