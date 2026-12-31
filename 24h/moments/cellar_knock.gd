extends Node3D
# Весь час і рух дверей веде фізичний крок моменту. Стрибок прибирає сцену разом з голосом.
const VIEW := "res://moments/cellar_view.gd"
const BUS := "Cellar"
const OUTSIDE := "За дверима"
const WAIT := "Перечекай горобину"
const Wounded := preload("res://moments/wounded.gd")
var m
var latch: Interactable
var view
var shut := false
var ending := false
var phase := "start"
var number := 0
var live := 0
var lines := ["intro_04"]
var elapsed := 0.0
var held := 0.0
var voice_left := 0.0
var _voice: AudioStreamPlayer3D
var _ruled := false
var _pleas := 0          # скільки разів живий озвався ще
var _plea_in := 2.5
var _steps := 0
var man: Node3D
var _walk := 0.0
var _start: Vector3
var _seat: Vector3
var _help := 0.0

func setup(host: Moment, hold: Vector3) -> void:
	m = host
	latch = Interactable.make(self, hold, "відсунути засув (тримай)", m._brace_door, false, 1.65, 0.8)
	latch.enabled = false
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Speech")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 900.0
		AudioServer.add_bus_effect(i, lp)
		var echo := AudioEffectReverb.new()
		echo.wet = 0.16
		echo.room_size = 0.36
		AudioServer.add_bus_effect(i, echo)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = BUS
	_voice.unit_size = 5.0
	latch.add_child(_voice)
	_voice.position.x = -0.45

func close_entry() -> void:
	shut = true
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, 2.0, 1.2)
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	body.global_position = latch.global_position + Vector3(-0.12, -0.15, 0)

func clear() -> void:
	if view: view.clear()
	_voice.stop()
	Sfx.stop_loop("knock_voice", 0.0)
	Voice.stop_who(OUTSIDE)

func _choose() -> void:
	if Game.guest_owed:
		live = int(Cfg.args.get("knock", 0))
		if live not in [2, 3]: live = randi_range(2, 3)
	# Буря має право лише на почуте. Хто пропустив вступ чи стрибнув сюди, той чув рацію й самого себе.
	var road := ""
	var others := []
	var mine := []
	var radio := ""
	for id in Game.heard:
		if id.begins_with("road_w_"): road = id if road == "" or id == "road_w_2" else road
		elif id in ["m5_radio_01", "m5_power"]: radio = id
		elif id == "intro_04" or Voice.length(id) > 6.0: continue
		elif id.begins_with("m5_"):
			if Voice.lines[id].who == "Сорока": mine.append(id)
		else: others.append(id)
	others.shuffle()
	mine.append("m5_shelter_02")
	if "intro_04" not in Game.heard: lines = [mine.pop_front()]
	if radio != "":
		# Її ж голос із-за дверей, поки вона сидить поруч. Останнім, коли живий не прийде.
		if live == 0: others.resize(mini(others.size(), 1 if road == "" else 0))
		if live != 0 and road == "": others.push_front(radio)
		else: others.append(radio)
	if road != "": others.push_front(road)
	others.append_array(mine)
	others.append("m5_shelter_03")
	for n in [2, 3]:
		lines.append("knock_w_1" if live == n else others.pop_front())

func _phase(next: String) -> void:
	phase = next
	elapsed = 0.0

func _sound(id: String, fallback: String, db := 0.0) -> void:
	Sfx.at(id if Sfx.has(id) else fallback, latch.global_position, db)

func _knock() -> void:
	number += 1
	Game.objective("Стукають. Відчинити чи ні?")
	Sfx.stop_loop("knock_voice", 0.3)
	_sound("knock_wood", "hit_wood", 2.0)
	if view: view.knock("alive" if number == live else "storm")
	_phase("knock")

func _outside(id: String) -> void:
	if not Voice.has(id): return
	voice_left = Voice.length(id)
	_voice.stream = Voice._get_stream(id)
	if _voice.stream: _voice.play()
	Voice.subtitle.emit(OUTSIDE, Voice.lines[id].text, voice_left, 0.0)

func _inside(id: String, actor: Node3D) -> void:
	if Voice.has(id): voice_left = Voice.say(id, actor) + 0.2

func _finish_turn() -> void:
	if number < 3 and Sfx.has("knock_voice"):
		Sfx.loop2d("knock_voice", -9.0, 0.4, "SFX")
	_phase("pause")

func _decide(open: bool) -> void:
	latch.enabled = false
	held = 0.0
	Game.objective(WAIT)
	if view: view.clear()
	if not open:
		if number == live:
			Game.guest = "out"
			_phase("left")
		else:
			_sound("knock_soft", "hit_wood", -13.0)
			# П'ять секунд на рішення можуть скінчитися посеред Орисиної репліки.
			_phase("reply")
		return
	_voice.stop()
	Voice.stop_who(OUTSIDE)
	voice_left = 0.0
	if number == live:
		Game.guest = "in"
		_sound("door_open", "door_open")
		man = Spawn.human("shplint")
		add_child(man)
		Wounded.dress_leg(man)
		_start = Game.world.marker("pump", "stairs_bottom", Vector3(2.55, -2.6, -2)) - Vector3.RIGHT * 0.72
		man.global_position = _start
		man.rotation.y = -PI * 0.5
		if view: view.open(false)
		_inside("knock_in_1", man)
		_phase("enter")
	else:
		_sound("knock_burst", "door_slam", 3.0)
		m._cold = 2.9
		m._dark = 1.0
		m._hurt(22.0, latch.global_position, "cold")
		Game.player.add_radiation(clampf(44.0 - Game.player.radiation, 0.0, 12.0))
		Game.player.shake(0.8)
		for i in 5:
			Fx.puff(latch.global_position + Vector3(0.35 * i, randf_range(-0.8, 0.8), randf_range(-0.4, 0.4)), Color(0.7, 0.65, 0.56), 1.5)
		if view: view.open(true)
		_phase("burst")

func _move_guest(d: float) -> void:
	if not man: return
	man.say_mouth(0.6 if Voice.is_speaking("Рашпіль") else 0.0)
	if _walk >= 1.0:
		if number > live: _help_door(d)
		man.look(latch.global_position if latch.enabled else Game.player.eye_pos(), 0.7)
		return
	# Спершу просто через поріг, далі праворуч між грубкою і полицями.
	var speed := 0.85 + 0.42 * sin(elapsed * 6.0)
	# Хто стоїть на дорозі, того гість відтісняє, а не проходить наскрізь.
	var p: Player = Game.player
	var gap: Vector3 = (p.global_position - man.global_position).slide(Vector3.UP)
	if gap.length() < 1.15 and gap.x > -0.3:
		p.move_and_collide(Vector3(0.75, 0, -1.0).normalized() * 2.4 * d)
		if gap.length() < 0.62: speed = 0.0
	_walk = minf(1.0, _walk + speed * d / 2.85)
	var dir := Vector3.RIGHT if _walk < 0.5 else Vector3(0.65, 0, 0.76)
	man.global_position = _start + Vector3.RIGHT * minf(_walk, 0.5) * 2.85 + dir * maxf(0.0, _walk - 0.5) * 2.85
	man.rotation.y = lerp_angle(man.rotation.y, atan2(-dir.x, -dir.z), d * 7.0)
	man.rotation.z = 0.07 * sin(elapsed * 6.0)
	man.move(Vector3.FORWARD * speed)
	if _walk >= 1.0:
		_seat = man.global_position
		man.rotation = Vector3(0, 0.5, 0)
		man.move(Vector3.ZERO)
		man.pose("sit_ground", 0.55)

func _help_door(d: float) -> void:
	# З боку грубки лишає листоноші вільний підхід до засува.
	var brace := phase in ["knock", "voice", "choice", "burst"]
	var old := _help
	_help = move_toward(_help, 1.0 if brace else 0.0, d * 0.52)
	if old == _help: return
	var shoulder := latch.global_position + Vector3(0.46, -1.15, 0.67)
	man.global_position = _seat.lerp(shoulder, _help)
	var target := shoulder if brace else _seat
	if _help >= 1.0: target = latch.global_position
	var dir := target - man.global_position
	if _help > 0.0: man.rotation.y = lerp_angle(man.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, d * 8.0))
	if _help > 0.0 and _help < 1.0:
		man.move(Vector3.FORWARD * 0.8)
		return
	man.move(Vector3.ZERO)
	if brace:
		man.rotation.y = atan2(-dir.x, -dir.z)
		man.pose("lean")
		man.act("palm_l")
	else:
		man.rotation.y = 0.5
		man.pose("sit_ground", 0.5)

func tick(d: float) -> void:
	elapsed += d
	voice_left = maxf(0.0, voice_left - d)
	_move_guest(d)
	# На стук Орися прикручує гніт: у щілинах видно, хто стоїть.
	if phase in ["knock", "voice", "choice"]: m._dark = move_toward(m._dark, 0.62, d * 0.9)
	elif phase != "burst": m._dark = move_toward(m._dark, 0.0, d * 0.7)
	var quiet := voice_left <= 0.0 and not Voice.is_speaking("Орися") and not Voice.is_speaking("Сорока")
	match phase:
		"start":
			if not quiet: return
			_choose()
			if m._leaf and ResourceLoader.exists(VIEW):
				view = load(VIEW).new()
				add_child(view)
				view.setup(m._leaf, latch.global_position)
			Sfx.loop2d("storm_inside", -12.0, 0.6, "SFX")
			_knock()
		"knock":
			Game.hud.keep(true)
			if elapsed >= 0.8 and quiet:
				_outside(lines[number - 1])
				_phase("voice")
		"voice":
			Game.hud.keep(true)
			if not quiet: return
			if number == 1 and not _ruled:
				_ruled = true
				_inside("knock_rule", m.orysia)     # спершу правило, тоді засув
				return
			latch.enabled = true
			_phase("choice")
		"choice":
			Game.hud.keep(true)
			# Живий не йде одразу: каже ще двічі нове. Рішення не закривається посеред слова.
			var limit := 5.0
			if number == live:
				if quiet: _plea_in -= d
				if _pleas < 2 and _plea_in <= 0.0:
					_pleas += 1
					_plea_in = 2.6
					_outside("knock_w_%d" % (_pleas + 1))
				limit = INF if _pleas < 2 or _plea_in > 0.0 else 0.0
			if m.holding(latch):
				if held == 0.0: _sound("knock_bolt", "bolt_open")
				held += d
				latch.prompt = "відсунути засув  %d%%" % mini(100, int(100.0 * held / 1.4))
			else:
				if held > 0.0: _sound("bolt_close", "bolt_close", -6.0)
				held = 0.0
				latch.prompt = "відсунути засув (тримай)"
			if held >= 1.4 or (held == 0.0 and elapsed >= limit and voice_left <= 0.0): _decide(held >= 1.4)
		"burst", "enter":
			var burst := phase == "burst"
			var end := 1.6 if burst else 2.2
			m._swing = 1.61 * minf(clampf(elapsed / 0.25, 0, 1), clampf((end - elapsed) / 0.42, 0, 1))
			if burst and elapsed >= 1.5: m._dark = 0.0
			if elapsed >= end and elapsed - d < end:
				_sound("door_slam", "door_slam", -4.0)
				if view: view.close()
			if elapsed >= end and quiet:
				_inside("knock_wrong" if burst else "knock_in_2", m.orysia)
				_phase("reply")
		"left":
			if quiet:
				_outside("knock_left")
				_phase("steps")
		"steps":
			if elapsed > 0.7 * _steps and _steps < 5:
				var at := latch.global_position + Vector3(-0.68, 0.4, 0) * _steps
				Sfx.at("knock_metal" if _steps % 2 == 0 and Sfx.has("knock_metal") else "step_concrete", at, -3.0 - 3.0 * _steps)
				_steps += 1
			if quiet: _finish_turn()
		"reply":
			if quiet: _finish_turn()
		"pause":
			if not quiet: return
			if number < 3:
				if elapsed >= 3.2: _knock()
			elif elapsed >= 2.0:
				ending = true
				Sfx.stop_loop("storm_inside", 3.0)
				_inside("m5_shelter_08", null)
				_phase("letter")
		"letter":
			if quiet:
				_inside("m5_shelter_09", m.orysia)
				_phase("done")
		"done":
			if quiet and m.shelter_t >= 54.0: m._calm()
