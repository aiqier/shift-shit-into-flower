extends RefCounted

const DIRECTIONS := [Vector2i(-1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(1,0)]
const KEYS := ["A","W","S","D"]
const ROOT_PORTS := {
	"root_straight":[0,3], "root_corner":[0,1], "root_t":[0,1,3],
	"root_end":[2], "fixed_root":[0,3], "water":[3], "outlet":[2]
}
const CANOPY_PORTS := {
	"leaf_end":[3], "leaf_straight":[0,3], "leaf_corner":[0,1],
	"leaf_t":[0,1,3], "leaf_cross":[0,1,2,3], "branch":[0,3]
}

static func ports_for(item: Dictionary) -> Array:
	var base: Array=item.get("ports", ROOT_PORTS.get(item.kind,CANOPY_PORTS.get(item.kind,[])))
	var turns: int=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP].find(item.get("facing",Vector2i.RIGHT))
	var result := []
	for port in base:
		var direction: Vector2i=DIRECTIONS[port]
		for i in range(turns): direction=Vector2i(-direction.y,direction.x)
		result.append(DIRECTIONS.find(direction))
	return result

static func build(layer: String,items: Array,names: Dictionary) -> String:
	var cells := {}
	for item in items:
		var text: String=names.get(item.kind,item.kind)
		var facing: Vector2i=item.get("facing",Vector2i.RIGHT)
		if item.kind in ["beetle","rival","caterpillar"]:
			var index := DIRECTIONS.find(facing)
			if index>=0: text+="（朝"+KEYS[index]+"）"
		elif ROOT_PORTS.has(item.kind) or CANOPY_PORTS.has(item.kind):
			var ports := PackedStringArray()
			for port in ports_for(item): ports.append(KEYS[port])
			text+="（"+"、".join(ports)+"）"
		cells[item.cell]=(str(cells[item.cell])+" + " if cells.has(item.cell) else "")+text
		if item.kind=="worm" and item.get("worm_offsets",[]).size()==2:
			cells[item.cell]+="（两节）"
			cells[item.cell+item.worm_offsets[1]]="蚯蚓第二节"
	var lines := PackedStringArray([
		"图层："+layer+"（8×8）",
		"方向：A=左上，W=右上，S=左下，D=右下；"+("叶子 / 树枝括号内为连接方向；同格物件用 + 分隔。" if layer in ["T","T1"] else "根系括号内为接口方向。"),
		"空=未放置物件。坐标与等轴地图一致，按字母行、数字列查找。",
		"", "| 行 / 列 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |",
		"| --- | --- | --- | --- | --- | --- | --- | --- | --- |"
	])
	for y in range(8):
		var row := PackedStringArray([String.chr(65+y)])
		for x in range(8): row.append(cells.get(Vector2i(x,y),"空"))
		lines.append("| "+" | ".join(row)+" |")
	return "\n".join(lines)
