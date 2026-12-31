extends SceneTree
func _init():
	for f in ["soldier_plain","soldier_heavy","mutant_walker","mutant_crawler"]:
		var n = load("res://assets/people_creatures_props/%s.glb"%f).instantiate()
		for s in n.find_children("*","Skeleton3D",true,false):
			var o := []
			for i in s.get_bone_count(): o.append(s.get_bone_name(i))
			print(f," ",n.get_path_to(s)," ",str(o).left(1800))
		n.free()
	quit()
