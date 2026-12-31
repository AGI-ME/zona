extends Node3D

signal fell(first: bool)
signal rose
signal took(node: Node3D)

const SIZE := Vector3(4.04, 2.85, 5.5)
const BREATH := 9.0
var box := AABB(Vector3.ZERO, SIZE)
var breathing_out := false
var left := 0.0
var lamp_broken := false
var _caught := {}
var _grace := 0.0
var _age := 2.0
var _wake: Area3D

func setup(center: Vector3) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	global_position = center
	box.position = center - Vector3(SIZE.x, 0, SIZE.z) * 0.5
	if not _wake:
		_furnish()
		_threshold()
		_wake = Area3D.new()
		_wake.collision_layer = 0
		_wake.collision_mask = 2
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 30.0
		shape.shape = sphere
		_wake.add_child(shape)
		_wake.body_entered.connect(_distance.bind(true))
		_wake.body_exited.connect(_distance.bind(false))
		add_child(_wake)
	reset()
	_distance(Game.player, Game.player != null and center.distance_to(Game.player.global_position) <= 30.0)

func _distance(body: Node, near_room: bool) -> void:
	if body != Game.player: return
	set_physics_process(near_room)
	_signs.visible = near_room
	_hum.stream_paused = not near_room or breathing_out

func reset() -> void:
	calm_state(false)

func calm_state(broken: bool) -> void:
	_release()
	lamp_broken = broken
	breathing_out = false
	left = 0.0
	_age = 2.0
	_grace = 0.0
	_pose_reset()
	if _hum: _hum.stream_paused = not is_physics_processing()

func _exit_tree() -> void:
	_release()

func _release() -> void:
	for n in _caught:
		if not is_instance_valid(n) or n.is_queued_for_deletion(): continue
		if n is Lid:
			n.queue_free()
		elif n == Game.player:
			n.lifted = false
			n.velocity = Vector3.ZERO
		elif n.is_inside_tree():
			n.global_position.y = box.position.y
			n.lift_end()
	_caught.clear()

var _stale := {}          # кришки, що вже лежали в кімнаті, коли все рушило вгору: нового видиху не дають

func _fall() -> void:
	# Усе падає — і листоноша теж, якщо стелі ще не торкнувся.
	var p = Game.player
	if _caught.has(p) and not _caught[p].hit:
		_caught.erase(p)
		p.lifted = false
		p.velocity = Vector3.ZERO
	var first := not lamp_broken
	breathing_out = true
	lamp_broken = true
	_hit = false
	_hum.stream_paused = true
	if _flame: _flame.hide()
	left = BREATH
	_age = 0.0
	# Нова кришка може вдарити, коли важкі речі ще летять угору.
	for f in _items:
		f.start = f.pivot.transform
		f.fall = sqrt(2.0 * maxf(0.0, f.start.origin.y - f.low.origin.y) / 9.8)
	Sfx.at("house_fall", global_position, 0.0, 1.0, 50.0)
	if first: Sfx.at("house_glass", global_position)
	fell.emit(first)

func _physics_process(d: float) -> void:
	_age += d
	_grace = maxf(0, _grace - d)
	if breathing_out:
		var prev := left
		left = maxf(0, left - d)
		if prev > 3.0001 and left <= 3.0001: Sfx.at("house_omen", global_position)
		if left < 0.0001:
			left = 0.0
			breathing_out = false
			_grace = 0.5
			_stale.clear()
			for n in get_tree().get_nodes_in_group("liftable"):
				if n is Lid and _inside(n): _stale[n] = true
			_age = 0.0
			_hum.stream_paused = false
			for f in _items:
				if f.body: f.body.collision_layer = 0
			Sfx.at("house_rise", global_position)
			rose.emit()
	_drift(d)
	if breathing_out or _age < 1.4: _animate(d)
	if not breathing_out: _scan()
	for n in _caught.keys():
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			_caught.erase(n)
		elif _caught.has(n):
			_step(n, _caught[n], d)

func _inside(n: Node3D) -> bool:
	var at := n.global_position
	at.y += 0.04 if not n is Lid else 0.0
	return box.has_point(at)

func _scan() -> void:
	for n in get_tree().get_nodes_in_group("liftable"):
		if _caught.has(n) or n.is_queued_for_deletion() or not _inside(n): continue
		if n is Lid:
			if n.dud or n.held: continue
		elif not n.has_method("lift_begin") or n.get("state") in ["dead", "lifted"]: continue
		_take(n)
	var p = Game.player
	if p and Game.playing and not p.god and not p.dead and not p.lifted and _inside(p):
		if _grace > 0.0001:
			p.shake(0.35)
			p.velocity.y = maxf(p.velocity.y, 0.9)
		else: _take(p)

func _take(n: Node3D) -> void:
	_caught[n] = {"time": 0.0, "start": n.global_position, "hit": false, "trigger": not _stale.has(n)}
	Sfx.at("attic_grab", n.global_position)
	if n is Lid:
		n.held = true
		n.linear_velocity = Vector3.ZERO
		n.angular_velocity = Vector3.ZERO
		n.freeze = true
		Game.make_noise(n.global_position, 24.0, n)
		Sfx.at("lid_up", n.global_position)
	elif n == Game.player:
		Game.player.lifted = true
		Game.player.shake(1.2)
	else: n.lift_begin(self)
	took.emit(n)

func _step(n: Node3D, v: Dictionary, d: float) -> void:
	v.time += d
	var t: float = v.time
	var lid := n is Lid
	var player: bool = n == Game.player
	var top := box.end.y - (0.03 if lid else (1.82 if player else 1.2))
	if not v.hit:
		n.global_position.y = minf(top, v.start.y + (10.5 if lid or player else 6.5) * t * t)
		if lid: n.global_basis = Basis(Vector3.UP, t * 14)
		elif player: Game.player.pitch = lerpf(Game.player.pitch, -0.9, d * 3)
		else: n.lift_spin(Vector3(3.5, 4, 1) * d)
		if n.global_position.y < top - 0.001: return
		v.hit = true
		v.time = 0.0
		if lid:
			n.crush()
			v.drop = _lid_drop(n.global_position)
			if v.trigger and not breathing_out: _fall()
			return
		Sfx.at("attic_slam", n.global_position)
		if player:
			_caught.erase(n)
			Game.player.lifted = false
			Game.player.velocity = Vector3.ZERO
			Game.player.damage(1000.0, Vector3.ZERO, "attic")
		else:
			Sfx.at("body_crunch", n.global_position)
			Fx.blood(n.global_position + Vector3.UP, Vector3.DOWN, true)
			n.lift_slam()
		return
	var down := t - (0.06 if lid else 2.4)
	if down <= 0: return
	var floor_y := box.position.y + (0.025 if lid else 0.0)
	if lid:
		# Відскік убік, щоб кришку не накрило столом.
		n.global_position = v.start.lerp(v.drop, minf(1.0, down / 0.7))
	n.global_position.y = maxf(floor_y, top - 4.9 * down * down)
	if n.global_position.y > floor_y + 0.001: return     # float32 проти float64: рівності тут не буває
	_caught.erase(n)
	if lid:
		n.dud = true
		n.held = false
		n.landed = true
		n.freeze = false
		n.linear_velocity = Vector3.ZERO
		n.angular_velocity = Vector3.ZERO
	else:
		Sfx.at("body_fall", n.global_position)
		n.lift_end()

func _lid_drop(at: Vector3) -> Vector3:
	for f in _items:
		if not f.body or not _overlaps(f, at, 0.10): continue
		var pos := at - global_position
		var a := Vector3(clampf(pos.x, -1.85, 1.07), 0, 0.8)
		var b := Vector3(1.07, 0, clampf(pos.z, -2.5, 0.8))
		return global_position + (a if a.distance_squared_to(pos) < b.distance_squared_to(pos) else b)
	return at

const PROPS := "res://world/geo/house_props.glb"
var _items: Array[Dictionary] = []
var _flame: Node3D
var _hit := false

func _furnish() -> void:
	var source: Node3D
	if ResourceLoader.exists(PROPS):
		source = load(PROPS).instantiate()
		Mats.apply(source)
	# Координати від центра підлоги. Вільна смуга z=0.3..1.3, далі x=0.57..1.57.
	_item(source, "rug", Vector3(1.8,0.012,2.4), Vector3.ZERO, Vector2(-0.1,0.4), 0, 0.08)
	_item(source, "table", Vector3(1.1,0.75,1.1), Vector3(0,0.012,0), Vector2(-0.25,-0.39), 0, -0.12, true)
	_item(source, "chair_a", Vector3(0.46,0.9,0.48), Vector3(-0.81,0.012,0), Vector2(-1.36,-0.25), PI/2, 0.22, true)
	_item(source, "chair_b", Vector3(0.46,0.9,0.48), Vector3(0.81,0.012,0), Vector2(-0.16,-1.48), -PI/2, 0.04, true)
	_item(source, "sideboard", Vector3(1.2,1.5,0.42), Vector3(-1.15,0,-2.42), Vector2(-1.24,-1.81), 0, 0.08, true)
	_item(source, "bookcase", Vector3(0.9,1.8,0.3), Vector3(-1.79,0,1.99), Vector2(-0.91,2), PI/2, 1.5, true)
	_item(source, "armchair", Vector3(0.83,0.95,0.84), Vector3(1.39,0,1.92), Vector2(1.34,2.01), -2.5, -0.24, true)
	_item(source, "lamp", Vector3(0.16,0.35,0.16), Vector3(0,0.762,0), Vector2(0.42,0.21), 0, -0.6)
	_item(source, "plate_a", Vector3(0.22,0.03,0.22), Vector3(-0.34,0.762,0), Vector2(-1,0.38), 0, 1.2)
	_item(source, "plate_b", Vector3(0.22,0.03,0.22), Vector3(0.34,0.762,0), Vector2(1.31,-0.32), 0, -1.2)
	_item(source, "teapot", Vector3(0.24,0.21,0.18), Vector3(0,0.762,-0.32), Vector2(0.37,-1.32), 0, 2)
	_item(source, "cup_a", Vector3(0.1,0.09,0.09), Vector3(-0.29,0.762,0.21), Vector2(-0.75,1.08), 0, 1.2)
	_item(source, "cup_b", Vector3(0.1,0.09,0.09), Vector3(0.29,0.762,0.21), Vector2(0.91,0.84), 0, -1)
	_item(source, "clock_wall", Vector3(0.3,0.48,0.12), Vector3(1.91,1.35,-1.74), Vector2(1.72,-1.54), -PI/2, 0.3)
	_item(source, "radio_set", Vector3(0.44,0.28,0.23), Vector3(-1.3,1.50,-2.4), Vector2(-0.15,-2.35), 0, 0.3)
	_item(source, "books_a", Vector3(0.32,0.18,0.23), Vector3(-0.85,1.50,-2.4), Vector2(0.24,-2.43), 0, 1.3)
	_item(source, "books_b", Vector3(0.32,0.18,0.23), Vector3(-1.79,1.8,1.98), Vector2(0.36,2.31), PI/2, 2.1)
	if source: source.free()
	_flame = find_child("lamp_flame", true, false)

func _item(source: Node3D, id: String, size: Vector3, at: Vector3, out: Vector2, yaw: float, turn: float, heavy := false) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	var obj: Node3D = source.get_node_or_null(id) if source else null
	if obj:
		obj.owner = null
		source.remove_child(obj)
		obj.position = Vector3.DOWN * size.y * 0.5
	else:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mi.mesh = mesh
		mi.name = id
		mi.material_override = Mats.get_mat("wood_old" if heavy else "metal_white")
		obj = mi
	pivot.add_child(obj)
	var flip := heavy or id in ["lamp", "clock_wall", "teapot", "cup_a", "cup_b"]
	var low := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI/2 if flip else 0.0)
	var high := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI)
	var base := Vector3(out.x, (size.z if flip else size.y) * 0.5, out.y)
	if id != "rug" and absf(out.x + 0.1) < 1.1 and absf(out.y - 0.4) < 1.3: base.y += 0.012
	var up := Transform3D(high, Vector3(at.x, SIZE.y - at.y - size.y * 0.5, at.z))
	var landed := Transform3D(low, base)
	var body: StaticBody3D
	if heavy:
		body = StaticBody3D.new()
		body.set_meta("surface", "wood")
		body.collision_layer = 0
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		body.transform = landed
		add_child(body)
	var i := _items.size()
	_items.append({"pivot": pivot, "up": up, "low": landed, "body": body, "size": size,
		"delay": (i * 7 % 17) * 0.011, "span": (1.12 if heavy else 0.80) + (i % 5) * 0.044,
		"start": up, "fall": 0.0})

func _pose_reset() -> void:
	if _flame: _flame.visible = not lamp_broken
	for f in _items:
		f.pivot.transform = f.up
		f.pivot.reset_physics_interpolation()
		if f.body: f.body.collision_layer = 0

func _animate(d: float) -> void:
	for f in _items:
		var pivot: Node3D = f.pivot
		var low: Transform3D = f.low
		var up: Transform3D = f.up
		if not breathing_out:
			var delay := 0.28 if f.body else 0.0
			var k := clampf((_age - delay) / (f.span - delay), 0, 1)
			pivot.transform = low.interpolate_with(up, k * k)
			if f.body and _age >= f.span and _age - d < f.span:
				Fx.puff(global_position + up.origin, Color(0.56,0.5,0.4), 0.65)
			continue
		var t: float = _age - f.delay
		if t <= 0: continue
		var k := minf(1, t / maxf(f.fall, 0.001))
		var pose: Transform3D = f.start.interpolate_with(low, k * k)
		var bounce: float = t - f.fall
		if bounce >= 0:
			if bounce < d:
				if f.body: Fx.puff(global_position + low.origin, Color(0.46,0.4,0.35), 0.65)
				elif pivot.get_child(0).name in ["lamp", "plate_a", "plate_b", "cup_a", "cup_b"]:
					Fx.impact(global_position + low.origin, Vector3.UP, "glass")
			if f.body and not f.body.collision_layer: _land(f)
			if bounce < 0.36:
				var hop := absf(sin(bounce * TAU / 0.36)) * (1 - bounce / 0.36)
				pose.origin.y += hop * 0.14
				pose.basis = pose.basis.rotated(Vector3.UP, 0.24 * hop)
			elif left <= 3:
				var shake := sin(left * 19 + low.origin.x * 7) * (3 - left)
				pose.basis = pose.basis.rotated(Vector3.BACK, 0.012 * shake)
				pose.origin.y += absf(shake) * 0.008
		pivot.transform = pose

func _overlaps(f: Dictionary, at: Vector3, radius: float) -> bool:
	# Після перекидання локальні осі X і Y лежать на підлозі.
	var local: Vector3 = f.body.to_local(at)
	var half: Vector3 = f.size * 0.5
	return absf(local.x) < half.x + radius and absf(local.y) < half.y + radius

func _land(f: Dictionary) -> void:
	var blocked := false
	var actors := get_tree().get_nodes_in_group("liftable")
	if Game.player: actors.append(Game.player)
	for n in actors:
		if n is Lid or n.is_queued_for_deletion() or not _inside(n): continue
		if not _overlaps(f, n.global_position, 0.38): continue
		blocked = true
		if n == Game.player and not _hit:
			_hit = true
			n.damage(18.0, f.body.global_position, "attic")
		_shove(n)
	if not blocked: f.body.collision_layer = 1

func _shove(n: Node3D) -> void:
	# Не вмикаємо тіло, доки під ним хтось є. Найближче вільне місце вздовж проходу.
	var pos := n.global_position - global_position
	var choices: Array[Vector3] = []
	for i in 6:
		choices.append(Vector3(-1.55 + i * 0.52, 0.04, 0.8))
		choices.append(Vector3(1.07, 0.04, 0.3 - i * 0.51))
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.82
	q.shape = shape
	q.collision_mask = 7
	if n is CollisionObject3D: q.exclude = [n.get_rid()]
	var best := INF
	var target := pos
	for at in choices:
		var dist := at.distance_squared_to(pos)
		if dist >= best: continue
		q.transform.origin = global_position + at + Vector3.UP * 0.91
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): continue
		best = dist
		target = at
	n.global_position = global_position + target

# Дрібні прикмети видно з майданчика ще до входу. Один MultiMesh біля одвірка.
var _signs: MultiMeshInstance3D
var _air := 0.0
var _hum: AudioStreamPlayer3D

func _threshold() -> void:
	_hum = Sfx.attach("house_hum", self, -8.0, true, 15.0)
	_hum.position.y = 1.9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	var mesh := BoxMesh.new()
	mesh.material = m
	mm.mesh = mesh
	mm.instance_count = 52
	for i in mm.instance_count:
		var color := Color("cbc198")
		if i < 6: color = Color("a6c1c6")
		elif i < 10: color = Color("b09c6d")
		elif i % 7 == 0: color = Color("a35728")
		mm.set_instance_color(i, color)
	_signs = MultiMeshInstance3D.new()
	_signs.multimesh = mm
	_signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_signs)
	_drift(0.0)

func _drift(d: float) -> void:
	var calm := breathing_out and left > 3
	var rate := 1.0 if not breathing_out else clampf(4 - left, 0.0, 3.5)
	_air += d * rate
	var mm := _signs.multimesh
	mm.visible_instance_count = 10 if calm else (52 if breathing_out or _age < 1.4 else 28)
	for i in mm.visible_instance_count:
		var a := i * 4.11 + _air
		var pos := Vector3(-2 + 0.16 * sin(a), fposmod(_air * (0.31 + 0.07 * (i % 4)) + i * 1.75, 2.08), 0.8 + 0.33 * cos(a * 0.6))
		var size := Vector3.ONE * 0.008
		var rot := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, a * 2)
		if i < 6:
			pos = Vector3(-2.48 + 0.12 * sin(i * 13.0), 1.5 + 0.64 * sin(2.8 * i) + sin(a) * 0.01, 0.8 + 0.31 * cos(4.7 * i))
			size = Vector3.ONE * 0.0005     # краплі над порогом малює house_look
			rot = Basis.IDENTITY
		elif i < 10:
			var tilt := (-0.32 - (i - 6) * 0.15) + sin(a * 1.3) * 0.065
			pos = Vector3(-2.005 + 0.04 * (i - 6), 0.9 + 0.07 * (i - 6), 0.24)
			size = Vector3(0.004,0.104,0.12)
			rot = Basis(Vector3.BACK, tilt)
		elif i % 7 == 0: size = Vector3(0.072,0.003,0.043)
		elif i > 28:
			pos.x += (i % 8) * 0.45
			pos.z += 1.45 * sin(i * 9.0)
			if i % 4 == 0: size = Vector3(0.092,0.002,0.067)
		mm.set_instance_transform(i, Transform3D(rot * Basis.from_scale(size), pos))
