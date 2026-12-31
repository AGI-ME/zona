class_name World extends Node3D
# Збирає світ: небо, землю, рослини, будівлі з world/geo, речі з assets, навігацію.
signal progress(t: float, what: String)

const PLACE := {
	"sub": Vector3(28, 0, -12),
	"post": Vector3(-3, 0, -27),
	"house": Vector3(-37, 0, -4),
	"square": Vector3(0, 0, 45), "depot": Vector3(70, 0, 5), "far": Vector3.ZERO,
	"school": Vector3(-38, 0, -62), "pump": Vector3(62, 0, -78), "swamp": Vector3(-75, 0, 20), "camp": Vector3(4, 0, 90),
}
# назва, місце, поворот (градуси), масштаб, колізія ("box", "trimesh", "")
const PROPS := [
	["people_creatures_props/bus_shelter.glb", Vector3(10, 0, 92), 90.0, 1.0, "trimesh"],
	["models/covered_car/covered_car.gltf", Vector3(-5.5, 0, 74), 14.0, 1.0, "box"],
	["people_creatures_props/substation.glb", Vector3(30, 0, -24), 25.0, 1.0, "trimesh"],
	["people_creatures_props/old_building.glb", Vector3(-46, 0, -20), -70.0, 1.0, "trimesh"],
	["people_creatures_props/brick_hut.glb", Vector3(24, 0, 84), 200.0, 0.01, "trimesh"],
]

var env: Node3D
var terrain: Node3D
var foliage: Node3D
var lamps: Node3D
var geo := {}
var covers := {}         # назва зони -> Array укриттів
var _nav := {}

func build() -> void:
	progress.emit(0.05, "небо")
	await get_tree().process_frame
	if ResourceLoader.exists("res://world/env.gd"):
		env = load("res://world/env.gd").new()
		add_child(env)
	Game.env = env
	Game.world = self
	progress.emit(0.12, "земля")
	await get_tree().process_frame
	if ResourceLoader.exists("res://world/terrain.gd"):
		terrain = load("res://world/terrain.gd").new()
		terrain.name = "Terrain"
		add_child(terrain)
	else: _fallback_ground()
	var i := 0
	for n in PLACE:
		i += 1
		progress.emit(0.15 + 0.4 * i / PLACE.size(), n)
		await get_tree().process_frame
		_place_geo(n)
	_place_mailboxes()
	progress.emit(0.6, "речі")
	await get_tree().process_frame
	for p in PROPS: _place_prop(p)
	_plug(Vector3(-20.1, 0, 19.95), Vector3(1.1, 1.88, 1.2))     # кишеня в завалі: зверху впадеш, а вибратися ніяк
	progress.emit(0.7, "ліс")
	await get_tree().process_frame
	if ResourceLoader.exists("res://world/foliage.gd"):
		foliage = load("res://world/foliage.gd").new()
		add_child(foliage)
	lamps = preload("res://world/lamps.gd").new()
	lamps.name = "Lamps"
	add_child(lamps)
	progress.emit(0.85, "стежки")
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	bake("m3", AABB(Vector3(38, -1.5, -30), Vector3(64, 5, 70)), true)
	bake("m4", AABB(Vector3(-52.5, -0.6, -71.5), Vector3(29, 3.0, 19.5)), false)

func _fallback_ground() -> void:
	var b := StaticBody3D.new()
	b.set_meta("surface", "mud")
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	b.add_child(c)
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	m.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/brown_mud_leaves_01/color.jpg")
	mat.uv1_scale = Vector3(80, 80, 1)
	m.material_override = mat
	b.add_child(m)
	add_child(b)

func _place_geo(n: String) -> void:
	var p := "res://world/geo/%s.glb" % n
	if not ResourceLoader.exists(p): return
	var ps: PackedScene = load(p)
	if ps == null: return
	var s: Node3D = ps.instantiate()
	s.name = n
	s.position = PLACE[n]
	if n == "sub":
		var net := s.find_child("main_chainlink", true, false) as MeshInstance3D
		if net:
			var mat := ShaderMaterial.new()
			mat.shader = Shader.new()
			mat.shader.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) * 8.0;
	vec2 d = abs(fract(q) - 0.5);
	ALPHA = 1.0 - step(0.029, min(d.x, d.y));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = vec3(0.095, 0.069, 0.052) * COLOR.r;
	ROUGHNESS = 0.76;
}"""
			net.material_override = mat
		var water := s.find_child("main_glass_dirty", true, false) as MeshInstance3D
		if water:
			var film := ShaderMaterial.new()
			film.shader = preload("res://shaders/power_puddle.gdshader")
			water.material_override = film
	if n == "house":
		var flat := AABB(s.position + Vector3(-6, 0, -4.5), Vector3(12, 6.35, 9))
		if not Mats.indoor.has(flat): Mats.add_indoor(flat)
	if n == "post":
		var room := AABB(s.position + Vector3(-6.8, 0, -4.3), Vector3(13.6, 3.61, 8.6))
		if not Mats.indoor.has(room): Mats.add_indoor(room)
		# Розсіяне світло від пролому та вікна над столом.
		for at: Vector3 in [Vector3(3, 2.85, 1.05), Vector3(-4.58, 2.22, -3.16)]:
			var sky := OmniLight3D.new()
			sky.position = at
			sky.light_color = Color(.84, .89, 1)
			sky.light_energy = .78
			sky.omni_range = 4.3 if at.x > 0 else 3.2
			sky.distance_fade_enabled = true
			sky.distance_fade_begin = 18
			s.add_child(sky)
		# Засув відкриває сама подія. Колізія рухається разом зі стулкою.
		var door := s.find_child("door_back", true, false)
		if door:
			var body := StaticBody3D.new()
			body.set_meta("surface", "wood")
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(.98, 2.19, .055)
			shape.shape = box
			shape.position = Vector3(.49, 1.105, 0)
			body.add_child(shape)
			door.add_child(body)
	if ResourceLoader.exists("res://world/materials.gd"): load("res://world/materials.gd").apply(s)
	add_child(s)
	geo[n] = s
	# Дрібні накладки (detail_*) зблизька дають рельєф, а здалеку лише коштують кадрів.
	for m in s.find_children("detail_*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 60.0 if Cfg.quality < 2 else 130.0

func _place_prop(p: Array) -> void:
	var path: String = "res://assets/" + p[0]
	if not ResourceLoader.exists(path): return
	var s: Node3D = load(path).instantiate()
	s.position = p[1] + Vector3(0, ground(p[1].x, p[1].z), 0)
	s.rotation_degrees.y = p[2]
	s.scale = Vector3.ONE * p[3]
	add_child(s)
	if p[4] == "": return
	var body := StaticBody3D.new()
	body.set_meta("surface", "concrete")
	add_child(body)
	body.global_transform = s.global_transform.orthonormalized()
	for m in s.find_children("*", "MeshInstance3D", true, false):
		var cs := CollisionShape3D.new()
		if p[4] == "trimesh":
			var tri: PackedVector3Array = m.mesh.get_faces()
			var xf: Transform3D = body.global_transform.affine_inverse() * m.global_transform
			tri = xf * tri
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(tri)
			cs.shape = sh
		else:
			var ab: AABB = m.mesh.get_aabb()
			var bx := BoxShape3D.new()
			bx.size = ab.size
			cs.shape = bx
			cs.transform = body.global_transform.affine_inverse() * m.global_transform * Transform3D(Basis(), ab.get_center())
		body.add_child(cs)

# П'ять поштових скриньок: номер хати й жерстяна ластівка на дроті. Більше нічого про них у грі не сказано.
const MAIL := [["camp", 1.0, Vector3(-6, 0, 2)], ["square", 2.0, Vector3(9, 0, 18)], ["swamp", 2.5, Vector3(22, 0, -4)], ["depot", 2.0, Vector3(-22, 0, 6)], ["school", 4.0, Vector3(5, 0, 11)]]

var mailboxes: Array[Node3D] = []

func _place_mailboxes() -> void:
	if not ResourceLoader.exists("res://world/geo/mailbox.glb"): return
	var box: PackedScene = load("res://world/geo/mailbox.glb")
	var bird: PackedScene = load("res://world/geo/swallow.glb") if ResourceLoader.exists("res://world/geo/swallow.glb") else null
	for i in MAIL.size():
		var b: Node3D = box.instantiate()
		add_child(b)
		mailboxes.append(b)
		var m := marker_node(MAIL[i][0], "mailbox")
		b.global_position = marker(MAIL[i][0], "mailbox", MAIL[i][2])
		if m: b.global_rotation = Vector3(0, m.global_rotation.y, 0)
		if MAIL[i][0] == "depot": b.rotate_y(PI) # з боку дороги скриньку закриває перешкода, підходять від воріт
		if ResourceLoader.exists("res://world/materials.gd"): load("res://world/materials.gd").apply(b)
		var lo := b.find_child("wire_%d" % int(floorf(MAIL[i][1])), true, false) as Node3D
		var hi := b.find_child("wire_%d" % int(ceilf(MAIL[i][1])), true, false) as Node3D
		if bird and lo and hi:
			var w: Node3D = bird.instantiate()
			b.add_child(w)
			w.position = lo.position.lerp(hi.position, 0.5) if lo != hi else lo.position
			if ResourceLoader.exists("res://world/materials.gd"): load("res://world/materials.gd").apply(w)
		var n := b.find_child("number", true, false) as Node3D
		var l := Label3D.new()
		l.text = str(i + 1)
		l.font_size = 96
		l.pixel_size = 0.0013
		l.modulate = Color(0.78, 0.76, 0.7)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		b.add_child(l)
		l.position = n.position if n else Vector3(0, 1.15, 0.13)

func ground(x: float, z: float) -> float:
	if terrain and terrain.has_method("height"): return terrain.height(x, z)
	return 0.0

# Стежка належить одному життю. Беремо лише місця з опорою, перевіряємо знову перед поверненням.
var _trail: Array[Vector3] = []
var _tried := 0          # біти восьми напрямків, у які вже тиснули, стоячи на місці
var _trail_life := -1
var _anchor := Vector3.ZERO
var _blocked := 0.0

func _physics_process(delta: float) -> void:
	var p := Game.player as Player
	if not p or not Game.playing: return
	if p._life != _trail_life:
		_trail.clear()
		_trail_life = p._life
		_blocked = 0.0
	if p.dead or not p.control or p.frozen or p.lifted or p.nook or not p._vault_path.is_empty():
		_blocked = 0.0
		return
	var here := p.global_position
	if here.y < -1.0 and here.y < ground(here.x, here.z) - 1.0:
		var cellar := false
		if terrain:
			for hole in terrain.holes:
				if hole.has_point(Vector2(here.x, here.z)): cellar = true
		if not cellar or here.y < -3.6:
			_return_to_trail(p)
			return
	if p.is_on_floor() and (_trail.is_empty() or here.distance_to(_trail.back()) >= 0.45):
		if _supported(p, here):
			_trail.append(here)
			if _trail.size() > 20: _trail.pop_front()
	var moving := p.pressed(KEY_W) or p.pressed(KEY_S) or p.pressed(KEY_A) or p.pressed(KEY_D)
	if p.has_meta("auto_move"): moving = p.get_meta("auto_move") != Vector2.ZERO
	if not moving or here.distance_to(_anchor) >= 0.3 or _blocked == 0.0:
		_anchor = here
		_blocked = 0.0
		_tried = 0
	if not moving: return
	_blocked += delta
	_tried |= 1 << (wrapi(roundi(p.yaw / (TAU / 8.0)), 0, 8))
	if _blocked <= 4.0: return
	# Хто впирається в одну стіну, той стоїть сам. Хто крутився на всі боки й не зрушив, той застряг, хоч би що казала перевірка.
	var turned := 0
	for i in 8: turned += _tried >> i & 1
	if (_blocked > 6.0 and turned >= 6) or (_blocked < 4.0 + delta * 1.5 and not _way_out(p)):
		_blocked = 0.0
		_tried = 0
		_return_to_trail(p)

func _plug(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.set_meta("surface", "concrete")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position.y = size.y * 0.5
	b.add_child(cs)
	add_child(b)
	b.position = at

func _supported(p: Player, pos: Vector3) -> bool:
	var t := Transform3D(p.global_basis, pos + Vector3.UP * 0.035)
	if p.test_move(t, Vector3.UP * 0.01, null, 0.001, true): return false
	var hit := KinematicCollision3D.new()
	return p.test_move(t, Vector3.DOWN * 0.12, hit) and hit.get_normal().y > 0.67 and hit.get_collider() is StaticBody3D

func _way_out(p: Player) -> bool:
	# Навіть біля глухої стіни є шлях назад. Перевіряємо також сходинку та перелаз.
	for h in [0.025, 0.4, 1.13]:
		var up := Vector3.UP * float(h)
		if p.test_move(p.global_transform, up): break
		var t := p.global_transform.translated(up)
		for i in 16:
			var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16)
			if not p.test_move(t, d * (1.05 if h > 1.0 else 0.31)): return true
	return false

func _return_to_trail(p: Player) -> void:
	var target := -1
	for i in range(_trail.size() - 1, -1, -1):
		var at := _trail[i]
		if not _supported(p, at): continue
		target = i
		if (at - p.position).slide(Vector3.UP).length() >= 3.0: break
	if target < 0: return
	_trail.resize(target + 1)
	var pitch := p.pitch
	p.teleport(Transform3D(Basis(Vector3.UP, p.yaw), _trail.back()))
	p.pitch = pitch
	_blocked = 0.0

func marker(g: String, n: String, fallback := Vector3.ZERO) -> Vector3:
	var node := marker_node(g, n)
	return node.global_position if node else PLACE.get(g, Vector3.ZERO) + fallback

func marker_node(g: String, n: String) -> Node3D:
	if not geo.has(g): return null
	return geo[g].find_child(n, true, false) as Node3D

func markers(g: String, prefix: String) -> Array:
	var out := []
	if geo.has(g):
		for i in range(1, 40):
			var m := marker_node(g, "%s%d" % [prefix, i])
			if m: out.append(m.global_position)
	return out

# ---------- навігація й укриття ----------
func bake(n: String, box: AABB, with_covers: bool) -> void:
	var path := "res://world/nav/%s.res" % n
	var nm: NavigationMesh = null
	if ResourceLoader.exists(path) and not Cfg.args.has("bake"): nm = load(path)
	if nm == null:
		nm = NavigationMesh.new()
		nm.cell_size = 0.2
		nm.cell_height = 0.1
		nm.agent_radius = 0.4
		nm.agent_height = 1.7 if with_covers else 1.0
		nm.agent_max_climb = 0.4
		nm.agent_max_slope = 48.0
		nm.region_min_size = 6.0
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		nm.filter_baking_aabb = box
		var src := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, src, self)
		NavigationServer3D.bake_from_source_geometry_data(nm, src)
		if Cfg.args.has("bake"):
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/nav"))
			ResourceSaver.save(nm, path)
	print("навігація ", n, ": полігонів ", nm.get_polygon_count())
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, 0.2)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.1)
	var r := NavigationRegion3D.new()
	r.navigation_mesh = nm
	add_child(r)
	_nav[n] = r
	if with_covers:
		var cp := "res://world/nav/%s_covers.json" % n
		if FileAccess.file_exists(cp) and not Cfg.args.has("bake"):
			var arr := []
			for c in JSON.parse_string(FileAccess.get_file_as_string(cp)): arr.append({"p": Vector3(c[0], c[1], c[2]), "low": c[3] > 0.5})
			covers[n] = arr
		else:
			covers[n] = _find_covers(nm)
			if Cfg.args.has("bake"):
				var js := []
				for c in covers[n]: js.append([snappedf(c["p"].x, 0.01), snappedf(c["p"].y, 0.01), snappedf(c["p"].z, 0.01), 1.0 if c["low"] else 0.0])
				var f := FileAccess.open(cp, FileAccess.WRITE)
				f.store_string(JSON.stringify(js))
				f.close()
		print("укриттів ", covers[n].size())

func _find_covers(nm: NavigationMesh) -> Array:
	# Точки на навігаційній сітці, біля яких є за що сховатися.
	var out := []
	var space := get_world_3d().direct_space_state
	var v := nm.get_vertices()
	var seen := {}
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		for k in poly.size():
			var a := v[poly[k]]
			var b := v[poly[(k + 1) % poly.size()]]
			var n := maxi(1, int(a.distance_to(b) / 1.1))
			for j in n:
				var p := a.lerp(b, (j + 0.5) / n)
				var key := Vector2i(roundi(p.x / 0.9), roundi(p.z / 0.9))
				if seen.has(key): continue
				seen[key] = true
				var low := false
				var high := false
				for dir_i in 8:
					var d := Vector3(cos(dir_i * TAU / 8.0), 0, sin(dir_i * TAU / 8.0))
					var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, 0.6, 0) + d * 0.95, 1)
					if space.intersect_ray(q).is_empty(): continue
					q.from.y = p.y + 1.5
					q.to.y = p.y + 1.5
					if space.intersect_ray(q).is_empty(): low = true
					else: high = true
				if low or high: out.append({"p": p, "low": low})
	return out
