extends StaticBody3D

const RUST := "rust_metal"
const WOOD := "wood_old"
const SOIL := "peat"
const GREEN := "green_metal_rust"
var frame := Transform3D.IDENTITY
var _parts := {}

func _paint(key: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(key)
	mat.roughness = 0.83
	return mat

func _finish() -> void:
	for key in _parts.keys(): _merge(key, self)

func _part(key: String, mesh: Mesh, at: Vector3, basis_ := Basis.IDENTITY) -> void:
	if not _parts.has(key):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[key] = batch
	_parts[key].append_from(mesh, 0, frame * Transform3D(basis_, at))

func _box(key: String, at: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	var b := BoxMesh.new()
	b.size = size
	_part(key, b, at, rot)

func _rod(a: Vector3, b: Vector3, r: float, key := RUST, sides := 8) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = sides
	c.rings = 0
	_part(key, c, (a + b) * 0.5, Basis(Quaternion(Vector3.UP, a.direction_to(b))))

func _merge(key: String, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	# Матеріали гри чекають UV у метрах і бруд у кольорі вершин (R відкритість, G патьоки, B волога).
	var arrays: Array = _parts[key].commit_to_arrays()
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	var tint := PackedColorArray()
	for i in pts.size():
		var v := pts[i]
		var n := nrm[i].abs()
		uv.append(Vector2(v.x, v.z) if n.y > 0.7 else Vector2(v.z, -v.y) if n.x > n.z else Vector2(v.x, -v.y))
		var inner := clampf(0.77 + v.y * 0.15 + n.y * 0.1, 0.55, 1.0)
		tint.append(Color(inner, clampf(0.75 - v.y * 0.42, 0.12, 0.75), clampf(0.35 - v.y * 0.6, 0.0, 0.35)))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_TANGENT] = null
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(raw, 0)
	st.generate_tangents()
	m.mesh = st.commit()
	m.material_override = Mats.get_mat(key) if not key.begins_with("#") else _paint(key)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	_parts.erase(key)
	return m

func _wall(at: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	cs.shape = bounds
	cs.transform = frame * Transform3D(rot, at)
	add_child(cs)


# Вершини низу і верху йдуть по колу в площині XZ. Одна оболонка для ніг і для ока.
func _bank(bottom: PackedVector3Array, top: PackedVector3Array, draw := true) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = bottom + top
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	if not draw: return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in top.size():
		var j := (i + 1) % top.size()
		for v in [bottom[i], bottom[j], top[j], bottom[i], top[j], top[i]]:
			st.add_vertex(v)
		if i > 0 and j != 0:
			for v in [top[0], top[i], top[j]]: st.add_vertex(v)
	st.generate_normals()
	_part(SOIL, st.commit(), Vector3.ZERO)
