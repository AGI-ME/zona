extends Node3D

signal stamped
const Queuer := preload("res://npc/queuer.gd")
const ORIGIN := Vector3(-3, 0, -27)
const MAIL := "res://moments/post_mail.gd"
const SCHOOL := "Іди до музичної школи"
var people: Array[Queuer] = []
var places: Array[Vector3] = []
var attic := Attic.new()
var lamp := OmniLight3D.new()
const LAMP := 0.9
var eye_mat: StandardMaterial3D
var mail: Node3D
var front: Vector3
var outside: Vector3
var cover: Vector3
var bell: Vector3
var button: Interactable
var stamp: Interactable
var bolt: Interactable
var book: Interactable
var leaf: Node3D
var closed: Transform3D
var blocker: StaticBody3D
var held: Interactable
var elapsed := 0.0
var pages := 0
var cooldown := 0.0
var advance_in := -1.0
var turn_in := -1.0
var idle_look := randf_range(10, 26)
var calls := 0
static var last_layout := 0
var layout := 1
var flash := 0.0
var echo_in := -1.0
var switch_in := 0.0
var fallen: Array[Queuer] = []
var taken := 0
var hum := 0.0
var guiding := false
var passed := false
var entered := false
var mess := false
var pending := []          # [репліка, доки доречна]
var said := {}
var clock := 0.0

func point(key: String, fallback: Vector3) -> Vector3:
	var node: Node3D = Game.world.marker_node("post", key)
	return node.global_position if node else ORIGIN + fallback

func inside(p: Vector3) -> bool:
	var v := p - ORIGIN
	return absf(v.x) < 7 and absf(v.z) < 4.5 and v.y < 3.7

func near(p: Vector3) -> bool:
	var v := (p - ORIGIN).abs()
	return Vector2(maxf(v.x - 7, 0), maxf(v.z - 4.5, 0)).length() <= 12

func covered(p: Vector3) -> bool:
	var v := p - ORIGIN
	return v.x < -4.6 and v.z >= 2.6 and v.z < 4.5

func _ready() -> void:
	front = point("door_front", Vector3(-5.7, 0.12, 4.5))
	outside = point("outside", Vector3(-5.7, 0, 7.5))
	cover = point("cover", Vector3(-5.6, 0.12, 3.2))
	bell = point("bell", Vector3(3, 2.7, -0.5))
	add_child(lamp)
	lamp.global_position = point("lamp", Vector3(3, 2.5, 0))
	lamp.light_color = Color(1, 0.68, 0.24)
	lamp.omni_range = 6.0
	lamp.light_energy = LAMP
	_glow(lamp.global_position + Vector3.UP * 0.05, Color(1, 0.74, 0.36), 0.05, 2.2)
	# Вічко кнопки: єдине, що видно за ширмою.
	var eye := point("button", Vector3(-4.66, 1.35, 3.1)) + Vector3(-0.05, 0.17, 0)
	eye_mat = _glow(eye, Color(1, 0.16, 0.08), 0.022, 3.0)
	var red := OmniLight3D.new()
	add_child(red)
	red.global_position = eye + Vector3(-0.3, 0.05, 0)
	red.light_color = Color(1, 0.34, 0.2)
	red.light_energy = 0.38
	red.omni_range = 1.5
	var day := OmniLight3D.new()       # від дверей на підлогу
	add_child(day)
	day.global_position = ORIGIN + Vector3(-5.7, 1.9, 3.7)
	day.light_color = Color(0.8, 0.87, 1)
	day.light_energy = 0.28 if Game.night else 0.8
	day.omni_range = 3.6
	attic.roadside = true
	attic.radius = 1.3
	attic.position = point("attic", Vector3(3, 0.12, 0.9))
	add_child(attic)
	attic.took.connect(_took)
	button = Interactable.make(self, point("button", Vector3(-4.66, 1.35, 3.1)), "викликати наступного", _call_next, false, 1.55)
	button.cone = 0.38
	stamp = Interactable.make(self, point("stamp", Vector3(-5.2, 1, -2.6)), "погасити лист (тримай)", _hold_stamp, false)
	book = Interactable.make(self, point("book", Vector3(-1.6, 0.9, 3.8)), "книга скарг", _read_book, false)
	Interactable.make(self, point("loot", Vector3(3, 1, -3)), "взяти бинт і 5 набоїв", _loot)
	_door()
	# Прогрів у main додає пошту напряму, без дороги.
	var forced := int(Cfg.args.get("queue", 0))
	if forced in [1, 2, 3]:
		layout = forced
	else:
		if get_parent() != Game.main and not Game.main._retrying:
			last_layout = last_layout % 3 + 1
		layout = maxi(1, last_layout)
	if layout == 2: _bench()
	if Game.stamped:
		attic.sleep()
		stamp.enabled = false
		button.enabled = false
		return
	if ResourceLoader.exists(MAIL):
		mail = load(MAIL).new()
		add_child(mail)
		mail.global_position = attic.global_position
		mail.start()
		stamped.connect(mail.release)
	Game.noise.connect(_noise)
	for i in 5:
		var z := Queuer.new()
		places.append(point("q_%d" % (i + 1), Vector3(0.9 - 1.2 * i, 0.12, 0.9)))
		z.position = places[i]
		if layout == 2 and i == 4:
			z.seated = true
			# Корінь скелета між ступнями, таз у sit_knees на 36 см позаду.
			z.position = ORIGIN + Vector3(0.6, 0.12, 3.37)
		elif layout == 3 and i >= 3:
			# Між капсулами лишається прохід до першого вікна.
			z.other = true
			z.position = ORIGIN + Vector3(-0.2, 0.12, 0.15 if i == 3 else 1.65)
		add_child(z)
		people.append(z)

func _bench() -> void:
	# Між лавою з книгою й батареєю в будівлі порожньо.
	for x in [0.6, 0.04, 1.16]:
		var seat: bool = x == 0.6
		var part := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.5, 0.06, 0.4) if seat else Vector3(0.06, 0.41, 0.35)
		box.material = Mats.get_mat("wood_old")
		part.mesh = box
		part.position = ORIGIN + Vector3(x, 0.56 if seat else 0.325, 3.9)
		add_child(part)
		if seat: part.create_convex_collision()

func _glow(at: Vector3, tint: Color, r: float, power: float) -> StandardMaterial3D:
	var bulb := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r * 2
	ball.radial_segments = 12
	ball.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint * 0.4
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = power
	ball.material = mat
	bulb.mesh = ball
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)
	bulb.global_position = at
	return mat

func _door() -> void:
	leaf = Game.world.marker_node("post", "door_back")
	if leaf:
		# Після повтору стара пошта ще не звільнена, а стулка відчинена: зачинене положення пам'ятає сам вузол.
		if not leaf.has_meta("closed"): leaf.set_meta("closed", leaf.transform)
		closed = leaf.get_meta("closed")
		leaf.transform = closed
	var at := ORIGIN + Vector3(-2.7, 1.2, -4.32)
	bolt = Interactable.make(self, at, "відсунути засув (тримай)", _hold_bolt, false)
	blocker = StaticBody3D.new()
	blocker.position = at
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 2.35, 0.1)
	cs.shape = box
	blocker.add_child(cs)
	add_child(blocker)

func _exit_tree() -> void:
	if is_instance_valid(leaf): leaf.transform = closed

func _hold_bolt() -> void:
	if Game.player.global_position.z > ORIGIN.z - 4.5: held = bolt
	else: Sfx.ui("dry")

func _hold_stamp() -> void:
	held = stamp

func _hold(d: float) -> void:
	var p = Game.player
	var indoors: bool = p.global_position.z > ORIGIN.z - 4.5
	bolt.prompt = "відсунути засув (тримай)" if indoors else "замкнено зсередини"
	if not held: return
	if p.dead or not p.control or p._aim_target != held or not (Input.is_physical_key_pressed(KEY_E) or p.get_meta("auto_use", false)) or (held == bolt and not indoors):
		held = null
		elapsed = 0
		return
	elapsed += d
	if elapsed + 0.00001 < (1.2 if held == stamp else 0.4): return
	held.enabled = false
	if held == stamp: _stamp()
	else:
		Sfx.at("post_bolt" if Sfx.has("post_bolt") else "door_open", bolt.global_position)
		blocker.queue_free()
		if leaf: create_tween().tween_property(leaf, "rotation:y", leaf.rotation.y + PI * 0.52, 0.35)
	held = null
	elapsed = 0

func _read_book() -> void:
	pages += 1
	book.enabled = pages < 3
	Sfx.ui("paper")
	_line("post_book_%d" % pages)

func _loot() -> void:
	Game.player.res["rifle"] += 5
	Game.player.bandages += 1
	Sfx.ui("pickup", -4)

func _line(id: String) -> void:
	if said.has(id) or not Voice.has(id): return
	said[id] = true
	pending.append([id, clock + (12.0 if id in ["post_stamp", "post_out", "post_in", "post_bell"] or id.begins_with("post_book") else 3.0)])

func waiting() -> Array:
	return people.filter(func(z): return z.state == "queue")

func _line_one() -> Array:
	return waiting().filter(func(z): return not z.other and not z.seated)

func _took(n: Node3D) -> void:
	if n is Queuer:
		taken += 1
		_line("post_took")

func _call_next() -> void:
	if calls >= 3 or Game.player.global_position.x > ORIGIN.x - 4.6: return
	for z in _line_one():
		if z.watching(): z.investigate(cover, [ORIGIN + Vector3(-5.65, 0.12, 1.65)])
	var line := _line_one()
	if cooldown > 0 or line.is_empty():
		Sfx.at("post_click" if Sfx.has("post_click") else "dry", button.global_position)
		return
	calls += 1
	if calls == 3:
		button.enabled = false
		for z in line: z.stop_glance()
	turn_in = randf_range(1, 2) - 0.65 if calls < 3 else -1.0
	idle_look = randf_range(14, 28)
	_ring(line[0])

func _ring(z: Queuer) -> void:
	cooldown = 3.2 if calls == 1 else (2.6 if calls == 2 else 2.0)
	flash = 1.1
	advance_in = 1.0
	if calls == 3: echo_in = 0.32
	Sfx.at("post_relay" if Sfx.has("post_relay") else "bolt_open", button.global_position)
	Sfx.at("post_bell" if Sfx.has("post_bell") else "hit_metal", bell, 3, 1.1)
	if mail: mail.serve()
	z.target = attic.global_position

func _transfer(d: float) -> void:
	switch_in -= d
	if switch_in > 0: return
	var ahead := 0
	for z in people:
		if z.state != "queue": continue
		if z.switched:
			ahead += 1
			continue
		if not z.other and not z.seated: return
		z.join_line(places[ahead], front if calls < 3 else Vector3.INF)     # дзвінок залип: можна визирати
		switch_in = 0.85
		return
	switch_in = INF

func _noise(pos: Vector3, loud: float, who: Node) -> void:
	if loud < 40 or who is Lid or not (inside(pos) or pos.distance_to(front) < 6.0): return
	if not mess and not waiting().is_empty(): _line("post_mess")
	mess = true
	for z in people: z.attack()

func _stamp() -> void:
	Game.stamped = true
	button.enabled = false
	attic.cooldown = INF
	stamped.emit()
	_line("post_stamp")
	Game.make_noise(stamp.global_position, 18, self)
	for z in waiting():
		z.investigate(stamp.global_position - Vector3.UP, [
			ORIGIN + Vector3(5.7, 0.12, 1.1), ORIGIN + Vector3(5.7, 0.12, -2.1)])
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	var letter := Letter.new()
	layer.add_child(letter)
	var view := get_viewport().get_visible_rect().size
	letter.scale = Vector2.ONE * view.y / 1080.0
	letter.position = view * Vector2(0.5, 0.58)
	letter.rotation = -0.07
	Sfx.at("post_stamp" if Sfx.has("post_stamp") else "stamp", stamp.global_position, 2)
	Sfx.at("attic_release", attic.global_position, -3)
	letter.mark()
	var tw := create_tween()
	tw.tween_property(letter, "scale", letter.scale, 0.12).from(letter.scale * 1.06)
	tw.tween_interval(1.9)
	tw.tween_property(letter, "modulate:a", 0.0, 0.35)
	tw.tween_callback(layer.queue_free)

func tick(p: Vector3, quiet: bool) -> void:
	if Game.stamped or p.z < -42:
		if not passed:
			passed = true
			guiding = false
			Game.objective(SCHOOL)
	elif not passed and not guiding and p.x < 8 and quiet:
		guiding = true
		Game.objective("Погаси лист на пошті: дах із діркою, праворуч від дороги")
	if inside(p):
		if not entered and not Game.stamped and layout != 3: _line("post_in")
		if not entered: idle_look = maxf(idle_look, 9.0)     # не озираються тієї ж миті, коли він на порозі
		entered = true
		if calls == 0 and not Game.stamped and p.distance_to(cover) < 1.5: _line("post_bell")
	elif entered and Game.stamped: _line("post_out")
	while not pending.is_empty() and (pending[0][1] < clock or (pending[0][0] in ["post_in", "post_bell"] and calls > 0)): said.erase(pending.pop_front()[0])
	if quiet and not Game.main._road_busy and not pending.is_empty() and not Voice.is_speaking("Сорока"):
		Game.main.moments[3].cue(pending.pop_front()[0])

func _physics_process(d: float) -> void:
	clock += d
	_clear_bodies()
	_hold(d)
	if Game.stamped:
		if attic.visible:
			if attic.victims.is_empty(): attic.sleep()
			else: attic.cooldown = INF
		lamp.light_energy = LAMP * 0.6
		return
	cooldown = maxf(0, cooldown - d)
	hum += d
	lamp.light_energy = LAMP * (0.92 + 0.08 * sin(hum * 9.0) * sin(hum * 2.3))
	flash -= d
	if flash > 0: lamp.light_energy = LAMP * 2.6 if fmod(flash, 0.32) > 0.1 else 0.15
	eye_mat.emission_energy_multiplier = 3.0 if cooldown <= 0.0 else 0.3     # згасло — ще рано
	if layout != 1 and (calls > 0 or _line_one().is_empty()): _transfer(d)
	if calls == 3:
		eye_mat.emission_energy_multiplier = 4.0 if fmod(hum, 0.38) < 0.17 else 0.15
		if echo_in > 0:
			echo_in -= d
			if echo_in <= 0: Sfx.at("post_bell", bell, -3, 0.85)
		if cooldown <= 0:
			for z in people:
				if z.state != "queue" or z.other or z.seated: continue
				if z.target != attic.global_position: _ring(z)
				break
	# Кожен талон відкриває наступний цикл, навіть поки попередній падає.
	if (cooldown > 0 or advance_in > 0) and attic.cooldown > 0: attic.cooldown = 0
	if advance_in > 0:
		advance_in -= d
		if advance_in <= 0:
			var line := _line_one()
			if not line.is_empty() and line[0].target == attic.global_position:
				advance_in = 0.1
				return
			for i in line.size(): line[i].target = places[i]
			if not line.is_empty(): Sfx.at("post_shuffle" if Sfx.has("post_shuffle") else "step_concrete", line[0].global_position)
	if calls == 3: return
	idle_look -= d
	if turn_in > 0:
		turn_in -= d
		if turn_in <= 0:
			var line := _line_one()
			if not line.is_empty() and line.back().target != attic.global_position:
				line.back().glance(front)
				_line("post_look")
	elif idle_look <= 0:
		idle_look = randf_range(16, 30)
		var line := _line_one()
		if not line.is_empty(): line.pick_random().glance(front)

func _clear_bodies() -> void:
	if fallen.size() <= 2: return
	var planes: Array[Plane] = Game.player.cam.get_frustum()
	for z in fallen.duplicate():
		if fallen.size() <= 2: break
		for plane in planes:
			if plane.distance_to(z.global_position) > 2.0:
				z.hide()
				z.set_physics_process(false)
				fallen.erase(z)
				break

class Letter extends Control:
	# Той самий конверт, що в торбі й у руках Орисі: верхня половина атласу 1024×512 на 16×11 см.
	const SIZE := Vector2(480, 330)
	func _ready() -> void:
		var src := preload("res://story/cutscene.gd").new()
		var prop: Node3D = src.prop_letter()
		src.free()
		var tex: Texture2D
		if prop.get_child_count(): tex = (prop.get_child(0).get_active_material(0) as BaseMaterial3D).albedo_texture
		prop.free()
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.35)
		shade.size = SIZE
		shade.position = -SIZE * 0.5 + Vector2(7, 9)
		add_child(shade)
		var paper := TextureRect.new()
		var cut := AtlasTexture.new()
		cut.atlas = tex
		cut.region = Rect2(0, 0, 1024, 512)
		paper.texture = cut
		paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper.size = SIZE
		paper.position = -SIZE * 0.5
		paper.modulate = Color(0.8, 0.77, 0.72)
		add_child(paper)
	func mark() -> void:
		var ink := preload("res://ui/postmark.gd").new()
		var k := SIZE / Vector2(1024, 512)
		ink.position = Vector2(554, 151) * k - SIZE * 0.5
		ink.scale = Vector2(1.0, 8.0 / 11.0) * 0.96 * k
		ink.material = UiStyle.ink()
		add_child(ink)
