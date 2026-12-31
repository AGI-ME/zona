class_name Foliage extends Node3D
# Рослини: ліс, кущі, трава, очерет, ламаччя.
# Дерева: ближні — справжні меші (два рівні), список оновлює процесор за положенням ока;
# дальні — одна картка на дерево, шматками 48 м. Трава й кущі — MultiMesh шматками 24×24 м.
# Розсадку пече _tools/blender/nature_ground.py, меші й атласи — nature_plants.py.

const D := "res://world/plants/"
const SHOT_RADIUS := 2.5
const SHOT_HALF_WIDTH := 0.65
const CELL := 24.0
const GRID := 11
# Дальності за рівнями якості (Низька..Ультра)
const R_DETAIL := [0.0, 0.0, 20.0, 34.0]     # детальне дерево
const R_TREE := [20.0, 26.0, 52.0, 82.0]     # середнє дерево, далі картка
const R_GRASS := [24.0, 36.0, 58.0, 92.0]
const R_BUSH := [42.0, 58.0, 95.0, 140.0]
const R_LOG := [40.0, 55.0, 75.0, 95.0]
const FULL := 1.6                            # густота, за якої малюється вся розсадка
const MAX_NEAR := 220                      # для Forward+ утричі більше
# ширина й висота пучка, м: 0 жухла трава, 1 висока, 2 осока, 3 очерет, 4 папороть, 5 кущ, 6 сухостій, 7 пучечок
const SIZE := [Vector2(1.0, 0.78), Vector2(1.05, 1.0), Vector2(1.05, 1.0), Vector2(1.7, 2.5), Vector2(1.35, 0.85), Vector2(2.1, 2.0), Vector2(1.1, 1.55), Vector2(0.5, 0.3)]
const TALL := [3, 5, 6]

var eye := Vector3(1e9, 0, 0)
var _eye_dir := Vector3.ZERO
var _tree_n := 0
var _xf := PackedFloat32Array()        # 12 чисел на дерево (рядки матриці)
var _pos := PackedVector3Array()
var _kind := PackedInt32Array()
var _rad := PackedFloat32Array()       # радіус крони
var _hgt := PackedFloat32Array()       # висота виду
var _cells := {}                       # Vector2i → PackedInt32Array дерев
var _meshes := []                      # [вид][рівень] → ArrayMesh
var _near := []                        # [вид][рівень] → MultiMesh
var _far_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _tall_mat: ShaderMaterial
var reeds := {} # клітинка 2×2 м → стебла поза галявинами
var _cards := []
var _tufts := {}                       # карток у пучку → [низький, високий]
var _low: Array[MultiMeshInstance3D] = []
var _tall: Array[MultiMeshInstance3D] = []
var _logs: Array[MultiMeshInstance3D] = []
var _log_meshes: Array[ArrayMesh] = []
var _q := 1
var _r0 := 0.0
var _r1 := 30.0
var info := {}
var _post_logs: PackedFloat32Array

# Від розвилки до фасаду зберігаємо просвіт. Відсікаємо до побудови і карток, і колізій.
func _plants(kind: int) -> PackedFloat32Array:
	var src := Terrain.plants(kind)
	var out := PackedFloat32Array()
	var start := 0
	var margin := 0.9 if kind == 1 else 3.4
	for i in range(0, src.size(), 6):
		var x := src[i]
		var z := src[i + 2]
		var at := Vector2(x, z)
		if Terrain.HOUSE_AREA.has_point(at):
			var yard := absf(x + 37) <= 6 + margin and absf(z + 4) <= 4.5 + margin
			yard = yard or (absf(x + 37) < 1.2 + margin and z > 0 and z < 14)
			# Щоб світле вікно було видно з виходу площі, високу поросль зі східного боку двору прибрано.
			if kind != 1 or int(src[i + 5]) in TALL: yard = yard or (x > -40 and x < -24 and z > -2 and z < 13)
			out.append_array(src.slice(start, i if yard else i + 6))
			if not yard: out[out.size() - 5] = Terrain.height(x, z)
			start = i + 6
			continue
		if z < -42 or z > 12 or x < -23 or x > 42: continue
		var clear := absf(x + 3) <= 7 + margin and absf(z + 27) <= 4.5 + margin
		if x > 10 and z >= -24:
			clear = clear or (absf(x - 28) <= 7 + margin and absf(z + 12.5) <= 4.5 + margin)
			clear = clear or (absf(x - 28) < 1 + margin and z >= -8 and z <= 5)
			# З дороги прибираємо високу поросль, залишаємо низьку траву.
			if z <= 5 and (kind != 1 or int(src[i + 5]) in TALL):
				var view := clampf((5 - z) / 13.0, 0, 1)
				clear = clear or (x >= 14 + 7 * view - margin and x <= 36 + margin)
		if z >= -22.5 and z <= 5:
			var t := (5 - z) / 27.5
			clear = clear or (x >= -19 * t - margin and x <= 4 * t + margin)
		if clear or Terrain.post_path(at) < 1 + margin:
			out.append_array(src.slice(start, i))
			start = i + 6
		elif Terrain.POST_AREA.has_point(at) or Terrain.SUB_AREA.has_point(at):
			out.append_array(src.slice(start, i + 6))
			out[out.size() - 5] = Terrain.height(x, z)
			start = i + 6
	out.append_array(src.slice(start))
	return out

func _ready() -> void:
	_materials_and_meshes()
	_place_trees()
	_place_cards()
	_place_logs()
	_wall()
	_colliders()
	Cfg.changed.connect(_apply)
	_apply()

func _tex(n: String) -> Texture2D:
	return load(D + n) if ResourceLoader.exists(D + n) else null

func _sm(sh: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/" + sh)
	for k in p: m.set_shader_parameter(k, p[k])
	return m

# Дешевий різновид того самого шейдера для вбудованої графіки: світло рахується у вершинах.
var _sh_cache := {}
func _shader(n: String, cheap: bool) -> Shader:
	var key := n + str(cheap)
	if _sh_cache.has(key): return _sh_cache[key]
	var s: Shader = load("res://shaders/" + n)
	if cheap:
		var c := Shader.new()
		c.code = s.code.replace("render_mode cull_disabled", "render_mode vertex_lighting, cull_disabled")
		s = c
	_sh_cache[key] = s
	return s

func _read_mesh(f: FileAccess, am: ArrayMesh, m: Material) -> void:
	var nv := f.get_32(); var ni := f.get_32()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	if nv == 0: return
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = f.get_buffer(nv * 8).to_vector2_array()
	a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(nv * 4)
	a[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	am.surface_set_material(am.get_surface_count() - 1, m)

func _materials_and_meshes() -> void:
	var tw := _tex("twigs.png")
	var barks := []
	for i in 3:
		var n: String = ["alder", "birch", "pine"][i]
		barks.append(_sm("foliage_bark.gdshader", {"tex": _tex("bark_%s.jpg" % n), "tex_n": _tex("bark_%s_n.jpg" % n), "kind": i}))
	var lying := _sm("foliage_bark.gdshader", {"tex": _tex("bark_alder.jpg"), "tex_n": _tex("bark_alder_n.jpg"), "kind": 3})
	_cards = [_sm("foliage_card.gdshader", {"tex": tw}), _sm("foliage_card.gdshader", {"tex": tw}), _sm("foliage_card.gdshader", {"tex": tw, "cut": 0.36})]
	_far_mat = _sm("foliage_far.gdshader", {"tex": _tex("far.png")})
	_far_mat.render_priority = 6
	_grass_mat = _sm("foliage_grass.gdshader", {"tex": _tex("grass.png")})
	_tall_mat = _sm("foliage_grass.gdshader", {"tex": _tex("grass.png")})
	_grass_mat.render_priority = 1; _tall_mat.render_priority = 1
	var f := FileAccess.open(D + "trees.bin", FileAccess.READ)
	if f == null:
		push_error("Foliage: нема trees.bin")
		return
	f.get_32()
	var n := f.get_32()
	for i in n:
		_hgt.append(f.get_float()); _rad.append(f.get_float()); f.get_float()
		var two := []
		for l in 2:
			var am := ArrayMesh.new()
			_read_mesh(f, am, barks[i / 3])
			_read_mesh(f, am, _cards[i / 3])
			two.append(am)
		_meshes.append(two)
		var mm := []
		for l in 2:
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.mesh = two[l]
			m.instance_count = (MAX_NEAR / 4 if l == 0 else MAX_NEAR / 2) * (3 if Cfg.is_forward() else 1)
			m.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.name = "near_%d_%d" % [i, l]
			mi.multimesh = m
			mi.custom_aabb = AABB(Vector3(-140, -5, -140), Vector3(280, 40, 280))
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(mi)
			mm.append(m)
		_near.append(mm)
	for i in f.get_32():
		var am := ArrayMesh.new()
		_read_mesh(f, am, lying)
		_read_mesh(f, am, _cards[0])
		_log_meshes.append(am)

static func _xform12(b: PackedFloat32Array, x: float, y: float, z: float, ang: float, s: float) -> void:
	var c := cos(ang) * s; var n := sin(ang) * s
	b.append_array([c, 0.0, n, x, 0.0, s, 0.0, y, -n, 0.0, c, z])

func _mmi(nm: String, mesh: Mesh, buf: PackedFloat32Array, stride: int, custom: bool, box: AABB, mat: Material = null) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = custom
	m.mesh = mesh
	m.instance_count = buf.size() / stride
	m.buffer = buf
	# У headless немає зворотного читання трансформацій з GPU.
	if (nm.begins_with("grass_") or nm.begins_with("bush_")) and box.position.x < -50 and box.end.z > -26 and box.position.z < 72:
		m.set_meta("swamp_cards", buf)
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = m
	mi.custom_aabb = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if mat: mi.material_override = mat
	add_child(mi)
	return mi

func _place_trees() -> void:
	var t := _plants(0)
	_tree_n = t.size() / 6
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var far := {}
	for i in _tree_n:
		var o := i * 6
		var p := Vector3(t[o], t[o + 1], t[o + 2]); var k := int(t[o + 5])
		_pos.append(p); _kind.append(k)
		_xform12(_xf, p.x, p.y, p.z, t[o + 3], t[o + 4])
		var c := Vector2i(int((p.x + 132.0) / 12.0), int((p.z + 132.0) / 12.0))
		if not _cells.has(c): _cells[c] = PackedInt32Array()
		_cells[c].append(i)
		var fc := Vector2i(int((p.x + 132.0) / 44.0), int((p.z + 132.0) / 44.0))
		if not far.has(fc): far[fc] = PackedFloat32Array()
		var b: PackedFloat32Array = far[fc]
		_xform12(b, p.x, p.y - 0.12, p.z, 0.0, t[o + 4])
		b.append_array([k * 2 + (rng.randi() & 1), rng.randf(), 1.0 if rng.randf() < 0.5 else -1.0, clampf((_hgt[k] + 2.3) / 20.0, 0.3, 1.0)])
		far[fc] = b
	var q := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	q.surface_set_material(0, _far_mat)
	for fc in far:
		var box := AABB(Vector3(fc.x * 44.0 - 137.0, -2, fc.y * 44.0 - 137.0), Vector3(54, 26, 54))
		_mmi("far_%d_%d" % [fc.x, fc.y], q, far[fc], 16, true, box)
	info["дерев"] = _tree_n

func _tuft(quads: int, lean: float) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array()
	for i in quads:
		var a := PI * i / quads + 0.2
		var s := Vector3(cos(a), 0, sin(a)); var f := Vector3(-sin(a), 0, cos(a))
		var b := v.size(); var top := Vector3.UP + f * lean * (1.0 if i % 2 == 0 else -1.0); var o := f * 0.07 * (1.0 if i % 2 == 0 else -1.0)
		v.append_array([-s * 0.5 + o, s * 0.5 + o, s * 0.5 + top + o, -s * 0.5 + top + o])
		n.append_array([f, f, f, f])
		u.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		u2.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ONE, Vector2.ONE])
		ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = v; a2[Mesh.ARRAY_NORMAL] = n; a2[Mesh.ARRAY_TEX_UV] = u; a2[Mesh.ARRAY_TEX_UV2] = u2; a2[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return m

func _place_cards() -> void:
	var g := _plants(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var low := {}; var tall := {}
	for i in g.size() / 6:
		var o := i * 6
		var k := int(g[o + 5]); var x := g[o]; var z := g[o + 2]
		var c := Vector2i(clampi(int((x + 132.0) / CELL), 0, GRID - 1), clampi(int((z + 132.0) / CELL), 0, GRID - 1))
		var dst := tall if k in TALL else low
		if not dst.has(c): dst[c] = PackedFloat32Array()
		var b: PackedFloat32Array = dst[c]
		_xform12(b, x, g[o + 1], z, g[o + 3], g[o + 4])
		var sz: Vector2 = SIZE[k]
		b.append_array([k, rng.randf(), sz.x, sz.y])
		dst[c] = b
	for q in [2, 3]: _tufts[q] = [_tuft(q, 0.22), _tuft(q, 0.05)]
	var m_low: ArrayMesh = _tufts[3][0]; var m_tall: ArrayMesh = _tufts[3][1]
	for c in low:
		_low.append(_mmi("grass_%d_%d" % [c.x, c.y], m_low, low[c], 16, true, AABB(Vector3(c.x * CELL - 133.5, -1.2, c.y * CELL - 133.5), Vector3(CELL + 3, 5.5, CELL + 3)), _grass_mat))
	for c in tall:
		_tall.append(_mmi("bush_%d_%d" % [c.x, c.y], m_tall, tall[c], 16, true, AABB(Vector3(c.x * CELL - 134, -1.2, c.y * CELL - 134), Vector3(CELL + 4, 7.5, CELL + 4)), _tall_mat))
	info["карток"] = g.size() / 6

func _place_logs() -> void:
	_post_logs = _plants(2)
	var g := _post_logs
	var by := {}
	for i in g.size() / 6:
		var o := i * 6
		var key := Vector3i(int((g[o] + 132.0) / 44.0), int((g[o + 2] + 132.0) / 44.0), int(g[o + 5]))
		if not by.has(key): by[key] = PackedFloat32Array()
		var b: PackedFloat32Array = by[key]
		_xform12(b, g[o], g[o + 1] - 0.03, g[o + 2], g[o + 3], g[o + 4])
		by[key] = b
	for key in by:
		if key.z >= _log_meshes.size(): continue
		_logs.append(_mmi("log_%d_%d_%d" % [key.x, key.y, key.z], _log_meshes[key.z], by[key], 12, false, AABB(Vector3(key.x * 44.0 - 137, -1, key.y * 44.0 - 137), Vector3(54, 5, 54))))

func _wall() -> void:
	# Стрічка дальнього лісу за межею: закриває просвіти між деревами.
	var t := _tex("wall.png")
	if t == null: return
	var m := _sm("foliage_wall.gdshader", {"tex": t})
	m.render_priority = 7
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for ring in 2:
		var r := 121.0 + ring * 7.0; var h := 15.0 + ring * 2.5
		var p := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]
		for i in 4:
			var a: Vector3 = p[i]; var b: Vector3 = p[(i + 1) % 4]; var s := v.size(); var o := ring * 0.37 + i * 0.21; var w := r * 2.0 / 60.0
			v.append_array([a + Vector3(0, 0.2, 0), b + Vector3(0, 0.2, 0), b + Vector3(0, h, 0), a + Vector3(0, h, 0)])
			var nn := -(a + b).normalized() * 0.4 + Vector3.UP
			for k in 4: n.append(nn.normalized())
			u.append_array([Vector2(o, 1), Vector2(o + w, 1), Vector2(o + w, 0), Vector2(o, 0)])
			ix.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = v; a2[Mesh.ARRAY_NORMAL] = n; a2[Mesh.ARRAY_TEX_UV] = u; a2[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "wall"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)

func _colliders() -> void:
	# Стовбури: спільний циліндр на три товщини, тіла шматками 44 м.
	var shapes: Array[CylinderShape3D] = []
	for i in 3:
		var c := CylinderShape3D.new()
		c.height = 5.0
		c.radius = [0.15, 0.125, 0.18][i]
		shapes.append(c)
	var bodies := {}
	for i in _tree_n:
		var p := _pos[i]
		if absf(p.x) > 124.0 or absf(p.z) > 124.0: continue
		var key := Vector2i(int((p.x + 132.0) / 44.0), int((p.z + 132.0) / 44.0))
		if not bodies.has(key):
			var b := StaticBody3D.new()
			b.name = "trunks_%d_%d" % [key.x, key.y]
			b.collision_layer = 1
			b.collision_mask = 0
			b.set_meta("surface", "wood")
			bodies[key] = b
		var body: StaticBody3D = bodies[key]
		var ow := body.create_shape_owner(body)
		body.shape_owner_set_transform(ow, Transform3D(Basis.IDENTITY, p + Vector3(0, 2.3, 0)))
		body.shape_owner_add_shape(ow, shapes[_kind[i] / 3])
	var g := _post_logs
	for i in g.size() / 6:           # повалені стовбури
		var o := i * 6
		var k := int(g[o + 5])
		if k > 1: continue
		var key := Vector2i(int((g[o] + 132.0) / 44.0), int((g[o + 2] + 132.0) / 44.0))
		if not bodies.has(key): continue
		var c := CapsuleShape3D.new()
		c.radius = 0.16 * g[o + 4]
		c.height = [6.6, 4.2][k] * g[o + 4]
		var body: StaticBody3D = bodies[key]
		var ow := body.create_shape_owner(body)
		body.shape_owner_set_transform(ow, Transform3D(Basis(Vector3.UP, g[o + 3]) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(g[o], g[o + 1] + 0.12, g[o + 2])))
		body.shape_owner_add_shape(ow, c)
	for k in bodies: add_child(bodies[k])

func _apply() -> void:
	_q = clampi(Cfg.quality, 0, 3)
	_r0 = R_DETAIL[_q]; _r1 = R_TREE[_q]
	_far_mat.set_shader_parameter("near_d", _r1)
	_grass_mat.set_shader_parameter("far_d", R_GRASS[_q])
	_tall_mat.set_shader_parameter("far_d", R_BUSH[_q])
	var cheap := _q < 2
	_grass_mat.shader = _shader("foliage_grass.gdshader", cheap)
	_tall_mat.shader = _grass_mat.shader
	for c in _cards: c.shader = _shader("foliage_card.gdshader", cheap)
	var pair: Array = _tufts[2 if cheap else 3]
	var k := clampf(pow(Cfg.foliage / FULL, 0.6), 0.05, 1.0)
	for m in _low:
		m.multimesh.mesh = pair[0]
		m.multimesh.visible_instance_count = int(ceil(m.multimesh.instance_count * k))
		m.visibility_range_end = R_GRASS[_q] + CELL * 0.72
	# високе рідшає менше: очерет і кущі тримають силует місця
	for m in _tall:
		m.multimesh.mesh = pair[1]
		m.multimesh.visible_instance_count = int(ceil(m.multimesh.instance_count * clampf(0.35 + 0.75 * k, 0.0, 1.0)))
		m.visibility_range_end = R_BUSH[_q] + CELL * 0.72
	for m in _logs: m.visibility_range_end = R_LOG[_q] + 31.0
	var sh := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Cfg.shadows > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in _near.size():
		for l in 2:
			var mi := get_node("near_%d_%d" % [i, l]) as MultiMeshInstance3D
			mi.cast_shadow = sh
	# на Високій тінь кидають очерет і кущі, на Ультрі й трава
	var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON; var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _tall: m.cast_shadow = on if Cfg.shadows >= 3 and not cheap else off
	for m in _logs: m.cast_shadow = on if Cfg.shadows >= 3 else off
	for m in _low: m.cast_shadow = on if Cfg.shadows >= 4 and not cheap else off
	eye = Vector3(1e9, 0, 0)

func disturb_reeds(value: Vector4) -> void:
	_tall_mat.set_shader_parameter("disturbance", value)

func clear_shot(p: Vector3, a: Vector3, b: Vector3) -> void:
	for mat in [_grass_mat, _tall_mat]:
		mat.set_shader_parameter("shot_eye", Vector4(p.x, p.z, SHOT_RADIUS, SHOT_HALF_WIDTH))
		mat.set_shader_parameter("shot_ends", Vector4(a.x, a.z, b.x, b.z))

func restore_shot() -> void:
	for mat in [_grass_mat, _tall_mat]:
		mat.set_shader_parameter("shot_eye", Vector4.ZERO)

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.global_position; var f := -cam.global_basis.z
	if p.distance_squared_to(eye) < 0.16 and f.dot(_eye_dir) > 0.9985: return
	eye = p; _eye_dir = f
	_far_mat.set_shader_parameter("eye", p)
	_grass_mat.set_shader_parameter("eye", p)
	_tall_mat.set_shader_parameter("eye", p)
	_update_near(p, f, cam)

func _update_near(p: Vector3, f: Vector3, cam: Camera3D) -> void:
	if _near.is_empty(): return
	var flat := Vector2(f.x, f.z)
	var level := flat.length() > 0.35
	flat = flat.normalized()
	# півкут огляду по горизонталі з запасом на крону
	var sz := get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(cam.fov) * 0.5) * maxf(sz.x / maxf(sz.y, 1.0), 1.0)) + 0.10
	var cs := cos(minf(half, 1.5))
	var bufs := []
	for i in _near.size(): bufs.append([PackedFloat32Array(), PackedFloat32Array()])
	var r := _r1; var keep := 9.0 if Cfg.shadows > 0 else 5.0
	var c0 := Vector2i(int((p.x - r + 132.0) / 12.0), int((p.z - r + 132.0) / 12.0)); var c1 := Vector2i(int((p.x + r + 132.0) / 12.0), int((p.z + r + 132.0) / 12.0))
	var total := 0
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key): continue
			for i in _cells[key]:
				var q := _pos[i]; var to := Vector2(q.x - p.x, q.z - p.z); var d := to.length()
				if d > r: continue
				if level and d > keep and to.dot(flat) < d * cs - _rad[_kind[i]] * 1.2: continue
				var l := 0 if d < _r0 else 1
				bufs[_kind[i]][l].append_array(_xf.slice(i * 12, i * 12 + 12))
				total += 1
	info["ближніх"] = total
	for i in _near.size():
		for l in 2:
			var m: MultiMesh = _near[i][l]; var b: PackedFloat32Array = bufs[i][l]
			var n := mini(b.size() / 12, m.instance_count)
			b.resize(m.instance_count * 12)
			if n > 0: m.buffer = b
			m.visible_instance_count = n
