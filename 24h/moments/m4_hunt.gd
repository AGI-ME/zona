extends Moment
# Момент 4. Тапер: темна музична школа, сліпа істота полює на слух.
# Перша хвилина після стрибка: тиша й крапання → одна нота з темряви → сповзає зі сцени, шкребеться ближче →
# завмирає за рогом і дихає → тінь перетинає прохід → полювання. Після ключа — тиша, крик і погоня до дверей.
const NOTES := {"c": "до", "d": "ре", "e": "мі", "f": "фа", "g": "соль", "a": "ля", "b": "сі"}
const TUNE := ["e", "g", "a", "g", "d"]
const HideSpot := preload("res://moments/hide_spot.gd")
const Ear := preload("res://moments/ear.gd")
const Metro := preload("res://moments/metronome.gd")
const Bell := preload("res://moments/school_bell.gd")
var metros: Array[Metro] = []
var bell: Bell
var _metro_seen := false
var _school_rng := RandomNumberGenerator.new()
const O := Vector3(-38, 0, -62)
# схованки: вид, очі, куди щілина, де стати, ширина й висота стулок (місцеві координати школи)
const NOOKS := [
	["coats", Vector3(-2.78, 1.45, 6.5), Vector3.RIGHT, Vector3(-3.42, 0.15, 5.7), 1.2, 1.7],
	["stage", Vector3(-2.48, 0.47, -3.5), Vector3.LEFT, Vector3(-3.05, 0.15, -3.5), 1.0, 0.4],
	["wardrobe", Vector3(2.33, 1.5, -4.5), Vector3.RIGHT, Vector3(2.9, 0.15, -4.5), 1.5, 2.1],
	["wardrobe", Vector3(5.54, 1.5, -1.9), Vector3.RIGHT, Vector3(6.1, 0.15, -1.9), 1.2, 2.0],
	["wardrobe", Vector3(7.4, 1.5, 3.56), Vector3.BACK, Vector3(7.3, 0.15, 4.1), 1.3, 2.1],
	["wardrobe", Vector3(10.0, 1.45, 3.56), Vector3.BACK, Vector3(10.05, 0.15, 4.12), 1.1, 1.9],
]
# стелажі, які можна звалити за собою: де стоїть, куди падає, де саме перегороджує прохід
const SHELVES := [
	[Vector3(-2.85, 0.15, 0.62), Vector3.LEFT, Vector3(-3.9, 0.15, 0.62)],
	[Vector3(7.75, 0.15, 0.56), Vector3.LEFT, Vector3(6.6, 0.15, 0.56)],
	[Vector3(2.02, 0.15, -5.62), Vector3.FORWARD, Vector3(2.02, 0.15, -6.6)],
]
# де цього разу ключ, по одному на крило: місце, точна підказка (якщо довго не знаходиться), записка, обхід Тапера біля крила,
# скільки секунд він бариться після дзенькоту (із західного класу один вихід: дати з нього вискочити)
const KEYS := [
	[Vector3(-10.9, 1.115, -7.72), "Ще раз: західний клас, підвіконня в дальньому кутку", "Записка: «Ключ у західному класі, ліворуч від зали. Прикрутив дротом. О.»", [Vector3(-6.7, 0.15, -0.8), Vector3(-11.6, 0.15, 1.6)], 2.6],
	[Vector3(3.05, 0.925, -7.2), "Ще раз: комора за сценою, скриня під стіною", "Записка: «Ключ у коморі за сценою. Прикрутив дротом. О.»", [Vector3(-4.6, 0.15, -6.5), Vector3(0.7, 0.15, -6.65)], 0.8],
	[Vector3(11.0, 1.115, -7.72), "Ще раз: східний клас, підвіконня в дальньому кутку", "Записка: «Ключ у східному класі, праворуч від зали. Прикрутив дротом. О.»", [Vector3(8.6, 0.15, -3.9), Vector3(11.6, 0.15, -0.9)], 1.4],
]
const WIRE := 6.0      # відпустив — розкручене лишається
static var _last_key := -1
var _key: Array = KEYS[0]
var _wire := 0.0
var _wiring := false
var _wire_item: Interactable
var _wire_mesh: Node3D
# бите скло на підлозі: хрускає навіть під тихим кроком, зате його видно й можна обійти
const GLASS := [
	Vector3(-1.1, 0.155, 2.15), Vector3(4.7, 0.155, 2.15), Vector3(8.9, 0.155, 2.2), Vector3(-7.2, 0.155, 2.3), Vector3(-3.5, 0.155, -2.5),
	Vector3(-6.0, 0.155, -0.7), Vector3(-0.8, 0.655, -3.2), Vector3(0.0, 0.155, -6.6), Vector3(6.4, 0.155, -0.7), Vector3(8.0, 0.155, -3.9),
	Vector3(10.7, 0.155, -4.1), Vector3(6.3, 0.155, 3.9), Vector3(5.0, 0.155, 5.5), Vector3(3.7, 0.155, -4.4),
]
const GLASS_R := 0.6
var _crunch := -9.0
var nooks: Array = []
var shelves: Array = []
var note_read := false
var ear: Control
var beast: Taper
var _scarf_tried := false
var taper_dead := false    # після школи повтор насосної вже не відтворює звіра
var piano := Vector3.ZERO
var item := Vector3.ZERO
var door := Vector3.ZERO
var taken := false
var _quiet := true
var _push := 0.0
const PUSH := 1.15
const GENTLE_PUSH := 1.85
var _door_loud := false
var manual := false        # для перевірок: режисер мовчить
var _played: Array = []
var _glimpsed := false
var _pass_started := -1.0
var _pass_near := 0.0
var _pass_done := false
var _still := 0.0
var _still_at := Vector3.INF
var _keynode: Node3D
var _lull: AudioStreamPlayer3D
var _heart: AudioStreamPlayer
var _lamps: Array = []
var _powered := false
var _saw_flicker := false
var _rim: OmniLight3D

const FIND := "Ключ від насосної десь у школі. Почни зі сцени в залі. Ctrl — тихий крок"
var _told := 0        # підказка про кришку: 0 — ще не було, 1 — на екрані, 2 — уже сказано
var _told_t := 0.0
func spawn_xf() -> Transform3D: return at(Vector3(-38, 0.05, -56.2), Vector3(-38, 0, -66))
func loadout() -> Dictionary: return {"rifle": 15, "shotgun": 14, "pistol": 16, "device": 1, "lids": 8, "bandages": 2, "iodine": 1, "drop": true, "torch": true, "hold": "shotgun"}
func region_has(p: Vector3) -> bool: return Game.main.in_school(p)
func goal() -> Vector3:
	if taken: return Vector3(-38, 0, -52)
	if not note_read: return _note_at
	return item if _look_t > 55.0 else Vector3.INF      # спершу хай пошукає сам
func death_text(c: String) -> String:
	if c == "taper" and beast: return "Тапер почув " + beast.last_sound
	return {"radiation": "Згубила радіація", "cold": "Невпадь забрала останнє тепло",
		"fall": "Розбився при падінні"}.get(c, "Лист не донесено")

func _reset() -> void:
	if not Game.main._retrying: _scarf_tried = false
	metros.clear()
	bell = null
	_metro_seen = false
	taken = false
	_quiet = true
	_push = 0.0
	_door_loud = false
	note_read = false
	nooks.clear()
	shelves.clear()
	ear = null
	_hide_told = false
	manual = false
	_played.clear()
	_glimpsed = false
	_pass_started = -1.0
	_pass_near = 0.0
	_pass_done = false
	_still = 0.0
	_still_at = Vector3.INF
	_lull = null
	_heart = null
	_lamps.clear()
	_powered = false
	_saw_flicker = false
	beast = null

func _prepare() -> void:
	var w: World = Game.world
	piano = w.marker("school", "piano", Vector3(8, 0.9, -5))
	_note_at = w.marker("school", "item_spot", Vector3(1.12, 1.15, -4.95))
	# щоспроби інше крило
	var ki := randi() % KEYS.size()
	if ki == _last_key: ki = (ki + 1 + randi() % (KEYS.size() - 1)) % KEYS.size()
	var forced := str(Cfg.args.get("key", ""))
	if forced in ["0", "1", "2"]: ki = int(forced)
	_last_key = ki
	_key = KEYS[ki]
	item = O + _key[0]
	_hint = _key[1]
	_wire = 0.0
	_wiring = false
	_look_t = 0.0
	door = w.marker("school", "door_main", Vector3(0, 0.15, 8)) + Vector3(0, 0, -1.2)
	beast = Taper.new()
	beast.scarf_tried = _scarf_tried
	beast.scarf_found.connect(_scarf_found)
	beast.scarf_taken.connect(_scarf_taken)
	taper_dead = false
	beast.fell.connect(func(): taper_dead = true)
	var pp := w.markers("school", "patrol_")
	if pp.is_empty(): pp = [Vector3(-48, 0, -60), Vector3(-28, 0, -60), Vector3(-30, 0, -67), Vector3(-46, 0, -67)]
	# На південному заході сітка закінчується в дверях класу.
	for i in pp.size():
		var local: Vector3 = pp[i] - O
		if local.x < -4.5 and local.z > 3.0: pp[i] = O + Vector3(-11.5, 0.15, 3.05)
	beast.points = pp
	beast.piano = piano
	beast.beat = _key[3].map(func(v): return O + v)
	beast.intercept = O + [Vector3(-9.8, 0.15, 1.55), Vector3(-1.4, 0.65, -5.6), Vector3(6.6, 0.15, 0.55)][ki]
	beast.door = door
	var bp := Vector3(piano.x, 0.05, piano.z)
	var bs := INF
	for q in w.markers("school", "beast_"):
		if q.distance_to(piano) < bs:
			bs = q.distance_to(piano)
			bp = q
	beast.position = bp + Vector3.UP * 0.03
	add_child(beast)
	_rim = OmniLight3D.new()
	_rim.light_color = Color(0.46, 0.68, 1.0)
	_rim.omni_range = 1.85
	_rim.light_energy = 0.0
	_rim.visible = false
	beast.add_child(_rim)
	beast.state = "frozen"
	# ключ від насосної
	_keynode = Node3D.new()
	add_child(_keynode)
	_keynode.global_position = item
	var km := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.028
	tm.outer_radius = 0.04
	km.mesh = tm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.75, 0.7, 0.62)
	mt.metallic = 1.0
	mt.roughness = 0.3
	km.material_override = mt
	_keynode.add_child(km)
	var stem := HideSpot.box(_keynode, Vector3(0.012, 0.012, 0.085), Vector3(0, 0, 0.078), mt)
	HideSpot.box(stem, Vector3(0.03, 0.012, 0.012), Vector3(0.018, 0, 0.032), mt)
	_wire_mesh = Node3D.new()
	_keynode.add_child(_wire_mesh)
	var rust := HideSpot.mat(Color(0.52, 0.29, 0.15))
	rust.emission_enabled = true
	rust.emission = Color(0.07, 0.035, 0.014)
	var coil := TorusMesh.new()
	coil.inner_radius = 0.012
	coil.outer_radius = 0.019
	coil.rings = 18
	coil.ring_segments = 6
	coil.material = rust
	for k in 6:
		var loop := MeshInstance3D.new()
		loop.mesh = coil
		loop.rotation.x = PI / 2
		loop.position.z = 0.05 + k * 0.011
		_wire_mesh.add_child(loop)
	HideSpot.box(_wire_mesh, Vector3(0.0045, 0.12, 0.0045), Vector3(0, 0.06, 0.05), rust)
	_wire_item = Interactable.make(_keynode, item, "розкрутити дріт на ключі (тримай)", _untwist, false, 2.1, 0.86)
	var paper := HideSpot.box(self, Vector3(0.15, 0.003, 0.21), Vector3.ZERO, HideSpot.mat(Color(0.74, 0.70, 0.58)), Vector3(0, 0.4, 0))
	paper.global_position = _note_at + Vector3(0, 0.008, 0)
	Interactable.make(paper, _note_at + Vector3(0, 0.03, 0), "прочитати записку", _read, true, 2.1, 0.86)
	for q in NOOKS:
		var h: Node3D = HideSpot.new()
		add_child(h)
		h.setup(q[0], O + q[1], q[2], O + q[3], q[4], q[5])
		h.entered.connect(_on_hide)
		nooks.append(h)
	beast.nooks = nooks
	for q in SHELVES: _make_shelf(q)
	beast.blocks = shelves
	_stage_step()
	_strew_glass()
	_crunch = -9.0
	for k in NOTES:
		var n := w.marker_node("school", "key_" + k)
		if n:
			var i := Interactable.make(self, n.global_position + Vector3(0, 0.02, 0), "натиснути клавішу", _press.bind(k, n), false, 1.25, 0.975)
			i.name = "Key_" + k
	# серце листоноші: чути, коли Тапер зовсім поруч
	var hs := Sfx.stream("heart")
	if hs:
		_heart = AudioStreamPlayer.new()
		_heart.stream = Sfx._looped(hs)
		_heart.bus = "SFX"
		_heart.volume_db = -60.0
		add_child(_heart)
	_make_lamps()
	_make_instruments()
	var cl := CanvasLayer.new()
	cl.layer = 8
	add_child(cl)
	ear = Ear.new()
	cl.add_child(ear)
	if not Game.noise.is_connected(_on_noise): Game.noise.connect(_on_noise)
	var vm = Game.player.vm
	if vm and vm.has_signal("event") and not vm.is_connected("event", _on_gun): vm.connect("event", _on_gun)

func _make_instruments() -> void:
	var slots := range(Metro.SPOTS.size())
	for i in 2:
		var m := Metro.new()
		add_child(m)
		m.setup(O, slots.pop_at(_school_rng.randi_range(0, slots.size() - 1)))
		metros.append(m)
	var forced := str(Cfg.args.get("bell", ""))
	if forced == "1" or (forced != "0" and _school_rng.randf() < 0.5):
		bell = Bell.new()
		add_child(bell)
		bell.setup(O, _school_rng)

func _see_metro() -> bool:
	var p: Player = Game.player
	if state != "active" or p.nook: return false
	for m in metros:
		var to := m.use.global_position - p.eye_pos()
		if m.use.enabled and to.length() <= 2.2 and p.aim_dir().dot(to.normalized()) > 0.82 and _clear(p.eye_pos(), m.use.global_position): return true
	return false

func _instruments(d: float) -> void:
	if Game.player.dead:
		if bell and bell.phase != "off": bell.stop(beast)
		for m in metros: m.stop()
		return
	if bell and beast.state in ["scarf", "piano"]:
		if bell.phase in ["warning", "ring", "quiet"]: bell.stop(beast)
	elif bell and not taken and (_hunting() or bell.phase in ["warning", "ring", "quiet"]):
		bell.tick(d, beast)
	for m in metros: m.tick(d, beast)
	if not _metro_seen and _see_metro():
		_metro_seen = true
		cue("m4_metro", false, 0.0, _see_metro)

func _begin(jumped: bool) -> void:
	_told = 0
	Game.objective(FIND)
	beast.state = "lurk"
	beast._motif = ["e"]
	beast._note_t = 3.7 if jumped else 7.5
	beast.fell.connect(func(): Sfx.music("", -60, 3.0))
	beast.attacked.connect(func(): cue("m4_08", false, 0.0, _in_danger))
	beast.left_nook.connect(func(): cue("m4_hide_2", false, 0.0, _in_nook))
	beast.seen_first.connect(_on_glimpse)
	beast.heard.connect(func(k): if ear: ear.heard = maxf(ear.heard, 0.35 + k * 0.65))
	if not Game.player.torch_on: Game.player.set_torch(true)
	if _heart: _heart.play()
	_first_minute(jumped)

# ================= перша хвилина =================
func _first_minute(jumped: bool) -> void:
	var my := run_id
	var late := 0.0 if jumped else 5.0
	# 0–5 с: крапає
	for t in [0.6, 1.3, 0.9, 1.5]:
		await wait(t)
		if not alive(my): return
		var a := randf() * TAU
		Sfx.at("drip", Game.player.global_position + Vector3(cos(a) * 5.0, 2.0, sin(a) * 5.0), -5.0, 1.0, 30.0)
		if not jumped: cue("m4_radio_02", true)
	await wait(0.7 + late)
	if not alive(my) or manual: return
	cue("m4_03", false, -4.0)
	await wait(0.5)
	if not alive(my) or manual or beast.state != "lurk": return
	# сповзає зі сцени: удар по низьких клавішах, далі самі пазурі
	Sfx.at("piano_low", piano, -2.0, 0.9, 45.0)
	Sfx.music("mus_tension", -19.0, 6.0)
	var plan: Array = await _plan_crossing()
	if not alive(my) or beast.state != "lurk": return
	if _ahead():
		# Іде навпростець до ключа: зустріч біля того крила. Спершу шкряботіння, тоді тінь, а вже потім полювання.
		await _meet(my)
		return
	if plan.is_empty():
		beast.start_hunt()
		_glimpsed = true
		return
	beast.stalk(plan[0])
	while alive(my) and beast.state == "stalk": await wait(0.1)
	if not alive(my): return
	if beast.state == "hold":
		# за рогом. Дихає.
		while alive(my) and beast.state == "hold" and time < 13.0 + late: await wait(0.1)
		if not alive(my): return
	if beast.state == "hold" and _pass_started < 0.0: _cross()
	_glimpsed = true

func _steps(a: Vector3, b: Vector3) -> PackedVector3Array:
	# шлях, порізаний на кроки по пів метра
	var out := PackedVector3Array()
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, a, b, true)
	if path.size() < 2 or path[path.size() - 1].distance_to(b) > 1.2: return out
	for i in range(1, path.size()):
		var n := maxi(1, int(path[i].distance_to(path[i - 1]) / 0.6))
		for k in n: out.append(path[i - 1].lerp(path[i], float(k) / n))
	out.append(path[path.size() - 1])
	return out

func _cross_score(st: PackedVector3Array) -> float:
	# скільки шляху видно листоноші просто перед ним; початок і кінець мають бути в темряві
	if st.size() < 5: return -1.0
	var p = Game.player
	var eye: Vector3 = p.eye_pos()
	if beast.seen_from(eye, st[0]) or beast.seen_from(eye, st[st.size() - 1]): return -1.0
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var n := 0
	for i in range(1, st.size() - 1):
		var to := st[i] - eye
		to.y = 0.0
		var l := to.length()
		if l < 2.6 or l > 15.0 or to.dot(fwd) < l * 0.5: continue
		if beast.seen_from(eye, st[i]): n += 1
	if n < 2: return -1.0
	return minf(n, 7.0) - st.size() * 0.05

func _plan_crossing() -> Array:
	# Звідки й куди перебігти, щоб листоноша побачив саму тінь. Рахується частинами, по точці на кадр.
	var my := run_id
	var best := []
	var bs := 0.0
	for a in beast.points:
		await get_tree().physics_frame
		if not alive(my) or beast.state != "lurk": return []
		if beast.seen_from(Game.player.eye_pos(), a): continue
		var way := _steps(beast.global_position, a)
		if way.is_empty() or way.size() > 34: continue
		var open := 0
		for q in way: open += int(beast.seen_from(Game.player.eye_pos(), q))
		for b in beast.points:
			if b == a: continue
			var s := _cross_score(_steps(a, b))
			if s <= 0.0: continue
			s -= open * 0.8 + way.size() * 0.12
			if best.is_empty() or s > bs:
				bs = s
				best = [a, b]
	return best

func _ahead() -> bool:
	# уже пройшов вестибюль і записки не чекав
	return not note_read and not taken and Game.player.global_position.z - O.z < 1.0

func _meet(my: int) -> void:
	_glimpsed = true
	var to: Vector3 = beast.beat[0]
	if Game.player.global_position.distance_to(to) < 3.5: to = beast.beat[1]
	Sfx.at("taper_scratch", beast.head(), beast.muffled(4.0), 0.9, 40.0)
	beast.stalk(to)
	while alive(my) and beast.state == "stalk" and beast._t < 6.0: await wait(0.1)
	if alive(my) and not taken and beast.state in ["stalk", "hold"]: beast.start_hunt()

func _cross() -> void:
	var to := Vector3.INF
	var bs := 0.0
	for b in beast.points:
		var s := _cross_score(_steps(beast.global_position, b))
		if s > bs:
			bs = s
			to = b
	if to == Vector3.INF: beast.start_hunt()
	else: beast.glimpse(beast.global_position, to)

func _on_glimpse() -> void:
	Game.player.shake(0.12)
	Sfx.music("mus_tension", -11.0, 0.6)
	var my := run_id
	await wait(1.7)
	if alive(my): cue("m4_05", false, -4.0, _need_advice)

# ================= шум, схованки, стелажі =================
var _note_at := Vector3.ZERO
var _hint := ""
var _look_t := 0.0      # скільки вже шукає ключ після записки
var _hide_told := false

func _scarf_found() -> void:
	_scarf_tried = true
	hush()
	Voice.stop_who("Орися")
	Voice.say("scarf_know", null, -4.0)

func _scarf_quiet() -> bool:
	return state == "active" and beast and beast.state == "piano" and not Game.player.dead

func _scarf_taken() -> void:
	hush()
	Voice.say("scarf_gone", null, -3.0)
	var my := run_id
	await wait(6.0)
	if not alive(my) or not _scarf_quiet(): return
	for i in range(1, 4):
		cue("scarf_radio_%d" % i, i != 2, 0.0, _scarf_quiet)

func _hunting() -> bool:
	return state == "active" and beast != null and beast.state not in ["calm", "dead", "frozen", "lurk", "leave", "scarf", "piano"]

func _in_danger() -> bool:
	return _hunting() and Game.player.nook == null

func _need_advice() -> bool:
	return not taken and _in_danger()

func _hide_advice() -> bool:
	return _need_advice() and not _hide_told and Game.player.crouching and beast.state in ["alert", "go", "sniff"]

func _in_nook() -> bool:
	return _hunting() and Game.player.nook != null

func _radio_fits() -> bool:
	return _need_advice() and beast.global_position.distance_to(Game.player.global_position) >= 6.0

func _glass_ahead() -> bool:
	var p: Player = Game.player
	if state != "active" or p.nook or taken: return false
	var forward := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	for g in GLASS:
		var to: Vector3 = O + g - p.global_position
		if absf(to.y) > 0.65 or to.length_squared() > 9.0: continue
		to.y = 0.0
		if to.dot(forward) > to.length() * 0.65 and _clear(p.eye_pos(), O + g + Vector3.UP * 0.1): return true
	return false

func _sound(at_: Vector3, loud: float, source: String) -> void:
	# Сигнал синхронний. Запам'ятовуємо причину лише там, де Тапер справді почув шум.
	var prev := beast.noise_source
	beast.noise_source = source
	Game.make_noise(at_, loud, Game.player)
	beast.noise_source = prev

func _on_noise(_pos: Vector3, loud: float, who: Node) -> void:
	if state != "active" or who != Game.player: return
	if loud >= 60.0: _pop_lamp(_pos)
	# Дріт і випадковий хрускіт навприсядки чутно на місці, але вони не видають увесь маршрут.
	if not taken and loud > 4.5 and not (beast.noise_source == "хрускіт скла" and loud == 7.5):
		_quiet = false
	if ear: ear.noise(loud)
	if loud > 20.0 or time - _crunch < 0.45: return
	for g in GLASS:
		var to: Vector3 = _pos - O - g
		if absf(to.y) > 0.4 or Vector2(to.x, to.z).length() > GLASS_R: continue
		_crunch = time
		Sfx.at("hit_glass", _pos, -9.0 if loud < 4.0 else -3.0, randf_range(0.75, 0.95), 25.0)
		_sound(_pos, 7.5 if loud < 4.0 else loud + 4.0, "хрускіт скла")
		return

func _on_gun(n: String) -> void:
	# Перезарядка дзвенить не гірше за кроки.
	if state != "active" or Game.player.dead: return
	var l: float = {"shell_in": 5.5, "mag_in": 6.0, "mag_out": 5.0, "bolt_open": 6.0, "bolt_close": 6.5, "pump": 8.0}.get(n, 0.0)
	if l > 0.0: _sound(Game.player.global_position, l, "клацання зброї")

func _read() -> void:
	note_read = true
	cue(["m4_note_w", "m4_note", "m4_note_e"][KEYS.find(_key)])
	Sfx.ui("paper", -6.0)
	if not taken: Game.objective(_key[2])

func _on_hide(spot: Node3D) -> void:
	if _told == 1: _told = 2
	if beast: beast.hid(spot)
	if _hide_told or taken: return
	_hide_told = true
	Game.objective("Підійде впритул — тримай Ctrl, не дихай")
	var my := run_id
	await wait(9.0)
	if alive(my) and state == "active" and not taken: Game.objective(_goal_text())

func _goal_text() -> String: return FIND if not note_read else (_hint if _look_t > 55.0 else _key[2])

func _stage_step() -> void:
	# Продовження задньої сходинки там, де шлях із комори перетинає край сцени.
	var step := StaticBody3D.new()
	step.set_meta("surface", "wood")
	add_child(step)
	step.global_position = O + Vector3(-0.4, 0.275, -6.05)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.25, 0.5)
	shape.shape = box
	step.add_child(shape)
	HideSpot.box(step, box.size, Vector3.ZERO, HideSpot.mat(Color(0.58, 0.5, 0.42), true))

func _strew_glass() -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.004, 0.055)
	var mt := HideSpot.mat(Color(0.60, 0.70, 0.68))
	mt.roughness = 0.12
	mt.metallic_specular = 0.9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = GLASS.size() * 16
	var i := 0
	for g in GLASS:
		for k in 16:
			var a := randf() * TAU
			var l := sqrt(randf()) * GLASS_R * 0.95
			var b := Basis(Vector3.UP, randf() * TAU).rotated(Vector3.RIGHT, randf_range(-0.12, 0.12)).scaled(Vector3.ONE * randf_range(0.4, 1.4))
			mm.set_instance_transform(i, Transform3D(b, O + g + Vector3(cos(a) * l, 0.004, sin(a) * l)))
			i += 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _make_shelf(q: Array) -> void:
	var b := StaticBody3D.new()
	b.set_meta("surface", "wood")
	add_child(b)
	b.global_position = O + q[0]
	b.rotation.y = atan2(-q[1].x, -q[1].z)      # −Z — куди падає
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.30, 1.85, 0.42)
	cs.shape = bx
	cs.position.y = 0.925
	b.add_child(cs)
	beast.add_collision_exception_with(b)
	var body := Node3D.new()
	b.add_child(body)
	var wood := HideSpot.mat(Color(0.58, 0.50, 0.42), true)
	for z in [-0.2, 0.2]: HideSpot.box(body, Vector3(0.30, 1.85, 0.025), Vector3(0, 0.925, z), wood)
	for y in [0.08, 0.5, 0.95, 1.4, 1.83]: HideSpot.box(body, Vector3(0.29, 0.025, 0.40), Vector3(0, y, 0), wood)
	var dull := [Color(0.24, 0.13, 0.10), Color(0.13, 0.17, 0.15), Color(0.30, 0.27, 0.2)]
	for y in [0.62, 1.07]: for i in 3: HideSpot.box(body, Vector3(0.2, 0.2, 0.05), Vector3(0, y, -0.12 + i * 0.07), HideSpot.mat(dull[i]))
	var s := {"at": O + q[2], "down": false, "gone": false, "node": b, "body": body, "shape": cs, "t": 0.0}
	s["smash"] = _smash.bind(s)
	var it := Interactable.make(b, b.global_position + Vector3(0, 1.15, 0), "звалити стелаж (тримай)", _topple.bind(s), false, 1.9, 0.55)
	it.margin = 0.7
	s["item"] = it
	shelves.append(s)

func _topple(s: Dictionary) -> void:
	# Тримати E трохи більш як пів секунди; відпустив — стелаж стоїть.
	if s["down"] or s["t"] > 0.0: return
	var my := run_id
	var p = Game.player
	s["t"] = 0.001
	Sfx.at("metal_groan", s["node"].global_position, -14.0, 1.6, 20.0)
	while s["t"] < 0.6:
		await get_tree().physics_frame
		if not alive(my): return
		if get_tree().paused: continue
		s["t"] += get_physics_process_delta_time()
		s["body"].rotation.x = -0.16 * smoothstep(0.0, 0.6, s["t"])
		var held: bool = Input.is_physical_key_pressed(KEY_E) or p.get_meta("auto_use", false)
		if not held or p.dead or p.nook or p.global_position.distance_to(s["node"].global_position) > 2.4:
			s["t"] = 0.0
			s["body"].rotation.x = 0.0
			return
	s["down"] = true
	s["item"].enabled = false
	# упав: низька перешкода, листоноша переступить, а Тапер у ній заплутається
	s["shape"].disabled = true
	var tw := create_tween()
	tw.tween_property(s["body"], "rotation:x", -PI * 0.5, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await wait(0.32)
	if not alive(my): return
	Sfx.at("door_slam", s["at"], 0.0, 1.15, 45.0)
	cue("m4_shelf")
	Sfx.at("hit_wood", s["at"], 2.0, 0.6, 40.0)
	Game.player.shake(0.25)
	_sound(s["at"], 14.0, "гуркіт стелажа")

func _smash(s: Dictionary) -> void:
	if s["gone"]: return
	s["gone"] = true
	s["down"] = false
	Sfx.at("body_crunch", s["at"], -2.0, 0.7, 35.0)
	Sfx.at("hit_wood", s["at"], 3.0, 0.55, 40.0)
	Fx.impact(s["at"] + Vector3(0, 0.3, 0), Vector3.UP, "wood")
	var i := 0
	for c in s["body"].get_children():
		c.rotation += Vector3(0.0, randf_range(-0.5, 0.5), randf_range(-0.4, 0.4))
		c.position.z = 0.17 - i * 0.004
		i += 1

# ================= піаніно =================
func _press(k: String, node: Node3D) -> void:
	_pop_lamp(node.global_position)
	Sfx.at("piano_" + k, piano, 1.0, 1.0, 50.0)
	var y: float = node.get_meta("y0", node.position.y)
	node.set_meta("y0", y)
	var tw := create_tween()
	tw.tween_property(node, "position:y", y - 0.012, 0.05)
	tw.tween_property(node, "position:y", y, 0.18)
	_played.append(k)
	if _played.size() > 5: _played.pop_front()
	if beast == null or beast.state == "calm": return
	if _played == TUNE and beast.state != "dead":
		_solve()
		return
	var right := 0
	for n in range(2, 5):
		if _played.size() >= n and _played.slice(-n) == TUNE.slice(0, n): right = n
	if right > 0: beast.hesitate(2.6 + right * 0.6)
	else: _sound(piano, 14.0, "піаніно")

func _solve() -> void:
	Game.solved_lullaby = true
	beast.calm_down()
	Sfx.music("", -60, 2.0)
	var my := run_id
	await wait(3.5)
	if not alive(my) or beast == null or beast.state != "calm": return
	_lull = Sfx.attach("piano_lullaby", beast, 2.0, true, 60.0)

# ================= ключ і погоня =================
func _show_wire() -> void:
	for k in 6: _wire_mesh.get_child(k).visible = k >= floori(_wire)
	var tail := _wire_mesh.get_child(6) as Node3D
	var angle := sin(_wire * TAU) * 1.1
	tail.rotation.z = angle
	tail.scale.y = 1.0 + _wire * 0.16
	tail.position = Vector3(-sin(angle), cos(angle), 0) * 0.06 * tail.scale.y
	tail.position.z = 0.05 + _wire * 0.011

func _untwist() -> void:
	# Довго, і дріт рипить: за п'ять метрів Тапер його чує. Підійшов — відпусти й завмри, розкручене не пропадає.
	if _wiring or taken: return
	_wiring = true
	var my := run_id
	var p = Game.player
	var tick := 0.0
	var hp: float = p.health
	while _wire < WIRE:
		await get_tree().physics_frame
		if not alive(my): return
		if get_tree().paused: continue
		var held: bool = Input.is_physical_key_pressed(KEY_E) or p.get_meta("auto_use", false)
		if taken or not held or p.health < hp - 1.0 or p.dead or p.nook or p.eye_pos().distance_to(item) > 2.4:
			_wiring = false
			if p.health < hp - 1.0: _wire = maxf(_wire - 2.0, 0.0)      # від удару дріт вислизнув
			_wire_item.prompt = "докрутити дріт (тримай)"
			_show_wire()
			return
		hp = p.health      # рахуємо лише удар, а не повільну втрату від радіації
		var d := get_physics_process_delta_time()
		# Навприсядки дріт піддається швидше.
		var shaky: bool = beast.loud_hunt and p.health < 100.0 and not p.crouching and beast.state not in ["dead", "calm"]
		_wire += d * (0.4 if shaky else 1.0)
		tick -= d
		if tick <= 0.0:
			tick = 0.9
			if beast.loud_hunt and beast.state in ["roam", "listen", "stalk", "hold", "flank"] and beast._deaf <= 0.0 and beast._wait < WIRE - _wire + 2.5:
				beast.flank(WIRE - _wire + 3.0)
			Sfx.at("metal_groan", item, -21.0, 2.2, 9.0)
			_sound(item, 8.5 if beast.loud_hunt and not p.crouching else 4.5, "рипіння дроту")
		_wire_item.prompt = "тремтять руки… присядь — Ctrl" if shaky else "дріт піддається…"
		_show_wire()
		if (_wire >= 2.0 and _wire - d < 2.0) or (_wire >= 4.0 and _wire - d < 4.0):
			if beast and beast.state not in ["dead", "calm"] and beast.global_position.distance_to(p.global_position) < 14.0:
				Sfx.at("taper_scratch", beast.head(), beast.muffled(4.0), 0.84, 24.0)
				for lamp in _lamps: lamp["off"] = 0.23
	_wiring = false
	if not taken: _take()

func _take() -> void:
	if taken: return
	if bell: bell.stop(beast)
	taken = true
	_wire_item.enabled = false
	_keynode.visible = false
	Sfx.ui("pickup", -4.0)
	Game.objective("До виходу через вестибюль. Ctrl — тихо відчинити двері" if _quiet else "До виходу через вестибюль. G — відволікти, E — звалити стелаж")
	cue("m4_07", false, -3.0)
	if beast == null or beast.state in ["calm", "dead"]: return
	# Дзенькіт ключа видає місце знахідки. Далі ведуть лише чутні кроки.
	var my := run_id
	Sfx.music("", -60.0, 0.5)
	var delay: float = [2.2, 1.35, 1.65][KEYS.find(_key)] if beast.loud_hunt else _key[4]
	if beast.state in ["lurk", "stalk", "hold", "roam", "listen", "glimpse"] and beast._deaf <= 0.0:
		beast.stalk(item)
		if _quiet and not beast.loud_hunt:
			beast.listening_for_key = true
			delay = 4.0
	if beast.log_states: print("  [%6.2f] ключ, тихо=%s, до погоні %.2f с" % [beast._clock, _quiet, delay])
	beast.angry = 0.7
	await wait(delay)
	if not alive(my) or state != "active" or beast.state in ["calm", "dead"]: return
	beast.chase = true
	beast._since_yell = 99.0
	beast._sniff_cd = 4.0
	if beast.state == "frozen": beast.state = "listen"
	Sfx.music("mus_tension", -3.0, 0.8)
	Sfx.at("piano_low", piano, 1.0, 0.8, 60.0)
	beast._since_contact = 0.0
	beast.pursue_key(item)
	for l in _lamps:
		if l["kind"] != "window": l["off"] = randf_range(0.3, 1.2)
	await wait(0.5)
	if alive(my) and _in_danger(): cue("m4_09", false, -2.0, _in_danger)

# ================= світло =================
const LAMPS := [
	# [мітка або місце відносно школи, вид, колір, сила, радіус]
	["lamp_3", "dying", Color(1.0, 0.78, 0.50), 1.5, 5.5],
	["lamp_6", "ember", Color(1.0, 0.58, 0.28), 1.3, 6.0],
	[Vector3(-11.7, 2.0, 1.6), "window", Color(0.66, 0.77, 0.98), 1.1, 7.0],
	[Vector3(11.7, 2.0, 1.6), "window", Color(0.66, 0.77, 0.98), 1.2, 7.0],
	[Vector3(-7.4, 2.1, -6.3), "window", Color(0.64, 0.76, 0.98), 1.35, 8.5],
	[Vector3(0.0, 2.2, 7.0), "window", Color(0.68, 0.78, 0.98), 0.8, 6.0],
]

func _make_lamps() -> void:
	# Холодне світло з вікон рівне, дві лампи доживають віку. Без тіней: дешево навіть на Середній.
	var w: World = Game.world
	_powered = Game.get("power") == true
	beast.lamp_hum = _powered
	var fixtures := LAMPS.slice(2) if _powered else LAMPS
	if _powered:
		_pick_t = 0.0
		for i in [1, 2, 3, 6, 7, 9]:
			fixtures.append(["lamp_%d" % i, "mains", Color(1.0, 0.81, 0.43), 1.85, 6.3])
	for q in fixtures:
		var at_: Vector3 = w.marker("school", q[0], Vector3(0, 2.8, 0)) if q[0] is String else World.PLACE["school"] + q[0]
		var l := OmniLight3D.new()
		l.light_color = q[2]
		l.light_energy = 0.0
		l.omni_range = q[4]
		l.omni_attenuation = 1.25
		l.light_specular = 0.35 if q[1] == "window" else 0.7
		l.shadow_enabled = false
		if _powered: l.hide()
		l.distance_fade_enabled = true
		l.distance_fade_begin = 26.0
		l.distance_fade_length = 6.0
		l.light_volumetric_fog_energy = 0.6
		add_child(l)
		l.global_position = at_ - Vector3(0, 0.10 if q[0] is String else 0.0, 0)
		var d := {"l": l, "kind": q[1], "e": q[3], "v": 0.0, "to": 0.3, "t": 0.0, "off": 0.0, "ph": randf() * 10.0, "bulb": null, "glow": null, "want": false, "on": 0.0}
		if q[0] is String:
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.03; sm.height = 0.075; sm.radial_segments = 8; sm.rings = 5
			b.mesh = sm
			var bm := StandardMaterial3D.new()
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			b.material_override = bm
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b)
			b.global_position = at_ + Vector3(0, 0.03, 0)
			var g := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.9, 0.9)
			g.mesh = qm
			var gm := StandardMaterial3D.new()
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			gm.disable_receive_shadows = true
			gm.albedo_texture = _halo()
			g.material_override = gm
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)
			g.global_position = b.global_position
			d["bulb"] = bm
			d["glow"] = gm
			if _powered:
				b.scale = Vector3.ONE * 1.45
				g.scale = Vector3.ONE * 1.55
				d["broken"] = false
				d["buzz"] = Sfx.attach("lamp_buzz", b, -17.0, true, 11.0) if Sfx.has("lamp_buzz") else null
		_lamps.append(d)

func _pop_lamp(pos: Vector3) -> void:
	if not _powered: return
	var best := 4.0
	var hit := {}
	for q in _lamps:
		if q.kind != "mains" or q.broken: continue
		var dist := pos.distance_to(q.l.global_position)
		if dist < best:
			best = dist
			hit = q
	if hit.is_empty(): return
	hit.broken = true
	hit.l.hide()
	hit.want = false
	hit.bulb.albedo_color = Color.BLACK
	hit.glow.albedo_color = Color.TRANSPARENT
	if hit.buzz: hit.buzz.stop()
	if Sfx.has("lamp_pop"): Sfx.at("lamp_pop", hit.l.global_position, 1.0, 1.0, 24.0)
	beast.lamp_hum = _lamps.any(func(q): return q.kind == "mains" and not q.broken)
	_pick_t = 0.0

func _flicker(q: Dictionary, bp: Vector3, d: float) -> void:
	var at_: Vector3 = q.l.global_position
	var near := 1.0 - smoothstep(3.0, 6.0, at_.distance_to(bp))
	var pulse := sin(q.ph * 21.0) + sin(q.ph * 37.0) > 0.35
	var strength := maxf(near, 0.8 if beast.loud_hunt and bp.is_finite() else 0.0)
	var target := 1.0 - strength * (0.97 if pulse else 0.55)
	q.v = lerpf(q.v, target if q.off <= 0.0 else 0.0, 1.0 - exp(-d * (36.0 if strength > 0.0 else 4.0)))
	if not _saw_flicker and state == "active" and near > 0.2 and pulse and q.off <= 0.0:
		if Game.player.cam.is_position_in_frustum(at_) and _clear(Game.player.eye_pos(), at_):
			_saw_flicker = true
			cue("m4_power", false, -5.0)

func _halo() -> GradientTexture2D:
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.45, 0.45, 0.45, 1), Color(0.10, 0.10, 0.10, 1), Color(0, 0, 0, 1)])
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.width = 64; t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

var _pick_t := 0.0
func _pick_lamps(p: Node3D) -> void:
	# На Середній кожна лампа коштує всім стінам школи, тож водночас світять лише дві найпомітніші: ті, що перед очима.
	var eye: Vector3 = p.eye_pos()
	var fwd: Vector3 = p.aim_dir()
	var sc := []
	for q in _lamps:
		if q.get("broken", false): continue
		var at_: Vector3 = q["l"].global_position
		var to := at_ - eye
		var l := to.length()
		var s := 1.0 if _clear(eye, at_) or _clear(eye, at_ - Vector3(0, 1.2, 0)) else (0.45 if l < 7.0 else 0.12)
		if l > 2.0: s *= 0.35 + 0.65 * smoothstep(0.1, 0.6, to.normalized().dot(fwd))
		s /= 1.0 + l / 24.0
		if q["want"]: s *= 1.25
		if q.kind == "mains": s *= 1.65
		sc.append([s, q])
	sc.sort_custom(func(a, b): return a[0] > b[0])
	var budget := 1 if _powered and _rim.visible else 2
	for i in sc.size(): sc[i][1]["want"] = i < budget

func _clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

func _light(d: float) -> void:
	var p = Game.player
	if p == null or _lamps.is_empty(): return
	var far: bool = p.global_position.distance_to(piano) > 45.0
	var bp := beast.global_position if beast and beast.state not in ["dead", "calm", "frozen"] else Vector3.INF
	var rim_was := _rim.visible
	_rim.visible = bp != Vector3.INF and (p.nook != null or beast.state in ["glimpse", "scarf"]) and bp.distance_to(p.global_position) < 7.0
	if _powered and rim_was != _rim.visible: _pick_t = 0.0
	if _rim.visible:
		var away: Vector3 = bp - p.global_position
		_rim.global_position = bp + away.normalized() * 0.72 + Vector3.UP * 1.15
		_rim.light_energy = 0.68 * (1.0 - smoothstep(6.0, 7.0, away.length()))
	_pick_t -= d
	if _pick_t <= 0.0 and not far:
		_pick_t = 0.25
		if Cfg.is_forward() and not _powered:
			for q in _lamps: q["want"] = true
		else: _pick_lamps(p)
	for q in _lamps:
		var l: OmniLight3D = q["l"]
		if q.get("broken", false): continue
		q["on"] = move_toward(q["on"], 1.0 if q["want"] else 0.0, d * 2.2)
		l.visible = not far and q["on"] > 0.01 and (not _powered or q.want)
		if far: continue
		q["ph"] += d
		q["t"] -= d
		q["off"] -= d
		match q["kind"]:
			"mains": _flicker(q, bp, d)
			"window": q["v"] = 0.92 + 0.08 * sin(q["ph"] * 0.31) # хмари
			"ember": q["v"] = lerpf(q["v"], 0.72 + 0.16 * sin(q["ph"] * 1.7) + 0.12 * sin(q["ph"] * 5.3 + 1.0) if q["off"] <= 0.0 else 0.0, 1.0 - exp(-d * 5.0))
			"dying":
				if q["t"] <= 0.0:
					# здебільшого жевріє, інколи спалахує або гасне
					var r := randf()
					if r < 0.55: q["to"] = randf_range(0.28, 0.42); q["t"] = randf_range(0.5, 2.2)
					elif r < 0.85: q["to"] = randf_range(0.7, 1.0); q["t"] = randf_range(0.05, 0.35)
					else: q["to"] = 0.02; q["t"] = randf_range(0.08, 0.7)
				q["v"] = lerpf(q["v"], q["to"] if q["off"] <= 0.0 else 0.0, 1.0 - exp(-d * 26.0))
		# коли він проходить під лампою, вона здригається
		var k: float = q["v"]
		if bell and bell.phase == "ring" and q["bulb"]:
			k *= 0.08 if sin(bell.elapsed * 18.0) + sin(bell.elapsed * 37.0) < -0.2 else 1.45
		if q["kind"] == "window" and q["off"] > 0.0: k *= 0.4
		if not _powered and q["bulb"] and bp != Vector3.INF:
			var near := clampf(1.0 - (bp.distance_to(l.global_position) - 2.2) / 2.5, 0.0, 1.0)
			if near > 0.0: k *= 1.0 - near * (0.35 + 0.5 * float(sin(q["ph"] * 43.0) + sin(q["ph"] * 71.0) > 0.2))
		l.light_energy = q["e"] * k * q["on"]
		if q["bulb"]:
			var c: Color = l.light_color
			q["bulb"].albedo_color = c.lerp(Color.WHITE, 0.25 * k) * clampf(k * 1.3 + 0.04, 0.0, 1.3)
			q["glow"].albedo_color = Color(c.r, c.g, c.b) * k * 0.55

# ================= щокадру =================
func _close_pass(d: float) -> void:
	if manual or taken or _pass_done or not beast or Game.player.dead: return
	if beast.loud_hunt: return
	var at_: Vector3 = Game.player.global_position - O
	if _pass_started < 0.0:
		if not note_read and (at_.x < 1.8 or at_.z > 2.8): return
		if beast.state not in ["roam", "listen", "lurk", "stalk", "hold"]: return
		if beast._deaf > 0.0 or beast._clock - beast._mine_t < 4.0: return
		# Наперед обраний прохід між сценою і класом. Шум перериває обхід.
		_pass_started = time
		Sfx.at("taper_scratch", beast.head(), beast.muffled(5.0), 0.84, 38.0)
		beast.stalk(O + (Vector3(3.55, 0.15, -4.35) if note_read else Vector3(6.25, 0.15, -2.6)))
		return
	if beast.state not in ["stalk", "hold"] or time - _pass_started > 18.0:
		_pass_done = true
		if beast.state in ["stalk", "hold"]: beast.start_hunt()
		return
	var gap := beast.global_position.distance_to(Game.player.global_position)
	if time - _pass_started >= 4.0 and gap >= 2.0 and gap <= 5.0 and beast.seen_from(Game.player.eye_pos(), beast.global_position):
		if _pass_near == 0.0:
			beast._set_state("hold")
			Sfx.at("taper_sniff", beast.head(), beast.muffled(1.0), 0.88, 24.0)
		_pass_near += d
	if _pass_near >= 6.0 or (_pass_near > 0.0 and (gap < 2.0 or gap > 5.5)):
		_pass_done = true
		beast.start_hunt()

func _idle_pass(d: float) -> void:
	var p: Player = Game.player
	if manual or not beast or p.dead or p.nook or _wiring or _lull or beast.state in ["dead", "calm", "frozen"]: return
	if p.global_position.distance_to(_still_at) > 0.35 or beast._clock - beast._mine_t < 1.0:
		_still_at = p.global_position
		_still = 0.0
		return
	_still += d
	if _still < 13.0 or beast.state not in ["hold", "stalk", "roam", "listen", "lurk"]: return
	# Вийти з темряви в поле зору, не переносячи істоту крізь стіну.
	var forward := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var best := Vector3.INF
	var score := INF
	for angle in [0.45, -0.45, 0.0, 0.9, -0.9, 1.6, -1.6]:
		var aim: Vector3 = p.global_position + forward.rotated(Vector3.UP, angle) * 2.6
		var path := _steps(beast.global_position, aim)
		if path.is_empty() or not beast.seen_from(p.eye_pos(), path[-1]): continue
		var gap := beast._near_path(path, p.global_position)
		var cost := path.size() * 0.1 + absf(angle) + (8.0 if gap < 1.2 else 0.0)
		# Не дертися на бічний край сцени заради короткого проходу.
		if absf(path[-1].y - p.global_position.y) > 0.4: cost += 12.0
		if cost < score:
			best = path[-1]
			score = cost
	_still = -7.0
	if best == Vector3.INF: return
	_pass_done = true
	_pass_started = time
	Sfx.at("piano_low", piano, -2.0, 0.9, 45.0)
	beast.glimpse(beast.global_position, best)

func _push_door(p: Player, d: float) -> void:
	if _push >= (PUSH if _door_loud else GENTLE_PUSH): return
	var local := p.global_position - O
	if local.z < 6.65 or absf(local.x) >= 1.35: return
	if p.velocity.z > 0.0:
		if not _door_loud and not p.crouching:
			_door_loud = true
			_push *= PUSH / GENTLE_PUSH
			Game.objective("Двері заїло. Тисни плечем уперед!")
			Sfx.at("door_slam", door, 1.0, 0.85, 40.0)
			_sound(door, 24.0, "гуркіт дверей")
			p.shake(0.18)
		elif _push == 0.0:
			Game.objective("Тихенько… Тримай Ctrl і тисни вперед")
		_push += d
		if _push >= (PUSH if _door_loud else GENTLE_PUSH):
			if _door_loud: Sfx.at("door_open", door, 1.0, 0.9, 35.0)
			else: Sfx.at("door_open", door, -16.0, 0.7, 8.0)
			return
	p.global_position.z = minf(p.global_position.z, O.z + 7.35)

func _tick(d: float) -> void:
	_light(d)
	if ear:
		ear.alarm = 0.0 if beast == null else (1.0 if beast.state in ["charge", "attack", "break"] else beast.susp)
		ear.air = Game.player.nook.air / HideSpot.AIR if Game.player.nook else -1.0
		ear.holding = Game.player.nook != null and Game.player.nook.holding
		ear.tick(d, state == "active" and not Game.player.dead and beast != null and beast.state not in ["dead", "calm"])
	if state != "active":
		if _heart and _heart.playing: _heart.stop()
		return
	var p = Game.player
	_instruments(d)
	_close_pass(d)
	_idle_pass(d)
	if _lull and beast and beast.state != "calm": _lull.stop()
	var hunting := _hunting()
	if _heart:
		var near := 0.0
		if hunting: near = clampf(1.0 - (beast.global_position.distance_to(p.global_position) - 1.6) / 6.0, 0.0, 1.0)
		_heart.volume_db = move_toward(_heart.volume_db, lerpf(-46.0, -8.0, sqrt(near)), d * 22.0)
		_heart.pitch_scale = lerpf(_heart.pitch_scale, 1.0 + near * 0.55, 1.0 - exp(-d * 2.0))
	if note_read and not taken:
		var was := _look_t
		_look_t += d
		if was <= 55.0 and _look_t > 55.0: Game.objective(_hint)
	if not _cued.has("m4_glass") and _glass_ahead(): cue("m4_glass", false, 0.0, _glass_ahead)
	if time > 16.0 and _need_advice(): cue("m4_02", false, -4.0, _need_advice)
	if time > 27.0 and _need_advice(): cue("m4_04", false, -4.0, _need_advice)
	if _told == 0 and not _hide_told and _need_advice() and time > 6.0 and beast.state in ["alert", "go", "charge"]:
		_told = 1
		_told_t = 9.0
		if _hide_advice(): cue("m4_hide_1", false, 0.0, _hide_advice)
		Game.objective("Він іде на звук. Кришку вбік — G, у схованку — E" if p.lids > 0 else "Він іде на звук. Завмри або сховайся — E")
	elif _told == 1:
		_told_t -= d
		if _told_t <= 0.0 or not _need_advice():
			_told = 2
			if not taken: Game.objective(_goal_text())
	if time > 42.0 and _radio_fits(): cue("m4_radio_03", true, 0.0, _radio_fits)
	if beast and beast.state == "lurk" and time > 7.0 and p.global_position.distance_to(piano) < 9.0: cue("m4_06", false, -4.0)
	if taken and not p.dead: _push_door(p, d)
	if taken and not Game.main.in_school(p.global_position) and not p.dead:
		Sfx.music("", -60, 2.0)
		if beast: beast.leave()
		for m in metros: m.stop()
		# За порогом одразу починається буря. Для m4_10 до рації вже немає паузи.
		hush()
		finish()
		Game.main._begin_next(5)
