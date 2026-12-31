extends Node3D
# Збирає модулі, перемикає моменти, знімає кадри для перевірки
const SPAWN := {
	0: [Vector3(2, 0, 84), 0.0],
	1: [Vector3(0, 0, 63), 0.0],
	2: [Vector3(-24, 0, 22), 90.0],
	3: [Vector3(13, 0, 0), -90.0],
	4: [Vector3(-23.5, 0, -50), 90.0],
	5: [Vector3(-20, 0, -44), -140.0],
	6: [Vector3(47, 0, 58), 90.0],
}
const MODS := ["sfx", "weather", "world", "interior", "flora", "fx", "trap", "player", "squad", "beasts", "story", "hud"]
var mods := []
var ready_done := false
var args := {}
var shot_mode := false
var _shake := 0.0
var _nav_region: NavigationRegion3D
var _loading: CanvasLayer
var _bar: ProgressBar

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	G.game = self
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	shot_mode = args.has("shots") or args.has("tour") or args.has("prof")
	if shot_mode:
		if not args.has("full"): get_window().mode = Window.MODE_WINDOWED
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
		AudioServer.set_bus_mute(0, true)
	_make_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	var i := 0
	for n in MODS:
		var t0 := Time.get_ticks_msec()
		await _load_mod(n)
		i += 1
		if _bar: _bar.value = 100.0*i/(MODS.size()+1)
		if args.has("moment"): print("mod %s %d ms" % [n, Time.get_ticks_msec()-t0])
		await get_tree().process_frame
	await _nav()
	if not G.player: _fallback_player()
	get_viewport().mesh_lod_threshold = 2.5   # спрощення моделей раніше: на Vega 8 трикутники дорогі
	if G.player:
		for n in G.player.find_children("*", "MeshInstance3D", true, false): n.lod_bias = 3.0
	_trim()
	await _warm_up()
	ready_done = true
	if _loading: _loading.queue_free()
	if args.has("moment") and args.moment != "0": jump(int(args.moment))
	elif shot_mode or args.has("moment"): jump(0)
	else: jump(0)   # гравець має стояти на зупинці
	if args.has("shots"): _shots()
	if args.has("tour"): _tour()
	if args.has("prof"): _prof()
	if args.has("jumptest"): _jumptest()
	if args.has("walk"): _walktest()
	if args.has("count"): _count()

func _make_loading():
	_loading = CanvasLayer.new(); _loading.layer = 100; add_child(_loading)
	var r := ColorRect.new(); r.color = Color(0.02, 0.025, 0.025); r.set_anchors_preset(Control.PRESET_FULL_RECT); _loading.add_child(r)
	var l := Label.new(); l.text = "МОКРИЙ КУТ"; l.add_theme_font_size_override("font_size", 64)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate = Color(0.75, 0.78, 0.7); _loading.add_child(l)
	_bar = ProgressBar.new(); _bar.show_percentage = false
	_bar.anchor_left = 0.4; _bar.anchor_right = 0.6; _bar.anchor_top = 0.6; _bar.anchor_bottom = 0.602
	_bar.custom_minimum_size.y = 4
	_loading.add_child(_bar)

func _load_mod(n: String):
	var p := "res://src/%s.gd" % n
	if not ResourceLoader.exists(p): return
	var s = load(p)
	if s == null or not (s is GDScript) or not s.can_instantiate():
		push_error("модуль не зібрався: " + n)
		var q := "res://src/backup/%s.gd" % n # остання справна копія
		if not ResourceLoader.exists(q): return
		s = load(q)
		if s == null or not s.can_instantiate(): return
	var node = s.new()
	node.name = n.capitalize()
	if n != "hud" and n != "sfx": node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(node)
	G.set(n, node)
	mods.append(node)
	if node.has_method("build"): await node.build()

func _nav():
	_nav_region = NavigationRegion3D.new(); add_child(_nav_region)
	G.nav_map = get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(G.nav_map, 0.25)
	NavigationServer3D.map_set_cell_height(G.nav_map, 0.2)
	var p := "res://src/nav.res"
	if ResourceLoader.exists(p) and not args.has("bakenav"):
		_nav_region.navigation_mesh = load(p); return
	await get_tree().physics_frame
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.cell_size = 0.25; nm.cell_height = 0.2; nm.agent_radius = 0.5; nm.agent_height = 1.8
	nm.agent_max_climb = 0.4
	nm.filter_baking_aabb = AABB(Vector3(-66, -3, -96), Vector3(132, 8, 192))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	_nav_region.navigation_mesh = nm
	print("навмеш: ", nm.get_polygon_count())
	if args.has("bakenav"): ResourceSaver.save(nm, "res://src/nav.res")

func _trim():
	# дрібниці табору й приміщень: здалеку не малюємо, тіні лише від помітного
	for md in [G.story, G.interior]:
		if md == null: continue
		for n in md.find_children("*", "MeshInstance3D", true, false):
			if n.mesh == null or n.mesh.get_surface_count() == 0 or n.skeleton != NodePath("") and n.get_parent() is Skeleton3D: continue
			var m = n.get_active_material(0)
			if m is BaseMaterial3D and (m.disable_fog or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.billboard_mode != 0): continue
			if m is ShaderMaterial: continue
			var sz: float = (n.global_transform*n.mesh.get_aabb()).size.length()
			var lim := 30.0 if sz < 0.7 else (48.0 if sz < 2.0 else (95.0 if sz < 9.0 else 118.0))
			if n.visibility_range_end <= 0.0 or n.visibility_range_end > lim: n.visibility_range_end = lim
			if sz < 0.45: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _warm_up():
	# за кадром завантаження малюємо по разу все, що зʼявляється раптово, щоб перший постріл чи скалки не смикали кадр
	if DisplayServer.get_name() == "headless": return
	var t0 := Time.get_ticks_msec()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var box := Node3D.new(); add_child(box); box.global_transform = cam.global_transform
	var seen := {}; var k := 0
	for n in find_children("*", "GeometryInstance3D", true, false):
		var ms: Mesh = null
		if n is MeshInstance3D: ms = n.mesh
		elif n is MultiMeshInstance3D: ms = n.multimesh.mesh if n.multimesh else null
		elif n is CPUParticles3D: ms = n.mesh
		if ms == null or ms.get_surface_count() == 0: continue
		var mo: Material = n.material_override
		var key := ""
		for i in ms.get_surface_count():
			var m: Material = mo if mo else (n.get_active_material(i) if n is MeshInstance3D else ms.surface_get_material(i))
			key += "%d|" % (m.get_instance_id() if m else 0)
		if seen.has(key): continue
		seen[key] = true
		var c := MeshInstance3D.new(); c.mesh = ms; c.material_override = mo
		if n is MeshInstance3D:
			for i in ms.get_surface_count(): c.set_surface_override_material(i, n.get_surface_override_material(i))
		var r := maxf(ms.get_aabb().size.length(), 0.001)
		box.add_child(c)
		c.scale = Vector3.ONE*(0.25/r)
		c.position = Vector3((k % 16)*0.3-2.3, ((k/16) % 9)*0.3-1.2, -4.0-(k/144)*0.5)-ms.get_aabb().get_center()*(0.25/r)
		k += 1
	# скло завмерті: той самий матеріал поверх звичайного меша і поверх тіла зі скелетом
	if G.trap and G.trap.has_method("_sh") and "GLASS" in G.trap:
		var gm := ShaderMaterial.new(); gm.shader = G.trap._sh(G.trap.GLASS)
		gm.set_shader_parameter("prog", 0.5)
		var nb := MeshInstance3D.new(); nb.mesh = SphereMesh.new(); nb.material_overlay = gm
		box.add_child(nb); nb.scale = Vector3.ONE*0.2; nb.position = Vector3(0.5, 0, -3.0)
		if G.beasts:
			for sk in G.beasts.find_children("*", "Skeleton3D", true, false):
				var cp = sk.duplicate(0)
				box.add_child(cp); cp.visible = true
				cp.global_transform = Transform3D(sk.global_transform.basis, cam.global_transform*Vector3(0, -0.8, -5.0))
				for mi in cp.find_children("*", "MeshInstance3D", true, false):
					mi.visible = true; mi.material_overlay = gm
	for i in 4: await get_tree().process_frame
	box.queue_free()
	print("прогріто матеріалів: %d за %d мс" % [k, Time.get_ticks_msec()-t0])

func _count():
	# --count : хто скільки викликів малювання дає (без вікна)
	await get_tree().create_timer(1.0).timeout
	var cam := get_viewport().get_camera_3d(); var pl := cam.get_frustum(); var sum := {}
	for n in find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var bb: AABB = n.global_transform*n.get_aabb()
		var d := cam.global_position.distance_to(bb.get_center())
		if n.visibility_range_end > 0.0 and d > n.visibility_range_end: continue
		if d < n.visibility_range_begin: continue
		var out := false
		for p in pl:
			var c := bb.get_center(); var e := bb.size*0.5
			if p.distance_to(c) > absf(p.normal.x)*e.x+absf(p.normal.y)*e.y+absf(p.normal.z)*e.z: out = true; break
		var sf := 1
		if n is MeshInstance3D and n.mesh: sf = n.mesh.get_surface_count()
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh: sf = n.multimesh.mesh.get_surface_count()
		var q: Node = n
		while q.get_parent() != self and q.get_parent(): q = q.get_parent()
		var k := "%s %s" % [q.name, n.get_class()]
		if not sum.has(k): sum[k] = [0, 0, 0, 0]
		var ms = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if ms is ArrayMesh:
			var tr := 0
			for i in ms.get_surface_count(): tr += ms.surface_get_array_index_len(i)/3
			if n is MultiMeshInstance3D: tr *= n.multimesh.instance_count
			var ps: int = (0 if out else 1)+(1 if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d < 45.0 else 0)
			sum[k][3] += tr*ps/1000
			if tr*ps > (3000 if args.count == "all" else 12000): print("    %s %s тр=%dk х%d d=%.0f" % [q.name, n.get_path().get_concatenated_names().right(60), tr/1000, ps, d])
		if not out and n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: sum[k][0] += sf
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d < 45.0: sum[k][1] += sf
		if not out and d > 60.0: sum[k][2] += sf
	for k in sum: print("  %-34s у кадрі=%d тіні=%d далі60м=%d тр=%dk" % [k, sum[k][0], sum[k][1], sum[k][2], sum[k][3]])
	get_tree().quit()

func _fallback_player():
	var c := Camera3D.new(); c.position = Vector3(2, 1.7, 84); c.far = 160; add_child(c); c.make_current()

func jump(m: int):
	if not ready_done: return
	_as_jump = Time.get_ticks_msec()
	get_tree().paused = false
	Engine.time_scale = 1.0
	if G.hud and G.hud.has_method("close_menu"): G.hud.close_menu()
	var s = SPAWN.get(m, SPAWN[0])
	if G.player and G.player.has_method("teleport"): G.player.teleport(s[0], s[1])
	_call_enter(m, true)

func begin(m: int):
	if m == G.moment: return
	_call_enter(m, false)

func _call_enter(m: int, jumped: bool):
	G.moment = m
	if jumped and G.player and G.player.has_method("set_loadout"): G.player.set_loadout(m)
	for n in mods:
		if n.has_method("enter"): n.enter(m, jumped)

func finish(): _call_enter(6, false)

func restart(): jump(0)

func shake(a: float): _shake = maxf(_shake, a)

func _process(d):
	if not ready_done: return
	_autoscale()
	_shake = move_toward(_shake, 0.0, d*1.6)
	var c := get_viewport().get_camera_3d()
	if c:
		c.h_offset = randf_range(-1, 1)*_shake*0.05
		c.v_offset = randf_range(-1, 1)*_shake*0.05

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode if e.physical_keycode else e.keycode
		match k:
			KEY_F1: jump(1)
			KEY_F2: jump(2)
			KEY_F3: jump(3)
			KEY_F4: jump(4)
			KEY_F5: jump(5)
			KEY_F6: jump(0)

func _shots():
	var times: PackedStringArray = args.get("shots", "2").split(",")
	var cam: Camera3D
	if args.has("cam"):
		var v: PackedStringArray = args.cam.split(",")
		cam = Camera3D.new(); add_child(cam); cam.far = 160; cam.fov = 70
		cam.position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		cam.rotation_degrees = Vector3(float(v[4]) if v.size() > 4 else 0.0, float(v[3]) if v.size() > 3 else 0.0, 0)
		cam.make_current()
	var t0 := Time.get_ticks_msec()
	var fr := 0
	for i in times.size():
		var target := float(times[i])*1000.0
		while Time.get_ticks_msec()-t0 < target:
			await get_tree().process_frame
			fr += 1
			if cam: cam.make_current()
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var p := "res://%s_%d.png" % [args.get("out", "shots/x"), i]
		img.save_png(p)
		print("%s fps=%d avg=%.1f draws=%d prims=%d vram=%dMB nodes=%d" % [p, Engine.get_frames_per_second(), fr*1000.0/maxf(1.0, Time.get_ticks_msec()-t0),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576, get_tree().get_node_count()])
	get_tree().quit()

func _jumptest():
	# стрибки F1..F6 тричі: час переходу й помилки
	for r in 3:
		for m in [1, 2, 3, 4, 5, 0]:
			var t0 := Time.get_ticks_usec()
			jump(m)
			var t1 := Time.get_ticks_usec()
			await get_tree().process_frame
			await get_tree().process_frame
			print("стрибок %d: %.1f мс, з кадром %.1f мс, hp=%s зброя=%s набої=%s" % [m, (t1-t0)/1000.0, (Time.get_ticks_usec()-t0)/1000.0, G.player.get("hp") if G.player else "-", G.player.get("weapon_name") if G.player else "-", G.player.get("ammo_mag") if G.player else "-"])
			await get_tree().create_timer(float(args.jumptest) if args.jumptest != "" else 1.0).timeout
	get_tree().quit()

func _walktest():   # --walk | --walk=death | --walk=chaos | --walk=rails
	add_child(load("res://tools/bot.gd").new())

func _tour():
	# --tour=1:2,1:6,3:4  : момент:секунда після стрибка, одним запуском
	var last := -1; var t0 := 0
	for e in args.tour.split(","):
		var kv: PackedStringArray = e.split(":")
		if int(kv[0]) != last:
			last = int(kv[0]); jump(last); t0 = Time.get_ticks_msec()
		if args.has("menu") and G.hud:
			G.hud.open_menu(); G.hud._show([G.hud.page_main, G.hud.page_moments, G.hud.page_sound][int(kv[1]) % 3])
		var fr := 0; var f0 := Time.get_ticks_msec()
		var worst := 0.0; var prev := Time.get_ticks_usec()
		while Time.get_ticks_msec()-t0 < float(kv[1])*1000.0:
			await get_tree().process_frame
			fr += 1
			var now := Time.get_ticks_usec(); worst = maxf(worst, (now-prev)/1000.0); prev = now
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://%s_%s_%s.png" % [args.get("out", "shots/t"), kv[0], kv[1]])
		print("М%s %sс: масштаб=%.2f сер=%.1f к/с найгірший=%.0f мс draws=%d prims=%dk vram=%dМБ hp=%s" % [kv[0], kv[1], get_viewport().scaling_3d_scale, fr*1000.0/maxf(1.0, Time.get_ticks_msec()-f0), worst,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576, G.player.get("hp") if G.player else 0])
	get_tree().quit()

func _meas(label: String):
	var vp := get_viewport().get_viewport_rid()
	await get_tree().create_timer(0.25).timeout
	var g := 0.0; var c := 0.0; var n := 0; var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0 < 700 or n < 8:
		await get_tree().process_frame
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		c += RenderingServer.viewport_get_measured_render_time_cpu(vp)+RenderingServer.get_frame_setup_time_cpu()
		n += 1
	print("  %-22s кадр=%.1f мс GPU=%.1f мс CPUрендер=%.1f мс скрипти=%.1f фіз=%.1f draws=%d prims=%dk" % [label, float(Time.get_ticks_msec()-t0)/n, g/n, c/n,
		Performance.get_monitor(Performance.TIME_PROCESS)*1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000])

func _prof():
	# --prof=1,3,5 : що скільки коштує в кадрі
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for ms in args.prof.split(","):
		jump(int(ms)); print("== момент ", ms)
		await get_tree().create_timer(2.0).timeout
		await _meas("усе")
		if args.has("lite"): continue
		if args.has("sweep"):
			for q in [1.0, 0.7]:
				get_viewport().scaling_3d_scale = q
				await _meas("масштаб %.1f" % q)
			get_viewport().scaling_3d_scale = 0.8
			continue
		if args.has("cpu"):
			get_viewport().scaling_3d_scale = 0.3
			await _meas("масштаб 0.3")
			get_viewport().scaling_3d_scale = 0.8
			for nd in ([] if args.cpu == "" else mods):
				var pm = nd.process_mode
				nd.process_mode = Node.PROCESS_MODE_DISABLED
				await _meas("спить "+nd.name)
				nd.process_mode = pm
			for nd in mods: nd.process_mode = Node.PROCESS_MODE_DISABLED
			await _meas("усі сплять")
			for nd in mods: if "visible" in nd: nd.visible = false
			await _meas("і сховані")
			get_viewport().scaling_3d_scale = 0.3
			await _meas("і масштаб 0.3")
			get_viewport().scaling_3d_scale = 0.8
			for nd in mods:
				if "visible" in nd: nd.visible = true
				nd.process_mode = Node.PROCESS_MODE_PAUSABLE
			continue
		for n in ["flora", "world", "interior", "trap", "squad", "beasts", "story", "player", "weather", "hud"]:
			var nd = G.get(n)
			if nd == null: continue
			var was: bool = nd.visible
			nd.visible = false
			await _meas("без "+n)
			nd.visible = was
		var suns := find_children("*", "DirectionalLight3D", true, false)
		for l in suns: l.shadow_enabled = false
		await _meas("без тіні сонця")
		for l in suns: l.shadow_enabled = true
		get_viewport().scaling_3d_scale = 0.6
		await _meas("масштаб 0.6")
		get_viewport().scaling_3d_scale = 0.8
	get_tree().quit()

# Плавна роздільність: тримає кадри, коли сцена важка (ліс, буря)
var _as_n := 0
var _as_t := 0
var _as_good := 0
var _as_jump := 0
func _autoscale():
	if args.has("prof"): return
	_as_n += 1
	var now := Time.get_ticks_msec()
	if _as_t == 0 or now-_as_t > 3000: _as_t = now; _as_n = 0; return
	if now-_as_t < 900: return
	var fps := _as_n*1000.0/(now-_as_t)
	_as_t = now; _as_n = 0
	var vp := get_viewport()
	var sc := vp.scaling_3d_scale
	if now-_as_jump < 2500: return # одразу після стрибка кадри стрибають, не зважай
	if fps < 47.0:
		_as_good = 0
		if sc > 0.67: vp.scaling_3d_scale = maxf(0.66, sc-(0.08 if fps < 38.0 else 0.04))
	elif fps > 72.0:
		_as_good += 1
		if _as_good >= 2 and sc < 0.99: vp.scaling_3d_scale = minf(1.0, sc+0.07); _as_good = 0
	elif fps < 55.0 and sc > 0.8:
		vp.scaling_3d_scale = sc-0.05; _as_good = 0
