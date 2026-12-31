extends Node3D

const Postcard := preload("res://ui/postcard.gd")
const PROMPTS := ["віддати Бубликові", "віддати Ганні", "покласти листівку", "віддати Рашпілю", "покласти листівку на піаніно"]
const THANKS := ["Бублик докинув три кришки", "Горище видно ще 20 с", "Бинт у торбі. Рукам тепліше", "Рашпіль дав шість набоїв", "Листівка на піаніно"]
var card := Postcard.new()
var boxes: Array[Interactable] = []
var corners: Array[MeshInstance3D] = []
var actions := {}
var hint: Label
var _p: Player
var _pending: Array = []
var _field: Attic
var _man: Node3D
var _water := false
var _listen := 0.0
var _late := false

func _ready() -> void:
	_p = Game.player
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	layer.add_child(card)
	if Game.hud:
		hint = Game.hud._tab.duplicate()
		Game.hud._game.add_child(hint)
		hint.position.y = 162
	for box in Game.world.mailboxes:
		var id := boxes.size() + 1
		var corner := _paper(box, Vector3(0.04, 1.154, 0.198))
		corner.rotation = Vector3(0.83, -0.13, 0.32)
		corners.append(corner)
		boxes.append(Interactable.make(box, corner.global_position, "вийняти листівку, що застрягла", _take.bind(id), false, 2.3))
		var action := Interactable.make(self, Vector3.ZERO, PROMPTS[id - 1], _give.bind(id), false, 2.6, 0.79)
		action.enabled = false
		if id in [1, 5]: action.margin = 0.85
		actions[id] = action

func _paper(parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var paper := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.17, 0.003, 0.115)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d9ceb0")
	mat.emission_enabled = true
	mat.emission = Color(0.045, 0.042, 0.035)
	mesh.material = mat
	paper.mesh = mesh
	parent.add_child(paper)
	paper.position = pos
	return paper

func clear_transient() -> void:
	card.hide()
	_pending.clear()
	_field = null
	_man = null
	_listen = 0.0
	for action in actions.values(): action.enabled = false
	if hint:
		Game.hud._vis[hint] = 0.0
		Game.hud._hidden(hint)

func reset(n: int) -> void:
	if n == 0:
		Game.mail.have.clear()
		Game.mail.given.clear()
	elif n < 5:
		Game.mail.have.erase(n + 1)
		Game.mail.given.erase(n + 1)
	for i in boxes.size():
		boxes[i].enabled = i + 1 not in Game.mail.have and i + 1 not in Game.mail.given
		corners[i].visible = boxes[i].enabled

func _take(id: int) -> void:
	if not boxes[id - 1].enabled or card.visible or _p.dead: return
	boxes[id - 1].enabled = false
	corners[id - 1].hide()
	Game.mail.have.append(id)
	card.open(id)
	if id == 4: _late = false
	Sfx.ui("paper", -5.0)
	_line("mail_take_%d" % id)

func _physics_process(d: float) -> void:
	if _listen > 0.0:
		_listen -= d
		var beast: Taper = Game.main.moments[4].beast
		# Зблизька Тапер може перервати паузу й принюхатися вже за 3,6 с.
		if _listen > 0.0 and is_instance_valid(beast) and beast.state != "listen":
			beast.hesitate(_listen)
			if beast.state != "listen": _listen = 0.0
	if Game.mail.have.is_empty(): return
	if not _late and Game.moment >= 4 and Game.playing and 4 in Game.mail.have:
		_late = true
		_say_hint("Листівка Андрієві лишилась у торбі", 4.0)
	for id in Game.mail.have:
		var action: Interactable = actions[id]
		action.enabled = false
		if not Game.playing or _p.dead or card.visible or _p.lifted: continue
		var at := _destination(id)
		if at == Vector3.INF: continue
		action.global_position = at
		action.enabled = true

func _destination(id: int) -> Vector3:
	var m = Game.main.moments[id - 1]
	if m.state == "off": return Vector3.INF
	match id:
		1:
			var elder: Node3D = m.men.get("Бублик")
			if is_instance_valid(elder): return elder.global_position + Vector3.UP * 1.24
		2:
			_field = null
			var best := INF
			for a: Attic in m.attics:
				if not a.visible: continue
				var gap := a.gap(_p.global_position)
				if gap >= 0.6 and gap <= 1.8 and gap < best:
					best = gap
					_field = a
			if _field:
				var edge := (_p.global_position - _field.global_position).slide(Vector3.UP).normalized()
				return _field.global_position + edge * _field.radius + Vector3.UP * 1.35
		3:
			if m.found: return _swamp(m)
		4:
			var road = Game.main._events
			if is_instance_valid(road) and is_instance_valid(road.man) and road.man.state != "dead":
				_man = road.man
				return _man.global_position + Vector3.UP * 1.08
		5:
			if m.state != "ready": return m.piano + Vector3(0.5, 1.30, 0)
	return Vector3.INF

func _swamp(m: Moment) -> Vector3:
	var body := Vector3.INF
	var best := INF
	_water = false
	for z in m._beasts:
		if not is_instance_valid(z) or z.state != "dead": continue
		var at: Vector3 = z.global_position + Vector3.UP * 0.24
		var dist := at.distance_squared_to(_p.eye_pos())
		if dist < best:
			body = at
			best = dist
	if body != Vector3.INF: return body
	if not m._risen: return Vector3.INF
	# Дивимося на воду з берега будь-якого з шести можливих острівців.
	var water := _p.global_position + _p.aim_dir().slide(Vector3.UP).normalized() * 1.1
	water.y = Terrain.WATER_Y
	if water.distance_to(m.target) > 9.0 or Game.world.ground(water.x, water.z) >= water.y: return Vector3.INF
	_water = true
	return water

func _give(id: int) -> void:
	if id not in Game.mail.have or _p.dead or card.visible: return
	var at := _destination(id)
	if at == Vector3.INF or at.distance_to(_p.cam.global_position) > actions[id].reach: return
	Game.mail.have.erase(id)
	Game.mail.given.append(id)
	actions[id].enabled = false
	var speaker: Node3D
	match id:
		1:
			_p.lids += 3
			speaker = Game.main.moments[0].men["Бублик"]
		2:
			# mark у Горища — залишок у секундах, кришка могла дати більше.
			_field.mark = maxf(_field.mark, 20.0)
			_lift(_field)
		3:
			_p.bandages += 1
			_p.cold *= 0.5
			if _water: _paper(Game.main.temp, at + Vector3.UP * 0.025)
			else: _paper(Game.main.temp, at)
		4:
			speaker = _man
			_p.res["rifle"] += 6
		5:
			_paper(Game.main.temp, at)
			var beast: Taper = Game.main.moments[4].beast
			if is_instance_valid(beast): beast.hesitate(6.0)
			if is_instance_valid(beast) and beast.state == "listen": _listen = 6.0
	_say_hint(THANKS[id - 1], 3.0)
	# Бублик чекає, доки Сорока договорить над листівкою (6,8 с).
	_line("mail_give_%d" % id, speaker, 9.0)

func _say_hint(text: String, secs: float) -> void:
	if not hint: return
	hint.text = text
	hint.reset_size()
	Game.hud._wake(hint, secs)

# Подарунок за вручене лишається й у наступних моментах, і після смерті.
func extra(kind: String) -> int:
	var gift: Array = {"lids": [1, 3], "bandages": [3, 1], "rifle": [4, 6]}.get(kind, [0, 0])
	return gift[1] if gift[0] in Game.mail.given else 0

func _lift(a: Attic) -> void:
	var start := _p.eye_pos() + _p.cam.global_basis * Vector3(0.21, -0.18, -0.48)
	var end := a.global_position + Vector3.UP * Attic.CEIL
	var paper := _paper(Game.main.temp, start)
	var tw := paper.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(t: float):
		var angle := t * TAU * 2.2
		var spiral := Vector3(cos(angle), 0, sin(angle)) * sin(PI * t) * 0.82
		paper.position = start.lerp(end, t) + spiral
		paper.rotation = Vector3(sin(angle) * 0.65, angle, cos(angle) * 0.48), 0.0, 1.0, 2.6)

func _line(id: String, speaker: Node3D = null, patience := 4.0) -> void:
	if Voice.has(id): _pending.append({"id": id, "speaker": speaker, "left": patience})

func _process(d: float) -> void:
	if _pending.is_empty(): return
	if _p.dead or not Game.playing:
		_pending.clear()
		return
	for queued in _pending: queued.left -= d
	var line: Dictionary = _pending.front()
	if line.left <= 0.0:
		_pending.pop_front()
		return
	for who in ["Орися", "Сорока", "Компот", Voice.lines[line.id].who]:
		if Voice.is_speaking(who): return
	_pending.pop_front()
	if line.id in ["mail_give_1", "mail_give_4"] and not is_instance_valid(line.speaker): return
	if line.id == "mail_give_4" and line.speaker.state == "dead": return
	Voice.say(line.id, line.speaker)
