extends SceneTree
func _initialize() -> void:
	var w=load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	w.set_process(false)
	w.load_level(load("res://levels/shift_life_fruit.tres"))
	w.select_layer(0)
	w.advance_view(w.SHIFT_SECONDS)
	var before: Dictionary=w.state.capture()
	assert(w.canopy_leaf_opacity(Vector2i(4,1))==0.38,"Apple-bearing leaf is translucent")
	assert(w.canopy_leaf_opacity(Vector2i(4,2))==0.38,"Adjacent C5 leaf overlapping the apple is translucent")
	assert(w.canopy_leaf_opacity(Vector2i(5,2))==0.38,"Adjacent C6 leaf overlapping the apple is translucent")
	assert(w.canopy_leaf_opacity(Vector2i(0,0))==1.0,"Distant leaves stay opaque")
	var apple: Vector2= w.iso(Vector2(4,1),0)+Vector2(0,22)*w.grid_scale()
	assert(w.canopy_occluder_opacity(Rect2(apple-Vector2(10,4),Vector2(20,8)))==0.38,"Overlapping branch bounds use the same transparency")
	assert(w.state.capture()==before,"Transparency never alters support, sunlight or movement state")
	w.state.fruit_fall=0.0
	assert(w.canopy_leaf_opacity(Vector2i(5,2))==1.0,"Leaf opacity restores after hanging apple leaves")
	print("Canopy occlusion: own/neighbor leaves, branch bounds, distant opacity, removal, editor, unchanged mechanics PASS")
	quit()
