extends Moment
# Момент 2. Шептун: прилад звуком і стрілкою веде до Невпаді, захованої на болоті.
var target := Vector3.ZERO
var found := false
var strength := 0.0
var _tick_t := 0.0
var _whisper: AudioStreamPlayer
var _tone: AudioStreamPlayer
var _drop: Node3D
var _said := {}
var _risen := false
var _beasts: Array = []
var _hit_cd := 0.0
var _used := 0.0
var _squeezed_at := -INF
var _holding := false
var _rim: ShaderMaterial
var _last_spot := -1
var _light: OmniLight3D
var _fakes: Array = []      # {pos, dead}: іржа, що шепоче не те
var _hot := Vector3.INF     # радіоактивна латка на прямій дорозі
const HOT_R := 3.6
const FAKE_R := 13.0
var force_spot := -1        # для перевірок
var needle := 0.0           # куди показує стрілка, відносно погляду (+ ліворуч)
var _far0 := 30.0
var _drift := 0.0
var _fake_k := 0.0
var _hot_k := 0.0
var _hot_tick := 0.0
const Companion := preload("res://moments/stalker.gd")
var _beside := Companion.new()
var _cards := {}
var _bent := []
const Train := preload("res://moments/bog_train.gd")
const Post := preload("res://moments/bog_postman.gd")
var train: Train
var post: Post
var _last_post := Vector2.INF
const Lift := preload("res://moments/water_attic.gd")
const LIFT_R := 2.8
var lift: Attic
var _lift_at := Vector2.INF
var _uncut := {}
const LidMark := preload("res://player/lid_mark.gd")
const ISLANDS := [Vector2(-106, 4), Vector2(-109, 19), Vector2(-103, -3),
	Vector2(-106, 34), Vector2(-111, 16), Vector2(-108, 44)]

func spawn_xf() -> Transform3D: return at(Vector3(-52, 0, 18.5), Vector3(-70, 0, 20))
func loadout() -> Dictionary: return {"rifle": 15, "shotgun": 14, "device": 1, "lids": 8, "bandages": 2, "iodine": 2, "hold": "device"}
func region_has(p: Vector3) -> bool: return p.x < -46.0 and p.z > -8.0 and p.z < 52.0
func death_text(c: String) -> String: return {"claw": "Мертві дістали листоношу. Невпадь — Q", "radiation": "Латка світила крізь чоботи", "attic": "Горище забрало листоношу разом із водою"}.get(c, "Лист не донесено")
func goal() -> Vector3: return Vector3.INF if state == "active" and not found else Vector3(0, 0, 5)

func _reset() -> void:
	if is_instance_valid(train): train.tick(0.0, false)
	post = null
	lift = null
	for card in _bent: card[0].set_instance_transform(card[1], card[2])
	_bent.clear()
	found = false
	strength = 0.0
	_said.clear()
	_risen = false
	_finishing = false
	_beasts.clear()
	_hit_cd = 0.0
	_used = 0.0
	_squeezed_at = -INF
	_holding = false
	_fakes.clear()
	_hot = Vector3.INF
	_drift = 0.0
	_fake_k = 0.0
	_hot_k = 0.0
	_hot_tick = 0.0
	_tick_t = 0.0
	_beside.stop()
	_beside = Companion.new()
	needle = 0.0
	if Game.env and Game.env.has_method("freeze_drops"): Game.env.freeze_drops(Vector3.ZERO, 0.0)
	if Game.player and Game.player.drop_used.is_connected(_on_drop_used): Game.player.drop_used.disconnect(_on_drop_used)

func _spots() -> Array:
	var w: World = Game.world
	var out := []
	for e in ISLANDS: out.append(Vector3(e.x, maxf(w.ground(e.x, e.y), -0.12) + 0.06, e.y))
	return out

func _plan(s: Array) -> void:
	# Дорога до знахідки: одна-дві оманливі купи й латка, яку треба обійти.
	var a := spawn_xf().origin
	_far0 = Vector2(target.x - a.x, target.z - a.z).length()
	var dir := (target - a) * Vector3(1, 0, 1)
	var n := dir.normalized()
	_hot = a + dir * 0.52
	_hot.y = Game.world.ground(_hot.x, _hot.z)
	var side := n.cross(Vector3.UP)
	var k := 1.0 if randf() < 0.5 else -1.0
	for f in [[0.28, 7.0 * k], [0.71, -7.0 * k]]:
		var q: Vector3 = a + dir * f[0] + side * f[1]
		if not region_has(q) or q.distance_to(target) < 7.0 or q.distance_to(_hot) < HOT_R + 2.5: continue
		q.y = Game.world.ground(q.x, q.z)
		_fakes.append({"pos": q, "dead": false})

func _clearings() -> void:
	var f = Game.world.foliage
	if not f: return
	f.reeds.clear()
	var tufts := {}
	for mi in f._tall + f._low:
		var mm: MultiMesh = mi.multimesh
		if mm.has_meta("swamp_cards"):
			_uncut[mm] = mm.get_meta("swamp_cards")
			mm.remove_meta("swamp_cards")
		if not _uncut.has(mm): continue
		var b: PackedFloat32Array = _uncut[mm].duplicate()
		var grass := 1.7 if mi in f._low else 0.0     # низька трава лізе на схили
		for j in range(0, b.size(), 16):
			var root := Vector2(b[j + 3], b[j + 11])
			var edge := grass + minf(Train.clearance(root), minf(root.distance_to(_last_post) - 1.9, root.distance_to(_lift_at) - LIFT_R - 0.4))
			if edge < 3.2:
				var cut := smoothstep(0.6, 2.8, edge + 0.38 * sin(root.y * 1.34 + root.x))
				b[j + 14] *= cut
				b[j + 15] *= cut
				if cut == 0: b[j + 7] -= 8.0
			var dist := 9.0
			var closest := Vector2.ZERO
			for v in ISLANDS:
				var r := root.distance_to(v)
				if r < dist:
					dist = r
					closest = v
			if dist >= 9.0:
				if b[j + 15] > 1.7 and int(b[j + 12]) == 3 and b[j + 7] < Terrain.WATER_Y and (mm.visible_instance_count < 0 or j / 16 < mm.visible_instance_count):
					var cell := Vector2i(floori(root.x / 2.0), floori(root.y / 2.0))
					if not f.reeds.has(cell): f.reeds[cell] = PackedVector3Array()
					f.reeds[cell].append(Vector3(root.x, Terrain.WATER_Y, root.y))
				continue
			var k := smoothstep(7.0, 9.0, dist)
			if dist > 3.0 and dist < 6.0 and int(b[j + 12]) == 3 and tufts.get(closest, 0) < 2:
				tufts[closest] = tufts.get(closest, 0) + 1
				k = 0.25
			b[j + 14] *= k
			b[j + 15] *= k
			if k == 0.0: b[j + 7] -= 8.0
		mm.buffer = b
		_cards[mm] = b

func _prepare() -> void:
	var s := _spots()
	var i := randi() % s.size()
	if s.size() > 1 and i == _last_spot: i = (i + 1) % s.size()
	if force_spot >= 0: i = force_spot % s.size()
	_last_spot = i
	target = s[i]
	_plan(s)
	var sites: Array = Post.SITES[i].duplicate()
	sites.erase(_last_post)
	_last_post = sites[RandomNumberGenerator.new().randi_range(0, sites.size() - 1)]
	if not is_instance_valid(train):
		# Насип стоїть завжди: будується раз під час завантаження.
		train = Train.new()
		train.add_to_group("keep")
		add_child(train)
	train.flash.global_position = target
	post = Post.new()
	post.position = Vector3(_last_post.x, 0, _last_post.y)
	post.rotation.y = 1.3
	add_child(post)
	_lift_at = _lift_spot()
	if _lift_at.is_finite():
		lift = Lift.new()
		lift.radius = LIFT_R
		lift.position = Vector3(_lift_at.x, 0, _lift_at.y)
		add_child(lift)
		lift.wake()
	_clearings()
	add_child(LidMark.new())
	if ResourceLoader.exists("res://player/vm/drop.tscn"):
		_drop = load("res://player/vm/drop.tscn").instantiate()
		add_child(_drop)
	else:
		_drop = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		(_drop as MeshInstance3D).mesh = sm
		add_child(_drop)
	_drop.global_position = target + Vector3(0, 0.12, 0)
	_drop.visible = false
	_light = OmniLight3D.new()
	_light.light_color = Color(0.55, 0.8, 0.95)
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.global_position = target + Vector3(0, 0.3, 0)

func _lift_spot() -> Vector2:
	# Поруч із прямою дорогою до знахідки: човен у небі видно здалеку, а обійти його можна з будь-якого боку.
	var a := Vector2(spawn_xf().origin.x, spawn_xf().origin.z)
	var b := Vector2(target.x, target.z)
	var side := (b - a).normalized().orthogonal()
	var best := Vector2.INF
	var score := INF
	for t in [0.26, 0.3, 0.34, 0.38, 0.42, 0.46, 0.5, 0.54, 0.58, 0.62]:
		for s in [-8.0, 8.0, -9.5, 9.5, -11.0, 11.0, -12.5, 12.5, -14.0, 14.0, -16.0, 16.0]:
			var q: Vector2 = a.lerp(b, t) + side * s
			if not region_has(Vector3(q.x, 0, q.y)) or not _wet_ring(q): continue
			if q.distance_to(b) < 17.0 or Train.clearance(q) < LIFT_R + 1.6 or q.distance_to(_last_post) < LIFT_R + 4.0: continue
			if q.distance_to(Vector2(_hot.x, _hot.z)) < HOT_R + LIFT_R + 1.5: continue
			if _fakes.any(func(f): return q.distance_to(Vector2(f["pos"].x, f["pos"].z)) < LIFT_R + 2.0): continue
			var rank := absf(s) + absf(t - 0.42) * 12.0 + randf() * 3.0
			if rank < score:
				score = rank
				best = q
	return best

func _wet_ring(q: Vector2) -> bool:
	# Вода має бути під усім колом і там, де людина стане, вийшовши з нього.
	if Terrain.surface_at(q.x, q.y) != "water": return false
	for i in 12:
		var dir := Vector2.from_angle(i * TAU / 12.0)
		for r in [LIFT_R * 0.5, LIFT_R, LIFT_R + 0.8]:
			var e: Vector2 = q + dir * r
			if Terrain.surface_at(e.x, e.y) != "water": return false
	return true

func _sees_lift() -> bool:
	if found or lift == null: return false
	var p: Player = Game.player
	var top := lift.global_position + Vector3.UP * 11.0
	return p.global_position.distance_to(lift.global_position) < 26.0 and p.cam.is_position_in_frustum(top)

func _begin(jumped: bool) -> void:
	post.bag.enabled = true
	_beside.start(self)
	Game.objective("Іди за стрілкою Шептуна — 4")
	Game.player.equip("device", jumped)
	_whisper = Sfx.loop2d("device_whisper", -40.0, 0.1, "SFX")
	_tone = Sfx.loop2d("device_tone", -50.0, 0.1, "SFX")
	var my := run_id
	await get_tree().create_timer(0.8 if jumped else 2.0, false, true).timeout
	if alive(my) and not found:
		cue("m2_01")
		cue("m2_radio_02", true, 0.0, func(): return not found and _distance_to_drop() > 25.0)

func _distance_to_drop() -> float:
	var offset: Vector3 = target - Game.player.global_position
	return Vector2(offset.x, offset.z).length()

func _tick(d: float) -> void:
	_hit_cd = maxf(0.0, _hit_cd - d)
	var p = Game.player
	if p == null or target == Vector3.ZERO: return
	if state != "active":
		return
	var high: bool = not found and not p.dead and p.global_position.y > 0.95 and p.eye_pos().y > Terrain.WATER_Y + 2.3     # саме стоїть на вагоні, а не підстрибнув
	train.tick(d, high)
	if high: cue("m2_view", false, 0.0, func(): return not found)
	if time > 3.0 and _sees_lift(): cue("m2_lift", false, 0.0, _sees_lift)
	post.flag.rotation.y = sin(time * 2.7) * 0.16
	post.flag.rotation.z = sin(time * 3.5) * 0.055
	var to: Vector3 = target - p.global_position
	var flat := _distance_to_drop()
	strength = clampf(1.0 - flat / 72.0, 0.0, 1.0)
	var on: bool = p.current == "device" and not found
	if not found: _listen(p, to, flat, on, d)
	if found:
		if p.slow_on and not _holding: _squeezed_at = time
		_holding = p.slow_on
		_sway_reeds()
		# На острові є час дослухати рацію. Утікача зустрічають уже біля берега.
		if not _risen and flat > 8.0: _rise()
		# Пройти далі можна й не стиснувши Невпаді: коли нема тепла платити або листоноша просто втік.
		if _risen and (_all_down() or _used > 1.2 or time > 200.0 or p.global_position.x > -44.0 or (p.health <= 8.0 and p.bandages == 0)): _finish_soon()
		return
	p.rad_source = maxf(clampf((strength - 0.72) * 7.0, 0.0, 1.6), _hot_k * 5.5)
	_beside.tick(d)
	_road(p, flat)
	# Біля знахідки дощ завмирає в повітрі.
	if flat < 11.0:
		_drop.visible = true
		_light.light_energy = clampf(1.0 - flat / 11.0, 0.0, 1.0) * 1.6
		if Game.env and not _said.has("_fr"):
			_said["_fr"] = true
			Game.env.freeze_drops(target + Vector3(0, 1.2, 0), 5.0)
			Sfx.at("drop_loop", target, 0.0, 1.0, 18.0)
	if time > 9.0 and flat < 30.0 and flat > 14.0: cue("m2_02")
	if flat < 11.0: cue("m2_03", false, 0.0, func(): return not found and _distance_to_drop() < 11.0)
	if flat < 5.0: cue("m2_04")
	if flat < 3.2 and not _said.has("_int"):
		_said["_int"] = true
		Sfx.ui("device_found", -6.0)
		Interactable.make(self, target + Vector3(0, 0.15, 0), "узяти Невпадь", _take, true, 2.9, 0.75)
	_drop.rotation.y += d * 0.5
	_drop.position.y = target.y + 0.14 + sin(time * 1.3) * 0.02

func _listen(p: Node3D, to: Vector3, flat: float, on: bool, d: float) -> void:
	# Шептун. Здалеку стрілка блукає, зблизька певна. Іржа тягне її на себе, латка глушить.
	var me := p.global_position
	var pull := Vector3(to.x, 0, to.z).normalized()
	var fake := {}
	var fk := 0.0
	for f in _fakes:
		if f["dead"]: continue
		var o: Vector3 = f["pos"] - me
		o.y = 0.0
		var k := clampf(1.0 - o.length() / FAKE_R, 0.0, 1.0) * smoothstep(8.0, 13.0, flat)
		if k > fk:
			fk = k
			fake = f
	_fake_k = lerpf(_fake_k, fk, 1.0 - exp(-d * 3.0))
	if fk > 0.0:
		var o: Vector3 = (fake["pos"] - me) * Vector3(1, 0, 1)
		# Чим ближча справжня знахідка, тим слабше її перебиває іржа.
		pull = pull.lerp(o.normalized(), clampf(fk * 1.9 * (1.25 - strength), 0.0, 0.92)).normalized()
		if on and o.length() < 2.2:
			fake["dead"] = true
			Sfx.ui("device_found", -13.0, 0.5)
			Sfx.at("hit_metal", fake["pos"], -8.0, 0.6, 20.0)
			Fx.puff(fake["pos"] + Vector3(0, 0.2, 0), Color(0.36, 0.2, 0.1, 0.5), 1.0)
			cue("m2_fake")
	var hot := Vector2(_hot.x - me.x, _hot.z - me.z).length()
	_hot_k = clampf((HOT_R + 0.8 - hot) / 1.6, 0.0, 1.0)
	var warn := clampf((HOT_R + 5.5 - hot) / 5.0, 0.0, 1.0)
	if warn > 0.35: cue("m2_hot")
	# Біля краплі зникають і блукання стрілки, і тремтіння від кроків.
	var far := smoothstep(8.0, 29.0, flat)
	_drift = (sin(time * 0.53) * 0.67 + sin(time * 0.91 + 2.0) * 0.33) * 1.65 * far
	_drift += sin(time * 17.0) * (0.06 * clampf(p.velocity.length() / 5.0, 0.0, 1.0) + 0.35 * warn) * far
	var ang := wrapf(atan2(-pull.x, -pull.z) - p.yaw, -PI, PI)
	needle = wrapf(ang - _drift, -PI, PI)
	var shown := strength * (1.0 - 0.45 * warn)
	if p.vm: p.vm.set_device(-ang + _drift, maxf(shown, _fake_k * 0.7))
	var facing := clampf(cos(ang), 0.0, 1.0)
	# Правда — чистий тон, що росте. Іржа — низьке гудіння. Латка — сухий тріск без тону.
	var s := maxf(strength, _fake_k * 0.75)
	if _whisper: _whisper.volume_db = linear_to_db(maxf((s * s * (0.35 + 0.65 * facing)) * 0.8 * (1.0 - 0.7 * warn), 0.0005)) if on else -60.0
	if _tone:
		_tone.volume_db = linear_to_db(maxf(pow(s, 2.2) * (0.25 + 0.75 * facing) * 0.34 * (1.0 - warn), 0.0005)) if on else -60.0
		_tone.pitch_scale = lerpf(0.5 + strength * strength * 1.3, 0.42 + 0.05 * sin(time * 9.0), clampf(_fake_k * 1.8 * (1.25 - strength), 0.0, 1.0))
	if not on: return
	_tick_t -= d
	if _tick_t <= 0.0:
		Sfx.ui("device_tick", -16.0 + s * 9.0 + facing * 3.0 - warn * 8.0, lerpf(0.8 + strength * 0.6, 0.55, clampf(_fake_k * 1.6, 0.0, 1.0)))
		_tick_t = lerpf(1.1, 0.06, pow(s, 1.6)) * lerpf(1.5, 0.85, facing) * (randf_range(0.4, 1.9) if _fake_k > 0.25 else randf_range(0.85, 1.15))
	_hot_tick -= d
	if warn > 0.0 and _hot_tick <= 0.0:
		_hot_tick = lerpf(0.4, 0.04, warn) * randf_range(0.5, 1.5)
		Sfx.ui("geiger_tick", -16.0 + warn * 9.0, 0.8)

func _road(p: Node3D, flat: float) -> void:
	# Дрібні пригоди дорогою й видимі ознаки латки та іржі.
	if Fx._mix and randf() < 0.12:
		var a := randf() * TAU
		var at := _hot + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * HOT_R
		at.y = maxf(_hot.y, -0.1) + 0.05
		Fx._p(at, Vector3(0, 0.35, 0), 0.2, 0.75, -0.1, 0.6, 2.6, -999, Color(0.62, 0.6, 0.22, 0.2), randi() % 4, randf())
		for f in _fakes:
			if not f["dead"] and randf() < 0.3: Fx._p(f["pos"] + Vector3(randf_range(-.6, .6), 0.15, randf_range(-.6, .6)), Vector3(0, 0.2, 0), 0.1, 0.4, -0.05, 0.6, 2.0, -999, Color(0.4, 0.2, 0.1, 0.22), randi() % 4, randf())

func _take() -> void:
	if found or state != "active": return
	found = true
	_beside.stop()
	hush()
	var p = Game.player
	p.has_drop = true
	p.rad_source = 0.0
	_drop.visible = false
	_light.light_energy = 0.0
	Sfx.stop_loop("device_whisper", 0.3)
	Sfx.stop_loop("device_tone", 0.3)
	Sfx.ui("drop_squeeze", -6.0, 0.8)
	if p.vm: p.vm.set_drop(true, 0.0)
	Game.env.freeze_drops(Vector3.ZERO, 0.0)
	Game.objective("Q — стиснути й відпустити. Кожен стиск забирає тепло й здоров’я")
	p.drop_used.connect(_on_drop_used)
	var my := run_id
	await get_tree().create_timer(0.7, false, true).timeout
	if not alive(my) or _risen: return
	cue("m2_05")
	cue("m2_radio_04", true)     # ціну названо до того, як доведеться платити
	await get_tree().create_timer(6.4, false, true).timeout
	if not alive(my): return
	_rise()

func _rise() -> void:
	# З води встають ті, хто шукав її раніше.
	if _risen: return
	hush()
	Voice.stop_who("Орися")
	_risen = true
	var p = Game.player
	if p.current == "device": p.equip("shotgun" if p.have["shotgun"] else "rifle")
	var facing: float = p.yaw
	_raise(p, 0.0, 11.3)
	_hit_cd = 3.55
	Game.objective("Мертві наступають. Стисни Q перед пострілом або тікай до дороги")
	var my := run_id
	await get_tree().create_timer(0.65, false, true).timeout
	if not alive(my) or state != "active" or p.dead: return
	_raise(p, _second_angle(p, facing), 11.6)
	await get_tree().create_timer(1.35, false, true).timeout
	if not alive(my) or state != "active" or p.dead: return
	_raise(p, facing - p.yaw - 1.85, 14.4)
	cue("m2_radio_flee", true, 0.0, _still_fleeing)

func _second_angle(p: Player, facing: float) -> float:
	var fallback := facing - p.yaw + 1.85
	if not _beside.pos.is_finite(): return fallback
	var dir := ((_beside.pos - p.global_position) * Vector3(1, 0, 1)).normalized()
	var a := atan2(-dir.x, -dir.z)
	var spot := _wet_spot(p.global_position, a, 11.6)
	var toward := ((spot - p.global_position) * Vector3(1, 0, 1)).normalized()
	if toward.dot(dir) < 0.94 or spot.y + 1.5 >= Terrain.WATER_Y: return fallback
	return a - p.yaw

func _still_fleeing() -> bool:
	var p = Game.player
	return state == "active" and not _all_down() and p.global_position.x <= -44.0 and p.surface() != "asphalt"

# Спільна пауза рахується від влучання, а не від початку замаху.
class Drowned extends Zabroda:
	var warned := false
	var last_blast := -1
	var intercept := false
	var _foam_cd := 0.0

	func _physics_process(d: float) -> void:
		super._physics_process(d)
		if state in ["dead", "lifted"]: return
		_foam_cd -= d
		if _foam_cd <= 0.0 and global_position.y < Terrain.WATER_Y and Vector2(velocity.x, velocity.z).length() > 0.5:
			_foam_cd = 0.14
			_foam()
		# Ривок від виринання: якщо обійшли дугою, другого ривка в спину не буде.
		if intercept and (_t >= 2.0 or Game.player.slow_on): _run_t = 2.0
		if warned or state != "chase": return
		var p = Game.player
		var offset: Vector3 = global_position - p.global_position
		if offset.length() < 8.0 and offset.dot(Basis(Vector3.UP, p.yaw) * Vector3.FORWARD) < 0.0:
			warned = true
			Sfx.at("step_water", global_position, 5.0, 0.65, 30.0)
			Sfx.at("zabroda_moan", global_position + Vector3.UP, 6.0, 0.8, 35.0)

	func _foam() -> void:
		if not Fx._mix: return
		var surface := Vector3(global_position.x, Terrain.WATER_Y + 0.025, global_position.z)
		var white := Color(0.76, 0.94, 1.0, 0.8)
		Fx._p(surface, Vector3.ZERO, 0.27, 0.79, 0, 1, 0.62, -999, white, 12, _t, 2)
		for side in [-1.0, 1.0]:
			var out: Vector3 = global_basis.x * side
			var spray := out * 0.55 + Vector3.UP * (2.4 + 0.45 * sin(_t * 13.0 + side))
			spray += Vector3(velocity.x, 0, velocity.z) * 0.9
			Fx._p(surface + out * 0.23, spray, 0.13, 0.32, 5.8, 0.5, 0.52, -999, white, 15, 0.0, 3)

	func take_hit(dmg: float, pos: Vector3, dir: Vector3, who: Node) -> bool:
		var killed_now := super.take_hit(dmg, pos, dir, who)
		if state != "chase" or who != Game.player: return killed_now
		if not intercept and (Game.player.current != "shotgun" or global_position.distance_to(Game.player.global_position) >= 4.0): return killed_now
		if dmg >= 2.0 and last_blast != Game.stats.shots:
			if intercept: _run_t = 2.0
			last_blast = Game.stats.shots
			_windup = 0.0
			_atk = maxf(_atk, 1.05)
			velocity = Vector3(dir.x, 0, dir.z).normalized() * 5.0
			_play("hit")
		return killed_now

	func _swing() -> void:
		var swamp = get_parent()
		if swamp._hit_cd > 0.0: return
		if intercept: _run_t = 2.0     # після випаду вгрузає, дає відірватися
		var before: float = Game.player.health
		super._swing()
		if Game.player.health < before: swamp._hit_cd = 1.3

func _raise(p: Node3D, a: float, far: float) -> void:
	var z := Drowned.new()
	z.hp = 275.0 if _beasts.size() < 2 else 265.0
	z.sight = 40.0
	z.claw = 34.0
	# На глибині крок коротший.
	z.wade = 0.88 if _beasts.size() < 2 else 0.82
	add_child(z)
	var ahead := _ambush_spot(p) if _beasts.size() == 2 else Vector3.INF
	z.intercept = ahead.is_finite()
	if z.intercept: z.wade = 0.94
	z.global_position = ahead if z.intercept else _wet_spot(p.global_position, p.yaw + a, far)
	_wet_rim(z)
	_part_reeds(p.global_position, z.global_position)
	z._seen = p.global_position
	z.state = "chase"             # висоту веде _emerge, але влучання вже діють
	z.set_physics_process(false)
	_beasts.append(z)
	_emerge(z)

func _ambush_spot(p: Node3D) -> Vector3:
	var me := p.global_position
	var road := Vector3(-44.0 - me.x, 0, 17.0 - me.z).normalized()
	var run := Vector3(p.velocity.x, 0, p.velocity.z)
	if run.dot(road) < 1.65 or run.normalized().dot(road) < 0.75: return Vector3.INF
	var side := 1.0 if road.cross(run).y >= 0.0 else -1.0
	var sp := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.55
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 4
	for angle in [21.0, 25.0, 30.0, 34.0]:
		for sign_side in [side, -side]:
			var dir := road.rotated(Vector3.UP, deg_to_rad(angle * sign_side))
			if dir.dot(run.normalized()) > cos(deg_to_rad(18.0)): continue
			for r in [11.8, 11.0, 10.0, 9.2]:
				var pos: Vector3 = me + dir * r
				pos.y = Game.world.ground(pos.x, pos.z)
				if Train.clearance(Vector2(pos.x, pos.z)) < 0.5: continue
				if pos.y >= Terrain.WATER_Y: continue
				q.transform.origin = pos + Vector3.UP * 0.95
				if not sp.intersect_shape(q, 1).is_empty(): continue
				var ray := PhysicsRayQueryParameters3D.create(p.eye_pos(), pos + Vector3.UP * 1.2, 1)
				if sp.intersect_ray(ray).is_empty(): return pos - Vector3.UP * 1.5
	return Vector3.INF

func _wet_rim(z: Drowned) -> void:
	if DisplayServer.get_name() == "headless": return     # у dummy немає матеріалу для другого проходу
	var mesh := z.model.get("mesh") as MeshInstance3D
	if mesh: mesh.material_overlay = _rim_mat()

func _rim_mat() -> ShaderMaterial:
	if not _rim:
		_rim = ShaderMaterial.new()
		_rim.shader = load("res://shaders/wet_rim.gdshader")
	return _rim

func warm(pos: Vector3) -> void:
	# Контур збираємо за екраном завантаження, а не тоді, коли мертвий виринає.
	var m := MeshInstance3D.new()
	m.mesh = SphereMesh.new()
	m.scale = Vector3.ONE * 0.2
	m.material_overlay = _rim_mat()
	add_child(m)
	m.global_position = pos

func _wet_spot(me: Vector3, a: float, far: float) -> Vector3:
	# Вільне місце, де постать не застрягне в човні чи корчах.
	var sp := get_world_3d().direct_space_state
	var s := SphereShape3D.new()
	s.radius = 0.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	var best := Vector3.ZERO
	var score := INF
	var road := Vector3(-44.0 - me.x, 0, 17.0 - me.z).normalized()
	# На південному березі між сушею й краєм поля зору лише кілька градусів.
	var steps := 240 if _beasts.is_empty() else 48
	for i in steps:
		var t := ceilf(i * 0.5) * TAU / steps * (1 if i % 2 else -1)
		if absf(t) >= score: break
		var dir := Basis(Vector3.UP, a + t) * Vector3.FORWARD
		var cost := absf(t)
		if dir.dot(road) > 0.84: cost += 0.65 if _beasts.is_empty() else 3.0
		for b in _beasts:
			if is_instance_valid(b) and dir.dot(((b.global_position - me) * Vector3(1, 0, 1)).normalized()) > 0.55: cost += 4.0
		for r in [far, 11.02, 12.5, 14.8]:
			var pos: Vector3 = me + dir * r
			pos.y = Game.world.ground(pos.x, pos.z)
			var rank := cost + absf(r - far) * 0.05
			if pos.y >= Terrain.WATER_Y or pos.x < -123.0: rank += 8.0
			if rank >= score: continue
			if Train.clearance(Vector2(pos.x, pos.z)) < 0.5: continue
			q.transform.origin = pos + Vector3(0, 1.0, 0)
			if not sp.intersect_shape(q, 1).is_empty(): continue
			var ray := PhysicsRayQueryParameters3D.create(Game.player.eye_pos(), pos + Vector3.UP * 1.2, 1)
			if not sp.intersect_ray(ray).is_empty(): rank += 5.0
			if rank < score:
				score = rank
				best = pos
	return best - Vector3.UP * 1.5

func _part_reeds(origin: Vector3, end: Vector3) -> void:
	# Від хлюпання очерет лягає обабіч проходу. Зберігаємо вихідну матрицю до повтору.
	var a := Vector2(origin.x, origin.z)
	var b := Vector2(end.x, end.z)
	for mm in _cards:
		var buf: PackedFloat32Array = _cards[mm]
		for j in range(0, buf.size(), 16):
			if buf[j + 15] * buf[j + 5] < 0.7: continue
			var v := Vector2(buf[j + 3], buf[j + 11])
			var side := v - Geometry2D.get_closest_point_to_segment(v, a, b)
			if side.length_squared() > 4.0: continue
			var basis := Basis(Vector3(buf[j], 0, buf[j + 8]), Vector3.UP * buf[j + 5], Vector3(buf[j + 2], 0, buf[j + 10]))
			var xf := Transform3D(basis, Vector3(v.x, buf[j + 7], v.y))
			_bent.append([mm, j / 16, xf, Vector3(side.x, 0, side.y).normalized(), time])

func _sway_reeds() -> void:
	for c in _bent:
		var t: float = time - c[4]
		if t > 1.0: continue
		var xf: Transform3D = c[2]
		var k := smoothstep(0.0, 0.45, t)
		xf.basis.y = xf.basis.y * (1.0 - 0.83 * k) + c[3] * k * (0.72 + 0.23 * sin(14.0 * t) * (1.0 - t))
		c[0].set_instance_transform(c[1], xf)

func _emerge(z: Zabroda) -> void:
	var my := run_id
	Sfx.at("step_water", z.global_position + Vector3(0, 1.6, 0), 4.0, 0.7, 40.0)
	var surface := Vector3(z.global_position.x, Terrain.WATER_Y, z.global_position.z)
	Fx.splash(surface)
	Sfx.at("zabroda_moan" if z.intercept else "zabroda_alert", surface + Vector3.UP, 3.0, 0.9, 45.0)
	var y := z.global_position.y
	# холодне світло з-за спини: постать видно ще до того, як вона рушить
	var back: Vector3 = z.global_position - Game.player.global_position
	back.y = 0.0
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.56, 0.86, 0.92)
	gl.omni_range = 8.5
	gl.omni_attenuation = 1.1
	gl.shadow_enabled = false
	gl.light_energy = 0.0
	add_child(gl)
	gl.global_position = z.global_position + back.normalized() * 1.5 + Vector3(0, 3.3, 0)
	var tw := gl.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(gl, "light_energy", 4.0, 0.5)
	tw.tween_interval(2.0)
	tw.tween_property(gl, "light_energy", 0.0, 4.0)
	tw.tween_callback(gl.queue_free)
	var up := 0.0
	var foam := 0.12
	while up < 1.2:     # у фізичному кроці, щоб підіймався плавно на будь-яких к/с
		await get_tree().physics_frame
		if not alive(my) or not is_instance_valid(z): return
		if z.state == "dead":
			z.set_physics_process(true)
			return
		if get_tree().paused: continue
		up += get_physics_process_delta_time()
		z.global_position.y = lerpf(y, y + 1.55, minf(up / 1.2, 1.0))
		if up > foam:
			foam += 0.24
			Fx.splash(surface)
	z.set_physics_process(true)

func _on_drop_used(secs: float) -> void:
	_used = maxf(_used, secs)
	if secs > 0.35: cue("m2_06", false, 0.0, func(): return state == "active" and time - _squeezed_at <= 3.0)
	if Game.player.cold >= 0.8 and Game.player.cold < 0.93 and not Voice.is_speaking("Сорока"): cue("m2_08")

func _all_down() -> bool:
	if _beasts.size() < 3: return false
	for b in _beasts:
		if is_instance_valid(b) and b.state != "dead": return false
	return true

var _finishing := false
func _finish_soon() -> void:
	if _finishing: return
	_finishing = true
	var my := run_id
	while alive(my):
		await get_tree().create_timer(0.5, false, true).timeout
		if not alive(my): break
		var left := []
		for b in _beasts:
			if is_instance_valid(b) and b.state != "dead": left.append(b)
		if (left.is_empty() and _beasts.size() >= 3) or time > 200.0 or Game.player.global_position.x > -44.0: break
	_finishing = false
	if not alive(my) or state != "active": return
	if Game.player.vm and Game.player.slow_amt == 0.0: Game.player.vm.set_drop(false, 0.0)     # не стиснув — ховає в кишеню
	Game.objective("Повернись до розвилки. Автобаза — на сході")
	finish()
