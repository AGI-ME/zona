extends Moment
# Момент 5. Горобина: сирена, небо, менше хвилини до погреба, перечекати всередині.
const LIMIT := 27.4
const RADIO := {
	"m5_power": "Даниле, біжи за ліхтарями до насосної! Буря їх гасить!",
	"m5_radio_door": "Бачиш зелені двері? Тобі туди!",
	"m5_radio_key": "Ключ у замок і вниз!",
}
const Front := preload("res://moments/storm_front.gd")
const Knock := preload("res://moments/cellar_knock.gd")
var knocks: Knock
var guest_model: Node3D:       # кого впустили: кінцівка бере його ж
	get: return knocks.man if knocks else null
var _intro_done := false
var _swing := 0.0
var front: Front
var _duration := LIMIT
const CROSS := [Vector3(4.0, 0, -60.7), Vector3(30.0, 0, -70.6)]     # де сосни падають упоперек стежки
const ALONG := [Vector3(0.976, 0, -0.217), Vector3(0.96, 0, -0.27)]
var left := LIMIT
var _walking := 0.0
var inside := false
var shelter_t := -1.0
var door: Node3D
var _door_open := false
var _door_body: StaticBody3D
var _lock: Interactable
var _brace: Interactable
var _turn := 0.0
var _last_use := -1.0
var _held := 0.0
var _wave := 0
var _cold := 0.0
var _wick: Interactable
var _dark := 0.0           # 1 — лампа згасла
var _next := 4.0           # коли в погребі станеться наступне
var _stage_t := -1.0
var _rattle := 0.0
var _leaf: MeshInstance3D  # стулка погреба
var _leaf_xf: Transform3D
const HINGE := Vector3(2.22, -2.6, -2.52)
var _siren: AudioStreamPlayer
var _bolt := 4.0
var orysia: Node3D
var lamp: OmniLight3D
var _fill: OmniLight3D
var _door_a := 0.0
var _hitdone := false
var _roar := false         # гул бурі над погребом уже чути
var _door_tw: Tween
var _trees := []           # {n: вісь біля кореня, side, done}
const PINE_HINT := "Під сосною — Ctrl або оббіжи"
var _pine_hint := -1
var _hint_until := 0.0
var _own_bolt := false     # ця блискавка наша, грім уже пущено
var _start := 82.0
var _hitsnd := false       # удар у звуці стається на 1.1 с, тому пускаємо його наперед

func _init() -> void: patience = 6.0

func spawn_xf() -> Transform3D:
	# Стоїть упівоберта: ліворуч дорога до насосної, праворуч краєм ока стіна бурі.
	var xf := at(Vector3(-20, 0, -51.5), Vector3(10, 0, -62))
	xf.basis = xf.basis.rotated(Vector3.UP, -0.52)
	return xf
func loadout() -> Dictionary: return {"rifle": 15, "shotgun": 14, "pistol": 16, "device": 1, "lids": 6, "bandages": 2, "iodine": 1, "drop": true, "hold": "rifle"}
func goal() -> Vector3:
	if inside:
		if knocks and knocks.latch.enabled: return knocks.latch.global_position
		if _wick.enabled: return _wick.global_position
		return _brace.global_position if _brace.enabled else Vector3.INF
	if _door_open and not inside: return Game.world.marker("pump", "stairs_top", Vector3(-2.6, 0.1, -1.4))
	return Game.world.marker("pump", "door", Vector3(0, 0, 3))
func region_has(_p: Vector3) -> bool: return false
func death_text(c: String) -> String:
	if c == "lightning": return "Удар блискавки. Вискоч зі світла!"
	if c == "storm": return "Горобина накрила ззаду. Не стій — біжи до погреба!"
	if c == "radiation": return "Завелика доза радіації"
	return "Лист не донесено"

func _reset() -> void:
	Game.guest = ""
	if not Game.main._retrying: Game.heard.clear()
	if knocks: knocks.clear()
	knocks = null
	_intro_done = false
	_swing = 0.0
	_dust_t = 0.0
	if Game.world and Game.world.lamps: Game.world.lamps.restore()
	left = LIMIT
	_walking = 0.0
	front = null
	if Game.env: Game.env.fade(0.0)
	inside = false
	shelter_t = -1.0
	_door_open = false
	if _door_tw: _door_tw.kill()
	_door_a = 0.0
	_hitdone = false
	_roar = false
	_hitsnd = false
	_turn = 0.0
	_last_use = -1.0
	_held = 0.0
	_wave = 0
	_cold = 0.0
	_dark = 0.0
	_next = 4.0
	_stage_t = -1.0
	_rattle = 0.0
	if is_instance_valid(_leaf): _leaf.transform = _leaf_xf
	_wick = null
	_lock = null
	_brace = null
	if Game.env: Game.env.frost(0.0)
	_bolt = 4.0
	_door_body = null
	_trees.clear()
	_pine_hint = -1
	_hint_until = 0.0
	Sfx.stop_loop("siren", 0.1)
	Sfx.stop_loop("storm_loop", 0.1)
	Sfx.stop_loop("storm_inside", 0.1)
	if door: door.rotation.y = door.get_meta("r0", 0.0)
	if Game.env:
		Game.env.storm = 0.0
		Game.env.set_mood("day", 0.0)
	if Game.hud: Game.hud.timer(-1.0)

func _prepare() -> void:
	var w: World = Game.world
	door = w.marker_node("pump", "door_pump")
	if door and not door.has_meta("r0"): door.set_meta("r0", door.rotation.y)
	var dp := w.marker("pump", "door", Vector3(0, 0, 3))
	_door_body = StaticBody3D.new()
	_door_body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.2, 2.2, 0.12)
	cs.shape = bx
	cs.position.y = 1.1
	_door_body.add_child(cs)
	add_child(_door_body)
	_door_body.global_position = dp
	_plant()
	orysia = Spawn.human("orysia")
	add_child(orysia)
	var seat := w.marker("pump", "seat_orysia", Vector3(-1.5, -2.15, -1))
	var pe := w.marker("pump", "player_end", Vector3(0.5, -2.6, 0))
	var d := (pe - seat).slide(Vector3.UP).normalized()
	# Табурет на 45 см над підлогою погреба. У позі sit таз позаду початку моделі.
	orysia.global_position = seat + d * 0.362 * orysia.hips_h - Vector3.UP * 0.446
	orysia.rotation.y = atan2(-d.x, -d.z)
	orysia.pose("sit", 0.0)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.68, 0.36)
	lamp.omni_range = 6.5
	lamp.light_energy = 2.2
	lamp.shadow_enabled = Cfg.shadows >= 2
	add_child(lamp)
	lamp.global_position = w.marker("pump", "lamp", Vector3(0, -1.2, 0)) + Vector3(0, 0.12, 0)
	# відблиск від побіленої стіни: обличчя господині видно й без ліхтаря гостя
	_fill = OmniLight3D.new()
	_fill.light_color = Color(1.0, 0.70, 0.42)
	_fill.omni_range = 3.2
	_fill.omni_attenuation = 0.8
	_fill.light_specular = 0.2
	_fill.shadow_enabled = false
	add_child(_fill)
	_fill.global_position = orysia.global_position + orysia.global_basis * Vector3(0.75, 1.55, -1.5)
	_lock = Interactable.make(self, dp + Vector3(0, 1.1, 0.1), "тримай, щоб повернути ключ", _open_door, false, 2.6, 0.55)
	var bottom := w.marker("pump", "stairs_bottom", Vector3(2, -2.6, -2))
	var hold := bottom + Vector3.UP * 1.15
	if w.geo.has("pump") and not is_instance_valid(_leaf):
		_leaf = w.geo["pump"].find_child("cell_wood_painted", true, false) as MeshInstance3D
		if _leaf: _leaf_xf = _leaf.transform
	if _leaf: hold = _leaf.get_parent().to_global(HINGE + Vector3(0.06, 1.15, 0.52))
	_brace = Interactable.make(self, hold, "тримай двері", _brace_door, false, 1.25, 0.8)
	_brace.enabled = false
	_wick = Interactable.make(self, lamp.global_position, "підкрути гніт", _brace_door, false, 2.1, 0.86)
	_wick.enabled = false
	knocks = Knock.new()
	add_child(knocks)
	knocks.setup(self, hold)

func _begin(jumped: bool) -> void:
	for id in RADIO:
		if not Voice.has(id):
			Voice.lines[id] = {"id": id, "who": "Орися", "voice": "tetiana", "text": RADIO[id], "file": "voice/%s.ogg" % id, "fx": "radio"}
	_start = maxf(Game.player.global_position.distance_to(goal()), 40.0)
	# Зі школи далі, і частина спринту могла піти на втечу від Тапера.
	_duration = LIMIT + maxf(0.0, _start - 85.0) / 3.2 + (1.0 - Game.player.stamina) * 5.5
	left = _duration
	front = Front.new()
	add_child(front)
	if jumped: front.skew = 0.9     # зі школи листоноша й так дивиться повз бурю
	front.setup(Game.player.global_position, goal(), left)
	Game.objective("Біжи до насосної! Shift — бігти")
	Game.env.set_mood("storm", 6.0)
	if not Game.env.lightning_struck.is_connected(_on_bolt): Game.env.lightning_struck.connect(_on_bolt)
	_siren = Sfx.loop2d("siren", -5.0, 2.5, "World")
	Sfx.at("thunder_far", Game.player.global_position + Vector3(20, 30, -40), 2.0, 1.0, 300.0)
	Sfx.music("mus_storm", -3.0, 6.0)
	var my := run_id
	await wait(0.9)
	if alive(my) and not inside:
		cue("m5_power" if Game.world.lamps.powered else "m5_radio_01", true)
		await wait(4.0)      # радіо говорить сім секунд, відповідь стає в чергу лише під кінець
		if alive(my) and not inside: cue("m5_01")

func _pine(src: ArrayMesh) -> ArrayMesh:
	# Лишаємо вгорі цілі трикутники хвої. Спільний меш лісу не змінюємо.
	var pine := ArrayMesh.new()
	for s in 2:
		var data := src.surface_get_arrays(s)
		if s == 0:
			# Коренева спідниця обох рівнів деталізації виступала за злам.
			var bark: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			for j in bark.size():
				if bark[j].y < 0.0: bark[j] = bark[j].slide(Vector3.UP).normalized() * 0.16
			data[Mesh.ARRAY_VERTEX] = bark
		if s == 1:
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for j in range(0, ids.size(), 3):
				if minf(vertices[ids[j]].y, minf(vertices[ids[j+1]].y, vertices[ids[j+2]].y)) >= 7.0:
					kept.append_array(ids.slice(j, j + 3))
			data[Mesh.ARRAY_INDEX] = kept
		pine.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		pine.surface_set_material(s, src.surface_get_material(s))
	return pine

func _plant() -> void:
	# Дві живі сосни край стежки. Стоять, доки в них не вдарить.
	var f = Game.world.foliage
	if f == null or f._meshes.size() < 9: return
	for i in CROSS.size():
		var side := Vector3(-ALONG[i].z, 0, ALONG[i].x).normalized()
		var best := Vector3.ZERO
		var room := -1.0
		for o in [2.5, 2.7, 2.9]:
			for a in [-1.5, 0.0, 1.5]:
				var c: Vector3 = CROSS[i] + side * o + ALONG[i] * a
				var near := 9.0
				for q in f._pos: near = minf(near, Vector2(q.x - c.x, q.z - c.z).length())
				if near > room:
					room = near
					best = c
		best.y = Game.world.ground(best.x, best.z)
		var n := Node3D.new()
		add_child(n)
		n.global_position = best
		var mi := MeshInstance3D.new()
		mi.mesh = _pine(f._meshes[6 + i][0 if Cfg.is_forward() else 1])
		mi.rotation.y = randf() * TAU
		n.add_child(mi)
		var b := StaticBody3D.new()
		b.set_meta("surface", "wood")
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.15
		cy.height = 9.0
		cs.shape = cy
		cs.position.y = 4.5
		b.add_child(cs)
		n.add_child(b)
		_trees.append({"n": n, "dir": -side, "done": false})

func _fracture(parent: Node3D, at_: float, down: bool) -> void:
	var cut := MeshInstance3D.new()
	var face := CylinderMesh.new()
	face.radial_segments = 12
	face.height = 0.025
	face.top_radius = 0.151
	face.bottom_radius = 0.151
	var sap := StandardMaterial3D.new()
	sap.albedo_color = Color(0.30, 0.215, 0.135)     # мокра серцевина, не свіжа дошка
	sap.roughness = 0.9
	face.material = sap
	cut.mesh = face
	cut.position.y = at_
	if down: cut.rotation.x = PI
	parent.add_child(cut)
	var lengths := [0.21, 0.06, 0.13, 0.34, 0.09, 0.05, 0.16, 0.04, 0.10]
	for j in lengths.size():
		var shard := MeshInstance3D.new()
		var tip := CylinderMesh.new()
		tip.radial_segments = 4
		tip.top_radius = 0.0
		tip.bottom_radius = 0.022 + 0.012 * (j % 3)
		tip.height = lengths[j]
		tip.material = sap
		shard.mesh = tip
		shard.position = Vector3(0.05 + 0.07 * absf(sin(j * 4.1)), tip.height * 0.5, 0).rotated(Vector3.UP, j * 0.7 + 0.3 * sin(j * 3.0))
		shard.rotation = Vector3(sin(j * 1.7) * 0.22, j * 0.9, sin(j * 2.3) * 0.26)
		cut.add_child(shard)

func _fell(i: int) -> void:
	# Блискавка б'є в сосну, і та лягає поперек стежки перед листоношею.
	var t: Dictionary = _trees[i]
	t["done"] = true
	var n: Node3D = t["n"]
	var my := run_id
	var top := n.global_position + Vector3(0, 9, 0)
	if time >= 7.0:
		_own_bolt = true
		Game.env.lightning(true)
		_own_bolt = false
		Game.env._show_bolt(n.global_position + Vector3(0, 8, 0), true)
		Sfx.at("thunder_near", Game.player.global_position.lerp(top, 0.8), 10.0, 1.1, 300.0)
		Fx._light(n.global_position + Vector3(0, 6, 0), Color(1.0, 0.62, 0.34), 9.0, 18.0, 0.7)
	else: Sfx.at("whiz", top, 8.0, 0.4, 120.0)     # перші секунди без блискавок: ламає вітром
	Sfx.at("tree_fall", n.global_position + Vector3(0, 2, 0), 9.0, 1.0, 120.0)
	for h in [3.0, 5.0, 7.0]:
		Fx.pine_break(n.global_position + Vector3.UP * h, (Game.player.global_position - n.global_position).normalized(), time >= 7.0)
	Game.player.shake(0.9)
	var dir: Vector3 = t["dir"]
	var ax := Vector3.UP.cross(dir).normalized()
	var a := 0.0
	var v := 0.10
	# Стовбур ламається над коренем і зависає на пні.
	var root := n.global_position
	var stump := MeshInstance3D.new()
	var wood := CylinderMesh.new()
	wood.radial_segments = 12
	wood.height = 1.48
	wood.top_radius = 0.15
	wood.bottom_radius = 0.22
	wood.material = Mats.get_mat("bark_brown_02")
	stump.mesh = wood
	add_child(stump)
	stump.global_position = root + Vector3.UP * 0.74
	_fracture(stump, 0.74, false)
	var collar := MeshInstance3D.new()
	var base := CylinderMesh.new()
	base.radial_segments = 12
	base.height = 0.30
	base.top_radius = 0.17
	base.bottom_radius = 0.16
	base.material = wood.material
	collar.mesh = base
	collar.position.y = -0.11
	n.add_child(collar)
	_fracture(collar, -0.15, true)
	var end := PI * 0.5
	var far: Vector3 = n.global_position + dir * 8.0
	end += atan2(root.y - Game.world.ground(far.x, far.z), 8.0)
	Spawn.smooth(n)
	while a < end:
		await get_tree().physics_frame
		if not alive(my) or not is_instance_valid(n): return
		if get_tree().paused: continue
		var d := get_physics_process_delta_time()
		v += (0.35 + 2.9 * sin(a)) * d
		a = minf(a + v * d * 1.18, end)
		n.global_basis = Basis(ax, a)
		n.global_position = root + Vector3.UP * 1.46 * sin(a)
	t["landed"] = true
	if Game.player.global_position.distance_to(root) < 13.0 and not _passed_pine(i):
		_pine_hint = i
		_hint_until = time + 8.0
		Game.hud.objective(PINE_HINT)
	var hit: float = Game.player.global_position.distance_to(CROSS[i])
	Game.player.shake(clampf(1.3 - hit / 18.0, 0.2, 1.1))
	for k in 7:
		var p: Vector3 = n.global_position + dir * (1.5 + k * 1.5) + Vector3(randf_range(-.6, .6), 0.15, randf_range(-.6, .6))
		p.y = Game.world.ground(p.x, p.z) + 0.15
		Fx.impact(p, Vector3.UP, "leaves")
		Fx.puff(p, Color(0.3, 0.27, 0.23), 1.7)

func _passed_pine(i: int) -> bool:
	var trunk: Node3D = _trees[i].n
	return (Game.player.global_position - trunk.global_position).dot(ALONG[i]) > 0.0

func _open_door() -> void:
	_last_use = time
	cue("m5_05", false, 0.0, func(): return _near_lock() and time - _last_use <= 0.46)

func _near_lock() -> bool:
	return not inside and not _door_open and Game.player.global_position.distance_to(_door_body.global_position) < 12.0

func _see_door() -> bool:
	if inside or _door_open: return false
	var p: Player = Game.player
	var dist := p.global_position.distance_to(_door_body.global_position)
	if dist >= 35.0 or dist < 12.0: return false
	# Стулка заглиблена на 10 см від площини вхідного колайдера.
	var target := _door_body.global_position + Vector3(0, 1.1, -0.1)
	if not p.cam.is_position_in_frustum(target): return false
	var ray := PhysicsRayQueryParameters3D.create(p.cam.global_position, target, 1, [_door_body.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _need_key() -> bool:
	return _near_lock() and _turn == 0.0 and _last_use < 0.0

func _key(d: float) -> void:
	if not _lock.enabled: return
	var p: Player = Game.player
	# Повторні спроби повернути ключ теж підтримують натиск.
	if p._aim_target == _lock and p.pressed(KEY_E): _open_door()
	if time - _last_use > 0.46 or p.eye_pos().distance_to(_lock.global_position) > _lock.reach:
		_turn = 0.0
		_lock.prompt = "тримай, щоб повернути ключ"
		return
	var step := int(_turn / 0.55)
	_turn += d
	if _turn <= d or int(_turn / 0.55) > step:
		Sfx.at("bolt_open", _lock.global_position, 0.0, 0.7 + step * 0.09, 20.0)
		p.shake(0.16)
		if step == 1: Game.env.lightning(true)
	_lock.prompt = "тримай ключ"
	if _turn < 1.6: return
	_lock.enabled = false
	_door_open = true
	Sfx.at("door_open", _door_body.global_position + Vector3(0, 1, 0), 3.0, 1.0, 30.0)
	if _door_tw: _door_tw.kill()
	_door_tw = create_tween()
	_door_tw.tween_property(self, "_door_a", 1.75, 0.55).set_trans(Tween.TRANS_QUAD)
	_door_body.collision_layer = 0
	Game.objective("Униз, у погріб!")

func _close_door() -> void:
	if not _door_open: return
	_door_open = false
	var my := run_id
	if _door_tw: _door_tw.kill()
	_door_tw = create_tween()
	_door_tw.tween_property(self, "_door_a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_door_body.collision_layer = 1
	await wait(0.27)
	if not alive(my) or not is_instance_valid(_door_body): return
	Sfx.at("door_slam", _door_body.global_position + Vector3(0, 1, 0), 5.0, 1.0, 40.0)
	Game.player.shake(0.5)

func _front_step(p: Player, d: float) -> float:
	# Перші п'ять секунд ходи безкоштовні. Таймер і стіна мають іти разом.
	if time <= Front.HOLD or p.get_meta("sprinting", false): return d
	# Виснаження з утриманим Shift не є вибором іти кроком.
	if not p.crouching and (p.pressed(KEY_SHIFT) or p.get_meta("auto_sprint", false)): return d
	var moving := p.pressed(KEY_W) or p.pressed(KEY_S) or p.pressed(KEY_A) or p.pressed(KEY_D)
	if not moving and p.get_meta("auto_move", Vector2.ZERO) == Vector2.ZERO: return d
	if p.get_real_velocity().slide(Vector3.UP).length_squared() < 0.25: return d
	if p.crouching:
		for tree in _trees:
			if not tree.get("landed", false): continue
			var local: Vector3 = tree.n.to_local(p.global_position)
			if local.y >= -0.6 and local.y < 9.6 and absf(local.z) + absf(local.x) < 3.2: return d
	_walking += d
	return d + 0.20 * clampf(_walking - 5.0, 0.0, d)

func _tick(d: float) -> void:
	if door: door.rotation.y = door.get_meta("r0", 0.0) + _door_a
	if lamp:
		var f := 1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.011) + 0.05 * sin(Time.get_ticks_msec() * 0.027)
		if inside and not _hitdone or shelter_t > 3.0 and shelter_t < 30.0: f *= 1.0 - 0.35 * maxf(0.0, sin(shelter_t * 2.3) * sin(shelter_t * 7.1))
		f *= 1.0 - 0.95 * _dark
		lamp.light_energy = 2.2 * f
		_fill.light_energy = 1.5 * f if inside else 0.0
	if state != "active": return
	var p = Game.player
	var k := clampf(1.0 - left / _duration, 0.0, 1.0)
	if not inside:
		if p.dead: return
		if _pine_hint >= 0 and (time >= _hint_until or _passed_pine(_pine_hint)):
			_pine_hint = -1
			if Game.hud._obj_text == PINE_HINT: Game.hud.objective(Game.objective_text)
		left -= _front_step(p, d)
		_key(d)
		front.advance(p, left, time, d)
		if Game.world.lamps.powered:
			Game.world.lamps.pass_front(front.global_position, front.direction)
		if p.dead: return
		# Буря наздоганяє: небо темніє і від часу, і від кожного метра до погреба.
		var way := clampf(1.0 - p.global_position.distance_to(Game.world.marker("pump", "door", Vector3(0, 0, 3))) / _start, 0.0, 1.0)
		var want := clampf(maxf(pow(k, 0.62) * 0.9, way * 0.82) + 0.05, 0.0, 1.0)
		if time < 7.0: want = minf(want, 0.34)     # вище небо саме сипле блискавками
		Game.env.storm = move_toward(Game.env.storm, want, d * 0.16)
		for i in _trees.size():
			if not _trees[i]["done"] and p.global_position.x > CROSS[i].x - 13.5 and p.global_position.x < CROSS[i].x + 2.0 and p.global_position.distance_to(CROSS[i]) < 17.0: _fell(i)
		if Game.hud:
			Game.hud.timer(maxf(left, 0.0))
			Game.hud.keep(time < 6.0)     # куди бігти, видно весь час; завдання — перші секунди
		if time > 8.0 and left > 16.0: cue("m5_02", false, 0.0, func(): return left > 16.0 and not _door_open)
		# Перевірка і перед чергою, і коли ефір справді звільниться.
		if not _cued.has("m5_radio_door") and _see_door():
			cue("m5_radio_door", true, 0.0, _see_door)
		if _need_key(): cue("m5_radio_key", true, 0.0, _need_key)
		if front.gap <= 3.5 and not _hitsnd:
			_hitsnd = true
			Sfx.ui("storm_hit", 5.0)
		if front.gap <= 0.0:
			Game.env.storm = 1.0
			_hitdone = true
		if Game.main.in_cellar(p.global_position) and p.global_position.y < -1.7: _enter()
	else: _shelter(d)

func _on_bolt(at_: Vector3, near: bool) -> void:
	# Грім наздоганяє спалах: далі — пізніше й глухіше.
	if state != "active" or Game.player == null or Game.player.dead or _own_bolt: return
	var p: Vector3 = Game.player.global_position
	var dist := p.distance_to(at_)
	var my := run_id
	await wait(clampf(dist / 340.0, 0.05, 0.5) if near else clampf(dist / 170.0, 0.5, 1.2))
	if not alive(my): return
	var dir := (at_ - p).normalized()
	Sfx.at("thunder_near" if near else "thunder_far", Game.player.global_position + dir * 22.0 + Vector3(0, 6, 0), 8.0 if near else 4.0, 1.0, 300.0)
	if near and not inside: Game.player.shake(0.55)

func _enter() -> void:
	inside = true
	hush()
	front.hide()
	_lock.enabled = false
	Game.player.stop_slow(true)
	Game.player.radiation = minf(Game.player.radiation, 44.0)
	Game.env.fade(0.0)
	shelter_t = 0.0
	if Game.hud: Game.hud.timer(-1.0)
	Game.objective("Перечекай горобину")
	_close_door()
	Game.player.put_away()
	Sfx.stop_loop("siren", 2.0)
	Sfx.stop_loop("storm_loop", 0.8)
	Sfx.music("", -60, 3.0)
	Game.env.set_mood("shelter", 1.0)
	var my := run_id
	await wait(0.8)
	if not alive(my): return
	orysia.look(Game.player.eye_pos(), 1.0)
	while Voice.is_speaking("Орися") or Voice.is_speaking("Сорока"):
		await wait(0.1)
		if not alive(my): return
	var ids := ["m5_shelter_01", "m5_shelter_02", "m5_shelter_03"]
	var gift = Game.get("gift")
	if gift and Voice.has("gift_end_" + gift): ids.append("gift_end_" + gift)
	await Voice.play_dialog(ids, {"Орися": orysia}, 0.2)
	if not alive(my): return
	_intro_done = true

func _brace_door() -> void:
	if _held == 0.0: Game.player.shake(0.1)

func _draft(d: float, p: Player) -> void:
	if _cold > 0.0:
		_cold = maxf(0, _cold - d)
		Game.env.frost(_cold * 0.34)
	_shake_leaf(d)
	if not knocks.shut:
		_pull_in(d, p)
		return
	if _wave >= 2 or shelter_t < _next: return
	var lit := _wave == 1
	var it := _wick if lit else _brace
	var at_it := it.global_position
	if _stage_t < 0.0:
		_stage_t = 0.0
		_held = 0.0
		it.enabled = true
		if lit:
			_dark = 1.0
			Game.objective("Протяг збив вогонь! Підкрути гніт у лампі")
			Sfx.at("whiz", at_it, 0.0, 0.5)
		else:
			_rattle = 1.0
			Game.objective("Вітер рве двері біля сходів! Підіпри їх")
			Sfx.at("door_slam", at_it, 2.0, 0.8, 40.0)
			p.shake(0.48)
	_stage_t += d
	Game.hud.keep(true)
	var need := 1.3 if lit else 2.0
	_held = _held + d if holding(it) else maxf(0.0, _held - d * 2.0)
	if lit: _dark = 1.0 - 0.6 * _held / need
	else: _rattle = 1.0 - 0.7 * _held / need
	if _held < need and _stage_t < (8.0 if _held > 0.0 else 6.0): return
	var won := _held >= need
	if lit:
		_dark = 0.0
		Sfx.at("bolt_close" if won else "glass", at_it, -8.0, 1.6)
		Game.objective("Лампа горить" if won else "Гніт спалахнув сам і бризнув гасом")
		if not won: _hurt(6.0, at_it, "fire")
	elif won:
		Game.objective("Засув витримав")
		Sfx.at("bolt_close", at_it, -4.0)
	else:
		Game.objective("Двері не втримано: протяг заніс радіоактивний пил")
		_cold = 2.6
		p.add_radiation(minf(10.0, maxf(0, 44.0 - p.radiation)))
		_hurt(9.0, at_it, "cold")
		Fx.puff(at_it, Color(0.63, 0.42, 0.26), 1.7)
		Sfx.at("door_slam", at_it, -5.0)
	it.enabled = false
	_wave += 1
	_held = 0.0
	_rattle = 0.0
	_stage_t = -1.0
	_next = maxf(11.5, shelter_t + 1.0)
	if lit: Game.objective("Перечекай горобину")

func _pull_in(d: float, p: Player) -> void:
	# Доки гравець на сходах, двері не зачинити. Протяг і Орисина рука затягують його через поріг.
	if shelter_t < 1.4: return
	var to := Vector3(_brace.global_position.x + 0.9, p.global_position.y, _brace.global_position.z)
	p.frozen = true
	to.y = minf(p.global_position.y, Game.world.marker("pump", "stairs_bottom", Vector3(2, -2.6, -2)).y + 0.02 + maxf(0.0, _brace.global_position.x - 0.4 - p.global_position.x) * 0.75)
	p.global_position = p.global_position.move_toward(to, 3.4 * d)

func holding(it: Interactable) -> bool:
	var p: Player = Game.player
	return p._aim_target == it and (p.pressed(KEY_E) or p.get_meta("auto_use", false))

func _hurt(n: float, from: Vector3, cause: String) -> void:
	# У погребі боляче, та не смертельно.
	var p: Player = Game.player
	if p.health > 25.0: p.damage(minf(n, p.health - 25.0), from, cause)

var _dust_t := 0.0
func _shake_leaf(d: float) -> void:
	if not is_instance_valid(_leaf): return
	var a := _rattle * (0.05 * sin(shelter_t * 31.0) + 0.05 * sin(shelter_t * 47.0))
	# У моделі двері вже відчинено на 122°. Зачиняємо за спиною, коли пройдено поріг.
	if not knocks.shut and Game.player.global_position.x > _brace.global_position.x + 0.35:
		knocks.close_entry()
		Game.player.frozen = false
	if knocks.shut: a += deg_to_rad(-122.0) + _swing
	_leaf.transform = Transform3D(Basis(), HINGE) * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO) * Transform3D(Basis(), -HINGE) * _leaf_xf
	if _rattle <= 0.0: return
	_dust_t -= d
	if _dust_t > 0.0: return
	_dust_t = 0.55
	var c := _brace.global_position
	Fx.puff(c + Vector3(randf_range(-0.3, 0.3), 0.75, randf_range(-0.3, 0.3)), Color(0.6, 0.45, 0.32), 0.7)
	Sfx.at("metal_groan" if randf() < 0.4 else "door_slam", c, -4.0, randf_range(0.9, 1.5), 40.0)

func _shelter(d: float) -> void:
	shelter_t += d
	_draft(d, Game.player)
	if _wave == 2 and _intro_done: knocks.tick(d)
	var p = Game.player
	if orysia:
		orysia.look(p.eye_pos(), 0.8)
		if orysia.has_method("say_mouth"): orysia.say_mouth(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02) if Voice.is_speaking("Орися") else 0.0)
	if knocks.ending:
		Game.env.storm = move_toward(Game.env.storm, 0.0, d * 0.4)
		return
	Game.env.storm = 1.0
	if shelter_t > 1.5 and not _hitsnd:
		_hitsnd = true
		Sfx.ui("storm_hit", 3.0)
	if shelter_t > (0.4 if _hitdone else 2.6) and not _roar:
		_roar = true
		_hitdone = true
		Sfx.loop2d("storm_inside", 0.0, 0.5, "SFX")
		p.shake(0.9)
	if shelter_t > 3.0 and _wave < 2:
		_bolt -= d
		if _bolt <= 0.0:
			_bolt = randf_range(3.0, 6.5)
			Sfx.at(["dust_fall", "metal_groan", "thunder_near"].pick_random(), p.global_position + Vector3(randf_range(-2, 2), 2.5, randf_range(-2, 2)), -3.0, 0.8, 60.0)
			p.shake(randf_range(0.25, 0.55))
			Fx.puff(p.global_position + Vector3(randf_range(-1.5, 1.5), 2.2, randf_range(-1.5, 1.5)), Color(0.5, 0.46, 0.4), 0.7)

func _calm() -> void:
	Sfx.stop_loop("storm_inside", 5.0)
	_wave = 3
	_rattle = 0.0
	_dark = 0.0
	_brace.enabled = false
	_wick.enabled = false
	var my := run_id
	await wait(1.4)
	if not alive(my): return
	state = "done"
	Game.main.finale()
