extends Attic
# Усі захоплення й траєкторії веде Attic. Замість листя — краплі й бризки по межі.
const STREAM := preload("res://shaders/water_attic.gdshader")
const POOL := preload("res://shaders/water_attic_pool.gdshader")
const DROP := preload("res://shaders/water_attic_drop.gdshader")
var _drops := ShaderMaterial.new()
var _pools: Array[ShaderMaterial] = []
var _clock := 0.0
var _bump := 2.0
var _creak := 14.0
var _water_y: float

func _ready() -> void:
	_water_y = Terrain.WATER_Y - global_position.y
	super()
	hum.pitch_scale = 0.71
	_dim()
	_pose()

func _make_leaves() -> void:
	_drops.shader = DROP
	_drops.set_shader_parameter("ceiling_y", global_position.y + CEIL)
	var q := QuadMesh.new()
	q.size = Vector2(0.042, 0.073)
	q.material = _drops
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = radius * 0.96
	pm.emission_ring_inner_radius = 0.0
	pm.emission_ring_height = 0.03
	pm.direction = Vector3.UP
	pm.spread = 0.0
	pm.initial_velocity_min = 0.78
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0, 0.38, 0)
	_leaves = GPUParticles3D.new()
	_leaves.process_material = pm
	_leaves.amount = 310
	_leaves.amount_ratio = 0.55
	_leaves.lifetime = 6.7
	_leaves.preprocess = 6.7
	_leaves.local_coords = true
	_leaves.position.y = _water_y
	_leaves.draw_pass_1 = q
	_leaves.visibility_aabb = _bounds()
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_leaves)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 96
	for i in 96:
		var a := TAU * ((i * 37) % 96) / 96.0
		var p := Vector3(cos(a)*radius, 0.24 + 0.18*sin(i*3.7), sin(a)*radius)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	_ring = MultiMeshInstance3D.new()
	_ring.multimesh = mm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)

func _bounds() -> AABB:
	var r := radius + 0.3
	return AABB(Vector3(-r,-0.5,-r), Vector3(2*r, CEIL + 1.0, 2*r))

func _mesh(mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _make_shimmer() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 174
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := 0
	# Кожна стрічка має сім пар вершин. Шейдер веде їх разом угору або вниз.
	for i in 76:
		var fall := i >= 48
		var a := TAU * rng.randf()
		var r := radius * (0.982 if fall else sqrt(rng.randf()) * 0.94)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var speed := -rng.randf_range(0.32,0.57) if fall else rng.randf_range(0.078,0.24)
		for j in (3 if fall else 5):
			var length := rng.randf_range(0.08,0.28) if fall else rng.randf_range(0.25,1.68)
			var phase := Vector2((j + rng.randf()) / (3.0 if fall else 5.0), speed)
			var width := Color(rng.randf_range(0.46,1.0),0,0)
			for k in 7:
				var t := k / 6.0
				for side in 2:
					st.set_uv(Vector2(side,t))
					st.set_uv2(phase)
					st.set_color(width)
					st.add_vertex(p + Vector3.UP * (t-0.5)*length)
				if k > 0:
					for idx in [0,1,2,2,1,3]: st.add_index(start + idx)
					start += 2
			start += 2
	_mat = ShaderMaterial.new()
	_mat.shader = STREAM
	_mat.set_shader_parameter("height", CEIL - _water_y)
	_shim = _mesh(st.commit(), _mat, _water_y)
	_shim.custom_aabb = _bounds()
	for top in [false,true]:
		var mat := ShaderMaterial.new()
		mat.shader = POOL
		mat.set_shader_parameter("radius", radius)
		mat.set_shader_parameter("overhead", top)
		_pools.append(mat)
		var disk := PlaneMesh.new()
		disk.size = Vector2.ONE * (radius + (0.0 if top else 3.2)) * 2.0
		if top:
			disk.subdivide_width = 29
			disk.subdivide_depth = 29
		_mesh(disk, mat, CEIL - 0.025 if top else _water_y + 0.012)

func _dim() -> void:
	super()
	_drops.set_shader_parameter("dim", 0.26 if Game.night else 1.0)
	for m in _pools: m.set_shader_parameter("dim", 0.26 if Game.night else 1.0)

func _board(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, end_width := 0.0) -> void:
	# На днищі обидва зрізи дошки паралельні шпангоутам, до носа вона вужча.
	var side := Vector3.RIGHT if end_width > 0.0 else Vector3.UP.cross(b-a).normalized()
	var x := side * w * 0.5
	var z := side * end_width * 0.5 if end_width > 0.0 else x
	var y := Vector3.UP * h * 0.5
	var points := [a-x-y, a+x-y, a+x+y, a-x+y, b-z-y, b+z-y, b+z+y, b-z+y]
	for face in [[0,1,2,3], [7,6,5,4], [3,2,6,7], [0,4,5,1], [0,3,7,4], [1,5,6,2]]:
		for k in [0,1,2,0,2,3]: st.add_vertex(points[face[k]])

func _hull(st: SurfaceTool) -> void:
	var stations := [
		Vector3(0.44,0,-1.78), Vector3(0.59,0,-0.75), Vector3(0.6,0,0.55),
		Vector3(0.43,0.06,1.25), Vector3(0.065,0.21,1.8)
	]
	for i in stations.size() - 1:
		var a: Vector3 = stations[i]
		var b: Vector3 = stations[i+1]
		for side in [-1,1]:
			for j in 5:
				var y := (j+0.5)*0.115 if j < 4 else 0.478
				var x: float = side*y*0.24
				var start := Vector3(a.x*side+x,a.y+y,a.z)
				var end := Vector3(b.x*side+x,b.y+y,b.z)
				_board(st, start, end, 0.042 if j < 4 else 0.081, 0.112 if j < 4 else 0.043)
		for j in 8:
			var x := (j-3.5)*0.25
			_board(st, Vector3(a.x*x,a.y,a.z), Vector3(b.x*x,b.y,b.z), a.x*0.242, 0.038, b.x*0.242)
	for i in 4:
		var y := (i+0.5)*0.115
		var w := 0.44+y*0.24
		_board(st, Vector3(-w,y,-1.78), Vector3(w,y,-1.78), 0.04, 0.112)
		_board(st, Vector3(-0.065-y*0.24,y+0.21,1.78), Vector3(0.065+y*0.24,y+0.21,1.78), 0.04, 0.112)
	for z in [-0.86,0.56]:
		_board(st, Vector3(-0.65,0.31,z), Vector3(0.65,0.31,z), 0.27, 0.05)
	for z in [-1.23,-0.48,0.27,0.95]:
		var w := 0.49 if absf(z) > 0.8 else 0.58
		_board(st, Vector3(-w,0.042,z), Vector3(w,0.042,z), 0.065, 0.055)

func _make_junk() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_hull(st)
	_board(st, Vector3(0.92,0.48,-1.3), Vector3(1.32,0.68,0.45), 0.048, 0.05)
	_board(st, Vector3(1.32,0.68,0.45), Vector3(1.47,0.81,1.1), 0.09, 0.046, 0.21)
	st.generate_normals()
	var data := st.commit_to_arrays()
	var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for i in pts.size():
		var p := pts[i]
		var n := norms[i].abs()
		uv.append(Vector2(p.z,p.x) if n.y > 0.7 else Vector2(p.z,-p.y) if n.x > n.z else Vector2(p.x,-p.y))
		var exposed := 0.92 if absf(p.x) > 0.43 or p.y > 0.28 else 0.67
		colors.append(Color(exposed, 0.58-p.y*0.46, 0.4))
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TANGENT] = null
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	st.create_from(raw,0)
	st.generate_tangents()
	_junk = _mesh(st.commit(), Mats.get_mat("wood_old"), CEIL)

func _pose() -> void:
	var strike := 1.0 - smoothstep(0.0, 0.12, _bump)
	var hit := sin(PI * clampf((_bump-0.05)/0.92, 0, 1))
	var rest := CEIL - 0.21 + 0.045*sin(_clock*1.4)
	_junk.position.y = lerpf(rest, CEIL-0.025, strike) - hit*0.56
	var roll := 0.09*cos(_clock) * (1.0-strike) + hit*0.18
	_junk.rotation = Vector3(0.05*sin(_clock*0.83)*(1.0-strike), 0.36+0.06*sin(_clock*0.4), PI+roll)

func _grab(n: Node3D, kind: String) -> void:
	var before := {}
	if kind == "body":
		before = {"at": n.global_position, "state": n.state, "layer": n.collision_layer, "rotation": n.model.rotation}
	super(n, kind)
	if kind == "body" and not victims.is_empty(): victims[-1]["before"] = before
	if kind == "player": _knock()

func _marked(d: float) -> void:
	mark = maxf(0.0, mark - d)
	_leaves.amount_ratio = 1.0 if mark > 0.0 else 0.55

func _slam(at: Vector3, big: bool) -> void:
	super(at,big)
	if not big: cooldown = 6.0
	_knock()

func _knock() -> void:
	if _bump < 0.1: return
	_bump = 0.0
	Sfx.at("hit_wood", _junk.global_position, 1.0, 0.61, 46.0)

func _omen(d: float) -> void:
	_omen_t -= d
	_creak -= d
	if cooldown > 0.0 or not Game.player or gap(Game.player.global_position) > 26.0: return
	if _omen_t <= 0.0:
		_omen_t = randf_range(2.3,5.6)
		Sfx.at("drip", global_position + Vector3.UP*randf_range(1,5), -7.0, 1.46, 26.0)
	if _creak <= 0.0:
		_creak = randf_range(19,39)
		Sfx.at("metal_groan", _junk.global_position, -10.0, 0.58, 43.0)

func _physics_process(d: float) -> void:
	var safe := cooldown > 0.0
	super(d)
	if not safe and cooldown > 0.0: _knock()
	_clock += d
	_bump += d
	_water_motion()

func _water_motion() -> void:
	_pose()
	_mat.set_shader_parameter("clock", _clock)
	var activity := 1.0 - smoothstep(2.2, 4.6, cooldown)
	for m in _pools:
		m.set_shader_parameter("clock", _clock)
		m.set_shader_parameter("pulse", _pulse)
		m.set_shader_parameter("activity", activity)
	_leaves.visible = _shim.visible
	hum.volume_db = -9.0 if _shim.visible else -34.0

func _release(v: Dictionary) -> void:
	var n = v["node"]
	if not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree(): return
	match v["kind"]:
		"lid", "rim":
			_drop_lid(v, n)
		"player":
			if not n.lifted: return
			n.lifted = false
			var to: Vector3 = v["to"]
			to.y = Game.world.ground(to.x, to.z) + 0.05
			n.teleport(Transform3D(Basis(Vector3.UP, n.yaw), to))
		"body":
			var before: Dictionary = v["before"]
			n.global_position = before["at"]
			if v["phase"] != "up":
				n.lift_end()
			else:
				n.collision_layer = before["layer"]
				n.state = before["state"]
				n.model.rotation = before["rotation"]

func sleep() -> void:
	# При перезапуску моменту жертви можуть ще бути в дереві, зокрема застигла кришка.
	for v in victims.duplicate(): _release(v)
	super()
	_clock = 0.0
	_bump = 2.0
	_creak = 14.0
	_omen_t = 2.0
	_tug = 0.0
	_lit = false
	_ring.rotation.y = 0.0
	_shim.visible = true
	_leaves.emitting = false
	_water_motion()

func wake() -> void:
	var asleep := process_mode == Node.PROCESS_MODE_DISABLED
	super()
	if asleep: _leaves.restart()
