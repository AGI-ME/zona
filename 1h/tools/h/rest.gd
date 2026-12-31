extends SceneTree
func _init():
	for n in ["soldier_plain","soldier_heavy"]:
		var s = load("res://assets/people_creatures_props/%s.glb"%n).instantiate()
		root.add_child(s)
		var sk = s.find_children("*","Skeleton3D",true,false)[0]
		print("== ",n," skel global(xf in root): ", _xf(sk,s))
		for i in sk.get_bone_count():
			var nm = sk.get_bone_name(i)
			if "Thumb" in nm or "Ring" in nm or "Pinky" in nm or "Middle" in nm: continue
			var g = _xf(sk,s)*sk.get_bone_global_rest(i)
			var gp = _xf(sk,s)*sk.get_bone_global_pose(i)
			print(i," ",nm," p=",sk.get_bone_parent(i)," rest=",g.origin.snapped(Vector3.ONE*0.01)," Y=",g.basis.y.normalized().snapped(Vector3.ONE*0.1)," Z=",g.basis.z.normalized().snapped(Vector3.ONE*0.1)," pose=",gp.origin.snapped(Vector3.ONE*0.01))
		for m in s.find_children("*","MeshInstance3D",true,false):
			print(m.name," ",m.get_path()," skin=",m.skin!=null," tris=",m.mesh.surface_get_array_index_len(0)/3 if m.mesh else 0," mat=",m.mesh.surface_get_material(0).resource_name, " aabb=",(_xf(m,s)*m.get_aabb()) if m.skin==null else m.get_aabb()," sk=",m.skeleton)
		var ap = s.find_children("*","AnimationPlayer",true,false)
		for a in ap: print(a.get_animation_list(), " tracks=", a.get_animation(a.get_animation_list()[0]).get_track_count())
	quit()
func _xf(n,top):
	var x=Transform3D.IDENTITY
	while n!=null and n!=top:
		if n is Node3D: x=n.transform*x
		n=n.get_parent()
	return top.transform*x
