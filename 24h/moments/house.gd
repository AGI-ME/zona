extends Node3D

const ORIGIN := Vector3(-37, 0, -4)
const PORCH := ORIGIN + Vector3(0, 0.2, 6.6)
const ATTIC := "res://moments/house_attic.gd"
const LOOK := "res://moments/house_look.gd"
static var state := {}

var attic: Node3D
var look: Node3D
var scarf: Interactable
var window: Interactable
var shelf: Interactable
var mail: Interactable
var cloth: Node3D
var leaf: Node3D
var blocker: StaticBody3D
var neighbours: Array[Zabroda] = []
var _door_in := -1.0
var _knock := 0.0
var _lines: Array[String] = []
var _delay := 0.0
var _board := 0.0

static func near(p: Vector3) -> bool:
	var v := p - ORIGIN
	return absf(v.x) < 8 and v.z > -9 and v.z < 8

static func inside(p: Vector3) -> bool:
	var v := p - ORIGIN
	return absf(v.x) < 5.9 and absf(v.z) < 4.45 and v.y < 6.15

func point(key: String, at: Vector3) -> Vector3:
	return Game.world.marker("house", key, at)

func _ready() -> void:
	if ResourceLoader.exists(ATTIC):
		attach_attic(load(ATTIC).new())
	if ResourceLoader.exists(LOOK):
		look = load(LOOK).new()
		add_child(look)
		look.setup(Game.world.geo.house)
		look.lit(not state.has("broken"), true)
	mail = Interactable.make(self, point("mailboxes", Vector3(-1.5, 1.45, 3.4)), "переглянути пошту", _read)
	shelf = Interactable.make(self, point("kitchen_shelf", Vector3(5.5, 1.1, 0.5)), "взяти 4 кришки й бинт", _loot)
	shelf.enabled = not state.has("empty")
	scarf = Interactable.make(self, point("scarf", Vector3(2.1, 4.9, -3.9)), "взяти шарф", _take)
	scarf.enabled = Game.scarf == ""
	window = Interactable.make(self, point("window_out", Vector3(3.2, 3.3, -4)) + Vector3(0, 1.25, -0.32), "вилізти у вікно", _escape, false, 2.15)
	_bedroom()
	_skylight()
	leaf = Game.world.marker_node("house", "door_flat1")
	if leaf:
		if not leaf.has_meta("closed"): leaf.set_meta("closed", leaf.rotation.y)
		leaf.rotation.y = leaf.get_meta("closed")
	blocker = _box(point("flat1_door", Vector3(-1.6, 0.15, 1.9)) + Vector3(0, 1, 0.45), Vector3(0.1, 2, 0.9))
	if state.has("opened"): _open(true)
	elif state.has("broken"): _door_in = 1.2
	Game.noise.connect(_noise)

func attach_attic(node: Node3D) -> void:
	attic = node
	add_child(attic)
	attic.setup(point("room_c", Vector3(3.78, 3.3, 1.55)))
	attic.calm_state(state.has("broken"))
	attic.fell.connect(_fell)
	attic.rose.connect(_rose)

func _exit_tree() -> void:
	if is_instance_valid(look): look.clear()
	if is_instance_valid(leaf) and not state.has("opened"):
		leaf.rotation.y = leaf.get_meta("closed")

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("surface", "wood")
	add_child(body)
	body.global_position = at
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	return body

func _bedroom() -> void:
	const FILE := "res://world/geo/house_props.glb"
	if not ResourceLoader.exists(FILE): return
	var props: Node3D = load(FILE).instantiate()
	var bed := point("bed", Vector3(5, 3.3, -3.4))
	var spots := {"bed": bed, "scarf": scarf.global_position,
		"hat_stand": scarf.global_position - Vector3.UP * 1.6,
		"wardrobe": ORIGIN + Vector3(2.12, 3.3, -2.23),
		"photo": point("photo", Vector3(4.2, 4.9, -4.28)),
		"nightstand": ORIGIN + Vector3(4.08, 3.3, -3.91),
		"curtain": ORIGIN + Vector3(3.2, 4.05, -4.21)}
	for key in spots:
		var item := props.find_child(key, true, false) as Node3D
		if not item: continue
		item.owner = null
		item.get_parent().remove_child(item)
		add_child(item)
		item.global_position = spots[key]
		if key == "wardrobe": item.rotate_y(PI / 2)
		if key == "scarf":
			cloth = item
			cloth.visible = scarf.enabled
		Mats.apply(item)
	props.free()
	_box(bed + Vector3.UP * 0.29, Vector3(0.9, 0.58, 1.8))
	_box(spots.wardrobe + Vector3.UP, Vector3(0.55, 2, 1.1))

func _skylight() -> void:
	# Розбите вікно спальні: з нього видно ліжко, вішак і шарф.
	var sky := OmniLight3D.new()
	sky.light_color = Color(0.8, 0.88, 1.0)
	sky.light_energy = 0.25 if Game.night else 0.85
	sky.omni_range = 3.6
	sky.distance_fade_enabled = true
	sky.distance_fade_begin = 14.0
	sky.distance_fade_length = 6.0
	add_child(sky)
	sky.global_position = ORIGIN + Vector3(3.2, 5.0, -3.55)

func _read() -> void:
	Sfx.at("house_mail", mail.global_position)
	_queue("house_mail")

func _loot() -> void:
	state.empty = true
	Game.player.lids += 4
	Game.player.bandages += 1
	Sfx.ui("pickup")

func _take() -> void:
	Game.scarf = "have"
	if cloth: cloth.hide()
	Sfx.at("house_cloth", scarf.global_position)
	_queue("house_scarf_1")
	_queue("house_scarf_2")

func _escape() -> void:
	var at := point("yard_back", Vector3(3.2, 0, -6.5))
	Game.player.teleport(Moment.at(at + Vector3.UP * 1.2, at + Vector3.FORWARD))
	Sfx.ui("land", -5)

func _queue(id: String) -> void:
	if state.has(id) or id in _lines: return
	_lines.append(id)

func tick(n: int, p: Vector3, phone: Node) -> void:
	var v := p - ORIGIN
	var cam: Camera3D = Game.player.cam
	if not near(p): _lines = _lines.filter(func(id): return id.begins_with("house_see") or id.begins_with("house_scarf"))
	if Game.moment >= 4 and Game.main.moments[Game.moment].state == "active": return
	var busy: bool = not Voice._speaking.is_empty() or Game.main._road_busy
	if n == 1 and Game.main.moments[1].state == "done" and p.z < 21 and v.z > 4.5 and not busy and not state.has("house_see_1") and not state.has("broken"):
		var win := ORIGIN + Vector3(3.8, 4.9, 4.68)
		if is_instance_valid(phone) and p.distance_to(win) < 48 and cam.is_position_in_frustum(win) and (not phone.running or phone.global_position.distance_to(p) > (9.0 if phone.seen else 24.0)) and Fx._ray(cam.global_position, win).is_empty():
			for i in range(1, 5): _queue("house_see_%d" % i)
	if inside(p) and v.y > 3.05:
		if v.x > 1.75 and v.z < -1.36: _queue("house_bed")
		elif v.x < 1.78 and absf(v.z - 2.35) < 1.4 and not state.has("broken"):
			var room := ORIGIN + Vector3(3.1, 5.2, 2.35)
			if cam.is_position_in_frustum(room) and Fx._ray(cam.global_position, room).is_empty(): _queue("house_room")
	_delay -= get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	if busy or _delay > 0 or _lines.is_empty(): return
	var id: String = _lines.pop_front()
	state[id] = true
	if not Voice.has(id): return
	if Voice.lines[id].fx == "radio": Game.main.moments[n].radio(id)
	else: Voice.say(id)
	_delay = Voice.length(id) + 0.25

func _fell(first: bool) -> void:
	if look: look.fall()
	if not first or state.has("broken"): return
	state.broken = true
	if look: look.lit(false)
	_door_in = 1.2
	Game.make_noise(point("room_c", Vector3(3.78, 3.3, 1.55)), 40, self)
	_lines.clear()
	_queue("house_crash")

func _rose() -> void:
	if look: look.rise()

func _noise(pos: Vector3, loud: float, who: Node) -> void:
	if who != Game.player or not inside(pos) or absf(pos.x - ORIGIN.x) > 1.6: return
	if pos.y > 0.2 and pos.y < 3.27 and _board <= 0 and loud > 3:
		_board = 0.65
		Sfx.at("house_board", pos, -6)
	if who.get_meta("sprinting", false) and loud > 4 and _knock <= 0 and not state.has("broken"):
		_knock = 9
		Sfx.at("house_neigh", blocker.global_position)

func _physics_process(d: float) -> void:
	if not Game.playing or Game.player.dead or is_queued_for_deletion(): return
	_board -= d
	_knock -= d
	if _door_in > 0:
		_door_in -= d
		if _door_in <= 0: _open(false)
	if look and attic and attic.breathing_out: look.exhale(attic.left)
	# Вуличні Заброди йдуть на гуркіт до ґанку, не в стіну під вікном.
	if state.has("broken") and near(Game.player.global_position):
		for z in get_tree().get_nodes_in_group("npc"):
			if z is Zabroda and z not in neighbours and z.state == "seek" and inside(z.target):
				z.target = PORCH
	for z in neighbours:
		if is_instance_valid(z) and z.state not in ["dead", "lifted"] and z.position.y > 0.22:
			_queue("house_up")
			break

func _open(instant: bool) -> void:
	state.opened = true
	blocker.collision_layer = 0
	if not instant: Sfx.at("house_door", blocker.global_position)
	if leaf:
		var angle := float(leaf.get_meta("closed")) - PI * 0.5
		if instant: leaf.rotation.y = angle
		else: create_tween().tween_property(leaf, "rotation:y", angle, 0.23)
	for i in 2:
		var key := "nb%d" % (i + 1)
		if state.has(key): continue
		var z := Neighbour.new()
		z.hp = 90
		z.sight = 5
		z.position = point(key, [Vector3(-3.6, 0.15, 1), Vector3(-4.2, 0.15, 3)][i])
		add_child(z)
		neighbours.append(z)
		z.killed.connect(_gone.bind(key))
		z.lifted_up.connect(_gone.bind(key))

func recover() -> void:
	# Листоноша знову на ґанку: живі сусіди вертаються до себе, меблі стихають.
	for z in neighbours:
		if is_instance_valid(z) and z.state not in ["dead", "lifted"]: z.queue_free()
	neighbours.clear()
	_lines.clear()
	if attic: attic.calm_state(state.has("broken"))
	if state.has("opened"): _open(true)
	elif state.has("broken"): _door_in = 1.2

func _gone(key: String) -> void:
	# Під час стрибка Горище відпускає піднятих уже після скидання стану.
	if is_inside_tree() and not is_queued_for_deletion(): state[key] = true

class Neighbour extends Zabroda:
	const PATH := [Vector3(-2.2, 0.15, 2.35), Vector3(-1, 0.15, 2.35),
		Vector3(0.88, 0.15, 2.35), Vector3(0.88, 1.72, -3.62),
		Vector3(-0.88, 1.72, -3.62), Vector3(-0.88, 3.3, 2.35),
		Vector3(0.92, 3.3, 2.35), Vector3(3.3, 3.3, 2.2)]
	var step := 0
	var lure := -1.0
	var downstairs := false

	func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
		if not who is Lid or global_position.distance_to(pos) > loud or state in ["dead", "lifted"]: return
		downstairs = pos.y < 2.6
		lure = 11
		_lured = lure

	func _sees_player() -> bool:
		if lure > 0 and global_position.distance_to(Game.player.global_position) > 1.55: return false
		if not Game.main.House.inside(global_position): return super._sees_player()
		return absf(global_position.y - Game.player.global_position.y) < 0.85 and super._sees_player()

	func _avoid(dir: Vector3) -> Vector3:
		return dir if state == "seek" else super._avoid(dir)

	func _physics_process(d: float) -> void:
		if state in ["dead", "lifted"]:
			super._physics_process(d)
			return
		if not Game.main.House.inside(global_position):     # вийшов за листоношею надвір — далі блукає, як усі
			super._physics_process(d)
			return
		lure -= d
		var goal := 2 if lure > 0 and downstairs else PATH.size() - 1
		var here := global_position - ORIGIN
		if step > goal and here.distance_to(PATH[step - 1]) < here.distance_to(PATH[step]): step -= 1
		if here.distance_to(PATH[step]) < 0.28: step += signi(goal - step)
		if not _sees_player():
			state = "seek"
			_t = 0
			var delta: Vector3 = PATH[step] - here
			delta.y = 0
			target = global_position + delta.normalized() * (1.0 if delta.length() > 0.18 else 0.0)
		super._physics_process(d)
