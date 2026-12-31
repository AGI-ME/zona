extends "res://moments/bog.gd"

const X := -88.0
const DECK := 1.33
const TOP := 0.28
const BLACK := "#292721"
var flash: MeshInstance3D
var glow := StandardMaterial3D.new()
var fade := 0.0

static func axis(z: float) -> float:
	return X - 2.14 * smoothstep(4, 18, z) * (1.0 - smoothstep(25, 36, z))

static func clearance(q: Vector2) -> float:
	var z := clampf(q.y, -14, 31)
	var d := q.distance_to(Vector2(axis(z), z)) - 2.6
	return minf(d, q.distance_to(Vector2(-82.9, -5)) - 2.5)

func _ready() -> void:
	set_meta("surface", "wood")
	_track()
	_soil()
	_engine()
	_car(Transform3D(Basis.IDENTITY, Vector3(X, DECK, -8)), false)
	_car(Transform3D(Basis.IDENTITY, Vector3(X, DECK, -4)), true)
	_car(Transform3D(Basis(Vector3.UP, 0.23) * Basis(Vector3.BACK, -1.42), Vector3(-83.6, -0.22, -5)), false)
	_ramp()
	_finish()
	_beacon()

func _track() -> void:
	for i in 15:
		var z := -14.0 + 3 * i
		var top := PackedVector3Array()
		var bottom := PackedVector3Array()
		for s in [Vector2(-1,0), Vector2(1,0), Vector2(1,3), Vector2(-1,3)]:
			var x := axis(z + s.y)
			top.append(Vector3(x + s.x * 1.1, TOP, z + s.y))
			var end := -1.6 if z + s.y == -14 else 1.6 if z + s.y == 31 else 0.0
			bottom.append(Vector3(x + s.x * 2.65, -0.72, z + s.y + end))
		_bank(bottom, top, false)
	for i in 75:
		var z := -14.0 + i * 0.6
		var a := _rail(z)
		var b := _rail(z + 0.6)
		var rot := Basis(Quaternion(Vector3.BACK, a.direction_to(b)))
		_box(WOOD, (a + b) * 0.5 - Vector3.UP * 0.08, Vector3(1.67, 0.11, 0.2), rot * Basis(Vector3.UP, sin(i * 8.0) * 0.045))
		for side in [-0.38, 0.38]:
			_box(RUST, (a + b) * 0.5 + Vector3.RIGHT * side, Vector3(0.066, 0.093, a.distance_to(b) + 0.01), rot)

# Видимий насип — одна суцільна смуга з нерівними схилами; колізії лишаються простими відрізками.
func _soil() -> void:
	const SIDE := [-2.95, -2.1, -1.45, -1.02, 0.0, 1.02, 1.45, 2.1, 2.95]
	const HIGH := [-0.75, -0.3, 0.1, 0.27, 0.285, 0.27, 0.1, -0.3, -0.75]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := SIDE.size()
	var rows := 91
	for r in rows:
		var z := -15.6 + r * (48.2 / (rows - 1))
		var end := smoothstep(0.0, 1.7, minf(z + 15.6, 32.6 - z))      # кінці сходять у воду
		for c in w:
			var rough := 0.0 if c in [3, 4, 5] else 0.16 * sin(z * 1.9 + c * 2.3) + 0.11 * sin(z * 4.3 + c * 5.1)
			st.add_vertex(Vector3(axis(z) + SIDE[c] + rough * 0.9, lerpf(-0.8, HIGH[c] + rough * 0.45, end), z))
	for r in rows - 1:
		for c in w - 1:
			var i := r * w + c
			for k in [i, i + 1, i + w, i + 1, i + w + 1, i + w]: st.add_index(k)
	st.generate_normals()
	_part(SOIL, st.commit(), Vector3.ZERO)

func _rail(z: float) -> Vector3:
	var sink := maxf(0, sin(z * 0.63)) * smoothstep(9, 12, z) * 0.091
	return Vector3(axis(z), TOP + 0.075 - sink, z)

func _chassis() -> void:
	_box(RUST, Vector3(0,-0.21,0), Vector3(1.62,0.27,3.62))
	for z in [-1.12,1.12]:
		_rod(Vector3(-0.7,-0.64,z), Vector3(0.7,-0.64,z), 0.085)
		for s in [-1,1]:
			_rod(Vector3(s*0.32,-0.64,z), Vector3(s*0.47,-0.64,z), 0.30, BLACK, 16)
			_box(RUST, Vector3(s*0.59,-0.46,z), Vector3(0.16,0.44,0.34))
	_box(RUST, Vector3(0,-0.29,0), Vector3(0.18,0.13,4.1))

func _engine() -> void:
	frame.origin = Vector3(X,DECK,-12)
	_chassis()
	_box(GREEN, Vector3(0,0.38,-0.78), Vector3(1.32,0.96,2.04))
	_box(BLACK, Vector3(0,0.42,-1.81), Vector3(1.12,0.68,0.04))
	for i in 12: _box(RUST, Vector3(i*0.09-0.495,0.42,-1.85), Vector3(0.035,0.68,0.04))
	_rod(Vector3(0.38,0.72,-0.6), Vector3(0.38,1.92,-0.6), 0.07)
	_box(GREEN, Vector3(0,0.31,1), Vector3(1.78,0.83,1.65))
	for x in [-0.84,0.84]:
		for z in [0.22,1.78]:
			_box(GREEN, Vector3(x,1.21,z), Vector3(0.1,1.12,0.1))
		_box(RUST, Vector3(x,1.25,1.23), Vector3(0.035,1.06,0.054))
	_box(GREEN, Vector3(0,1.78,1), Vector3(1.98,0.15,1.91))
	_box(BLACK, Vector3(0,0.92,1.44), Vector3(0.57,0.48,0.15))
	_wall(Vector3(0,0.45,0), Vector3(1.76,2.82,3.65))
	frame = Transform3D.IDENTITY

func _car(xf: Transform3D, open: bool) -> void:
	frame = xf
	_chassis()
	_box(WOOD, Vector3(0,-0.04,0), Vector3(1.78,0.08,3.62))
	for s in [-1,1]:
		for i in 7:
			_box(RUST, Vector3(0.86*s,0.62,i*0.59-1.77), Vector3(0.067,1.24,0.063))
		for h in [0.12,0.41,0.7,0.99,1.22]:
			_box(RUST, Vector3(0.86*s,h,0), Vector3(0.054,0.066,3.6))
			if not open or s < 0:
				_box(RUST, Vector3(0,h,1.77*s), Vector3(1.72,0.066,0.05))
		if open: _wall(Vector3(0.86*s,0.62,0), Vector3(0.07,1.24,3.6))
	if open:
		_wall(Vector3(0,-0.55,0), Vector3(1.76,1.1,3.62))
		_wall(Vector3(0,0.62,-1.77), Vector3(1.7,1.24,0.07))
	else:
		_wall(Vector3(0,0.13,0), Vector3(1.78,2.22,3.65))
	frame = Transform3D.IDENTITY

func _ramp() -> void:
	var rot := Basis(Vector3.RIGHT, atan2(DECK - TOP, 2.7))
	var center := Vector3(X,(DECK + TOP)*0.5,-0.86) - rot.y * 0.06
	for i in 6:
		_box(WOOD, center + Vector3.RIGHT * (i - 2.5) * 0.226, Vector3(0.22,0.12,2.96), rot)
	_wall(center, Vector3(1.36,0.12,2.96), rot)

func _beacon() -> void:
	for i in 130:
		var a := i * 2.4
		var r := 0.08 + 0.42 * fmod(i * 0.37,1.0)
		_box("#bfeaff", Vector3(cos(a)*r,1.7+i*0.071,sin(a)*r), Vector3(0.027,0.17+0.12*sin(a),0.027))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.disable_fog = true
	flash = _merge("#bfeaff", self)
	flash.material_override = glow
	flash.hide()

func tick(d: float, high: bool) -> void:
	fade = 0.0 if d == 0.0 else move_toward(fade, 1.0 if high else 0.0, d / (0.7 if high else 0.35))
	flash.visible = fade > 0
	glow.albedo_color = Color(0.45,0.83,1.0,fade * 0.82)
