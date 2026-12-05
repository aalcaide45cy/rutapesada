extends SceneTree
func _init() -> void:
	var m := MapDB.get_map("cantera")
	var lay := MapDB.build_layout(m, MapDB.seed_for(m))
	print("mounds ", lay.mounds)
	var x := 60600.0
	var s := ""
	while x < 61800.0:
		s += "%d:%.0f " % [x, MapDB.rise(m, x)]
		x += 40.0
	print(s)
	quit()
