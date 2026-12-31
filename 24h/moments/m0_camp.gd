extends Moment
# Початок: зупинка, вогнище, троє людей зі своїми байками.
var men := {}            # ім'я -> модель
var fire_pos := Vector3.ZERO
var _talk := 0
var _startle_cd := 12.0
var _talking := false
var _lids_taken := false
var _gun_taken := false
var _gun_action: Interactable
var _rustle := 26.0
var _quiet := 0.0
var _fire: Node3D
var _life := {}          # ім'я -> стан: поза, погляд, відліки
var _ids := {}          # текст репліки -> її номер
var _peak := 0.05
var _gun: Node3D
var _stack: Node3D
var _fuel := 20.0
const Gifts := preload("res://moments/gift.gd")
var _gifts: Gifts
var _fire_time := 0.0

# що вміє кожен, коли мовчить; Протяг завжди з кухлем
const CALM := {"Бублик": ["sit_knees", "sit_warm", "sit"], "Протяг": ["sit_mug"], "Мовчун": ["sit_warm", "sit", "sit_knees"]}
const GESTURE := {"Бублик": ["palm", "finger", "wave_off", "palm", "shrug"], "Протяг": ["palm_l", "wave_off_l", "palm_l", "finger_l"], "Мовчун": ["palm", "chest", "shrug", "finger", "palm"]}
# жест під певну репліку
const ON_LINE := {"camp_1_02": "finger", "camp_1_03": "wave_off_l", "camp_1_07": "north", "camp_1_08": "finger", "camp_2_02": "shrug", "camp_2_03": "shrug", "camp_2_05": "wave_off", "camp_2_08": "finger",
	"camp_2_07": "palm", "camp_3_01": "player", "camp_3_06": "shrug", "camp_3_09": "chest", "camp_4_03": "palm_l", "camp_4_04": "back", "camp_4_09": "chest", "camp_tune_02": "wave_off", "camp_player_1": "north", "camp_player_4": "chest",
	"camp_shot_1": "wave_off", "camp_startle_6": "shrug", "camp_greet_1": "palm"}
# хто сміється наприкінці репліки
const LAUGH := {"camp_1_09": ["Бублик"], "camp_2_02": ["Мовчун"], "camp_2_09": ["Бублик"], "camp_3_03": ["Бублик", "Мовчун"], "camp_3_05": ["Протяг"], "camp_4_06": ["Бублик"], "camp_4_08": ["Мовчун", "Бублик"]}

func spawn_xf() -> Transform3D: return at(Vector3(0.5, 0, 101), Vector3(3.5, 0, 88))
func loadout() -> Dictionary: return {"rifle": 15, "device": 1, "bandages": 1, "iodine": 1, "lids": 0, "hold": "none"}
func goal() -> Vector3:
	if not _lids_taken: return Vector3(4, 0, 90)
	if not _gun_taken and _life.has("Протяг") and Game.player.global_position.z > 84.0: return _life["Протяг"]["seat"]
	return Vector3(0, 0, 64)

func _reset() -> void:
	if _gifts and Game.hud: Game.hud.gift_hint(false)
	_gifts = null
	_fire_time = 0.0
	men.clear()
	_talk = 0
	_startle_cd = 12.0
	_talking = false
	_lids_taken = false
	_gun_taken = false
	_rustle = 26.0
	_quiet = 0.0
	_life.clear()
	_fuel = 20.0
	if Voice.subtitle.is_connected(_on_line): Voice.subtitle.disconnect(_on_line)
	if Game.noise.is_connected(_on_noise): Game.noise.disconnect(_on_noise)

func _prepare() -> void:
	var w: World = Game.world
	fire_pos = w.marker("camp", "fire", Vector3(0, 0.15, -1))
	var who := ["Бублик", "Протяг", "Мовчун"]
	var look := ["bublyk", "protiah", "movchun"]
	var fall := [Vector3(-1.7, 0.42, -1.6), Vector3(1.5, 0.42, -2.1), Vector3(1.6, 0.42, 0.5)]
	# куди дивляться колоди: сідають упоперек колоди, трохи довернувшись до вогню
	var across := [Vector3(1.9, 0, -0.45), Vector3(-1.02, 0, 1.65), Vector3(-1.85, 0, -0.85)]
	for i in 3:
		var m: HumanModel = Spawn.human(look[i])
		add_child(m)
		var p := w.marker("camp", "seat_%d" % (i + 1), fall[i])
		var d: Vector3 = ((across[i] as Vector3).normalized() * 0.65 + (fire_pos - p).normalized() * 0.35).normalized()
		# у позі сидіння таз на 0.36 зросту таза позаду початку координат, стопи на землі
		m.global_position = Vector3(p.x, p.y - 0.42, p.z) + d * 0.362 * m.hips_h
		m.global_position.y = maxf(p.y - 0.42, w.ground(m.global_position.x, m.global_position.z)) + 0.004
		m.rotation.y = atan2(-d.x, -d.z)
		m.pose(CALM[who[i]][0], 0.0)
		m.mod.look_k = 4.5
		men[who[i]] = m
		for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false): g.set_layer_mask_value(6, true)
		_life[who[i]] = {"seat": p, "pose": CALM[who[i]][0], "pose_t": randf_range(8.0, 16.0), "act_t": randf_range(3.0, 7.0), "gaze": "fire", "gaze_t": randf_range(0.5, 2.0), "talk": false, "busy": 0.0, "aim": 0.0, "aim_at": Vector3.ZERO, "aim_t": 0.0}
		# прості колайдери, щоб не ходити крізь людей
		var b := StaticBody3D.new()
		b.set_meta("surface", "mud")
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.3
		cs.shape = cap
		cs.position.y = 0.3
		b.add_child(cs)
		add_child(b)
		b.global_position = p + d * 0.12
	_fire = preload("res://moments/campfire.gd").new()
	add_child(_fire)
	_fire.global_position = fire_pos
	for id in Voice.lines: if str(id).begins_with("camp"): _ids[str(Voice.lines[id]["text"])] = str(id)
	Voice.subtitle.connect(_on_line)
	_props()

func _begin(jumped: bool) -> void:
	Game.objective("Візьми біля вогнища кришки й рушницю")
	Game.noise.connect(_on_noise)
	for pair in [["Бублик", "узяти в Бублика кришки", _take_lids], ["Протяг", "позичити в Протяга рушницю", _take_gun]]:
		var seat: Vector3 = _life[pair[0]]["seat"]
		var action := Interactable.make(self, seat + Vector3(0, 0.52, 0) + (fire_pos - seat).normalized() * 0.3, pair[1], pair[2], true, 2.8, 0.8)
		action.margin = 0.9
		if pair[0] == "Протяг": _gun_action = action
	_chat(run_id, 1.5 if jumped else 0.5)

func _near_fire() -> bool:
	return Game.playing and Game.moment < 2 and Game.player.global_position.distance_to(fire_pos) <= 30.0

func _chat(my: int, delay: float) -> void:
	_talking = true
	await wait(delay)
	if not alive(my): return
	var gr := Voice.pick("camp_greet")
	if gr != "" and _near_fire() and _quiet <= 0.0: await wait(Voice.say(gr, men.get(Voice.lines[gr]["who"])) + 1.2)
	if not alive(my): return
	if _near_fire() and _quiet <= 0.0: await Voice.play_dialog(["camp_tune_01", "camp_tune_02", "camp_tune_03"], men, 0.5)
	if not alive(my): return
	await wait(2.5)
	while alive(my) and state != "off":
		# Листоноша пішов далі — балачки не мають перебивати розмов деінде.
		var near := _near_fire()
		if _quiet > 0.0 or not near:
			await wait(1.0)
			continue
		_talk += 1
		var ids := []
		for l in Voice.lines:
			if l.begins_with("camp_%d_" % _talk): ids.append(l)
		if ids.is_empty():
			_talk = 0
			await wait(9.0)
			continue
		ids.sort()
		await Voice.play_dialog(ids, men, 0.4)
		if not alive(my): return
		await wait(randf_range(5.0, 9.0))

func _take_lids() -> void:
	_lids_taken = true
	_offer_gifts()
	_cued["x"] = true
	Game.player.lids += 10
	Sfx.ui("pickup", -4.0)
	Sfx.ui("lid_land", -10.0)
	_quiet = 7.0
	if _stack: _stack.visible = false
	Voice.interrupt()
	Voice.say("camp_player_1", men["Бублик"])
	if state == "active": Game.objective("Іди дорогою на північ, до площі Торфовиків" if _gun_taken else "Позич у Протяга рушницю та йди дорогою на північ")

func _offer_gifts() -> void:
	if _gifts or Game.gift != "" or state != "active": return
	_gifts = Gifts.new()
	add_child(_gifts)
	_gifts.offer(_life, _take_gift)

func _take_gift(id: String) -> void:
	if Game.gift != "" or state != "active" or Game.player.dead: return
	Game.gift = id
	_gifts.close()
	if Game.hud: Game.hud.gift_hint(false)
	Sfx.ui("pickup", -4.0)
	var owner_name: String = Gifts.OWNER[id]
	Voice.interrupt()
	for n in men:
		Voice.stop_who(n)
		if n != owner_name: _act(n, "wave_off")
	_quiet = Voice.say("gift_" + id, men[owner_name]) + 1.0

func _take_gun() -> void:
	_gun_taken = true
	Game.player.have["shotgun"] = true
	Game.player.res["shotgun"] = 12
	Game.player.mag["shotgun"] = 6
	Game.player.equip("shotgun")
	if _gun: _gun.visible = false
	if _lids_taken and state == "active": Game.objective("Іди дорогою на північ, до площі Торфовиків")
	Sfx.ui("pickup", -4.0)
	_directions()

func _directions() -> void:
	if _cued.has("camp_player_2") or not _near_fire(): return
	_cued["camp_player_2"] = true
	_quiet = 7.0
	Voice.interrupt()
	Voice.say("camp_player_2", men["Протяг"])

func _farewell() -> void:
	if not _gun_taken:
		_directions()
	elif _lids_taken and not Voice.is_speaking("Протяг") and not Voice.is_speaking("Бублик"):
		Voice.interrupt()
		_quiet = Voice.length("camp_player_4") + 1.0
		Voice.say("camp_player_4", men["Бублик"])

func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
	if _startle_cd > 0.0 or men.is_empty() or not _near_fire(): return
	if loud < 18.0 or pos.distance_to(fire_pos) > minf(loud, 45.0): return
	startle(pos, loud > 50.0)

func startle(pos: Vector3, shot := false) -> void:
	# Лякаються шурхоту: здригаються, обертаються, хтось шепоче.
	_startle_cd = 14.0
	_quiet = 6.0
	Voice.interrupt()
	for n in men:
		var m: HumanModel = men[n]
		var l: Dictionary = _life[n]
		get_tree().create_timer(randf_range(0.0, 0.22), false).timeout.connect(func() -> void: if is_instance_valid(m): m.act("startle"))
		l["busy"] = 1.6; l["gaze"] = "noise"; l["gaze_t"] = randf_range(3.4, 5.0); l["noise"] = pos + Vector3(0, 1.0, 0)
		l["pose"] = "sit_mug" if n == "Протяг" else "sit_knees"; l["pose_t"] = randf_range(6.0, 11.0)
		m.pose(l["pose"], 0.5)
	var id := Voice.pick("camp_shot" if shot else "camp_startle")
	if id != "" and _near_fire(): Voice.say(id, men.get(Voice.lines[id]["who"], men["Мовчун"]))
	var my := run_id
	await wait(3.8)
	if not alive(my): return
	# відлягло: хтось пирхне, хтось кивне
	var k: String = ["Бублик", "Мовчун"].pick_random()
	if not shot and not Voice.is_speaking(k): _act(k, "laugh")
	men["Протяг"].nod(0.8)

# ---------- живі люди ----------
func _props() -> void:
	# кухоль у Протяга, гілля біля Бублика, рушниця й кришки поруч
	men["Протяг"].hold(_mug())
	var s1: Vector3 = _life["Бублик"]["seat"]
	var b: Node3D = men["Бублик"]
	var pile := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _stick_mesh()
	mm.instance_count = 7
	var o: Vector3 = b.global_position + b.global_basis.x * 0.52 + b.global_basis.z * 0.10
	for i in 7:
		var row := i if i < 4 else i - 4
		var bs := Basis(Vector3.UP, b.rotation.y + randf_range(-0.16, 0.16)) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, randf() * TAU)
		mm.set_instance_transform(i, Transform3D(bs, o + b.global_basis.x * (row * 0.055 + (0.03 if i > 3 else 0.0)) + Vector3(0, 0.03 if i < 4 else 0.075, 0)))
	pile.multimesh = mm
	add_child(pile)
	# рушниця сперта на колоду ліворуч від Протяга
	var ps := HumanModel._weapon_scene("shotgun")
	if ps:
		_gun = ps.instantiate()
		add_child(_gun)
		var pr: Node3D = men["Протяг"]
		var foot: Vector3 = pr.global_position - pr.global_basis.x * 0.52 + Vector3(0, 0.02, 0) - pr.global_basis.z * 0.02
		var dir := (Vector3(0, 0.80, 0) + pr.global_basis.z * 0.46 - pr.global_basis.x * 0.05).normalized()     # стволом угору, спиною на колоду
		_gun.global_basis = Basis.looking_at(dir, pr.global_basis.z)
		_gun.global_position = foot + dir * 0.36
	# стос кришок на колоді коло Бублика
	if ResourceLoader.exists("res://player/vm/lid.tscn"):
		_stack = Node3D.new()
		add_child(_stack)
		_stack.global_position = s1 + Vector3(0.10, 0.012, 0.42)
		for i in 3:
			var l: Node3D = load("res://player/vm/lid.tscn").instantiate()
			_stack.add_child(l)
			l.position = Vector3(randf_range(-0.006, 0.006), i * 0.011, randf_range(-0.006, 0.006))
			l.rotation.y = randf() * TAU
			for t in l.find_children("*", "GeometryInstance3D", true, false):
				t.visibility_range_end = 22.0
				t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if i > 0 and str(t.name).contains("thread"): t.visible = false
	for t in [pile] + (_gun.find_children("*", "MeshInstance3D", true, false) if _gun else []): t.visibility_range_end = 45.0

static var _stick: Mesh
static func _stick_mesh() -> Mesh:
	if _stick: return _stick
	var c := CylinderMesh.new()
	c.top_radius = 0.018; c.bottom_radius = 0.026; c.height = 0.44; c.radial_segments = 7; c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/bark_brown_02/color.jpg")
	m.albedo_color = Color(0.62, 0.58, 0.55)
	m.uv1_scale = Vector3(1.0, 1.6, 1.0)
	c.material = m
	_stick = c
	return c

static func _mug() -> MeshInstance3D:
	# емальований кухоль: обертання обрису, вушко, темний край і чай усередині
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.50, 0.52, 0.47); var rim := Color(0.025, 0.035, 0.06); var tea := Color(0.055, 0.022, 0.010)
	var prof := [[0.0, -0.044, white], [0.034, -0.044, rim], [0.037, -0.040, white], [0.038, 0.034, white], [0.0385, 0.0345, rim], [0.0405, 0.043, rim], [0.037, 0.044, rim], [0.036, 0.036, white], [0.035, 0.018, white], [0.0345, 0.0175, tea], [0.0, 0.0175, tea]]
	var seg := 16
	for k in prof.size() - 1:
		for i in seg:
			var q := []
			for e in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var a: float = TAU * e[1] / seg
				q.append([Vector3(cos(a) * prof[e[0]][0], prof[e[0]][1], sin(a) * prof[e[0]][0]), prof[e[0]][2]])
			for v in [0, 1, 2, 0, 2, 3]: st.set_color(q[v][1]); st.add_vertex(q[v][0])
	# вушко в бік долоні (+X)
	for i in 8:
		var a0 := -PI * 0.5 + PI * i / 8.0; var a1 := -PI * 0.5 + PI * (i + 1) / 8.0
		for j in 5:
			var b0 := TAU * j / 5.0; var b1 := TAU * (j + 1) / 5.0
			var f := func(a: float, b: float) -> Vector3: return Vector3(0.036 + cos(a) * (0.024 + cos(b) * 0.004), sin(a) * (0.025 + cos(b) * 0.004), sin(b) * 0.0045)
			for v in [f.call(a0, b0), f.call(a1, b1), f.call(a1, b0), f.call(a0, b0), f.call(a0, b1), f.call(a1, b1)]: st.set_color(rim); st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.38
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	return mi

func _act(n: String, a: String) -> void:
	var m: HumanModel = men[n]
	_life[n]["busy"] = m.act(a)
	_life[n]["act"] = a

func _point(n: String, at_: Vector3) -> void:
	# показати рукою: тулуб довертається, рука йде за ним
	var l: Dictionary = _life[n]
	l["aim_at"] = at_; l["aim_t"] = 1.9; l["gaze"] = "spot"; l["gaze_t"] = 1.8; l["noise"] = at_
	_act(n, "palm_l" if n == "Протяг" else "point_sit")

func _on_line(who: String, text: String, secs: float, _dist: float) -> void:
	if not men.has(who) or not _ids.has(text): return
	var id: String = _ids[text]
	var my := run_id
	var l: Dictionary = _life[who]
	l["act_t"] = randf_range(1.6, 2.8)
	if ON_LINE.has(id):
		get_tree().create_timer(minf(0.35, secs * 0.2), false).timeout.connect(_on_line_act.bind(who, id, my))
	# слухачі: погляд на мовця не водночас, хтось кивне, хтось засміється
	for n in men:
		if n == who: continue
		if _life[n]["gaze"] != "noise":
			_life[n]["gaze_t"] = randf_range(0.12, 0.55); _life[n]["next"] = "speaker"
		if randf() < 0.45:
			get_tree().create_timer(maxf(secs * randf_range(0.5, 0.9), 0.6), false).timeout.connect(func() -> void: if alive(my) and is_instance_valid(men.get(n)): men[n].nod(randf_range(0.6, 1.1)))
		if LAUGH.has(id) and n in LAUGH[id]:
			get_tree().create_timer(maxf(secs - 0.7, 0.4), false).timeout.connect(func() -> void: if alive(my) and _startle_cd < 10.0: _act(n, "laugh"))

func _on_line_act(who: String, id: String, my: int) -> void:
	if not alive(my) or not Voice.is_speaking(who): return
	var a: String = ON_LINE[id]
	if a == "north": _point(who, fire_pos + Vector3(-1.5, 0.9, -14))
	elif a == "player": _point(who, Game.player.eye_pos())
	elif a == "back": _point(who, fire_pos + Vector3(8, 0.6, 5))
	else: _act(who, a)

func _feed(n: String) -> void:
	# підкинути гілку: нагнувся, узяв, кинув, іскри
	_act(n, "feed")
	var my := run_id
	var m: HumanModel = men[n]
	await wait(0.85)
	if not alive(my): return
	var st := MeshInstance3D.new()
	st.mesh = _stick_mesh()
	m.hold(st)
	await wait(0.95)
	if not alive(my) or not is_instance_valid(st): return
	var g := st.global_transform
	st.get_parent().remove_child(st)
	add_child(st)
	st.global_transform = g
	var to := fire_pos + Vector3(randf_range(-0.08, 0.08), 0.10, randf_range(-0.08, 0.08))
	var tw := st.create_tween()	# гілки не стане — і твіна теж
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(st): return
		st.global_position = g.origin.lerp(to, u) + Vector3(0, 0.38 * 4.0 * u * (1.0 - u), 0)
		st.global_basis = g.basis * Basis(Vector3(1, 0, 0.3).normalized(), u * 4.2), 0.0, 1.0, 0.55)
	tw.tween_callback(func() -> void: if is_instance_valid(_fire): _fire.stoke())
	tw.tween_interval(9.0)
	tw.tween_property(st, "scale", Vector3(0.05, 0.05, 0.05), 5.0)
	tw.tween_callback(st.queue_free)

func _level() -> float:
	# гучність голосу просто зараз: рот іде за звуком
	var i := AudioServer.get_bus_index("Voice")
	if i < 0: return 0.5
	var v := db_to_linear(maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)))
	_peak = maxf(_peak * 0.995, maxf(v, 0.004))
	return clampf(pow(v / _peak, 0.65) * 1.15 - 0.12, 0.0, 1.0)

func _alive_tick(d: float) -> void:
	var p = Game.player
	var eye: Vector3 = p.eye_pos() if p else Vector3.INF
	var speaker := ""
	for n in men: if Voice.is_speaking(n): speaker = n
	var lvl := _level() if speaker != "" else 0.0
	_fuel -= d
	for n in men:
		var m: HumanModel = men[n]
		var l: Dictionary = _life[n]
		var talk: bool = n == speaker
		m.say_mouth(lvl if talk else 0.0)
		l["busy"] -= d; l["act_t"] -= d; l["pose_t"] -= d; l["gaze_t"] -= d; l["aim_t"] -= d
		var near: float = eye.distance_to(m.head_pos())
		# --- поза
		if talk != l["talk"]:
			l["talk"] = talk
			if talk and l.get("act", "") == "drink": m.mod.stop_act(); l["busy"] = 0.0      # заговорив — кухоль від рота
			l["pose_t"] = 0.0 if talk and randf() < 0.65 else randf_range(1.0, 3.0)
		if l["pose_t"] <= 0.0 and l["busy"] <= 0.0:
			var opts: Array = CALM[n]
			var q: String = opts.pick_random()
			if talk and n != "Протяг": q = "sit_talk" if l["pose"] != "sit_talk" else "sit_knees"
			l["pose_t"] = randf_range(3.6, 7.2) if talk else randf_range(9.0, 20.0)
			if q != l["pose"]:
				l["pose"] = q
				m.pose(q, 0.9)
		# --- дія
		if l["act_t"] <= 0.0 and l["busy"] <= 0.0:
			if talk:
				l["act_t"] = randf_range(2.6, 4.4)
				if l["pose"] != "sit_talk": _act(n, GESTURE[n].pick_random())
			elif _startle_cd < 9.0:
				l["act_t"] = randf_range(9.0, 18.0)
				if n == "Протяг": _act(n, "drink")
				elif n == "Бублик" and _fuel <= 0.0:
					_fuel = randf_range(34.0, 60.0)
					_feed(n)
				elif randf() < 0.3: m.nod(0.6)
		# --- погляд
		if near < 1.7 and not talk and l["gaze"] in ["fire", "other"]: l["gaze_t"] = 0.0; l["next"] = "player"
		if l["gaze_t"] <= 0.0:
			var g: String = l.get("next", "")
			l["next"] = ""
			var r := randf()
			if g == "":
				if talk: g = "other" if r < 0.5 else ("player" if near < 7.0 and r < 0.85 else "fire")
				elif speaker != "": g = "speaker" if r < 0.74 else ("player" if near < 5.0 and r < 0.88 else "fire")
				else: g = "player" if near < 4.5 and r < 0.5 else ("fire" if r < 0.82 else "other")
			l["gaze"] = g
			l["gaze_t"] = randf_range(1.2, 3.0) if talk else randf_range(1.8, 4.6)
			if g == "other":
				var ks: Array = men.keys().filter(func(k: String) -> bool: return k != n)
				l["who"] = ks.pick_random()
		var to := fire_pos + Vector3(0, 0.15, 0)
		var w := 0.55
		match l["gaze"]:
			"speaker":
				if speaker != "" and speaker != n:
					to = men[speaker].head_pos()
					w = 0.95
			"player":
				if near < 9.0:
					to = eye
					w = 1.0
			"other":
				to = men[l["who"]].head_pos()
				w = 0.9
			"noise", "spot":
				to = l["noise"]
				w = 1.0
		if m.mod.act_anim and l["busy"] > 0.0 and n == "Протяг" and not talk and l["gaze"] != "noise": w = 0.0      # п'є — голова з кухлем
		m.look(to, w)
		var aw := 0.75 if l["aim_t"] > 0.0 else (0.30 if w > 0.8 else 0.0)
		l["aim"] = move_toward(l["aim"], aw, d * 1.2)
		if l["aim"] > 0.01: m.aim(l["aim_at"] if l["aim_t"] > 0.0 else Vector3(to.x, m.chest_pos().y, to.z), l["aim"])
		else: m.aim(to, 0.0)

func _tick(d: float) -> void:
	_startle_cd -= d
	_quiet -= d
	if men.is_empty(): return
	var p = Game.player
	if p == null or p.global_position.distance_to(fire_pos) < 45.0: _alive_tick(d)
	if state == "active":
		if p and not p.dead and Game.gift == "":
			var near: bool = p.global_position.distance_to(fire_pos) <= 5.0
			if not _gifts:
				_fire_time = _fire_time + d if near else 0.0
				if _fire_time >= 4.0: _offer_gifts()
			if _gifts and Game.hud: Game.hud.gift_hint(near)
		_rustle -= d
		if _rustle <= 0.0:
			_rustle = randf_range(40.0, 70.0)
			var pos := fire_pos + Vector3(randf_range(9, 15), 1, randf_range(-6, 6))
			Sfx.at("far_branch", pos, 2.0, 1.0, 40.0)
			startle(pos)
		if p and not p.dead and p.global_position.z < 87.0 and not _cued.has("bye") and _near_fire():
			_cued["bye"] = true
			_farewell()
		if p and not p.dead and p.global_position.z < 84.0:
			if _gifts: _gifts.close()
			if Game.hud: Game.hud.gift_hint(false)
			if not _lids_taken and p.lids == 0:
				p.lids = 6     # кришки лишилися в кишені ще з торік
			Game.objective("Перейди площу Торфовиків")
			finish()
			if not _gun_taken: _gun_action.use(p)
