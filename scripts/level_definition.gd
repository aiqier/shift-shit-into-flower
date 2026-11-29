extends Resource
## Immutable layout and starting conditions; live play copies these into GameState.

const BOARD_SIZE := 8
const ABSENT := Vector2i(-9,-9)
const DIRECTIONS := [Vector2i(-1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(1,0)]
const MECHANICS := ["push","canopy","roots"]
const PLANT_CONDITIONS := ["seed","light","dung","water"]
const GOAL_CONDITIONS := ["bloom","pupa"]

@export var id: String = ""
@export var title: String = ""
@export var active_layers: Array[int] = [1]
@export var start_layer: int = 1
@export var mechanics: PackedStringArray = PackedStringArray(["push"])
@export var target: Vector2i = Vector2i(4,2)
@export var shaft: Vector2i = ABSENT
@export var worm_layers: Array[int] = []
@export var gilded_border := false
@export var obstacles: Array[Vector2i] = []
## Ordered obstacle cells covered by one wooden walking cane.
@export var cane_cells: Array[Vector2i] = []
## Ordered obstacle cells covered by one antique door key.
@export var key_cells: Array[Vector2i] = []
## Three cells occupied by an antique pocket watch and its chain.
@export var watch_cells: Array[Vector2i] = []
## Extra dung rolled away by the first rival before play starts.
@export var opening_dung := ABSENT
@export var underground_water_tiles: Array[Vector2i] = []
@export var surface_water_tiles: Array[Vector2i] = []
@export var resin_tiles: Array[Vector2i] = []
@export var mycelium_tiles: Array[Vector2i] = []
@export var ant_nest: Vector2i = ABSENT
## Visible B1 tunnel from the surface nest to a deeper burrow.
@export var ant_burrow: Array[Vector2i] = []
@export var ant_burrow_occupied := true
@export var ant_burrow_retires_after_fruit := false
@export var ant_cheese: Vector2i = ABSENT
@export var fruit_pieces: int = 0
@export var fruit_in_canopy := false
## Water already present at the plant, for chapters without underground roots.
@export var water_available := false
## Number of completed straight runs until pupation.
@export var eat_limit: int = 0
@export var seed_anchor: Vector2i = ABSENT
@export var canopy_nodes: Dictionary = {}
@export var canopy_edges: Array = []
@export var canopy_rocks: Array[Vector2i] = []
## A fixed branch tip outside the playable leaf network for each anchored leaf.
@export var canopy_mounts: Dictionary = {}
## Ground-cell offset from a canopy opening. Zero points straight down.
@export var sunlight_offset: Vector2i = Vector2i.ZERO
@export var sliding_roots: bool = false
@export var root_empty_cells: int = 1
@export var root_region: Rect2i = Rect2i(2,2,3,3)
@export var initial_pipes: Dictionary = {}
@export var root_links: Dictionary = {}
@export var water_source: Vector3i = Vector3i(-1,-1,-1)
@export var root_outlet: Vector3i = Vector3i(-1,-1,-1)
@export var initial_state: Dictionary = {}
@export var plant_requirements: PackedStringArray = PackedStringArray(["dung"])
@export var goal_requirements: PackedStringArray = PackedStringArray(["bloom"])
@export var ending: String = "bloom"
@export var intro: String = ""

func has_mechanic(name: String) -> bool:
	return name in mechanics

func sliding_lift_entry() -> Vector2i:
	return shaft.clamp(root_region.position,root_region.end-Vector2i.ONE)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id.is_empty(): errors.append("Level id must not be empty.")
	if title.is_empty(): errors.append("Level title must not be empty.")
	if active_layers.is_empty(): errors.append("At least one layer must be active.")
	var seen_layers: Array[int] = []
	for n in active_layers:
		if n<0 or n>4: errors.append("Layer must be between 0 and 4: %s" % n)
		if n in seen_layers: errors.append("Duplicate active layer: %s" % n)
		seen_layers.append(n)
	if start_layer not in active_layers: errors.append("Starting layer must be active.")
	if not _inside(target) or target in obstacles: errors.append("Plant target must be an unblocked board cell.")
	for cell in obstacles:
		if not _inside(cell): errors.append("Obstacle is outside the board: %s" % cell)
	if not cane_cells.is_empty():
		if cane_cells.size()!=3:
			errors.append("The walking cane must cover three obstacle cells.")
		else:
			var direction := cane_cells[1]-cane_cells[0]
			if direction not in DIRECTIONS or cane_cells[2]-cane_cells[1]!=direction:
				errors.append("Walking cane cells must form a straight connected row.")
		for cell in cane_cells:
			if cell not in obstacles: errors.append("Walking cane cells must remain solid obstacles.")
	if not key_cells.is_empty():
		if key_cells.size()!=2 or key_cells[1]-key_cells[0] not in DIRECTIONS:
			errors.append("The antique key must cover two adjacent obstacle cells.")
		for cell in key_cells:
			if cell not in obstacles or cell in cane_cells:
				errors.append("Key cells must be solid obstacles without another prop.")
	if not watch_cells.is_empty():
		if watch_cells.size()!=3:
			errors.append("The pocket watch and chain must occupy three cells.")
		else:
			var direction := watch_cells[1]-watch_cells[0]
			if direction not in DIRECTIONS or watch_cells[2]-watch_cells[1]!=direction:
				errors.append("Pocket watch cells must form a straight connected row.")
		for cell in watch_cells:
			if cell not in obstacles or cell in cane_cells or cell in key_cells:
				errors.append("Pocket watch cells must be solid without another prop.")
	for mechanic in mechanics:
		if mechanic not in MECHANICS: errors.append("Unknown mechanic: "+mechanic)
	if has_mechanic("push") and 1 not in active_layers:
		errors.append("Ground mechanics require the surface layer.")
	for key in ["beetle","ball","seed","worm","caterpillar"]:
		var cell: Variant = initial_state.get(key,ABSENT)
		if cell!=ABSENT and not _inside(cell): errors.append("Invalid initial position: "+key)
		if key in ["beetle","ball"] and cell in obstacles:
			errors.append("Initial object overlaps an obstacle: "+key)
	if has_mechanic("push") and not _inside(initial_state.get("beetle",ABSENT)):
		errors.append("Push levels require a beetle on the board.")
	if fruit_pieces<0: errors.append("Fruit pieces cannot be negative.")
	var sections: Array=initial_state.get("ant_sections",[])
	if fruit_pieces>0 and (ant_nest==ABSENT or sections.is_empty()):
		errors.append("Fruit requires an ant nest and movable ant sections.")
	if fruit_pieces>0 and fruit_in_canopy and (not has_mechanic("canopy") or not canopy_nodes.has(target)):
		errors.append("Hanging fruit requires a canopy support directly above the target.")
	if ant_nest!=ABSENT and (not has_mechanic("push") or not _inside(ant_nest) or ant_nest in obstacles or ant_nest in [target,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]):
		errors.append("The ant nest must occupy a free surface cell.")
	if ant_cheese!=ABSENT and (ant_nest==ABSENT or not _inside(ant_cheese) or ant_cheese in obstacles or ant_cheese in sections or ant_cheese in [target,ant_nest,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]):
		errors.append("The cheese must occupy a free surface cell with an ant nest on the map.")
	for cell in sections:
		if not _inside(cell) or cell in obstacles or sections.count(cell)>1 or cell in [target,ant_nest,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]:
			errors.append("The ant section must start in a free board cell: %s" % cell)
	for cell in resin_tiles:
		if not has_mechanic("push") or not _inside(cell) or resin_tiles.count(cell)>1 or cell in obstacles or cell in sections or cell in [target,seed_anchor,ant_nest,ant_cheese,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]:
			errors.append("A resin trap must occupy a free surface cell: %s" % cell)
	var rival_cells: Array[Vector2i]=[]
	for rival in initial_state.get("rivals",[]):
		if not rival is Dictionary:
			errors.append("A rival must define a cell and facing.")
			continue
		var cell: Variant=rival.get("cell",ABSENT)
		if not has_mechanic("push") or not _inside(cell) or cell in rival_cells or cell in obstacles or cell in sections or cell in resin_tiles or cell in [target,ant_nest,ant_cheese,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")] or rival.get("facing") not in DIRECTIONS:
			errors.append("A rival must start on free ground with a cardinal facing.")
		if _inside(cell): rival_cells.append(cell)
	if opening_dung != ABSENT:
		if not _inside(opening_dung) or rival_cells.is_empty():
			errors.append("The opening dung needs a rival and a cell on the board.")
		else:
			var direction := (opening_dung-rival_cells[0]).sign()
			if direction not in DIRECTIONS:
				errors.append("The opening dung must lie on the same row or column as the rival.")
			else:
				var cell := rival_cells[0]+direction
				while _inside(cell):
					if cell in surface_water_tiles or cell in obstacles or cell in resin_tiles or cell in sections or cell in rival_cells or cell in [initial_state.get("beetle"),initial_state.get("ball"),target,ant_cheese,ant_nest]:
						errors.append("The opening rival needs a clear path to the board edge.")
						break
					cell+=direction
	for cell in surface_water_tiles:
		if not has_mechanic("push") or not _inside(cell) or surface_water_tiles.count(cell)>1 or cell in obstacles or cell in resin_tiles or cell in mycelium_tiles or cell in sections or cell in rival_cells or cell in [target,seed_anchor,ant_nest,ant_cheese,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]:
			errors.append("Surface water requires a free ground cell: %s" % cell)
	for cell in mycelium_tiles:
		if not has_mechanic("push") or not _inside(cell) or mycelium_tiles.count(cell)>1 or cell in obstacles or cell in sections or cell in resin_tiles or cell in canopy_rocks or cell in [target,seed_anchor,ant_nest,ant_cheese,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]:
			errors.append("A mycelium trap must occupy a free surface cell: %s" % cell)
	if has_mechanic("canopy"):
		if 0 not in active_layers: errors.append("Canopy mechanics require the canopy layer.")
		if eat_limit<1: errors.append("Canopy run limit must be positive.")
		# A canopy without an anchor is an unstable layout, not invalid data.
		if canopy_nodes.get(initial_state.get("caterpillar",ABSENT))!="leaf":
			errors.append("Caterpillar must start on a canopy leaf.")
		if initial_state.get("facing",Vector2i.ZERO) not in DIRECTIONS:
			errors.append("Caterpillar facing must be a cardinal direction.")
		if "seed" in plant_requirements and fruit_pieces==0 and initial_state.get("seed",ABSENT)==ABSENT and not canopy_nodes.has(seed_anchor):
			errors.append("A seed above ground requires a canopy support.")
	for cell in canopy_nodes:
		if not _inside(cell) or canopy_nodes[cell] not in ["leaf","branch"]:
			errors.append("Canopy cells must contain leaves or branches: %s" % cell)
	for cell in canopy_rocks:
		if not canopy_nodes.has(cell) or cell in [target,seed_anchor,ant_cheese] or cell in obstacles or 1 not in active_layers:
			errors.append("Canopy rock requires a support and a free ground destination: %s" % cell)
	for cell in canopy_mounts:
		if not canopy_nodes.has(cell) or not canopy_mounts[cell] is Vector2:
			errors.append("Each fixed branch must attach to an existing leaf.")
	for edge in canopy_edges:
		if not edge is Array or edge.size()!=2:
			errors.append("Canopy edges must contain two node positions.")
		elif not canopy_nodes.has(edge[0]) or not canopy_nodes.has(edge[1]):
			errors.append("Canopy edge refers to a missing node.")
		elif (edge[1]-edge[0]) not in DIRECTIONS:
			errors.append("Canopy edges must join neighbouring cells.")
	if has_mechanic("roots"):
		if worm_layers.is_empty(): errors.append("Roots require an underground layer.")
		if (worm_layers.size()>1 or shaft!=ABSENT) and not _inside(shaft):
			errors.append("A lift connecting underground layers needs a board cell.")
		if initial_state.get("worm_layer",-1) not in worm_layers or not _inside(initial_state.get("worm",ABSENT)):
			errors.append("Worm must start on a configured underground layer.")
		if not initial_pipes.has(water_source) or not initial_pipes.has(root_outlet):
			errors.append("Water source and plant outlet must refer to root tiles.")
		if Vector2i(root_outlet.x,root_outlet.y)!=target:
			errors.append("Plant outlet must lie below the plant target.")
	for n in worm_layers:
		if n<2 or n>4 or n not in active_layers: errors.append("Worm layers must be active underground layers.")
	for key in initial_pipes:
		if not _root_cell(key):
			errors.append("Invalid root tile: %s" % key)
			continue
		if key.z not in active_layers: errors.append("Root tile lies on an inactive layer.")
		var pipe: Variant = initial_pipes[key]
		if not pipe is Dictionary or not pipe.get("ports") is Array or not pipe.get("fixed",false) is bool:
			errors.append("Root tile requires ports and may have a boolean fixed flag.")
			continue
		for port in pipe.ports:
			if not port is int or port<0 or port>3: errors.append("Root port must be a direction index from 0 to 3.")
		if pipe.get("surface_rock",false):
			var cell := Vector2i(key.x,key.y)
			if not sliding_roots or key.z!=2 or 1 not in active_layers or not root_region.has_point(cell):
				errors.append("A surface rock needs a sliding block directly below the surface.")
			if cell in obstacles or cell in sections or cell in resin_tiles or cell in mycelium_tiles or cell in surface_water_tiles or cell in [target,seed_anchor,ant_nest,ant_cheese,initial_state.get("beetle"),initial_state.get("ball"),initial_state.get("seed")]:
				errors.append("A linked surface rock overlaps another surface feature: %s" % cell)
	var groups: Dictionary={}
	for key in initial_pipes:
		var group: String=initial_pipes[key].get("group","")
		if group.is_empty(): continue
		if not groups.has(group): groups[group]=[]
		groups[group].append(key)
		if initial_pipes[key].get("fixed",false) or initial_pipes[key].get("surface_rock",false) or not root_region.has_point(Vector2i(key.x,key.y)):
			errors.append("Linked root blocks must be movable underground cells.")
	for group in groups:
		var cells: Array=groups[group]
		var anchor: Vector3i=cells[0]
		for key in cells: anchor=Vector3i(mini(anchor.x,key.x),mini(anchor.y,key.y),anchor.z)
		if cells.size()==2:
			if absi(cells[0].x-cells[1].x)+absi(cells[0].y-cells[1].y)!=1: errors.append("A long root block must contain two adjacent cells.")
		elif cells.size()==4:
			for offset in [Vector3i.ZERO,Vector3i(1,0,0),Vector3i(0,1,0),Vector3i(1,1,0)]:
				if anchor+offset not in cells: errors.append("Linked root cells must form one 2x2 block.")
		else: errors.append("A linked root block must contain two or four cells.")
	for key in root_links:
		var peer: Variant = root_links[key]
		if not initial_pipes.has(key) or not initial_pipes.has(peer):
			errors.append("Vertical root link refers to a missing tile.")
		elif root_links.get(peer)!=key:
			errors.append("Vertical root links must be paired in both directions.")
		elif _root_cell(key) and _root_cell(peer) and (key.x!=peer.x or key.y!=peer.y or absi(key.z-peer.z)!=1):
			errors.append("Vertical root links must connect the same cell on adjacent layers.")
	if sliding_roots:
		if not has_mechanic("roots"):
			errors.append("Sliding blocks require root mechanics.")
		var start: Vector2i=initial_state.get("worm",ABSENT)
		var body: Array=initial_state.get("worm_cells",[])
		if not body.is_empty():
			if body.size()!=2 or body[0]==body[1] or root_empty_cells!=2:
				errors.append("A two-cell worm requires two distinct empty body cells.")
			else:
				if start!=body[0]: errors.append("Worm anchor must match its first body cell.")
				if initial_state.get("worm_joined",false)!=preload("res://scripts/b1_worm_motion.gd").adjacent(body): errors.append("Worm joined state must match body adjacency.")
				for cell in body:
					if not cell is Vector2i or not root_region.has_point(cell) or initial_pipes.has(Vector3i(cell.x,cell.y,initial_state.get("worm_layer",2))): errors.append("Worm body cells must occupy empty region cells.")
			if shaft!=ABSENT or worm_layers.size()!=1: errors.append("Two-cell worms currently require one underground board without lifts.")
		var entry := sliding_lift_entry() if shaft!=ABSENT else start
		if shaft!=ABSENT and (root_region.has_point(shaft) or (entry-shaft) not in DIRECTIONS):
			errors.append("The lift must be beside the sliding region.")
		if (shaft==ABSENT or start!=shaft) and not root_region.has_point(start):
			errors.append("The worm must start on the board or in the lift.")
		for depth in worm_layers:
			var empty := start if depth==initial_state.get("worm_layer",-1) and start!=shaft else entry
			if initial_pipes.has(Vector3i(shaft.x,shaft.y,depth)):
				errors.append("The lift cannot contain a soil block or root.")
			var empty_count := 0
			for x in range(root_region.position.x,root_region.end.x):
				for y in range(root_region.position.y,root_region.end.y):
					var cell := Vector2i(x,y)
					if not _inside(cell): errors.append("Sliding region must fit the board.")
					if not initial_pipes.has(Vector3i(x,y,depth)): empty_count+=1
					elif cell==empty: errors.append("The worm or entrance must occupy an empty cell.")
			if empty_count!=root_empty_cells or root_empty_cells<1:
				errors.append("Sliding floor empty-cell count must match its configuration.")
		var fixed_roots := root_links.keys()+[water_source,root_outlet]
		for key in fixed_roots:
			if _root_cell(key) and key.z in worm_layers and root_region.has_point(Vector2i(key.x,key.y)):
				errors.append("Fixed root connections must remain outside the sliding region.")
	for requirement in plant_requirements:
		if requirement not in PLANT_CONDITIONS: errors.append("Unknown plant condition: "+requirement)
		if requirement=="light" and not has_mechanic("canopy"): errors.append("Light condition requires canopy mechanics.")
		if requirement=="water" and not has_mechanic("roots"): errors.append("Water condition requires root mechanics.")
	if goal_requirements.is_empty(): errors.append("Level must define a completion goal.")
	for requirement in goal_requirements:
		if requirement not in GOAL_CONDITIONS: errors.append("Unknown goal condition: "+requirement)
		if requirement=="pupa" and not has_mechanic("canopy"):
			errors.append("Canopy goal conditions require canopy mechanics.")
	if ending not in ["bloom","butterfly"]: errors.append("Unknown ending: "+ending)
	if ending=="butterfly" and (not has_mechanic("canopy") or 1 not in active_layers):
		errors.append("Butterfly ending requires canopy and surface layers.")
	return errors

func _inside(cell: Variant) -> bool:
	return cell is Vector2i and cell.x>=0 and cell.y>=0 and cell.x<BOARD_SIZE and cell.y<BOARD_SIZE

func _root_cell(cell: Variant) -> bool:
	return cell is Vector3i and cell.x>=0 and cell.y>=0 and cell.x<BOARD_SIZE and cell.y<BOARD_SIZE and cell.z>=2 and cell.z<=4

func is_gilded_cell(cell: Vector2i) -> bool:
	return gilded_border and cell in obstacles and (cell.x in [0,BOARD_SIZE-1] or cell.y in [0,BOARD_SIZE-1])

func display_title() -> String:
	var parts := title.split(" / ",true,1)
	if parts.size() == 2 and title.get_slice(" ",0).get_slice(".",0).is_valid_int():
		return title.get_slice(" ",0) + "  " + parts[1]
	return title
