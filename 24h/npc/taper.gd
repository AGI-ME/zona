class_name Taper extends CharacterBody3D
# Тапер: сліпий, полює на слух. Спершу його чути (ноти, шкряботіння, дихання), потім видно.
# Правила, які гравець може відчути:
#   стоїш тихо — підійде, понюхає й піде; навприсядки чути лише впритул або на склі;
#   кришка дзенькнула — біжить до неї й на кілька секунд глухне до решти;
#   загубив звук — шукає довкола останнього місця й заглядає в сусідню схованку, тоді вертається до обходу;
#   сховався на його слуху — витягне; сховався тихо — понюхає щілину: не дихай.
var model: Node3D
var hp := 520.0
var state := "lurk"       # lurk, stalk, hold, glimpse, roam, alert, go, listen, search, sniff, nose, lure, charge, break, attack, flee, flank, leave, calm, dead, frozen
var points: Array = []     # точки обходу
var beat: Array = []       # точки біля крила з ключем: туди навідується частіше (ставить момент)
var piano := Vector3.ZERO
var door := Vector3.INF    # поріг, за який не виходить
var angry := 0.0           # 0..1, росте після знахідки
var chase := false         # погоня після ключа: тримається за спиною, доки листоноша біжить
var susp := 0.0            # підозра 0..1: копиться від кроків, стихає з часом
var attacks := 0
var stuck_n := 0           # для перевірок: скільки разів застрягав
var log_states := false
var nooks: Array = []      # схованки (moments/hide_spot.gd): ставить момент
var blocks: Array = []     # перекинуті стелажі: {"at": Vector3, "down": bool, "smash": Callable}
var losses := 0            # для перевірок: скільки разів загубив слід у погоні
var drags := 0             # скільки разів витяг зі схованки
var _mine_t := -99.0       # коли востаннє чув саме листоношу
var _glass_t := -99.0
var noise_source := ""
var last_sound := "кроки"
var _known: Node3D = null  # схованка, у якій він його ЧУВ
var _search := 0.0
var _peek := false         # чи вже заглянув у схованку цього разу
var _block = null
var _pace := 4.0           # розгін у погоні: на прямій росте, на повороті губиться
var calls := 0             # скільки разів обізвався здалеку
var _dull := 0.0           # скільки вже ходить далеко й тихо
var _scare := 0.0
var _repels := 0
var intercept := Vector3.INF
var loud_hunt := false
var lamp_hum := false
var listening_for_key := false
var _guess_at := Vector3.INF
var _guess_t := 0.0
signal heard(strength: float)      # почув листоношу: 0..1 — наскільки певно
var _path := PackedVector3Array()
var _pi := 0
var _t := 0.0
var _wait := 0.0
var _target := Vector3.ZERO
var _heard := Vector3.ZERO
var _heard_t := -99.0
var _clock := 0.0
var _since_contact := 0.0
var _since_yell := 99.0
var _hurt_acc := 0.0
var _deaf := 0.0
var keen := 0.0
var tick_source: Node3D
var metro: Node3D
var lures := 0
var _lure_time := 0.0
var _sniff_cd := 0.0
var _next_pass := 0.0
var _restless := 0.0
var _scr := 1.0
var _breath: AudioStreamPlayer3D
var _run: AudioStreamPlayer3D
var _occ := 0.0
var _blocked := true
var _speed := 0.0
var _atk_cd := 0.0
var _act := 0.0            # ще стільки секунд веде разовий рух (удар, крик, біль)
var _note_t := 3.4
var _motif: Array = []
var _step := 0.0
var _jam_t := 0.0
var _jam_p := Vector3.ZERO
var _jams := 0
var _side := 0.0
var _side_t := 0.0
var _vis_y := 0.0
var _tilt := 0.0
var _last_q := Vector3.INF
var _repath := 0.0
var _swing := 0            # номер удару: старі await його звіряють
signal seen_first
signal attacked
signal left_nook
signal fell
signal scarf_found
signal scarf_taken
var scarf_tried := false
var _sniff_sound: AudioStreamPlayer3D
var _scarf_notes := 0
var _peace_until := 0.0

func _ready() -> void:
	add_to_group("npc")
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.45
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 0.9
	cs.shape = cap
	cs.position.y = 0.46
	add_child(cs)
	model = Spawn.beast("taper")
	add_child(model)
	Spawn.smooth(self, model)
	if Game.scarf == "given": _wear_scarf()
	_breath = Sfx.attach("taper_breath", self, -60.0, true, 18.0)
	_run = Sfx.attach("taper_run", self, -60.0, true, 26.0)
	_vis_y = global_position.y
	Game.noise.connect(_on_noise)
	_anim("listen")

func _anim(n: String, sp := 1.0, blend := 0.3) -> void:
	model.play(n, sp, blend)

func _once(n: String, sp: float, hold: float, blend := 0.12) -> void:
	_act = hold
	model.play(n, sp, blend)

func _set_state(s: String) -> void:
	if state == "scarf" and s != state:
		_sniff_sound.stop()
		_sniff_sound.queue_free()
		_act = 0.0
	if log_states and s != state: print("  [%6.2f] тапер: %s → %s, до гравця %.1f" % [_clock, state, s, global_position.distance_to(Game.player.global_position)])
	state = s
	_t = 0.0

func _path_to(p: Vector3) -> void:
	# Звуки з глухого класу перевіряє на порозі, а не крізь бічну стіну.
	if p.x < -42.5 and p.z > -58.9: p = Vector3(-49.5, 0.15, -58.95)
	_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, p, true)
	# Сітка зрізає кут добудованої сходинки і веде на скриню.
	# Лишаємо місце для капсули й заходимо на сходи прямо.
	for i in range(1, _path.size()):
		var q := _path[i] + Vector3(38, 0, 62)
		if q.z < -6.2 and q.x > -1.0 and q.x < 0.6:
			if q.y > 0.45: q.x = -1.25
			else: q.z = minf(q.z, -6.85)
		if q.x >= 1.1 and q.x < 2.5 and q.z < -6.15: q.z = -6.7
		if q.x >= 2.5 and q.x < 4.6 and q.z < -6.55: q.z = -6.55
		if q.x > 2.25 and q.x < 2.95 and q.z > -6.2 and q.z < -4.0: q.x = 2.95
		_path[i] = q - Vector3(38, 0, 62)
	# Після обнюхування біля скрині спершу відступити від торця сходинки.
	var here := global_position + Vector3(38, 0, 62)
	if state == "roam" and here.y < 0.3 and absf(here.x) < 0.35 and here.z < -6.45 and here.z > -6.8:
		if _path.size() > 1 and _path[1].x < -39.0 and _path[1].y > 0.45:
			_path.insert(1, Vector3(-38.65, 0.15, -69.05))
	_pi = 1 if _path.size() > 1 else 0
	_target = p
	_t = 0.0
	_repath = 0.25

func head() -> Vector3: return global_position + Vector3(0, 0.62, 0)

func _clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

# ================= слух =================
func muffled(db: float) -> float:
	return db - 4.0 if lamp_hum else db

func step_factor(loud: float, who: Node) -> float:
	if lamp_hum and who == Game.player and noise_source == "" and loud < 13.0 and loud != 7.5 and not p_nook():
		return 0.85
	return 1.0

func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
	if state == "scarf": return
	if state == "piano" and loud < 60.0 and loud != 7.5 and noise_source != "хрускіт скла": return
	if state in ["bell", "swat", "hush"]: return
	if who == self or state in ["dead", "calm", "frozen", "flee", "attack", "glimpse", "leave"]: return
	if _atk_cd > 0.0: return
	if who and who != Game.player and who.is_in_group("npc"): return
	var d := global_position.distance_to(pos)
	var open := _clear(head(), pos + Vector3(0, 0.45, 0))
	var reach := loud * (1.25 if open else 0.95) + angry * 1.4
	if who == Game.player and p_nook() and loud == 4.0: reach = 4.0
	if state == "lurk": reach *= 0.55                 # заслухався сам себе
	if state in ["stalk", "hold"]: reach *= 0.7
	var lid := who is Lid
	if keen > 0.0: reach *= 1.15
	if _deaf > 0.0 and not lid and not tick_source and loud < 60.0: reach *= 0.4
	var factor := step_factor(loud, who)
	reach *= factor
	if d > reach: return
	# Тихий крок не видає напрямку. Хрускіт скла приходить окремим шумом.
	if who == Game.player and loud < 4.0 and Game.player.crouching and d >= 1.2 * factor: return
	if log_states: print("  [%6.2f] чує %s %.1f за %.2f м, %s у %s" % [_clock, "гравця" if who == Game.player else "інше", loud, d, state, pos.snappedf(0.01)])
	var near := 1.0 - d / reach
	if lid or (who == null and loud >= 20.0 and loud < 60.0):
		_scare = 0.0
		_lure(pos)
		return
	_heard = pos
	_heard_t = _clock
	if who == Game.player:
		if noise_source == "хрускіт скла" or loud == 7.5: _glass_t = _clock
		if noise_source != "": last_sound = noise_source
		elif loud >= 60.0: last_sound = "постріл"
		elif p_nook(): last_sound = "дихання"
		elif _clock == _glass_t: last_sound = "хрускіт скла"
		elif loud >= 13.0: last_sound = "біг"
		else: last_sound = "кроки"
		_mine_t = _clock
		heard.emit(clampf(near + 0.25, 0.0, 1.0))
	# Після тихого підходу ще визначає напрямок. Кришка й постріл перебивають вагання.
	if listening_for_key and state in ["stalk", "hold"] and loud < 24.0: return
	if state in ["break", "flank"]: return
	if state == "lurk" and who == Game.player and loud >= 13.0 and loud < 60.0 and noise_source == "" and intercept != Vector3.INF:
		# На гуркіт у вестибюлі виходить у прохід.
		loud_hunt = true
		Sfx.at("piano_low", piano, 3.0, 0.9, 40.0)
		flank(2.65)
		return
	if state == "nose":
		susp += 0.5 * _sensitivity()
		return
	if state == "charge":
		if _repath <= 0.0 or d < 3.0: _path_to(pos)
		return
	var gain := _sensitivity()
	if state == "sniff": susp += (0.35 + near * 0.5) * gain
	elif loud < 4.0: susp += near * 0.7 * gain
	elif loud < 13.0: susp += near * 0.6 * gain
	else: susp += (0.35 + near * 1.3) * gain
	if loud >= 60.0:
		if d < 17.0: _charge(pos)
		else: _go(pos)
	elif susp >= 1.0 and (d < 9.0 or loud > 13.0): _charge(pos)
	elif state in ["lurk", "stalk", "hold"]:
		if near > 0.45: _go(pos)
	elif state != "sniff": _go(pos)

func _go(pos: Vector3) -> void:
	# Завмер, різко повернув голову на звук — і рушив туди.
	if state == "go":
		if _repath <= 0.0: _path_to(pos)
		return
	if state == "alert": return
	if state not in ["lure", "inspect"]:
		_set_state("alert")
		_wait = randf_range(0.45, 0.8)
		Sfx.at("taper_sniff", head(), muffled(1.0), 1.0, 24.0)      # завмер і прислухався: цей звук завжди означає «почув»

func _lure(pos: Vector3) -> void:
	if state == "break": return
	if tick_source and state in ["lure", "inspect"] and metro:
		_deaf = maxf(_deaf, 0.6)
		return
	metro = tick_source
	if not metro or metro.dwell == 0.0: lures += 1
	var factor := pow(0.75, lures - 1)
	if metro and metro.dwell == 0.0: metro.dwell = maxf(3.0, 6.0 * factor)
	_lure_time = metro.dwell if metro else maxf(3.0, 4.0 * factor)
	if state == "charge": losses += 1
	_known = null
	susp = 0.0
	_heard = pos
	_heard_t = _clock
	_deaf = 7.0
	_set_state("lure")
	_path_to(metro.approach() if metro else pos)
	Sfx.at("taper_attack", head(), -6.0, 1.25, 30.0)

func pursue_key(item: Vector3) -> void:
	var fresh_steps := listening_for_key and _clock - _mine_t < 1.0
	listening_for_key = false
	if state in ["scarf", "piano"]: return
	if state in ["bell", "inspect", "swat", "hush"]: return
	if state == "flank" or state == "flee" and loud_hunt:
		_scare = 0.0
		_deaf = 0.0
		_set_state("alert")
		_wait = maxf(_atk_cd, 0.0)
		_heard = item
	if state in ["attack", "break", "lure", "flee", "nose"] or _deaf > 0.0 or _atk_cd > 0.0:
		Sfx.at("taper_scream", head(), 3.0, 0.94, 50.0)
		return
	if not fresh_steps:
		_heard = item
		_heard_t = _clock
		last_sound = "дзенькіт ключа"
	if state == "charge": _set_state("alert")
	_charge(_heard)

func _charge(pos: Vector3) -> void:
	if state == "scarf": return
	if _atk_cd > 0.0 or state in ["charge", "attack", "dead", "calm"]: return
	_set_state("charge")
	susp = 1.0
	_pace = 4.0
	_path_to(pos)
	if _since_yell > 8.0:
		# здійнявся, роззявив рота — і вже тоді кинувся; цієї миті досить, щоб кинути кришку чи зірватись
		_since_yell = 0.0
		_wait = 0.62
		_once("yell", 2.3, 0.66, 0.1)
		Sfx.at("taper_scream", head(), 4.0, 1.0, 50.0)
		var d := global_position.distance_to(Game.player.global_position)
		Game.player.shake(clampf(0.55 - d * 0.03, 0.1, 0.5))
	else:
		_wait = 0.12
		Sfx.at("taper_attack", head(), 0.0, 0.9, 35.0)

# ================= щокадру =================
func _physics_process(d: float) -> void:
	keen = maxf(0.0, keen - d)
	_clock += d
	_t += d
	_atk_cd -= d
	_act -= d
	_deaf -= d
	_sniff_cd -= d
	_repath -= d
	_since_contact += d
	_since_yell += d
	_scare -= d
	if state not in ["sniff", "nose"]: susp = maxf(susp - d * 0.16, 0.0)
	if p_nook() == null: _known = null
	_audio(d)
	var p = Game.player
	if state in ["dead", "frozen"] or p == null:
		_pose(d)
		return
	var dist := global_position.distance_to(p.global_position)
	var moving: bool = p.velocity.length() > 0.55 and not p.dead
	var sp := 0.0
	match state:
		"scarf":
			_face(p.global_position, d)
			if p.dead: _roam()
			elif _t >= 2.2: _take_scarf()
		"piano":
			if _clock >= _peace_until: _roam()
			# Дорога з дальнього класу може тривати понад 14 с. Тут час обмежує _peace_until.
			elif _pi < _path.size(): sp = 1.55
			else:
				_face(piano, d)
				if _scarf_notes > 0 and _flat(piano) < 2.0:
					_note_t -= d
					if _note_t <= 0.0:
						Sfx.at("piano_" + ["a", "g", "e"][_scarf_notes - 1], piano, -9.0, 1.0, 35.0)
						_scarf_notes -= 1
						_note_t = 0.85
		"lurk": _play_piano(d)
		"flank":
			_wait -= d
			sp = 3.8 if not _done() else 0.0
			if _scare > 0.0 and _scare <= 0.9:
				Sfx.at("taper_scratch", head(), muffled(5.0), 0.85, 42.0)
				_scare = 0.0
			if _wait <= 0.0:
				if _clock - _mine_t < 1.5 and _atk_cd <= 0.0: _charge(_heard)
				else: _roam()
		"stalk":
			sp = 0.95
			if _done(): _set_state("hold")
		"glimpse":
			sp = 4.7
			if _done(): _roam()
		"roam":
			sp = 1.12 + angry * 0.9
			_dull = 0.0 if dist < 4.5 else _dull + d
			if _dull > 8.5:
				# давно ніде нічого: спиняється й подає голос, щоб було чути, де він
				_dull = randf_range(-3.0, 1.0)
				calls += 1
				_call()
			if _done():
				_set_state("listen")
				_wait = randf_range(1.4, 3.2)
		"alert":
			_wait -= d
			if _wait <= 0.0:
				_set_state("go")
				_path_to(_heard)
		"go":
			sp = 2.1 + angry * 0.9 + susp * 0.8
			if _done():
				_set_state("listen")
				_wait = randf_range(1.6, 3.0)
				Sfx.at("taper_sniff", head(), muffled(2.0), 1.0, 22.0)
		"listen":
			_wait -= d
			if _wait <= 0.0: _roam()
		"search":
			_search -= d
			_wait -= d
			if _wait <= 0.0:
				if _search <= 0.0: _roam()
				elif _done():
					_wait = randf_range(0.9, 1.9)
					_path_to(_search_point())
					Sfx.at("taper_sniff" if randf() < 0.6 else "taper_scratch", head(), muffled(0.0), 1.0, 24.0)
				else: sp = 2.0 + angry * 0.5
		"nose":
			# Підійшов до щілини. Дихаєш — чує; не дихаєш — за кілька секунд піде.
			if p_nook() == null:
				_set_state("listen")
				_wait = 1.2
				_sniff_cd = 1.0
			else:
				var spot := p_nook()
				if _flat(spot.out) > 0.5 and _t < 5.0: sp = 0.75
				if spot.holding: susp = maxf(susp - d * 0.10, 0.0)
				elif _flat(spot.out) < 1.5: susp += d * 0.27 * _sensitivity()
				if susp >= 1.0: _drag(spot)
				elif _t > _wait:
					susp = 0.0
					_sniff_cd = 12.0
					_since_contact = 0.0
					_next_pass = _clock + randf_range(10.0, 16.0)
					_roam(true)
					left_nook.emit()
		"break":
			# Перекинутий стелаж: гатить у нього, доки не розтрощить.
			_wait -= d
			_act_hit -= d
			if _act_hit <= 0.0:
				_act_hit = 0.8
				_once("attack", 1.5, 0.6)
				Sfx.at("hit_wood", head(), 2.0, 0.7, 40.0)
				if randf() < 0.5: Sfx.at("taper_attack", head(), -1.0, 1.0, 40.0)
			if _wait <= 0.0:
				if _block: _block["smash"].call()
				_block = null
				if dist < 6.0 and moving and not p.crouching and _clock - _mine_t < 1.0:
					_charge(_heard)
				else:
					_heard = global_position
					susp = 0.0
					_lose()
		"sniff":
			# Підсувається ближче й нюхає. Ворухнешся — почує.
			if _t > 0.8 and dist > 1.75 and _t < _wait - 0.6: sp = 0.42
			if moving and _exposed(p): _restless += d
			if _exposed(p) and (susp >= 1.0 or _restless > 0.4): _charge(p.global_position)
			elif _t > _wait:
				susp = 0.0
				_sniff_cd = 9.0
				_next_pass = _clock + randf_range(9.0, 15.0)
				_roam(true)
		"lure":
			sp = 4.4
			if metro and _flat(metro.global_position) < (1.25 if _done() else 0.88):
				sp = 0.0
				_set_state("inspect")
				_deaf = _lure_time + 0.4
				Sfx.at("taper_sniff", head(), muffled(2), 0.85, 24)
			elif metro and _done(): _roam()
			elif not metro and (global_position.distance_to(_target) < 0.95 or _done()):
				_set_state("listen")
				_wait = _lure_time
				_deaf = _wait
				_once("attack", 1.5, 0.6)
				Sfx.at("taper_attack", head(), 0.0, 1.1, 35.0)
				Sfx.at("lid_land", _target, -6.0, 0.8, 30.0)
		"inspect": metro.inspect(self, d)
		"swat": metro.swat(self)
		"hush":
			if _deaf <= 0.0: _roam()
		"charge":
			_wait -= d
			if _wait <= 0.0:
				_pace = _run_pace(d)
				sp = _pace
				var spot := p_nook()
				if _barred(): _start_break()
				elif spot:
					if spot == _known and _flat(spot.out) < 1.45 and _clear(head(), spot.out + Vector3.UP * 0.6): _drag(spot)
					elif _done(): _lose()
				elif dist < 1.8 and _atk_cd <= 0.0 and not p.dead and _can_reach(p):
					if _exposed(p): _attack()
					else: _lose()
				elif _done(): _lose()
		"flee":
			sp = 6.0
			if _scare > 0.0 and (_done() or _scare < 4.0):
				flank(_scare)
			elif _done():
				_set_state("listen")
				_wait = randf_range(0.6, 1.2) if chase else randf_range(3.0, 5.0)
		"leave":
			sp = 5.0 if _t < 6.0 and _path.size() > 0 else 0.0
			if _done(): sp = 0.0
			if _t > 7.0: _set_state("frozen")
		"calm":
			sp = 1.05
			if dist < 1.2 and _path.size() > 0 and (p.global_position - global_position).dot(_path[mini(_pi, _path.size() - 1)] - global_position) > 0.0: sp = 0.0      # чемно чекає, доки відійдуть від клавіш
			if _done():
				sp = 0.0
				var to := piano - global_position
				rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-d * 2.0))
	# хто поруч і мовчить — того обнюхати; хто поруч і йде — того вже чути
	var nk := p_nook()
	if nk:
		if state in ["roam", "listen", "go", "search"] and _sniff_cd <= 0.0 and _deaf <= 0.0 and not p.dead and _flat(nk.out) < 2.0 and _clear(head(), nk.out + Vector3(0, 0.6, 0)):
			_set_state("nose")
			_wait = randf_range(5.0, 6.6)
			susp = minf(susp, 0.25)
			_path_to(nk.out)
			Sfx.at("taper_sniff", head(), muffled(2.0), 0.9, 24.0)
	elif state in ["roam", "listen", "go", "search"] and not p.dead and absf(p.global_position.y - global_position.y) < 1.3:
		if dist < 1.35 and moving and _exposed(p) and _can_reach(p): _charge(p.global_position)
		elif dist < (2.7 if state != "go" else 2.2) and _sniff_cd <= 0.0 and _deaf <= 0.0 and _can_reach(p):
			_set_state("sniff")
			_wait = randf_range(3.0, 4.2)
			_restless = 0.0
			susp = minf(susp, 0.45)
			_path_to(p.global_position)
			Sfx.at("taper_sniff", head(), muffled(1.0), 0.95, 22.0)
	if sp > 0.0 and state in ["go", "roam", "search", "lure", "flank"] and _barred(): _start_break()
	if state == "break": sp = 0.0
	if sp <= 0.0 and state in ["alert", "charge", "sniff", "nose", "break", "search"]:
		# на місці розвертається до звуку всім тілом
		var face_to: Vector3 = p.global_position
		if state in ["alert", "search"] or state == "charge" and dist > 3.0: face_to = _heard
		elif state == "break" and _block: face_to = _block["at"]
		elif nk and state == "nose": face_to = nk.eye
		var to2: Vector3 = face_to - global_position
		if Vector2(to2.x, to2.z).length() > 0.3: rotation.y = lerp_angle(rotation.y, atan2(-to2.x, -to2.z), 1.0 - exp(-d * (7.0 if state == "charge" else 3.0)))
	_move(d, sp, p, dist)
	_pose(d)

# Біля меблів остання точка сітки іноді ближча до стінки, ніж радіус тіла.
func _blocked_end(to: Vector3) -> bool:
	if _pi != _path.size() - 1 or to.length() >= 0.85: return false
	if state not in ["glimpse", "roam", "stalk", "search", "go"]: return false
	if not test_move(global_transform, to.normalized() * 0.12): return false
	if log_states: print("  край меблів: ", global_position, " → ", _path[_pi])
	return true

func _move(d: float, sp: float, p: Node3D, dist: float) -> void:
	var v := Vector3.ZERO
	if sp > 0.0 and _pi < _path.size():
		var near := 0.42 if sp < 4.0 else 0.6
		var to := _path[_pi] - global_position
		to.y = 0.0
		while to.length() < near and _pi < _path.size() - 1:
			_pi += 1
			to = _path[_pi] - global_position
			to.y = 0.0
		if to.length() < 0.35 or _blocked_end(to): _pi += 1
		else:
			var dir := to.normalized()
			if _side_t > 0.0:
				_side_t -= d
				dir = dir.rotated(Vector3.UP, _side)
			elif state in ["roam", "go", "stalk", "search"] and dist < 1.5 and not p.dead and p.nook == null:
				# обминає того, хто завмер, а не йде крізь нього
				var off := global_position - p.global_position
				off.y = 0.0
				if off.length() > 0.05 and dir.dot(-off.normalized()) > 0.1:
					var tan := off.normalized().cross(Vector3.UP)
					if tan.dot(dir) < 0.0: tan = -tan
					dir = (tan + off.normalized() * (1.5 - dist)).normalized()
			# спершу розвертається, потім біжить: боком не ковзає
			var fwd := -global_basis.z
			v = dir * sp * clampf(fwd.dot(dir) * 0.75 + 0.4, 0.12, 1.0)
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-d * (5.0 if sp < 2.0 else 9.0)))
	velocity.x = lerpf(velocity.x, v.x, 1.0 - exp(-d * 9.0))
	velocity.z = lerpf(velocity.z, v.z, 1.0 - exp(-d * 9.0))
	velocity.y = -0.5 if is_on_floor() else velocity.y - 14.0 * d
	var was := global_position
	Step.up(self, velocity * d, 0.58)      # на сцену вилазить просто через край
	move_and_slide()
	var gone := Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(d, 0.001)
	_speed = lerpf(_speed, minf(gone, 8.0), 1.0 - exp(-d * 10.0))
	# застряг: новий шлях, тоді крок убік, тоді інша мета
	if v.length() > 0.5:
		_jam_t += d
		if _jam_t > 0.6:
			if global_position.distance_to(_jam_p) < 0.16 * minf(sp, 2.0):
				_jams += 1
				stuck_n += 1
				if log_states: print("  [%6.2f] застряг %d: %s, місце %s, далі %s" % [_clock, _jams, state, (global_position + Vector3(38, 0, 62)).snappedf(0.01), (_path[_pi] + Vector3(38, 0, 62)).snappedf(0.01) if _pi < _path.size() else "-"])
				if state == "stalk" and _jams > 1:
					# підкрастися туди не виходить — краще вже ходити
					_jams = 0
					_roam()
				elif state == "piano" and _jams >= 4:
					_jams = 0
					_path_to(_target)
				elif _jams == 1: _path_to(_target)
				elif _jams < 4:
					_side = [1.2, -1.2, 2.4].pick_random()
					_side_t = 0.45
				else:
					_jams = 0
					_roam()
			else: _jams = 0
			_jam_t = 0.0
			_jam_p = global_position
	else:
		_jam_t = 0.0
		_jam_p = global_position

func _pose(d: float) -> void:
	# ---- рух тіла ----
	if _act <= 0.0 and state != "dead":
		if _speed > 0.22 and state != "frozen":
			model.walk_at(_speed, 0.22) if model.has_method("walk_at") else model.play("run" if _speed > 1.6 else "walk")
		elif state in ["calm", "lurk", "piano"]: _anim("idle", 0.7, 0.5)
		elif state == "alert": _anim("idle", 0.25, 0.25)
		else: _anim("listen", 1.0, 0.35)
	# ---- нахил за підлогою й плавні сходинки ----
	if state != "frozen":
		var f := -global_basis.z * 0.42
		var hf := _floor(global_position + f)
		var hb := _floor(global_position - f)
		_tilt = lerp_angle(_tilt, clampf(atan2(hf - hb, 0.84), -0.55, 0.55), 1.0 - exp(-d * 8.0))
		_vis_y = lerpf(_vis_y, clampf((hf + hb) * 0.5, global_position.y - 0.3, global_position.y + 0.3), 1.0 - exp(-d * 11.0))
		if absf(_vis_y - global_position.y) > 0.8: _vis_y = global_position.y
		model.position.y = _vis_y - global_position.y
		model.rotation.x = _tilt
	# ---- голова й рот ----
	var tm = model.get("tmod")
	if tm == null: return
	var p = Game.player
	var w := 0.0
	tm.snap = 4.0
	tm.nerves = 1.0
	match state:
		"scarf":
			tm.snap = 10.0
			tm.nerves = 0.25
			model.look(p.eye_pos() - Vector3.UP * 0.22, 1.0)
		"inspect", "swat": pass
		"alert":
			tm.snap = 22.0
			w = 1.0
			model.look(_heard + Vector3(0, 0.5, 0), w)
		"nose":
			tm.nerves = 2.6
			w = 1.0
			if p.nook: model.look(p.nook.eye + Vector3(sin(_clock * 1.7) * 0.22, sin(_clock * 2.3) * 0.2 - 0.15, cos(_clock * 1.5) * 0.22), w)
		"search":
			# крутить головою: слухає то ліворуч, то праворуч
			tm.nerves = 1.8
			w = 0.8 if _wait > 0.0 else 0.4
			model.look(head() - global_basis.z.rotated(Vector3.UP, sin(_clock * 2.1) * 1.1) * 2.0, w)
		"go", "listen":
			w = 0.75 * clampf(1.0 - (_clock - _heard_t) / 6.0, 0.0, 1.0)
			model.look(_heard + Vector3(0, 0.6, 0), w)
		"sniff":
			# веде носом довкола обличчя листоноші, трохи повз: він же не бачить
			tm.nerves = 2.4
			w = 0.95
			model.look(p.eye_pos() + Vector3(sin(_clock * 1.9) * 0.45, sin(_clock * 2.7) * 0.22 - 0.1, cos(_clock * 1.6) * 0.45), w)
		"charge", "attack", "hold":
			w = 0.9
			tm.snap = 12.0
			model.look(p.eye_pos() if state != "charge" or _clock - _mine_t < 0.6 else _heard + Vector3(0, 0.6, 0), w)
		"lure":
			w = 0.8
			model.look(_target, w)
		"leave": model.look(p.eye_pos(), 0.9 if _speed < 0.5 else 0.0)
		_: model.look(p.eye_pos(), 0.0)
	tm.jaw = 1.0 if state in ["charge", "attack"] else (0.35 + 0.25 * sin(_clock * 5.0) + 0.4 * susp if state in ["sniff", "nose"] else (0.6 if state == "break" else 0.0))

func _floor(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.62, 0), at - Vector3(0, 0.7, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y if r.is_empty() or r["normal"].y < 0.6 else r["position"].y

func _done() -> bool:
	# Дійшов до того, хто завмер просто на його шляху: далі нікуди, лишається слухати.
	if state in ["go", "search", "roam"] and p_nook() == null and _flat(_target) < 1.6 and _flat(Game.player.global_position) < 1.65: return true
	return _pi >= _path.size() or _t > 14.0

# ================= погоня, втрата сліду, схованки =================
var _act_hit := 0.0

func p_nook() -> Node3D: return Game.player.nook if Game.player else null

func _flat(q: Vector3) -> float: return Vector2(q.x - global_position.x, q.z - global_position.z).length()

func _run_pace(d: float) -> float:
	# На прямій розганяється швидше за листоношу, на повороті мусить пригальмувати.
	var top := 6.9 if chase else 6.6
	if _pi >= _path.size(): return clampf(_pace, 4.0, top)
	var to := _path[_pi] - global_position
	to.y = 0.0
	var turn := (-global_basis.z).dot(to.normalized()) if to.length() > 0.2 else 1.0
	if turn < 0.8: return maxf(_pace - d * 14.0, 3.6)
	return minf(_pace + d * 2.6, top)

func _start_break() -> void:
	_set_state("break")
	_wait = randf_range(3.2, 4.4)
	_act_hit = 0.1
	velocity.x = 0.0
	velocity.z = 0.0

func _barred() -> bool:
	for b in blocks:
		if not b["down"] or _flat(b["at"]) > 1.5 or _pi >= _path.size(): continue
		var to: Vector3 = b["at"] - global_position
		var ahead := _path[mini(_pi + 1, _path.size() - 1)] - global_position
		if absf(to.y) > 1.2 or Vector2(to.x, to.z).dot(Vector2(ahead.x, ahead.z)) <= 0.0: continue
		_block = b
		return true
	return false

func _lose() -> void:
	# Звук обірвався. Нишпорить довкола останнього місця.
	losses += 1
	_set_state("search")
	_search = randf_range(10.0, 14.5)
	_peek = false
	_wait = randf_range(0.8, 1.4)
	_path = PackedVector3Array()
	Sfx.at("taper_sniff", head(), muffled(2.0), 1.0, 26.0)

func _search_point() -> Vector3:
	# Одна з точок — найближча до звуку схованка, порожня вона чи ні. Де листоноша, він не знає.
	if not _peek:
		_peek = true
		var near: Node3D = null
		for n in nooks:
			if n.out.distance_to(_heard) < 4.5 and (near == null or n.out.distance_to(_heard) < near.out.distance_to(_heard)): near = n
		if near and randf() < 0.75: return near.out
	var map := get_world_3d().navigation_map
	for i in 6:
		var a := randf() * TAU
		var q := NavigationServer3D.map_get_closest_point(map, _heard + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 4.8))
		var way := NavigationServer3D.map_get_path(map, global_position, q, true)
		if way.size() > 1 and way[way.size() - 1].distance_to(q) < 1.0 and way.size() < 14 and q.distance_to(global_position) > 1.0: return q
	return _heard

func hid(spot: Node3D) -> void:
	# Листоноша заліз у схованку. Чув кроки щойно й зблизька — знає, куди саме.
	_known = null
	if state in ["scarf", "piano"]: return
	if state in ["dead", "calm", "frozen", "flee", "leave", "lurk", "glimpse", "break", "lure"] or _deaf > 0.0: return
	if _clock - _mine_t < 2.5 and _flat(spot.out) < 5.0 and _clear(head(), spot.out + Vector3.UP * 0.6):
		_known = spot
		_heard = spot.out
		_heard_t = _clock
		if state in ["charge", "attack"]: _path_to(spot.out)
		else: _charge(spot.out)

func _drag(spot: Node3D) -> void:
	if _atk_cd > 0.0: return
	if _known != spot: last_sound = "дихання"
	# Витягає назовні: рана, не смерть. Далі тікає, як після звичайного удару.
	_set_state("attack")
	_swing += 1
	var my := _swing
	_atk_cd = 1.5
	attacks += 1
	drags += 1
	_path = PackedVector3Array()
	_once("attack", 1.35, 0.74, 0.08)
	Sfx.at("taper_scream", head(), 3.0, 1.1, 45.0)
	var u := 0.0
	while u < 0.35:
		await get_tree().physics_frame
		if not is_inside_tree() or state != "attack" or my != _swing: return
		if get_tree().paused: continue
		u += get_physics_process_delta_time()
	var p = Game.player
	if p.nook == spot and not p.dead:
		_since_contact = 0.0
		spot.leave(global_position)
		if _recognize(): return
		_atk_cd = 4.5
		p.damage(15.0, global_position, "taper")
		attacked.emit()
	_known = null
	await get_tree().create_timer(0.38, false).timeout
	if is_inside_tree() and state == "attack" and my == _swing: _flee()

func _call() -> void:
	_act = 0.0
	_set_state("listen")
	_wait = randf_range(1.2, 2.2)
	if global_position.distance_to(piano) < 5.5: Sfx.at("piano_low", piano, -1.0, randf_range(0.85, 1.0), 50.0)
	else:
		Sfx.at("taper_sniff", head(), muffled(5.0), 0.8, 40.0)
		Sfx.at("taper_scratch", head(), muffled(4.0), 0.8, 40.0)

func _guess() -> Vector3:
	# Де, на його думку, хтось є: останній почутий звук; давно тихо — навмання в тому крилі.
	if _clock - _mine_t < 25.0: return _heard
	if _guess_at == Vector3.INF or _clock > _guess_t:
		_guess_t = _clock + 15.0
		var a := randf() * TAU
		_guess_at = Game.player.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 5.0)
	return _guess_at

# ================= куди далі =================
func _near_path(path: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	for i in range(1, path.size()):
		var q := Geometry3D.get_closest_point_to_segment(p, path[i - 1], path[i])
		var l := p.distance_to(q)
		if l < best: best = l + (0.0 if l > 7.0 or _clear(q + Vector3(0, 0.7, 0), p + Vector3(0, 0.9, 0)) else 6.0)      # за стіною — не поруч
	return best

func _roam(away := false) -> void:
	_set_state("roam")
	if points.is_empty(): return
	var map := get_world_3d().navigation_map
	var pp: Vector3 = _guess()
	# Режисер: здебільшого кружляє неподалік, час від часу проходить зовсім поруч. Крізь того, хто стоїть, шляху не веде.
	var pass_by := not away and _since_contact > 11.0 and _clock > _next_pass
	var want := 0.8 if pass_by else (9.0 if away or _since_contact < 11.0 else 5.5)
	var best: Vector3 = points[0]
	var bp := PackedVector3Array()
	var bs := INF
	for q in points:
		var path := NavigationServer3D.map_get_path(map, global_position, q, true)
		if path.size() < 2 or path[path.size() - 1].distance_to(q) > 1.2: continue
		var c := _near_path(path, pp)
		var s := absf(c - want) + randf() * 2.2
		if c < 1.2 and not pass_by: s += 30.0        # повз — так, крізь — ні; коли йде саме до нього, спиниться й понюхає
		if q.distance_to(global_position) < 2.5: s += 12.0
		if _last_q.distance_to(q) < 0.5: s += 4.0
		if away:
			s -= q.distance_to(pp) * 0.4
			# Після обнюхування не намагатися протиснутись між шафою і гравцем.
			var player_at: Vector3 = Game.player.global_position
			if _near_path(path, player_at) < minf(1.45, _flat(player_at) - 0.05): s += 60.0
		elif not chase and beat.any(func(v): return v.distance_to(q) < 1.0): s -= 2.5
		if s < bs:
			bs = s
			best = q
			bp = path
	if pass_by: _next_pass = _clock + randf_range(9.0, 16.0)
	_last_q = global_position
	_path_to(best)
	if randf() < 0.5: Sfx.at("taper_scratch", global_position + Vector3(0, 0.5, 0), muffled(0.0), 1.0, 30.0)

func start_hunt() -> void:
	if state in ["lurk", "stalk", "hold", "frozen"]: _roam()

func stalk(to: Vector3) -> void:
	# Тихо зійти з місця й підкрастися туди, де його ще не видно.
	_set_state("stalk")
	_path_to(to)

func glimpse(from: Vector3, to: Vector3) -> void:
	# Промайнув у прорізі. from — там, де його не видно (або де він уже є).
	if global_position.distance_to(from) > 0.6: place(from)
	_set_state("glimpse")
	_path_to(to)
	Sfx.at("taper_scratch", global_position + Vector3(0, 0.5, 0), muffled(4.0), 1.15, 35.0)
	seen_first.emit()

func place(at: Vector3) -> void:
	global_position = at + Vector3(0, 0.03, 0)
	velocity = Vector3.ZERO
	_vis_y = global_position.y
	reset_physics_interpolation()

func leave() -> void:
	# Добіг до порога й далі не йде.
	if state in ["dead", "calm", "frozen"]: return
	chase = false
	_set_state("leave")
	if door != Vector3.INF: _path_to(door)
	if _since_yell > 3.0: Sfx.at("taper_scream", head(), 2.0, 0.85, 60.0)

func seen_from(eye: Vector3, at: Vector3) -> bool:
	return _clear(eye, at + Vector3(0, 0.75, 0)) or _clear(eye, at + Vector3(0, 0.2, 0))

func _can_reach(p: Node3D) -> bool:
	# Крізь стіну не дістати.
	return _clear(global_position + Vector3(0, 0.7, 0), p.global_position + Vector3(0, 0.9, 0))

# ================= напад =================
func _exposed(p: Player) -> bool:
	if p.crouching: return global_position.distance_to(p.global_position) < 1.2 or _clock - _glass_t < 0.85
	# Поки лунає наступний рип дроту, замах ще не закінчився.
	if loud_hunt and last_sound == "рипіння дроту": return _clock - _mine_t < 1.3 or p.velocity.length() > 0.55
	return p.velocity.length() > 0.55 or _clock - _mine_t < (1.55 if last_sound == "біг" else 1.0)

func _attack() -> void:
	_set_state("attack")
	_swing += 1
	var my := _swing
	_atk_cd = 1.5
	attacks += 1
	_path = PackedVector3Array()
	_once("attack", 1.35, 0.74, 0.08)
	Sfx.at("taper_attack", head(), 3.0, 1.0, 40.0)
	# замах, стрибок, удар: хто встиг відскочити далі двох метрів — урятувався
	var p = Game.player
	var sprint: bool = p.get_meta("sprinting", false)
	if _clock - _mine_t > 1.0: last_sound = "біг" if sprint else "кроки"
	var u := 0.0
	while u < 0.3:      # рахуємо ігровий час: на паузі замах стоїть, під Невпаддю сповільнюється разом зі світом
		await get_tree().physics_frame
		if not is_inside_tree() or state != "attack" or my != _swing: return
		if get_tree().paused: continue
		var d := get_physics_process_delta_time()
		u += d
		var to: Vector3 = p.global_position - global_position
		to.y = 0.0
		if to.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-d * 15.0))
		if u > 0.1 and to.length() > 1.05: velocity += to.normalized() * 90.0 * d
	if p and not p.dead and p.nook == null and global_position.distance_to(p.global_position) < 2.1 and _exposed(p) and _can_reach(p):
		if _recognize(): return
		_atk_cd = 3.0 if loud_hunt else 4.5
		_since_contact = 0.0
		# Низько пригнувся — пазурі лише зачепили плече.
		var damage := 50.0 if loud_hunt else (29.0 if chase else (40.0 if sprint else 30.0))
		p.damage(10.0 if p.crouching else damage, global_position, "taper")
		p.velocity += (p.global_position - global_position).normalized() * 4.0
		attacked.emit()
	await get_tree().create_timer(0.38, false).timeout
	if is_inside_tree() and state == "attack" and my == _swing:
		if loud_hunt and not chase and intercept != Vector3.INF:
			Sfx.at("taper_scratch", head(), muffled(4.0), 0.9, 35.0)
			flank(_atk_cd + 0.2)
		else: _flee()

func flank(secs: float) -> void:
	_set_state("flank")
	_path_to(intercept)
	_wait = secs

func _flee() -> void:
	_set_state("flee")
	_deaf = 1.5
	susp = 0.0
	_sniff_cd = 7.0
	var p = Game.player
	var best: Vector3 = global_position
	var bs := -INF
	for q in points:
		var s: float = q.distance_to(p.global_position) + randf() * 4.0
		if seen_from(p.eye_pos(), q): s -= 6.0
		var way := NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, q, true)
		if way.size() < 2: continue
		if (way[1] - global_position).normalized().dot((p.global_position - global_position).normalized()) > 0.3: s -= 14.0      # не через листоношу
		if s > bs:
			bs = s
			best = q
	_path_to(best)

func take_hit(dmg: float, pos: Vector3, _dir: Vector3, _who: Node) -> bool:
	if state in ["dead"]: return false
	if dmg < 2.0:
		_on_noise(pos, 30.0, null)
		return false
	if state in ["scarf", "piano"]:
		_set_state("listen")
		_on_noise(Game.player.global_position, 90.0, Game.player)
	if state == "calm":
		# Стріляти в того, хто грає… можна. Але гра це запам'ятає.
		Game.solved_lullaby = false
	hp -= dmg
	if _scare <= 0.0: _hurt_acc += dmg
	if hp <= 0.0:
		_set_state("dead")
		_act = 0.0
		_anim("die", 1.0, 0.12)
		Sfx.at("taper_scream", head(), 3.0, 0.7, 45.0)
		collision_layer = 0
		_breath.stop()
		_run.stop()
		fell.emit()
		return true
	if (_hurt_acc > 145.0 + 45.0 * _repels and _scare <= 0.0) or state == "calm":
		_hurt_acc = 0.0
		Sfx.at("taper_scream", head(), 4.0, 1.12, 45.0)
		_once("hit", 1.2, 0.35, 0.06)
		loud_hunt = true
		if intercept != Vector3.INF: _scare = maxf(3.5, 6.2 - _repels * 1.1)
		_repels += 1
		_known = null
		_block = null
		_flee()
	return false

func hesitate(secs: float) -> void:
	if state in ["scarf", "piano"]: return
	# Почув знайомі ноти в правильному порядку: завмирає на пів кроку.
	if state in ["dead", "calm", "frozen", "leave", "flee"]: return
	_swing += 1
	_known = null
	_set_state("listen")
	_path = PackedVector3Array()
	_wait = secs
	_deaf = secs * 0.6
	susp = 0.0
	_heard = piano
	_heard_t = _clock

func _sensitivity() -> float:
	return 0.8 if Game.scarf == "given" else 1.0

func _face(target: Vector3, d: float) -> void:
	var to := target - global_position
	if Vector2(to.x, to.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-d * 9.0))

func _recognize() -> bool:
	if Game.scarf != "have" or scarf_tried: return false
	scarf_tried = true
	_known = null
	_atk_cd = 0.0
	_deaf = 0.0
	susp = 0.0
	velocity = Vector3.ZERO
	_speed = 0.0
	var to: Vector3 = Game.player.global_position - global_position
	to.y = 0.0
	if to.length() > 1.0: move_and_collide(to - to.normalized())
	_set_state("scarf")
	var reach: float = model.length("attack") if model.has_method("length") else 1.0
	_once("attack", reach / 2.2, 2.2, 0.35)
	_sniff_sound = Sfx.attach("taper_sniff_long", self, 0.0, false, 15.0)
	if _sniff_sound.stream: _sniff_sound.play()
	scarf_found.emit()
	return true

func _take_scarf() -> void:
	Game.scarf = "given"
	_wear_scarf()
	Sfx.at("taper_soft", head(), 0.0, 1.0, 18.0)
	_set_state("piano")
	_peace_until = _clock + 25.0
	_scarf_notes = 3
	_note_t = 0.45
	_path_to(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, piano + Vector3(-0.75, 0.0, 0.85)))
	scarf_taken.emit()

func _wear_scarf() -> void:
	var mount: Node3D
	if model.get("skel"):
		var jaw := BoneAttachment3D.new()
		model.skel.add_child(jaw)
		jaw.bone_name = "Head"
		mount = jaw
	else:
		mount = Node3D.new()
		model.add_child(mount)
		mount.position = Vector3(0, 0.62, -0.35)
	var cloth: Node3D
	const PROPS := "res://world/geo/house_props.glb"
	if ResourceLoader.exists(PROPS):
		var props: Node3D = load(PROPS).instantiate()
		cloth = props.find_child("scarf", true, false)
		if cloth: cloth.get_parent().remove_child(cloth)
		props.free()
	if not cloth:
		var strip := MeshInstance3D.new()
		var wool := StandardMaterial3D.new()
		wool.albedo_color = Color(0.56, 0.55, 0.53)
		wool.roughness = 1.0
		var box := BoxMesh.new()
		box.size = Vector3(0.15, 0.38, 0.028)
		strip.mesh = box
		strip.material_override = wool
		cloth = strip
		cloth.position = Vector3(0.03, -0.15, 0.145)
		cloth.rotation.z = 0.18
	else:
		# Початок моделі на гаку, обидва кінці вже звисають донизу.
		cloth.scale *= 0.48
		cloth.position = Vector3(0.03, 0.04, 0.145)
	cloth.name = "scarf"
	mount.add_child(cloth)
	if not cloth is MeshInstance3D or cloth.material_override == null: preload("res://world/materials.gd").apply(cloth)

func calm_down() -> void:
	if state == "dead": return
	_scare = 0.0
	chase = false
	_set_state("calm")
	Sfx.at("taper_calm", head(), 3.0, 1.0, 40.0)
	# біля басових клавіш: не заступає ані табурета з ключем, ані сходів
	_path_to(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, piano + Vector3(-0.75, 0.0, 0.85)))

# ================= звук =================
func _play_piano(d: float) -> void:
	# Самі перші ноти, наче забув, як далі. Інколи — всією лапою по низах.
	_note_t -= d
	if _note_t > 0.0: return
	if _motif.is_empty():
		_motif = [["e"], ["e", "g"], ["e", "g", "a"], ["low"]].pick_random().duplicate()
	var n: String = _motif.pop_front()
	Sfx.at("piano_" + n, piano, -1.0 if n != "low" else -3.0, 1.0, 45.0)
	_note_t = randf_range(0.55, 0.8) if not _motif.is_empty() else randf_range(3.2, 5.5)

func _audio(d: float) -> void:
	if state in ["dead", "frozen"]:
		if _breath.volume_db > -59.0: _breath.volume_db = -60.0
		if _run.volume_db > -59.0: _run.volume_db = -60.0
		return
	_scr -= d
	if _scr <= 0.0:
		_scr = {"stalk": randf_range(0.9, 1.8), "hold": randf_range(2.0, 3.0), "roam": randf_range(2.0, 4.5), "search": randf_range(1.2, 2.6)}.get(state, randf_range(3.0, 6.0))
		if state in ["roam", "listen", "go", "stalk", "hold", "search"]: Sfx.at("taper_scratch", global_position + Vector3(0, 0.4, 0), muffled(-1.0 if state == "stalk" else -4.0), 1.0, 28.0)
	_run.volume_db = linear_to_db(clampf((_speed - 2.0) / 4.0, 0.001, 1.0))
	_step += _speed * d
	if _step > (0.62 if _speed < 1.8 else 1.15):
		_step = 0.0
		Sfx.at("step_heavy", global_position, -14.0 + minf(_speed, 7.0) * 1.3, 1.25 if _speed < 1.8 else 1.1, 24.0)
	_occ -= d
	if _occ <= 0.0:
		_occ = 0.2
		var cam := get_viewport().get_camera_3d()
		if cam: _blocked = not _clear(head(), cam.global_position)
		for s in [_breath, _run]: s.attenuation_filter_cutoff_hz = 900.0 if _blocked else 9000.0
	var br := -9.0 if _blocked else -1.0
	match state:
		"lurk": br -= 5.0
		"sniff": br += 5.0
		"nose": br += 7.0
		"search": br += 2.0
		"hold": br += 4.0
		"calm": br -= 8.0
	_breath.volume_db = move_toward(_breath.volume_db, muffled(br), d * (40.0 if _breath.volume_db < -20.0 else 12.0))
	_breath.pitch_scale = lerpf(_breath.pitch_scale, 1.25 if state in ["charge", "go"] else (0.92 if state == "sniff" else 1.0), 1.0 - exp(-d * 2.0))
