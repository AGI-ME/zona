extends Node3D
# contact sheet of models
var list := []
func _ready():
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1600,900)
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.5,0.55,0.6)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE
	e.environment.ambient_light_energy = 0.6
	add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-40,30,0); add_child(s)
	var cam := Camera3D.new(); add_child(cam)
	for f in DirAccess.get_files_at("res://assets/people_creatures_props"):
		if f.ends_with(".glb"): list.append("res://assets/people_creatures_props/"+f)
	for d in ["bolt_action_rifle_7_62","service_pistol","modular_chainlink_fence","modular_electricity_poles","covered_car","shrub_01","fern_02","grass_medium_01","dead_tree_trunk","dry_branches_medium_01"]:
		list.append("res://assets/models/%s/%s.gltf" % [d,d])
	DirAccess.make_dir_recursive_absolute("res://shots/sheet")
	for f in list:
		var n = load(f).instantiate(); add_child(n)
		var bb = box(n,Transform3D.IDENTITY)
		for c in n.find_children("*","AnimationPlayer",true,false): 
			var l = c.get_animation_list()
			if l.size(): c.play(l[0]); c.seek(0.5,true)
		var sz = bb.size.length(); var ctr = bb.get_center()
		cam.near = sz*0.01; cam.far = sz*10
		var i := 0
		for dir in [Vector3(0.6,0.35,1),Vector3(-1,0.35,-0.6)]:
			cam.position = ctr+dir.normalized()*sz*0.95; cam.look_at(ctr)
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img = get_viewport().get_texture().get_image(); img.resize(480,270)
			img.save_png("res://shots/sheet/%s_%d.png" % [f.get_file().get_basename(),i]); i+=1
		n.queue_free()
	get_tree().quit()
func box(n,x):
	var r = null
	if n is Node3D: x = x*n.transform
	if n is MeshInstance3D and n.mesh: r = x*n.mesh.get_aabb()
	for c in n.get_children():
		var b = box(c,x)
		if b!=null: r = b if r==null else r.merge(b)
	return r
