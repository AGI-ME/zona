extends SceneTree
func _init():
	var fs := []
	for d in DirAccess.get_directories_at("res://assets/models"):
		fs.append("res://assets/models/%s/%s.gltf" % [d,d])
	for f in DirAccess.get_files_at("res://assets/people_creatures_props"):
		if f.ends_with(".glb"): fs.append("res://assets/people_creatures_props/"+f)
	for f in fs:
		var n = load(f).instantiate()
		root.add_child(n)
		var o := {"t":0,"s":0,"m":0,"bb":null,"an":[],"sk":0,"names":[]}
		walk(n,Transform3D.IDENTITY,o)
		var bb = o.bb
		print("%s tris=%d surf=%d meshes=%d pos=%s size=%s an=%s bones=%d root=%s names=%s" % [f.get_file(),o.t,o.s,o.m,bb.position.snapped(Vector3.ONE*0.01),bb.size.snapped(Vector3.ONE*0.01),o.an,o.sk,n.name,str(o.names).left(300)])
		n.queue_free()
	quit()
func walk(n,x,o):
	if n is Node3D: x = x*n.transform
	if n is MeshInstance3D and n.mesh:
		o.m+=1
		var bb = x*n.mesh.get_aabb()
		o.bb = bb if o.bb==null else o.bb.merge(bb)
		o.names.append(n.name)
		for i in n.mesh.get_surface_count():
			o.s+=1
			var a = n.mesh.surface_get_arrays(i)
			o.t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[0].size())/3
	if n is AnimationPlayer:
		for a in n.get_animation_list(): o.an.append([a,n.get_animation(a).length])
	if n is Skeleton3D: o.sk=n.get_bone_count()
	for c in n.get_children(): walk(c,x,o)
