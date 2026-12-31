class_name Attic extends Node3D
# Горище: місце, де падають угору. Майже невидиме.
# Осердя рве вгору. Край лише здригає: кришка котиться по колу й випадає назовні.
const CEIL := 13.0
const CORE := 0.72         # частка радіуса: осердя для кришки
const BITE := 0.85         # …і для листоноші: край ще прощає
const RIM := 0.4           # край сягає трохи далі за радіус
const HANG := 2.3          # на такій висоті зависає впіймана кришка
const MARK := 26.0         # стільки секунд місце лишається позначеним
const HURT := 40.0
var radius := 3.0
var roadside := false
var probe_only := false # повне коло від кришки, без підказки від самого наближення
var _rustle := 0.0
var mark := 0.0
var cooldown := 0.0        # «видих»: кілька секунд безпечно
var victims := []          # {node, vy, phase, t, spin, kind}
var hum: AudioStreamPlayer3D
var _leaves: GPUParticles3D
var _ring: MultiMeshInstance3D
const TRACE := 8.0
var _shim: MeshInstance3D
var _junk: Node3D
var _mat: ShaderMaterial
var _pulse := 0.0
signal took(node: Node3D)

func _ready() -> void:
	add_to_group("attics")
	hum = Sfx.attach("attic_hum", self, -9.0, true, 16.0)
	hum.position.y = 1.2
	_make_leaves()
	_make_shimmer()
	_make_junk()

func _make_leaves() -> void:
	_leaves = GPUParticles3D.new()
	_leaves.local_coords = true
	_leaves.amount = int(26 + radius * 6)
	_leaves.amount_ratio = 0.55
	_leaves.lifetime = 9.0
	_leaves.preprocess = 9.0
	_leaves.visibility_aabb = AABB(Vector3(-radius, -1, -radius), Vector3(radius * 2, CEIL + 2, radius * 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.1
	pm.emission_ring_radius = radius * 0.95
	pm.emission_ring_inner_radius = 0.0
	pm.direction = Vector3.UP
	pm.spread = 4.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, 0.22, 0)
	pm.angular_velocity_min = -60.0
	pm.angular_velocity_max = 60.0
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	_leaves.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.075)
	if roadside:
		_leaves.amount *= 2
		_leaves.lifetime = 4.0
		pm.initial_velocity_max = 0.31
		q.size *= 1.45
	q.subdivide_width = 2
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaf_up.gdshader")
	m.set_shader_parameter("leaf", load("res://moments/leaf.png"))
	q.material = m
	_leaves.draw_pass_1 = q
	add_child(_leaves)
	# Перші листки розкидані по всьому колу. Дзвін піднімає решту одразу.
	_ring = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 96
	for i in mm.instance_count:
		var a := TAU * ((i * 37) % 96) / 96.0
		var pos := Vector3(cos(a) * radius, 0.32 + 0.19 * sin(i * 3.7), sin(a) * radius)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 1.55), pos))
	_ring.multimesh = mm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)

func _make_shimmer() -> void:
	_shim = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius * 0.8
	c.bottom_radius = radius * 0.96
	c.height = CEIL
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 28
	c.rings = 1
	_shim.mesh = c
	_shim.position.y = CEIL * 0.5
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/attic.gdshader")
	_shim.material_override = m
	_mat = m
	_dim()
	_shim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shim)

func _make_junk() -> void:
	# Мотлох, що давно впав угору й висить під невидимою стелею.
	_junk = Node3D.new()
	_junk.position.y = CEIL
	add_child(_junk)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 31.0 + global_position.z * 17.0)
	var pool := ["old_tyre", "wooden_crate_01", "SchoolChair_01", "barrel_03", "dry_branches_medium_01", "dry_branches_medium_01"]
	for i in 3 + rng.randi() % 3:
		var p: String = pool[rng.randi() % pool.size()]
		var n: Node3D = load("res://assets/models/%s/%s.gltf" % [p, p]).instantiate()
		_junk.add_child(n)
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.8
		n.position = Vector3(cos(a) * r, -rng.randf_range(0.05, 0.3), sin(a) * r)
		n.rotation = Vector3(PI + rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		for mi in n.find_children("*", "GeometryInstance3D", true, false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sleep() -> void:
	# Момент скинуто: Горище зникає, але лишається в пам'яті.
	victims.clear()
	cooldown = 0.0
	mark = 0.0
	_near = false
	_ring.visible = false
	_leaves.amount_ratio = 0.55
	_pulse = 0.0
	_mat.set_shader_parameter("pulse", 0.0)
	hum.stream_paused = true
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED

func wake() -> void:
	_dim()
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	hum.stream_paused = false
	if not hum.playing: hum.play()

func _dim() -> void:
	_mat.set_shader_parameter("dim", 0.26 if Game.night else 1.0)

func gap(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() - radius

func inside_xz(p: Vector3) -> bool:
	return gap(p) < 0.0

func _physics_process(d: float) -> void:
	cooldown -= d
	if _pulse > 0.0:
		_pulse = maxf(_pulse - d * 0.85, 0.0)
	if mark > 0.0: _marked(d)
	var glow := maxf(_pulse * _pulse, 0.16 * clampf(mark / 3.0, 0.0, 1.0))
	if glow > 0.0 or _lit: _mat.set_shader_parameter("pulse", glow)
	_lit = glow > 0.0
	# прикмети вертаються за півтори секунди до того, як Горище знову хапає
	_shim.visible = cooldown <= 1.5
	_leaves.emitting = cooldown <= 1.5
	var distance := gap(Game.player.global_position) if Game.player != null else INF
	var close := distance <= (10.0 if roadside else TRACE)
	if roadside and cooldown <= 0.0:
		_rustle -= d
		if distance <= 9.0 and _rustle <= 0.0:
			Sfx.at("step_leaves", global_position + Vector3.UP, 4.0, 0.78, 36.0)
			_rustle = 1.4
	if close and not probe_only and cooldown <= 0.0: mark = maxf(mark, 0.5)
	_ring.visible = mark > 0.0 and cooldown <= 1.5
	if _ring.visible:
		_ring.multimesh.visible_instance_count = 96 if mark > 0.5 else (28 if roadside else 14)
		_ring.rotation.y += d * 0.18
	if cooldown <= 0.0:
		for n in get_tree().get_nodes_in_group("liftable"):
			if not (n is Node3D) or n.global_position.y > global_position.y + CEIL - 0.5: continue
			var g := gap(n.global_position)
			if g > RIM or _is_victim(n): continue
			if n is Lid:
				if n.held or n.dud: continue
				if g < -radius * (1.0 - CORE):
					probe(n.global_position)
					_grab(n, "lid")
				elif not _heads_in(n): _grab(n, "rim")
			elif g < -radius * 0.1: _grab(n, "body")
		var p = Game.player
		if p and not p.lifted and not p.dead and Game.playing and p.global_position.y < CEIL - 1.0: _feel(p, d)
	_omen(d)
	for v in victims.duplicate(): _step(v, d)

func probe(at: Vector3) -> void:
	if cooldown > 0.0: return
	var g := gap(at)
	if g > 3.0: return
	# Ближні краї відгукуються колом. Смуга листя лишається в межах поля.
	mark = maxf(mark, 12.0)
	if g > RIM + 0.45 or not Fx._mix: return
	var off := at - global_position
	off.y = 0.0
	var ground := global_position + off.limit_length(radius - 0.15)
	for side in [-0.12, 0.0, 0.12]:
		var pos := ground + Vector3(side, 0.06, -side)
		Fx._p(pos, Vector3(0.08, 1.6 + side * 3.0, 0), 0.11, 0.08, -1.55, 0.2, 1.8, -999, Color(0.62, 0.34, 0.09), 9, side + 0.2)

func _heads_in(l: Lid) -> bool:
	# Кришка ще в повітрі над краєм, але летить в осердя: край її не чіпає.
	var y := maxf(l.global_position.y - global_position.y, 0.0)
	if y < 0.08: return false
	var t := (l.linear_velocity.y + sqrt(maxf(l.linear_velocity.y * l.linear_velocity.y + 19.6 * y, 0.0))) / 9.8
	var a := Vector2(l.global_position.x - global_position.x, l.global_position.z - global_position.z)
	var v := Vector2(l.linear_velocity.x, l.linear_velocity.z) * t
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, a + v).length() < radius * CORE

var _lit := false
var _near := false
var _from := Vector3.ZERO   # звідки листоноша підійшов: туди його й викине
var _tug := 0.0
func _feel(p: Node3D, d: float) -> void:
	var g := gap(p.global_position)
	if g > 1.6:
		_near = false
		return
	if not _near:
		_near = true
		_from = p.global_position
	if p.god or g > RIM: return
	if g < -radius * (1.0 - BITE):
		_grab(p, "player")
		return
	# Край тягне за поли: ще мить, щоб відступити.
	_tug -= d
	p.shake(0.32)
	if _tug <= 0.0:
		_tug = 0.55
		Sfx.at("attic_grab", p.global_position + Vector3(0, 0.5, 0), -13.0, 1.7, 20.0)
		_dust(p.global_position, 7)

var _omen_t := randf_range(1.0, 7.0)
func _omen(d: float) -> void:
	# Для уважних: камінець на межі зривається вгору і цокає, падаючи.
	_omen_t -= d
	if _omen_t > 0.0 or cooldown > 0.0: return
	_omen_t = randf_range(4.0, 8.0)
	var p = Game.player
	if p == null or gap(p.global_position) > 14.0: return
	var a := randf() * TAU
	var at := global_position + Vector3(cos(a), 0.05, sin(a)) * radius * 0.97
	at.y = global_position.y + 0.05
	Sfx.at("hit_concrete", at, -19.0, 1.9, 18.0)
	if Fx._mix: Fx._p(at, Vector3(0, 0.8, 0), 0.035, 0.03, -2.2, 0.2, 1.5, -999, Color(0.3, 0.29, 0.27), 9, randf())
	_dust(at, 2)

func _dust(at: Vector3, n: int) -> void:
	if Fx._mix == null: return
	for i in n:
		var o := Vector3(randf_range(-.5, .5), randf() * 0.1, randf_range(-.5, .5))
		Fx._p(at + o, Vector3(0, randf_range(0.3, 1.2), 0), randf_range(0.03, 0.06), 0.03, -randf_range(2, 6), 0.5, randf_range(0.8, 1.4), -999, Color(0.36, 0.25, 0.12) * randf_range(0.7, 1.2), 9, randf())

var _mark_t := 0.0
func _marked(d: float) -> void:
	# Перевірене місце пам'ятає кинуте: листя стоїть по колу, доки не висне сила.
	mark -= d
	_mark_t -= d
	_leaves.amount_ratio = 1.0 if mark > 0.0 else 0.55
	if _mark_t > 0.0 or Fx._mix == null: return
	_mark_t = 0.16
	var a := randf() * TAU
	var at := global_position + Vector3(cos(a) * radius, 0.05, sin(a) * radius)
	Fx._p(at, Vector3(-sin(a) * 0.7, 0.25, cos(a) * 0.7), 0.05, 0.045, -0.25, 0.1, 2.4, -999, Color(0.5, 0.3, 0.12) * randf_range(0.7, 1.2), 9, randf())

func _is_victim(n: Node) -> bool:
	for v in victims:
		if is_instance_valid(v["node"]) and v["node"] == n: return true
	return false

func _grab(n: Node3D, kind: String) -> void:
	victims.append({"node": n, "vy": 0.0, "phase": "up", "t": 0.0, "spin": Vector3(randf_range(-3, 3), randf_range(-4, 4), randf_range(-3, 3)), "kind": kind})
	var at := n.global_position
	if kind in ["lid", "rim"]:
		n.held = true
		n.freeze = true
		mark = MARK
		# Дзенькіт іде з самої пастки: хто піде на нього, той у неї й ступить.
		Game.make_noise(global_position.lerp(Vector3(at.x, global_position.y, at.z), 0.25), 24.0, n)
	match kind:
		"rim":
			var o := at - global_position
			victims[-1]["a"] = atan2(o.z, o.x)
			victims[-1]["dir"] = 1.0 if (n.linear_velocity.cross(o)).y > 0.0 else -1.0
			victims[-1]["y"] = maxf(at.y, global_position.y + 0.3)
			Sfx.at("lid_roll", at, 2.0, 1.25, 45.0)
			Sfx.at("attic_grab", at, -12.0, 1.6, 40.0)
			_dust(at, 12)
		"lid":
			Sfx.at("attic_grab", at, -5.0, 1.0, 50.0)
			Sfx.at("lid_up", at, 0.0, 1.0, 50.0)
			_burst(at, false)
		"body":
			Sfx.at("attic_grab", at, -2.0, 1.0, 50.0)
			_burst(at, true)
			n.lift_begin(self)
		"player":
			Sfx.at("attic_grab", at, 0.0, 1.0, 50.0)
			_burst(at, true)
			n.lifted = true
			n.shake(1.2)
			victims[-1]["to"] = _way_out(at)
			mark = MARK
	took.emit(n)

func _way_out(at: Vector3) -> Vector3:
	# Викидає туди, звідки прийшов, — на тверде й не в сусіднє Горище.
	var o := _from - global_position
	o.y = 0.0
	if o.length() < 0.5: o = at - global_position
	o.y = 0.0
	o = o.normalized() if o.length() > 0.05 else Vector3.BACK
	var sp := get_world_3d().direct_space_state
	for turn in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, PI]:
		var to: Vector3 = global_position + o.rotated(Vector3.UP, turn) * (radius + 1.5)
		if get_tree().get_nodes_in_group("attics").any(func(a): return a != self and a.visible and a.gap(to) < 0.6): continue
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.4
		q.shape = s
		q.collision_mask = 1
		q.transform.origin = to + Vector3(0, 1.0, 0)
		if not sp.intersect_shape(q, 1).is_empty(): continue
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 4, 0), to + Vector3(0, 1.4, 0), 1)).is_empty(): continue
		return to
	return global_position + o * (radius + 1.5)

func _drop_lid(v: Dictionary, n: Lid) -> void:
	# Кришка випадає на край — її можна підібрати, не ступаючи в пастку.
	var o := Vector3(n.global_position.x - global_position.x, 0, n.global_position.z - global_position.z)
	o = o.normalized() if o.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var out := global_position + o * (radius + RIM + 0.7)
	out.y = global_position.y + 0.05
	n.freeze = false
	n.held = false
	n.landed = false
	n.dud = true
	n.linear_damp = 0.0
	n.linear_velocity = Lid.arc(n.global_position, out)
	victims.erase(v)

func _burst(at: Vector3, big: bool) -> void:
	# Усе легке довкола рветься вгору: вода з калюж, листя, пил. Так видно межі Горища.
	_pulse = 1.0
	if Fx._mix == null: return
	var g := global_position.y + 0.02
	for i in (46 if big else 34):
		var a := randf() * TAU
		var r := sqrt(randf()) * radius * 0.95
		var p := Vector3(global_position.x + cos(a) * r, g + randf() * 0.25, global_position.z + sin(a) * r)
		if i % 3: Fx._p(p, Vector3(0, randf_range(0.5, 3.5), 0), randf_range(0.016, 0.034), 0.012, -randf_range(12, 21), 0.1, randf_range(0.8, 1.15), -999, Color(0.78, 0.83, 0.84, 0.85), 5, 0.014, 1)
		else: Fx._p(p, Vector3(randf_range(-.3, .3), randf_range(0.4, 1.6), randf_range(-.3, .3)), randf_range(0.04, 0.075), 0.04, -randf_range(5, 11), 0.5, randf_range(1.2, 1.7), -999, Color(0.36, 0.23, 0.1) * randf_range(0.6, 1.2), 9, randf())
	for i in 5: Fx._p(Vector3(at.x, g + 0.1, at.z) + Vector3(randf_range(-.6, .6), 0, randf_range(-.6, .6)), Vector3(0, randf_range(1.5, 4.0), 0), 0.25, randf_range(0.9, 1.5), -7.0, 0.6, randf_range(0.7, 1.1), -999, Color(0.55, 0.55, 0.53, 0.3), i % 4, randf())
	for i in 2: Fx._p(Vector3(at.x, g + 0.02, at.z), Vector3.ZERO, 0.2, radius * (1.0 - 0.35 * i), 0, 1, 0.45 + 0.2 * i, -999, Color(0.75, 0.8, 0.8, 0.5), 12, 0, 2)

func _slam(at: Vector3, big: bool) -> void:
	# Невидима стеля йде брижами від удару.
	if Fx._mix == null: return
	for i in 3: Fx._p(Vector3(at.x, global_position.y + CEIL - 0.02, at.z), Vector3.ZERO, 0.1, (3.4 if big else 2.2) - 0.5 * i, 0, 1, 0.5 + 0.28 * i, -999, Color(0.12, 0.13, 0.14, 0.6), 12, 0, 2)
	for i in (10 if big else 5): Fx._p(at, Vector3(randf_range(-3, 3), -randf_range(0, 1.0), randf_range(-3, 3)), 0.05, 0.3, 0.6, 2.0, randf_range(0.6, 1.2), -999, Color(0.45, 0.43, 0.4, 0.45), i % 4, randf())

func _step(v: Dictionary, d: float) -> void:
	if not is_instance_valid(v["node"]):
		victims.erase(v)
		return
	v["t"] += d
	match v["kind"]:
		"rim": _step_rim(v, v["node"], d)
		"lid": _step_lid(v, v["node"], d)
		"body": _step_body(v, v["node"], d)
		"player": _step_player(v, v["node"], d)

func _step_rim(v: Dictionary, n: Lid, d: float) -> void:
	# Здригнулась, покотилась по межі, зависла — і випала.
	var t: float = v["t"]
	v["a"] += v["dir"] * d * 1.5 * (1.0 - smoothstep(1.4, 2.2, t))
	v["y"] = lerpf(v["y"], global_position.y + 0.85, 1.0 - exp(-d * 3.0))
	var r := radius * 0.97
	n.global_position = global_position + Vector3(cos(v["a"]) * r, v["y"] - global_position.y + sin(t * 31.0) * 0.03, sin(v["a"]) * r)
	n.global_basis = Basis(Vector3.UP, -v["a"]) * Basis(Vector3.BACK, PI * 0.5 + sin(t * 23.0) * 0.22) * Basis(Vector3.UP, t * 9.0)
	if fmod(t, 0.2) < d: _dust(n.global_position - Vector3(0, 0.7, 0), 2)
	if t > 3.0: _drop_lid(v, n)

func _step_lid(v: Dictionary, n: Lid, d: float) -> void:
	var t: float = v["t"]
	var top := global_position.y + CEIL - 0.03
	match v["phase"]:
		"up":
			v["vy"] += 21.0 * d
			n.global_position.y += v["vy"] * d
			n.global_basis = n.global_basis.rotated(Vector3.UP, 14.0 * d).orthonormalized()
			if n.global_position.y >= top:
				n.global_position.y = top
				_next(v, "hang")
				_slam(Vector3(n.global_position.x, top, n.global_position.z), false)
				n.global_basis = Basis(Vector3.UP, randf() * TAU)
				n.crush()
		"hang":
			n.global_position.y = top - absf(sin(t * 40.0)) * 0.05
			if t > 0.7:
				Sfx.at("attic_release", n.global_position, -4.0, 1.3, 50.0)
				_next(v, "sink")
		"sink":
			# Спускається до очей і висить, поволі крутячись: сюди — ні.
			n.global_position.y = lerpf(n.global_position.y, global_position.y + HANG, 1.0 - exp(-d * 2.6))
			n.global_basis = Basis(Vector3.UP, t * 2.4) * Basis(Vector3.RIGHT, 0.5 + sin(t * 1.7) * 0.25)
			v["ring"] = v.get("ring", 2.0) - d
			if v["ring"] <= 0.0:
				v["ring"] = 3.2
				Sfx.at("lid_land", n.global_position, -12.0, 0.75, 40.0)
				Game.make_noise(Vector3(n.global_position.x, global_position.y, n.global_position.z).lerp(global_position, 0.75), 16.0, n)
			if t > MARK - 2.0: _drop_lid(v, n)

func _next(v: Dictionary, phase: String) -> void:
	v["phase"] = phase
	v["t"] = 0.0
	v["vy"] = 0.0

func _step_body(v: Dictionary, n: Node3D, d: float) -> void:
	var top := global_position.y + CEIL - 1.2
	match v["phase"]:
		"up":
			v["vy"] += 13.0 * d
			n.global_position.y += v["vy"] * d
			n.global_position += Vector3(global_position.x - n.global_position.x, 0, global_position.z - n.global_position.z) * 0.25 * d
			n.lift_spin(v["spin"] * d)
			if n.global_position.y >= top:
				n.global_position.y = top
				_next(v, "hang")
				_slam(Vector3(n.global_position.x, top + 1.2, n.global_position.z), true)
				Sfx.at("attic_slam", n.global_position, 3.0, 1.0, 80.0)
				Sfx.at("body_crunch", n.global_position, 1.0, 1.0, 60.0)
				Fx.blood(n.global_position + Vector3(0, 0.96, 0), Vector3.DOWN, true)
				n.lift_slam()
				if Game.player: Game.player.shake(clampf(1.0 - Game.player.global_position.distance_to(global_position) / 25.0, 0.0, 0.35))
		"hang":
			if v["t"] < 2.4 and randf() < d * 6.0: Fx.blood(n.global_position, Vector3.DOWN)
			if v["t"] > 2.4:
				_next(v, "down")
				cooldown = 6.0
				Sfx.at("attic_release", global_position + Vector3(0, 6, 0), 0.0, 1.0, 50.0)
		"down":
			v["vy"] -= 13.0 * d
			n.global_position.y += v["vy"] * d
			var g := 0.0
			if Game.world and Game.world.has_method("ground"): g = Game.world.ground(n.global_position.x, n.global_position.z)
			n.lift_spin(v["spin"] * d * 0.4)
			if n.global_position.y <= g:
				n.global_position.y = g
				Sfx.at("body_fall", n.global_position, 2.0, 1.0, 50.0)
				Fx.blood(n.global_position + Vector3(0, 0.2, 0), Vector3.UP, true)
				Fx.puff(n.global_position, Color(0.3, 0.26, 0.2), 1.6)
				n.lift_end()
				victims.erase(v)

func _step_player(v: Dictionary, p: Node3D, d: float) -> void:
	# Листоношу рве вгору, трусить і жбурляє назад. Боляче, але живий — як лишилось здоров'я.
	match v["phase"]:
		"up":
			v["vy"] = minf(v["vy"] + 22.0 * d, 7.5)
			p.global_position.y += v["vy"] * d
			p.pitch = lerpf(p.pitch, -0.9, d * 3.0)
			if p.global_position.y > global_position.y + 4.6:
				_next(v, "hang")
				v["at"] = p.global_position
		"hang":
			p.shake(0.9)
			var t: float = v["t"]
			p.global_position = v["at"] + Vector3(sin(t * 37.0), sin(t * 29.0) * 0.6, cos(t * 33.0)) * 0.06
			if t > 0.75:
				_next(v, "down")
				v["at"] = p.global_position
				Sfx.at("attic_slam", p.global_position, -3.0, 1.3, 50.0)
				Sfx.at("attic_release", p.global_position, 0.0, 1.2, 50.0)
		"down":
			var k := clampf(v["t"] / 0.85, 0.0, 1.0)
			var a: Vector3 = v["at"]
			var b: Vector3 = v["to"]
			b.y = Game.world.ground(b.x, b.z) if Game.world else 0.0
			p.global_position = Vector3(lerpf(a.x, b.x, k), lerpf(a.y, b.y, k * k) + 0.05, lerpf(a.z, b.z, k))
			p.pitch = lerpf(p.pitch, 0.1, d * 5.0)
			if k >= 1.0:
				victims.erase(v)
				p.lifted = false
				p.velocity = Vector3.ZERO
				_near = false
				Sfx.at("body_fall", p.global_position, 2.0, 1.0, 50.0)
				Fx.puff(p.global_position, Color(0.4, 0.36, 0.3), 1.4)
				p.shake(1.3)
				p.damage(HURT, Vector3.ZERO, "attic")
