extends Node3D
# Події на дорогах 1→2, 2→3 і 3→4.
const Phone := preload("res://moments/phone.gd")
var phone: Phone
const Post := preload("res://moments/post.gd")
var post: Post
const Substation := preload("res://moments/substation.gd")
var sub: Substation
const LINES := [
	["road_q_1", "Сорока", "oleksa", "Ще один бреде. Ану, краплино, притримай час."],
	["road_w_1", "Рашпіль", "mykyta", "Гей, хто там? Не стріляй… Я своє вже відстріляв. Нога."],
	["road_w_2", "Рашпіль", "mykyta", "Бинта не даси? Свої сказали: «Чекай тут». То я й чекаю."],
	["road_w_3", "Рашпіль", "mykyta", "О, тримає. Слухай: у школі той іде на звук. Сядеш у шафу й не дихатимеш — мине."],
	["road_w_4", "Рашпіль", "mykyta", "І набої бери. Чотири. П'ятий у мене в нозі."],
	["road_w_5", "Рашпіль", "mykyta", "Іди, йди! Пошта, хай їй грець. Навіть біду не приймають без черги!"],
	["road_w_6", "Сорока", "oleksa", "Він бинта просив. А я…"],
]
const Wounded := preload("res://moments/wounded.gd")
var _shots := false
var _crossing := false
var _note := false
var _called := false
var _spotted := false
static var _turn := 0       # щоразу інший бік дороги й інша знахідка
var _shot_one: Zabroda      # той, у кого стріляють на автобазі: шкутильгає назустріч
var _keeper: Zabroda        # стоїть над ящиком перед школою спиною до дороги
var stash: Node3D
var fields: Array = []
var box: Node3D
var man: Node3D
var walker: Zabroda

func setup(n: int) -> void:
	if n == 1:
		_field(Vector3(-27.5, 0, 9), 2.2)
		phone = Game.main.moments[1].phone
		phone.start()
		return
	_turn += 1
	for l in LINES:
		if not Voice.has(l[0]): Voice.lines[l[0]] = {"id": l[0], "who": l[1], "voice": l[2], "text": l[3], "file": "voice/%s.ogg" % l[0], "fx": ""}
	if n == 2:
		_letters()
		_straggler()
		# Ящик видно з дороги. Між ним і дорогою листя летить угору.
		_field(Vector3(-41, 0, 11.8), 2.1)
		box = load("res://assets/models/wooden_crate_01/wooden_crate_01.gltf").instantiate()
		box.position = Vector3(-38, Game.world.ground(-38, 10), 10)
		add_child(box)
		Interactable.make(box, box.global_position + Vector3.UP * 0.4, "взяти бинт і 6 набоїв", _loot)
		_field(Vector3(-5, 0, 6.6), 2.4)      # поперек дороги: обійти з будь-якого боку або кинути кришку
		# Далі дорога веде просто в те Горище: зійди вбік — і стріляти не доведеться.
		_shot_one = _still(Vector3(13, 0, 3.4 + 2.4 * (_turn % 2)), PI * 0.5)
		_shot_one.hp = 60.0
		_shot_one.sight = 9.0
		sub = Substation.new()
		add_child(sub)
	elif n == 3:
		if Game.world.geo.has("post"):
			post = Post.new()
			add_child(post)
		_guarded()
		man = Wounded.new()
		man.position = Vector3(15, Game.world.ground(15, 8.5), 8.5)
		man.rotation.y = -0.63
		add_child(man)
		if Game.guest_owed:     # повтор після смерті: бинт уже на ньому
			man.already_helped()
			_called = true
		# На цьому узбіччі немає стовпів. Під спиною той самий ящик, що й на західній дорозі.
		box = load("res://assets/models/wooden_crate_01/wooden_crate_01.gltf").instantiate()
		box.rotation.y = man.rotation.y
		box.position = man.to_global(Vector3(0, 0, 0.65))
		box.scale = Vector3.ONE * 1.3
		add_child(box)
		var body := StaticBody3D.new()
		body.set_meta("surface", "wood")
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = Vector3(0.82, 0.34, 0.40)
		shape.shape = bounds
		shape.position.y = 0.17
		body.add_child(shape)
		box.add_child(body)
		_field(Vector3(-28.3, 0, -32), 2.2)

func _field(at: Vector3, r: float) -> void:
	var f := Attic.new()
	f.roadside = true
	f.radius = r
	f.position = Vector3(at.x, maxf(Game.world.ground(at.x, at.z), 0.0), at.z)
	add_child(f)
	fields.append(f)

func _letters() -> void:
	# Черги ще нема, а листи вже летять: будівлю з діркою в даху видно з розвилки заздалегідь.
	if not Game.world.geo.has("post"): return
	var at: Vector3 = Game.world.marker("post", "attic", Vector3(3, 0.12, 0.9))
	_field(at, 1.3)
	fields.back().global_position = at
	var mail: Node3D = load("res://moments/post_mail.gd").new()
	add_child(mail)
	mail.global_position = at
	mail.start()

func _straggler() -> void:
	# Ще один мертвий між знахідкою й дорогою: саме час спробувати Невпадь.
	var p: Vector3 = Game.player.global_position
	var way := Vector3(-46, 0, 16) - p
	way.y = 0.0
	if way.length() < 28.0: return
	if way.length() > 44.0: _field(p + way - way.normalized() * 11.5, 2.2)
	var at := p + way.normalized() * minf(26.0, way.length() * 0.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	q.shape.radius = 0.45
	q.collision_mask = 1
	for side in [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5]:
		var to: Vector3 = at + way.normalized().cross(Vector3.UP) * side
		to.y = Game.world.ground(to.x, to.z)
		q.transform.origin = to + Vector3.UP * 1.1
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): continue
		walker = Zabroda.new()
		walker.position = to + Vector3.UP * 0.05
		walker.sight = 9.0
		walker.wade = 0.55
		walker.rotation.y = atan2(way.x, way.z)
		add_child(walker)
		return

func _still(at: Vector3, yaw: float) -> Zabroda:
	# Стоїть, доки щось не почує чи не побачить.
	var z := Zabroda.new()
	z.position = Vector3(at.x, Game.world.ground(at.x, at.z) + 0.05, at.z)
	z.rotation.y = yaw
	z.state = "idle"
	z._t = -600.0
	add_child(z)
	return z

func _guarded() -> void:
	# Ящик осторонь дороги, над ним мертвий. Навшпиньки не почує; дзвін кришки заведе його в Горище; крок чи біг — розбудить.
	var side := 1.0 if _turn % 2 else -1.0
	var at := Vector3(-34.5 + 8.2 * side, 0, -42)
	stash = load("res://assets/models/wooden_crate_01/wooden_crate_01.gltf").instantiate()
	stash.position = Vector3(at.x, Game.world.ground(at.x, at.z), at.z)
	stash.rotation.y = 0.5 * side
	stash.scale = Vector3.ONE * 1.3
	add_child(stash)
	# Другий ящик зверху: одного з трави не видно.
	var upper: Node3D = load("res://assets/models/wooden_crate_01/wooden_crate_01.gltf").instantiate()
	upper.position.y = 0.34
	upper.rotation.y = 0.35
	stash.add_child(upper)
	var body := StaticBody3D.new()
	body.set_meta("surface", "wood")
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(0.82, 0.68, 0.45)
	shape.shape = bounds
	shape.position.y = 0.34
	body.add_child(shape)
	stash.add_child(body)
	var lids := side > 0.0
	Interactable.make(stash, stash.global_position + Vector3.UP * 0.85, "взяти 4 кришки й бинт" if lids else "взяти 2 бинти й 5 набоїв", _take_stash.bind(lids))
	_keeper = _still(at + Vector3(2.4 * side, 0, -2.4), -PI * 0.25 * side)
	_keeper.sight = 8.0

func _take_stash(lids: bool) -> void:
	var p = Game.player
	p.bandages += 1 if lids else 2
	if lids: p.lids += 4
	else: p.res["rifle"] += 5
	Sfx.ui("pickup", -4.0)

func _limp() -> void:
	# Черга зачепила мертвого, і він суне від неї дорогою — назустріч листоноші.
	if not is_instance_valid(_shot_one) or _shot_one.state != "idle": return
	Fx.blood(_shot_one.global_position + Vector3.UP * 1.2, Vector3.LEFT, true)
	Sfx.at("zabroda_alert", _shot_one.global_position + Vector3.UP * 1.6, 3.0, 0.9, 60.0)
	_shot_one.state = "seek"
	_shot_one.target = Vector3(-5, 0, 6.6)
	_shot_one._t = 0.0
	_shot_one._seek_max = 24.0

func _loot() -> void:
	Game.player.bandages += 1
	Game.player.res["rifle"] += 6
	Sfx.ui("pickup", -4.0)

func _quiet() -> bool:
	return not (Voice.is_speaking("Сорока") or Voice.is_speaking("Орися") or Voice.is_speaking("Рашпіль"))

func talking() -> bool:
	# Доки листоноша не минув пораненого, балачки в рації чекають.
	return Voice.is_speaking("Рашпіль") or (is_instance_valid(man) and man.state != "dead" and Game.player.global_position.x > man.global_position.x - 13.5)

func tick(n: int, p: Vector3) -> void:
	if Game.player.slow_on:
		# Під Невпаддю листя над Горищем видно по всьому колу.
		for f in fields: if f.gap(p) < 22.0: f.mark = maxf(f.mark, 1.0)
	if n == 1: phone.tick(p, get_process_delta_time())
	elif n == 2: _tick2(p)
	elif n == 3: _tick3(p)

func _tick2(p: Vector3) -> void:
	sub.tick(p)
	if not _spotted and is_instance_valid(walker) and walker.state != "dead" and p.distance_to(walker.global_position) < 17.0 and _quiet():
		_spotted = true
		Sfx.at("zabroda_moan", walker.global_position + Vector3.UP, 2.0)
		Voice.say("road_q_1")
	if _shots or p.x < -15.0: return
	_shots = true
	var fire := Vector3(48, 1.6, 5)
	Sfx.at("shot_far", fire, 4.0, 1.0, 95.0)
	var burst := create_tween()
	burst.tween_interval(0.32)
	burst.tween_callback(Sfx.at.bind("shot_far", fire, 3.0, 0.91, 95.0))
	burst.tween_callback(_limp)
	burst.tween_interval(0.75)
	burst.tween_callback(_call_out)

func _tick3(p: Vector3) -> void:
	if post: post.tick(p, not talking())
	if not _called and is_instance_valid(man) and p.distance_to(man.global_position) < 42.0 and _quiet():
		_called = true
		man.call_out()
	if not _crossing and p.distance_to(Vector3(-14, 0, -15)) < 19.0:
		_crossing = true
		var start := Vector3(-19, 0, -10)
		if start.distance_to(p) >= 10.0:
			var z := Zabroda.new()
			z.position = start
			z.sight = 6.0
			add_child(z)
			z.target = Vector3(-33, 0, -13) if post else Vector3(-9, 0, -20)
			z.state = "seek"
			Sfx.at("zabroda_moan", z.global_position + Vector3.UP, 2.0)
	if not _note and p.distance_to(Vector3(-38, 0, -54)) < 21.0:
		_note = true
		Sfx.at("piano_e", Vector3(-33, 2.3, -54), 4.0, 1.0, 48.0)

func _call_out() -> void:
	if Game.moment != 2 or Game.player.dead: return
	var speaker := Node3D.new()
	speaker.position = Vector3(39, 1.6, 5)
	add_child(speaker)
	Voice.say("m3_idle_1_03", speaker, 5.0)
