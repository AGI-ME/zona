extends RefCounted
# У воді немає тіла чи колайдера. Лише слід у стеблах і звук.
enum { WAIT, WALK, BACK, RUSH, QUIET, GONE }
const FLAT := Vector3(1, 0, 1)
var mode := WAIT
var pos := Vector3.INF
var force := 0.0
var first := -1.0
var paused := false
var _side := Vector3.ZERO
var _offset := Vector3.ZERO
var _track := 0.0
var _velocity := Vector3.ZERO
var _end := Vector3.ZERO
var _still := 0.0
var _watch := 0.0
var _retreat := 0.0
var _step := 0.0
var _until := 8.0
var _noticed := false
var _remark := false
var _m: Moment
var _p: Player
var _f: Foliage

func start(m: Moment) -> void:
	_m = m
	_p = Game.player
	_f = Game.world.foliage
	Game.noise.connect(_noise)
	_p.weapon_fired.connect(_shot)
	_p.died.connect(stop)

func stop(_cause := "") -> void:
	if Game.noise.is_connected(_noise): Game.noise.disconnect(_noise)
	if _p and _p.weapon_fired.is_connected(_shot): _p.weapon_fired.disconnect(_shot)
	if _p and _p.died.is_connected(stop): _p.died.disconnect(stop)
	mode = GONE
	force = 0.0
	if _f: _f.disturb_reeds(Vector4.ZERO)

func _noise(at: Vector3, loud: float, who: Node) -> void:
	if mode != WALK or not who is Lid or loud < 20.0: return
	var to := (at - _p.global_position) * FLAT
	if to.normalized().dot((pos - _p.global_position).normalized()) < 0.72: return
	mode = RUSH
	_end = Vector3(at.x, Terrain.WATER_Y, at.z)

func _shot(_kind: String) -> void:
	if mode not in [WALK, RUSH, BACK] or _aim() < 0.88: return
	_splash()
	_side = ((pos - _p.global_position) * FLAT).normalized()
	mode = GONE
	force = maxf(force, 0.05)
	_until = _m.time + 0.7

func _splash() -> void:
	Fx.splash(pos)
	Sfx.at("step_water", pos, 6.0, 0.55, 40.0)

func _aim() -> float:
	return _p.aim_dir().dot((pos + Vector3.UP * 0.85 - _p.eye_pos()).normalized())

func _fits() -> bool:
	return _m.state == "active" and mode == WALK

# Беремо справжній пучок із густої клітинки. Поворот голови не рухає слід.
func _find(me: Vector3, side: Vector3) -> Vector3:
	var center := me + side * 6.2
	var cell := Vector2i(floori(center.x / 2.0), floori(center.z / 2.0))
	var best := Vector3.INF
	var score := -INF
	for x in range(-2, 3):
		for z in range(-2, 3):
			var roots: PackedVector3Array = _f.reeds.get(cell + Vector2i(x, z), PackedVector3Array())
			if roots.is_empty(): continue
			# Поодиноке стебло руху не покаже: рахуємо, скільки їх довкола.
			var mass := 0
			for i in range(-1, 2):
				for j in range(-1, 2): mass += _f.reeds.get(cell + Vector2i(x + i, z + j), PackedVector3Array()).size()
			if mass < 6: continue
			for root in roots:
				var r := me.distance_squared_to(root)
				if r < 25.0 or r > 60.0: continue
				# Ближчий очерет не має затуляти слід.
				var cover := 0
				for k in [0.3, 0.5, 0.7]:
					var q := me.lerp(root, k)
					cover += _f.reeds.get(Vector2i(floori(q.x / 2.0), floori(q.z / 2.0)), PackedVector3Array()).size()
				var rank := mini(mass, 16) * 0.4 - cover * 0.5 - root.distance_squared_to(center) * 0.15
				if rank > score:
					best = root
					score = rank
	return best

func _appear(me: Vector3, v: Vector3) -> void:
	_until = _m.time + 0.3
	if me.x > -60.0 or not _m.region_has(me) or _p.surface() != "water": return
	if first < 0.0:
		if v.length_squared() < 0.04 or _p.current != "device": return
		_side = v.normalized().cross(Vector3.UP)
	var root := _find(me, _side)
	if first < 0.0:
		var other := _find(me, -_side)
		if other.is_finite() and (not root.is_finite() or randf() < 0.5): root = other
	elif not root.is_finite():
		# Біля краю води шукаємо далі вздовж того самого берега.
		for angle in [-0.64, 0.64]:
			root = _find(me, _side.rotated(Vector3.UP, angle))
			if root.is_finite(): break
	if not root.is_finite(): return
	if first < 0.0: first = _m.time
	pos = root
	_offset = (pos - me) * FLAT
	_side = _offset.normalized()
	_track = 1.0
	_still = 0.0
	_watch = 0.0
	_step = 0.0
	paused = false
	_velocity = v
	mode = WALK

func tick(d: float) -> void:
	if not _f or _p.dead or (mode == GONE and force <= 0.0): return
	var me := _p.global_position
	var v := _p.velocity * FLAT
	if mode in [WAIT, QUIET] and _m.time >= _until: _appear(me, v)
	var want := 0.0
	match mode:
		WALK:
			_walk(me, v, d)
			want = 1.0 - smoothstep(0.44, 0.68, _still)
		BACK:
			# Відступ видно й тоді, коли гравець роздивлявся нерухомий очерет.
			pos += _side * d * 2.5
			_retreat -= d
			want = 0.65 * smoothstep(0.0, 0.45, _retreat)
			if _retreat <= 0.0:
				_side = -_side
				mode = QUIET
		GONE:
			pos += _side * d * 7.0
			want = smoothstep(0.0, 0.7, _until - _m.time)
		RUSH:
			pos = pos.move_toward(_end, d * 13.0)
			want = 1.35
			if pos == _end:
				_splash()
				mode = QUIET
				_until = _m.time + randf_range(12.0, 18.0)
	if force == 0.0 and want == 0.0: return
	force = move_toward(force, want, d * (7.0 if mode == RUSH or _still > 0.45 else 2.8))
	_f.disturb_reeds(Vector4(pos.x, pos.y, pos.z, force) if force > 0.0 else Vector4.ZERO)

func _walk(me: Vector3, v: Vector3, d: float) -> void:
	if not _noticed and _m.time >= first + 6.0:
		_noticed = true
		_m.cue("m2_beside_1", false, 0.0, _fits)
	_watch = _watch + d if me.distance_squared_to(pos) < 256.0 and _aim() > 0.98 else 0.0
	if _watch > 1.5:
		mode = BACK
		_retreat = 0.65
		_until = _m.time + randf_range(4.0, 7.0)
		return
	if v.length_squared() > 0.04:
		_still = 0.0
		_velocity = v
		_track -= d
		if _track <= 0.0:
			_track = 0.55
			if not _m.region_has(me) or _p.surface() != "water":
				mode = QUIET
				_until = _m.time + 0.6
				return
			var side := v.normalized().cross(Vector3.UP)
			if side.dot(_side) < 0: side = -side
			var root := _find(me, side)
			if root.is_finite(): _offset = (root - me) * FLAT
		var delta := (pos - me) * FLAT
		_side = delta.normalized()
		pos += delta.move_toward(_offset, d * 1.4) - delta
	else: _still += d
	paused = _still >= 0.7
	if paused:
		if not _remark and not _velocity.is_zero_approx():
			_remark = true
			_m.cue("m2_beside_2", false, 0.0, func(): return _fits() and paused)
		return
	pos += _velocity * d * (1.0 - _still / 0.7)
	_step -= d
	if _step <= 0.0 and _still < 0.4 and not _velocity.is_zero_approx():
		Sfx.at("step_water", pos, 3.0, randf_range(0.58, 0.7), 34.0)
		Sfx.at("step_leaves", pos + Vector3.UP, 0.0, 0.74, 28.0)
		Fx.puff(pos + Vector3(randf_range(-0.4, 0.4), 2.1, randf_range(-0.4, 0.4)), Color(0.62, 0.56, 0.44), 0.55)     # пух із китиць
		_step = randf_range(0.52, 0.78)
