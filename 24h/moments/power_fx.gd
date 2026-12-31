class_name PowerFx extends Node3D
# Світові координати. Два пакети на весь двір, навіть коли б'є кількох одразу.
const WIRE := Color(0.61, 0.81, 1.0)
const MIST := Color(0.83, 0.87, 0.92, 0.085)
const SMOKE := Color(0.205, 0.19, 0.18, 0.75)

class Bolt:
	var a: Vector3
	var b: Vector3
	var left := 0.0
	var flash: OmniLight3D

class Ember:
	var pos: Vector3
	var vel: Vector3
	var floor_y: float
	var left := 0.0
	var width: float
	var trail: float

class Plume:
	var body: Node3D
	var pos: Vector3
	var left := 0.0
	var delay := 0.0

var _bolts: Array[Bolt] = []
var _embers: Array[Ember] = []
var _plumes: Array[Plume] = []
var _lines: MultiMesh
var _fog: MultiMesh
var _fog_mat: ShaderMaterial
var _used := 0
var _ib := 0
var _ie := 0
var _ip := 0
var _im := 0
var _now := 0.0
var _until := 0.0
var _center: Vector3
var _radius := 0.0
var _wave := 0.0
var _period := 0.0
var _angles := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

func _pool(count: int, mat: Material) -> MultiMesh:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = count
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-150, -20, -150), Vector3(300, 80, 300))
	add_child(node)
	return mm

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var ribbon := ShaderMaterial.new()
	ribbon.shader = preload("res://shaders/power_ribbon.gdshader")
	ribbon.render_priority = 3
	_lines = _pool(768, ribbon)
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = preload("res://shaders/fx_mix.gdshader")
	_fog_mat.set_shader_parameter("atlas", load("res://player/vm/fx/atlas.png"))
	_fog = _pool(64, _fog_mat)
	for i in 6:
		var bolt := Bolt.new()
		bolt.flash = OmniLight3D.new()
		bolt.flash.light_color = WIRE
		bolt.flash.shadow_enabled = false
		bolt.flash.omni_range = 3.4
		add_child(bolt.flash)
		_bolts.append(bolt)
	for i in 144: _embers.append(Ember.new())
	for i in 8: _plumes.append(Plume.new())
	_angles.resize(13)
	clear()

func clear() -> void:
	_radius = 0.0
	_until = 0.0
	_im = 0
	for b in _bolts:
		b.flash.hide()
		b.left = 0.0
	for e in _embers: e.left = 0.0
	for p in _plumes:
		p.body = null
		p.left = 0.0
	if _lines: _lines.visible_instance_count = 0
	if _fog: _fog.visible_instance_count = 0
	set_process(false)

func arc(from: Vector3, to: Vector3, secs := 0.12) -> void:
	if secs <= 0.0: return
	var b := _bolts[_ib]
	_ib = (_ib + 1) % _bolts.size()
	b.a = from
	b.b = to
	b.left = secs
	b.flash.position = (from + to) * 0.5 + Vector3.UP * 0.17
	b.flash.light_energy = 2.6
	b.flash.show()
	set_process(true)

func field(center: Vector3, r: float) -> void:
	if _radius <= 0.0: _period = 0.0
	_center = center
	_radius = r
	set_process(true)

func field_off() -> void:
	_radius = 0.0
	if _lines: _lines.visible_instance_count = 0

func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))

func shock(at: Vector3) -> void:
	var side := _radial(_rng.randf() * TAU)
	arc(at + side * 0.43 + Vector3.UP * 0.035, at - side * 0.17 + Vector3.UP * 0.46)
	arc(at - side * 0.42 + Vector3.UP * 0.04, at + side * 0.18 + Vector3.UP * 0.27, 0.17)
	for i in 6: _puff(at + side * _rng.randf_range(-0.3, 0.3), SMOKE, 1.25)

func sparks(at: Vector3, n := 36) -> void:
	var floor_y := minf(at.y, Terrain.height(at.x, at.z)) + 0.015
	for i in mini(n, _embers.size()):
		var e := _embers[_ie]
		_ie = (_ie + 1) % _embers.size()
		e.pos = at
		e.floor_y = floor_y
		e.vel = _radial(_rng.randf() * TAU) * _rng.randf_range(0.5, 3.6)
		e.vel.y = _rng.randf_range(0.4, 4.1)
		e.left = _rng.randf_range(0.44, 1.12)
		e.width = _rng.randf_range(0.0028, 0.006)
		e.trail = _rng.randf_range(0.011, 0.038)
	set_process(true)

func burn(node_or_pos) -> void:
	var p := _plumes[_ip]
	_ip = (_ip + 1) % _plumes.size()
	p.body = node_or_pos if node_or_pos is Node3D else null
	p.pos = p.body.global_position if p.body else node_or_pos
	p.left = 4.0
	p.delay = 0.0
	set_process(true)

func _puff(at: Vector3, tint: Color, life: float, size := Vector3(0.085, 0.46, -0.12)) -> void:
	var v := _radial(_rng.randf() * TAU) * 0.15 + Vector3.UP * _rng.randf_range(0.38, 0.68)
	_fog.set_instance_transform(_im, Transform3D(v, size, Vector3(0.8, life, -999), at))
	_fog.set_instance_color(_im, tint)
	_fog.set_instance_custom_data(_im, Color(_now, _rng.randi_range(0, 3), _rng.randf(), 0))
	_im = (_im + 1) % _fog.instance_count
	_fog.visible_instance_count = mini(_fog.instance_count, _fog.visible_instance_count + 1)
	_until = maxf(_until, _now + life)

func _line(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	if _used >= _lines.instance_count: return
	var half := (b - a) * 0.5
	_lines.set_instance_transform(_used, Transform3D(half, Vector3.UP, Vector3.BACK, a + half))
	_lines.set_instance_custom_data(_used, Color(width, 0, 0, 0))
	_lines.set_instance_color(_used, col)
	_used += 1

func _jag(a: Vector3, b: Vector3, spread: float, width: float, tint: Color, count: int) -> void:
	var prev := a
	for j in range(1, count + 1):
		var p := a.lerp(b, float(j) / count)
		if j < count:
			p += _radial(_rng.randf() * TAU) * _rng.randf() * spread
			p.y += _rng.randf_range(-0.25, 0.95) * spread
		_line(prev, p, width * _rng.randf_range(0.7, 1.3), tint)
		prev = p

func _field_step(d: float) -> void:
	_wave += d
	if _wave >= _period:
		_wave = 0.0
		_period = _rng.randf_range(0.5, 1.2)
		for i in _angles.size(): _angles[i] = _rng.randf() * TAU
		# Пара тонка: кілька блідих пасом над водою, а не один клубок.
		for i in 3: _puff(_center + _radial(_rng.randf() * TAU) * _rng.randf_range(0.05, 0.6), MIST, _rng.randf_range(1.3, 2.1), Vector3(0.05, 0.36, -0.1))
	# Дві брижі в калюжі. Далі хвиля розпадається на короткі відтинки.
	for k in 2:
		var r := _wave * 1.55 - k * 0.19
		if r <= 0.0 or r >= 1.5: continue
		var c := Color(0.6, 0.7, 0.76)
		var prev := _center + Vector3.RIGHT * r
		for i in range(1, 49):
			var angle := TAU * i / 48.0
			var glint := sin(angle * 3 + k + _angles[0]) * cos(angle * 5 - r)
			var p := _center + _radial(angle) * r * (1.0 + 0.021 * glint)
			c.a = (0.048 + 0.045 * glint) * (1.0 - r / 1.5)
			_line(prev, p, 0.009, c)
			prev = p
	for i in _angles.size():
		var t := _wave / 0.46 - (i % 4) * 0.063
		if t <= 0.0 or t > 1.0: continue
		var dir := _radial(_angles[i])
		var a := _center + dir * _radius * t
		var b := a + dir.cross(Vector3.UP) * _rng.randf_range(0.15, 0.49)
		var strength := _rng.randf_range(0.07, 0.31) * smoothstep(0.0, 0.19, t)
		_jag(a, b, 0.045, 0.007, Color(0.59, 0.74, 0.82, strength), 7)

func _process(d: float) -> void:
	_now += d
	_used = 0
	if _radius > 0.0: _field_step(d)
	for b in _bolts:
		if b.left <= 0.0: continue
		b.left -= d
		b.flash.visible = b.left > 0.0
		if b.left <= 0.0: continue
		b.flash.light_energy = 2.8 * minf(1.0, b.left * 18.0) * _rng.randf_range(0.6, 1.0)
		var spread := clampf(b.a.distance_to(b.b) * 0.09, 0.025, 0.16)
		for k in 3:
			_jag(b.a, b.b, spread * (1.0 + k * 0.42), 0.012 if k == 0 else 0.005, WIRE if k == 0 else Color(WIRE, 0.46), 16)
	for e in _embers:
		if e.left <= 0.0: continue
		e.left -= d
		e.vel.y -= 9.81 * d
		e.pos += e.vel * d
		if e.pos.y < e.floor_y:
			e.pos.y = e.floor_y
			e.vel *= Vector3(0.72, -0.48, 0.72)
		var heat := clampf(e.left * 2.0, 0.0, 1.0)
		_line(e.pos, e.pos - e.vel * e.trail, e.width, Color(1, 0.13 + 0.43 * heat, 0.09 * heat, heat))
	for p in _plumes:
		if p.left <= 0.0: continue
		p.left -= d
		p.delay -= d
		if p.delay > 0.0 or p.left < 0.1: continue
		if is_instance_valid(p.body): p.pos = p.body.global_position
		_puff(p.pos + Vector3.UP * 0.21, SMOKE, minf(1.3, p.left))
		p.delay = 0.14
	_lines.visible_instance_count = _used
	_fog_mat.set_shader_parameter("now", _now)
	if _now >= _until: _fog.visible_instance_count = 0
	if _used == 0 and _radius <= 0.0 and _now >= _until: set_process(false)
