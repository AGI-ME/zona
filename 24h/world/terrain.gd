class_name Terrain extends Node3D
# Земля 260×260 м: меш, колайдери з метою surface, болотна вода, отвір під погріб насосної.
# Дані пече _tools/blender/nature_ground.py у world/plants/ground.bin.
# Terrain.height(x, z) і Terrain.surface_at(x, z) — статичні, працюють і без вузла в сцені.

const DATA := "res://world/plants/ground.bin"
const N := 261
const HALF := 130.0
const SURF := ["mud", "leaves", "asphalt", "water"]
const WATER_Y := -0.17
# Вікно, яке домощуємо навколо отвору (пласке, y=0), і сам отвір під сходи погреба (світові X,Z).
const PATCH := Rect2(52, -88, 20, 20)
# Якщо в pump.glb є мітки hole1_min/hole1_max, hole2_… (або одна пара hole_min/hole_max), беремо їх; інакше ці сталі.
const HOLES: Array[Rect2] = [Rect2(58.95, -80.75, 5.25, 1.5), Rect2(63.95, -82.15, 5.4, 4.3)]
const PUMP_AT := Vector2(62, -78)
const POST_ROAD := Vector2(-38.0 * 18 / 55, -13)
const POST_TURN := Vector2(-8.7, -17)
const POST_STEP := Vector2(-8.7, -21.3)
const POST_AREA := Rect2(-20, -42, 34, 36)
const SUB_AREA := Rect2(14, -24, 28, 36)
const HOUSE_AREA := Rect2(-52, -18, 30, 32)
const SUB_ROAD := Vector2(28, 5)
const SUB_GATE := Vector2(28, -8)

static var _h := PackedFloat32Array()
static var _s := PackedByteArray()
static var _faces: Array[PackedVector3Array] = []
static var _chunks := []
static var _plants: Array[PackedFloat32Array] = []

var holes: Array[Rect2] = HOLES.duplicate()
var mat: ShaderMaterial
var water_mat: ShaderMaterial
var body: StaticBody3D

static func _load() -> void:
	if not _h.is_empty(): return
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f == null:
		push_error("Terrain: нема " + DATA)
		_h.resize(N * N); _s.resize(260 * 260)
		return
	f.get_32(); f.get_32()
	_h = f.get_buffer(N * N * 4).to_float32_array()
	_s = f.get_buffer(260 * 260)
	for i in 4:
		var n := f.get_32()
		_faces.append(f.get_buffer(n * 12).to_vector3_array())
	var nc := f.get_32()
	for i in nc:
		var cx := f.get_32(); var cz := f.get_32(); var k := f.get_32()
		_chunks.append([cx, cz, k, f.get_buffer(k * k * 12).to_vector3_array(), f.get_buffer(k * k * 12).to_vector3_array()])
	for i in 3:
		var n := f.get_32()
		_plants.append(f.get_buffer(n * 24).to_float32_array())
	_level_sites()

static func post_path(p: Vector2) -> float:
	return minf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, POST_ROAD, POST_TURN)),
			p.distance_to(Geometry2D.get_closest_point_to_segment(p, POST_TURN, POST_STEP)))

# У ground.bin базова сітка через 2 м. Проміжні вершини фізики лежать на її діагоналях.
static func _level_sites() -> void:
	for z in range(-42, -5, 2):
		for x in range(-20, 15, 2):
			var edge := maxf(absf(x + 3) - 11, absf(z + 27) - 9)
			var d := minf(edge, post_path(Vector2(x, z)) - 3.2)
			_h[(z + 130) * N + x + 130] *= smoothstep(0, 4, d)
	for z in range(-24, 13, 2):
		for x in range(14, 43, 2):
			var edge := maxf(absf(x - 28) - 10, absf(z + 13) - 7)
			var at := Vector2(x, z)
			var path := at.distance_to(Geometry2D.get_closest_point_to_segment(at, SUB_GATE, SUB_ROAD))
			_h[(z + 130) * N + x + 130] *= smoothstep(0, 4, minf(edge, path - 2))
	for z in range(-18, 13, 2):
		for x in range(-52, -21, 2):
			var edge := maxf(absf(x + 37) - 8, absf(z + 4) - 7)
			var yard := maxf(absf(x + 37) - 3, absf(z - 4) - 10)
			_h[(z + 130) * N + x + 130] *= smoothstep(0, 5, minf(edge, yard))
	_update_ground(HOUSE_AREA)
	_update_ground(POST_AREA)
	_update_ground(SUB_AREA)

static func _update_ground(area: Rect2) -> void:
	for z in range(int(area.position.y) + 1, int(area.end.y)):
		for x in range(int(area.position.x) + 1, int(area.end.x)):
			var step := (x & 1) + (z & 1) * N
			if step == 0: continue
			var i := (z + 130) * N + x + 130
			_h[i] = (_h[i - step] + _h[i + step]) * 0.5
	for faces in _faces:
		for j in faces.size():
			var p := faces[j]
			if area.has_point(Vector2(p.x, p.z)):
				faces[j].y = _h[(int(p.z) + 130) * N + int(p.x) + 130]
	for chunk in _chunks:
		if not area.intersects(Rect2(chunk[0] * 20 - HALF, chunk[1] * 20 - HALF, 20, 20)): continue
		var verts: PackedVector3Array = chunk[3]
		var norms: PackedVector3Array = chunk[4]
		for j in verts.size():
			var p := verts[j]
			if not area.has_point(Vector2(p.x, p.z)): continue
			var i := (int(p.z) + 130) * N + int(p.x) + 130
			verts[j].y = _h[i]
			norms[j] = Vector3(_h[i-1] - _h[i+1], 2, _h[i-N] - _h[i+N]).normalized()

static func height(x: float, z: float) -> float:
	_load()
	var fx := clampf(x + HALF, 0.0, 259.999)
	var fz := clampf(z + HALF, 0.0, 259.999)
	var i := int(fx); var j := int(fz)
	fx -= i; fz -= j
	var a := _h[j * N + i]; var c := _h[(j + 1) * N + i + 1]
	# трикутники v0-v1-v2 і v0-v2-v3, як у меші
	if fx >= fz:
		var b := _h[j * N + i + 1]
		return a + (b - a) * fx + (c - b) * fz
	var d := _h[(j + 1) * N + i]
	return a + (d - a) * fz + (c - d) * fx

static func surface_at(x: float, z: float) -> String:
	_load()
	var i := int(clampf(x + HALF, 0.0, 259.9)); var j := int(clampf(z + HALF, 0.0, 259.9))
	return SURF[_s[j * 260 + i]]

# 0 дерева, 1 картки (трава, очерет…), 2 ламаччя: по 6 чисел x,y,z,кут,масштаб,вид
static func plants(i: int) -> PackedFloat32Array:
	_load()
	return _plants[i] if i < _plants.size() else PackedFloat32Array()

func _ready() -> void:
	_load()
	_read_hole()
	_materials()
	_build_mesh()
	_build_bodies()
	_build_water()
	_pave_path(POST_ROAD, POST_TURN, POST_STEP)
	_pave_path(SUB_ROAD, Vector2(28, -2), SUB_GATE)

# Два ряди старих плит врівень із землею.
func _pave_path(start: Vector2, turn: Vector2, finish: Vector2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(Mats.get_mat("dirty_concrete"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var prev := start
	var initial := -start.direction_to(turn).orthogonal()
	var side := initial
	for i in range(1, 14):
		var pt := start.lerp(turn, i / 7.0) if i <= 7 else turn.lerp(finish, (i - 7) / 6.0)
		var next := initial.lerp(Vector2.RIGHT, smoothstep(5, 9, i)).normalized()
		for k: int in [-1, 1]:
			var a := prev + side * (0.012 * k)
			var b := prev + side * (0.82 * k)
			var c := pt + next * (0.82 * k)
			var d := pt + next * (0.012 * k)
			var mid := (a + b + c + d) * 0.25
			var col := Color(rng.randf_range(0.62, 0.91), 0.42, 0.4)
			for v: Vector2 in ([a,c,b,a,d,c] if k == 1 else [a,b,c,a,c,d]):
				var q := v.lerp(mid, 0.035)
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.set_uv(q + Vector2(i, k))
				st.add_vertex(Vector3(q.x, 0.012, q.y))
		prev = pt
		side = next
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)

func set_rain(v: float) -> void:      # густота кілець на калюжах, 0..1
	mat.set_shader_parameter("rain", v)
	water_mat.set_shader_parameter("rain", v)

func _read_hole() -> void:
	var p := "res://world/geo/pump.glb"
	if not ResourceLoader.exists(p): return
	var ps := load(p) as PackedScene
	if ps == null: return
	var st := ps.get_state()
	var pts := {}
	for i in st.get_node_count():
		var nm := str(st.get_node_name(i))
		if not nm.begins_with("hole"): continue
		for k in st.get_node_property_count(i):
			var pn := str(st.get_node_property_name(i, k))
			if pn == "transform": pts[nm] = (st.get_node_property_value(i, k) as Transform3D).origin
			elif pn == "position": pts[nm] = st.get_node_property_value(i, k)
	var found: Array[Rect2] = []
	for base in ["hole1", "hole2", "hole3", "hole"]:
		if base == "hole" and not found.is_empty(): break
		if not (pts.has(base + "_min") and pts.has(base + "_max")): continue
		var a: Vector3 = pts[base + "_min"]; var b: Vector3 = pts[base + "_max"]
		var r := Rect2(PUMP_AT + Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))
		if r.has_area() and PATCH.encloses(r): found.append(r)
		else: push_warning("Terrain: дивний отвір погреба %s" % r)
	if not found.is_empty(): holes = found

# Forward+: дзеркальна калюжа дала б від сонця сліпучу білу пляму, тож блиск світла рахуємо самі — ширший і з межею.
const SOFT_SUN := """
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * nl / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = max(ROUGHNESS, 0.24);
	a *= a;
	float dn = nh * nh * (a * a - 1.0) + 1.0;
	float fr = 0.04 + 0.6 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * nl * SPECULAR_AMOUNT * min(a * a / (PI * dn * dn) * fr, 1.6);
}
"""
var _sun_sh: Shader
var _lite_sh: Shader

# На Низькій/Середній — без анізотропії: удвічі менше звернень до текстур.
func _apply() -> void:
	var s: Shader = load("res://shaders/terrain.gdshader")
	if not Cfg.is_forward():
		if _lite_sh == null:	# один раз: інакше кожен рух повзунка в налаштуваннях збирав би шейдер наново
			_lite_sh = Shader.new()
			_lite_sh.code = s.code.replace("filter_linear_mipmap_anisotropic", "filter_linear_mipmap")
		s = _lite_sh
	else:
		if _sun_sh == null:
			_sun_sh = Shader.new()
			_sun_sh.code = s.code + SOFT_SUN
		s = _sun_sh
	mat.shader = s

func _materials() -> void:
	mat = ShaderMaterial.new()
	mat.render_priority = 5               # після дерев, трави й будинків: закриту ними землю не рахуємо
	_apply()
	Cfg.changed.connect(_apply)
	var D := "res://world/plants/"
	mat.set_shader_parameter("map_w", load(D + "ground_w.png"))
	mat.set_shader_parameter("map_m", load(D + "ground_m.png"))
	mat.set_shader_parameter("noise_t", load(D + "ground_noise.png"))
	mat.set_shader_parameter("alb", load(D + "ground_albedo.png"))
	mat.set_shader_parameter("nrm", load(D + "ground_normal.png"))
	water_mat = ShaderMaterial.new()
	water_mat.render_priority = 4
	water_mat.shader = load("res://shaders/water_swamp.gdshader")
	water_mat.set_shader_parameter("noise_t", load(D + "ground_noise.png"))
	water_mat.set_shader_parameter("alb", load(D + "ground_albedo.png"))
	# берег рахують за висотами: спільна карта, вузол сітки = піксель
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_RF, _h.to_byte_array())
	hi.convert(Image.FORMAT_RH)          # половинна точність фільтрується на всіх відеокартах
	var ht := ImageTexture.create_from_image(hi)
	mat.set_shader_parameter("map_h", ht)
	water_mat.set_shader_parameter("map_h", ht)
	if Cfg.is_forward():
		mat.set_shader_parameter("pud_rough", 0.05)
		water_mat.set_shader_parameter("pud_rough", 0.06)

func _mesh(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, m: Material, nm: String, c := PackedColorArray()) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	if not c.is_empty(): arr[Mesh.ARRAY_COLOR] = c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	if Cfg.is_forward():
		# Для SDFGI земля існує окремою невидимою копією: сама вона бере відбиття просто з неба, інакше калюжі чорніють.
		var g := MeshInstance3D.new()
		g.name = nm + "_gi"
		g.mesh = am
		g.material_override = _gi_mat()
		g.layers = 1 << 24                  # шар, якого не бачить жодна камера
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		add_child(g)
	return mi

var _gi_m: StandardMaterial3D
func _gi_mat() -> StandardMaterial3D:
	if _gi_m == null:
		_gi_m = StandardMaterial3D.new()
		_gi_m.albedo_color = Color(0.20, 0.17, 0.13)
		_gi_m.roughness = 1.0
	return _gi_m

# прямокутник a без прямокутника b
static func _cut(a: Rect2, b: Rect2) -> Array[Rect2]:
	if not a.intersects(b): return [a]
	var h := a.intersection(b); var out: Array[Rect2] = []
	for q in [Rect2(a.position, Vector2(a.size.x, h.position.y - a.position.y)), Rect2(a.position.x, h.end.y, a.size.x, a.end.y - h.end.y),
			Rect2(a.position.x, h.position.y, h.position.x - a.position.x, h.size.y), Rect2(h.end.x, h.position.y, a.end.x - h.end.x, h.size.y)]:
		if q.size.x > 0.001 and q.size.y > 0.001: out.append(q)
	return out

# PATCH без отворів
func _patch_rects() -> Array[Rect2]:
	var rs: Array[Rect2] = [PATCH]
	for h in holes:
		var nx: Array[Rect2] = []
		for r in rs: nx.append_array(_cut(r, h))
		rs = nx
	return rs

func _build_mesh() -> void:
	# Пласкі шматки (k=2) збираємо в один меш на чверть карти, рельєфні — окремо, для відсікання.
	var fv: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var rect := func(x0: float, z0: float, x1: float, z1: float) -> void:
		var q := (0 if (x0 + x1) < 0.0 else 1) + (0 if (z0 + z1) < 0.0 else 2)
		fv[q].append_array([Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)])
	for c in _chunks:
		var k: int = c[2]
		var x0: float = c[0] * 20.0 - HALF; var z0: float = c[1] * 20.0 - HALF
		var r := Rect2(x0, z0, 20, 20)
		if k == 2:
			for q in _cut(r, PATCH): rect.call(q.position.x, q.position.y, q.end.x, q.end.y)
			continue
		var st := 20.0 / (k - 1)
		var idx := PackedInt32Array()
		var over := r.intersects(PATCH)
		for j in k - 1:
			for i in k - 1:
				if over and PATCH.has_point(Vector2(x0 + (i + 0.5) * st, z0 + (j + 0.5) * st)): continue
				var a := j * k + i
				idx.append_array([a, a + 1, a + k + 1, a, a + k + 1, a + k])
		if idx.is_empty(): continue
		_mesh(c[3], c[4], idx, mat, "g_%d_%d" % [c[0], c[1]])
	for r in _patch_rects():
		if r.size.x > 0.0 and r.size.y > 0.0: rect.call(r.position.x, r.position.y, r.end.x, r.end.y)
	for q in 4:
		if fv[q].is_empty(): continue
		var n := PackedVector3Array(); n.resize(fv[q].size()); n.fill(Vector3.UP)
		var idx := PackedInt32Array()
		for i in range(0, fv[q].size(), 4): idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
		_mesh(fv[q], n, idx, mat, "flat_%d" % q)

func _build_bodies() -> void:
	for t in 4:
		var f := _faces[t] if t < _faces.size() else PackedVector3Array()
		if t == 0:
			f = f.duplicate()
			for r in _patch_rects():
				if r.size.x <= 0.0 or r.size.y <= 0.0: continue
				var a := Vector3(r.position.x, 0, r.position.y); var c := Vector3(r.end.x, 0, r.end.y)
				var b := Vector3(c.x, 0, a.z); var d := Vector3(a.x, 0, c.z)
				f.append_array([a, b, c, a, c, d])
		if f.is_empty(): continue
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(f)
		_static(sh, SURF[t], "ground_" + SURF[t])
	# невидимі межі світу
	for i in 4:
		var bx := BoxShape3D.new()
		bx.size = Vector3(1, 30, 250) if i < 2 else Vector3(250, 30, 1)
		var p := [Vector3(-123, 10, 0), Vector3(123, 10, 0), Vector3(0, 10, -123), Vector3(0, 10, 123)]
		_static(bx, "wood", "edge_%d" % i).position = p[i]

func _static(sh: Shape3D, surf: String, nm: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nm
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta("surface", surf)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)
	add_child(b)
	return b

func _build_water() -> void:
	# Вода лежить лише там, де дно нижче рівня: клітинки 2 м по болоту.
	var v := PackedVector3Array(); var c := PackedColorArray(); var idx := PackedInt32Array()
	for j in range(20, 200, 2):
		for i in range(0, 84, 2):
			var wet := false
			for q in 4:
				if _h[(j + (q >> 1) * 2) * N + i + (q & 1) * 2] < WATER_Y: wet = true
			if not wet: continue
			var b := v.size()
			for q in 4:
				var ii := i + (2 if q == 1 or q == 2 else 0); var jj := j + (2 if q >= 2 else 0)
				v.append(Vector3(ii - HALF, WATER_Y, jj - HALF))
				c.append(Color(clampf((WATER_Y - _h[jj * N + ii]) * 2.0, 0, 1), 0, 0))
			idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	if v.is_empty(): return
	var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP)
	_mesh(v, n, idx, water_mat, "swamp_water", c)
