extends RefCounted
## Pure movement planning for the two-cell prototype. No input/UI or side effects.
static func adjacent(cells: Array) -> bool:
	return cells.size()==2 and absi(cells[0].x-cells[1].x)+absi(cells[0].y-cells[1].y)==1

static func movable(pipes: Dictionary,cell: Vector2i,depth: int) -> bool:
	var tile: Dictionary=pipes.get(Vector3i(cell.x,cell.y,depth),{})
	return not tile.is_empty() and not tile.get("fixed",false) and not tile.get("surface_rock",false) and tile.get("group","").is_empty()

static func result(cells: Array,moves: Array) -> Dictionary:
	return {"worm_cells":cells,"joined":adjacent(cells),"moves":moves}

static func plan(region: Rect2i,pipes: Dictionary,depth: int,cells: Array,joined: bool,delta: Vector2i) -> Dictionary:
	if cells.size()!=2 or absi(delta.x)+absi(delta.y)!=1: return {}
	if joined:
		var front: Array=[]
		for cell in cells:
			if cell+delta not in cells: front.append(cell+delta)
		var clear: bool=front.all(func(cell):return region.has_point(cell) and movable(pipes,cell,depth))
		if clear:
			if front.size()==1:
				var next: Array=[cells[0]+delta,cells[1]+delta]
				for cell in cells:
					if cell not in next: return result(next,[{"from":front[0],"to":cell}])
			elif front.size()==2:
				return result([cells[0]+delta,cells[1]+delta],[{"from":front[0],"to":front[0]-delta},{"from":front[1],"to":front[1]-delta}])
	var next: Array=cells.duplicate()
	var moves: Array=[]
	for i in range(2):
		var destination: Vector2i=cells[i]+delta
		if destination in cells or not region.has_point(destination) or not movable(pipes,destination,depth): continue
		next[i]=destination
		moves.append({"from":destination,"to":cells[i]})
	if moves.is_empty() or next[0]==next[1]: return {}
	return result(next,moves)
