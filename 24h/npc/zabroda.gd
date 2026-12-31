class_name Zabroda extends CharacterBody3D
# Заброда: заблукав у тумані й ходить досі. Іде на звук, поночі й удень однаково сліпий до пасток.
var model: Node3D
var hp := 150.0
var last_zone := "body"
var state := "wander"       # idle, wander, seek, chase, attack, lifted, dead
var target := Vector3.ZERO
var home := Vector3.ZERO
var hear := 1.0
var sight := 12.0
var _t := 0.0
var _moan := 2.0
var _atk := 0.0
var _windup := 0.0
var _stagger := 0.0
var _crack_f := -1
var _stuck := 0.0
var _side := 0.0
var _anim := ""
var _corpse_t := 0.0
var _fall := {}
var _lost := 0.0            # скільки вже не бачить здобичі
var _lured := 0.0           # щойно пішов на дзвін: здобич помічає лише впритул
var _seek_max := 20.0
var _jam := 0.0
const SEEK := 1.9           # хода на дзвін: рівна, щоб її можна було вирахувати
const CHASE := 3.3
var claw := 22.0
var wade := 1.0             # у воді вгрузає: від мертвих болотом можна відірватися
signal lifted_up
signal killed

func _ready() -> void:
	add_to_group("npc")
	add_to_group("liftable")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	model = Spawn.beast("zabroda")
	add_child(model)
	Spawn.smooth(self, model)
	home = global_position
	target = home
	Game.noise.connect(_on_noise)
	_play("idle")

func _play(n: String, sp := 1.0) -> void:
	if _anim == n: return
	_anim = n
	model.play(n, sp)

func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
	if state in ["dead", "lifted"] or who == self: return
	if who and who.is_in_group("npc"): return
	var far := global_position.distance_to(pos)
	if far > loud * hear: return
	var bell := who is Lid
	if state == "chase":
		var p = Game.player
		if bell:
			# Дзвін перебиває погоню, якщо листоноша не під самими руками.
			if p and global_position.distance_to(p.global_position) < 3.5: return
		else:
			if who == p and _lost > 0.0: _seen = pos     # почув кроки — знає, де шукати
			return
	elif _lured > 0.0 and not bell and loud < 40.0: return
	if state != "seek":
		Sfx.at("zabroda_alert", global_position + Vector3(0, 1.6, 0), 0.0, 1.0, 45.0)
	state = "seek"
	target = pos
	_t = 0.0
	_seek_max = far / SEEK + 6.0
	if bell: _lured = 6.0

func _sees_player() -> bool:
	var p = Game.player
	if p == null or p.dead or p.lifted: return false
	var d: float = global_position.distance_to(p.global_position)
	var far := sight if not p.crouching else sight * 0.5
	if state != "chase" and d >= 6.0: far *= Game.sight_mul()
	if _lured > 0.0: far = minf(far, 3.5)
	if d > far: return false
	# За спиною не бачить: туди можна зайти навшпиньки.
	if state != "chase" and d > 2.5 and (-global_basis.z).dot((p.global_position - global_position) / d) < -0.15: return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.6, 0), p.global_position + Vector3(0, 1.1, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

var _seen := Vector3.ZERO
var _run_t := 0.0

func _physics_process(d: float) -> void:
	_t += d
	_atk -= d
	_lured -= d
	if state == "lifted": return
	if state == "dead":
		Fx.fall(self, _fall, d)
		return
	if _windup > 0.0:
		_windup = maxf(0.0, _windup - d)
		if _windup == 0.0: _swing()
	if _stagger > 0.0:
		rotation.y += minf(d, _stagger) * 3.5
		_stagger = maxf(0.0, _stagger - d)
	_moan -= d
	if _moan <= 0.0:
		_moan = randf_range(4.0, 9.0)
		Sfx.at("zabroda_moan", global_position + Vector3(0, 1.6, 0), -2.0, 1.0, 45.0)
	var p = Game.player
	var want := Vector3.ZERO
	var sp := 0.0
	if state != "chase" and _sees_player():
		if state != "attack": Sfx.at("zabroda_alert", global_position + Vector3(0, 1.6, 0), 2.0, 1.0, 45.0)
		state = "chase"
		_seen = p.global_position
		_lost = 0.0
	match state:
		"idle":
			if _t > 5.0:
				state = "wander"
				_t = 0.0
				target = _stroll()
		"wander":
			want = target - global_position
			sp = 0.75
			if want.length() < 0.8 or _t > 12.0:
				state = "idle"
				_t = 0.0
		"seek":
			want = target - global_position
			sp = SEEK
			if want.length() < 0.7 or _t > _seek_max:
				state = "idle"
				_lured = minf(_lured, 1.5)
				_t = 0.0
		"chase":
			if _sees_player():
				_lost = 0.0
				_seen = p.global_position
			else: _lost += d
			want = _seen - global_position
			sp = CHASE * (wade if global_position.y < -0.12 else 1.0)
			if wade < 1.0 and not p.slow_on:
				if want.length() < 4.0: sp *= 1.65
				# Після першого ривка мертві вгрузають у мул. Від них можна відірватись.
				if _lost == 0.0 and p.velocity.dot(want.normalized()) > 1.5:
					_run_t += d          # лічимо саму втечу, а не час від виринання
					sp = (6.4 if _run_t < 2.0 else 2.2) * wade
			if p.dead or p.lifted:
				state = "idle"
				_t = 0.0
			elif _lost > 2.5 or (_lost > 0.3 and want.length() < 0.9):
				# Загубив з очей: доходить туди, де бачив востаннє, постоїть і забуде.
				state = "seek"
				target = _seen
				_t = 0.0
				_seek_max = want.length() / SEEK + 1.0
			elif want.length() < 1.55 and _atk <= 0.0 and _can_reach(p):
				_atk = 1.35
				_anim = ""
				_play("attack")
				Sfx.at("zabroda_attack", global_position + Vector3(0, 1.5, 0), 1.0, 1.0, 40.0)
				_windup = 0.42
	want.y = 0.0
	var v := Vector3.ZERO
	if want.length() > 0.3 and (_atk < 0.6 or (wade < 1.0 and _windup > 0.0)):
		var dir := want.normalized()
		dir = _avoid(dir)
		v = dir * sp
		var yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-d * 5.0))
	velocity.x = lerpf(velocity.x, v.x, 1.0 - exp(-d * 6.0))
	velocity.z = lerpf(velocity.z, v.z, 1.0 - exp(-d * 6.0))
	velocity.y = -0.5 if is_on_floor() else velocity.y - 14.0 * d
	var before := global_position
	Step.up(self, velocity * d, 0.58 if global_position.y < -0.12 else 0.4)
	move_and_slide()
	if v.length() > 0.5 and global_position.distance_to(before) < v.length() * d * 0.3:
		_stuck += d
		_jam += d
		if _jam > 2.0: _hop(want.normalized())
		if _stuck > 0.4:
			_side = randf_range(-1.3, 1.3)
			_stuck = -0.6
	else:
		_stuck = move_toward(_stuck, 0.0, d)
		_jam = move_toward(_jam, 0.0, d * 0.4)
	if absf(_side) > 0.0: _side = move_toward(_side, 0.0, d * 0.8)
	var hs := Vector2(velocity.x, velocity.z).length()
	if _atk > 0.6: pass
	elif hs > 2.0: _play("run")
	elif hs > 0.2: _play("walk")
	else: _play("idle")
	if state == "chase" and p: model.look(p.eye_pos(), 0.8)
	if hs > 0.3:
		_corpse_t += hs * d
		if _corpse_t > 1.2:
			_corpse_t = 0.0
			Sfx.at("step_mud", global_position, -3.0, 0.8, 30.0)     # важка хода: чути, звідки йде

func _stroll() -> Vector3:
	# Удома ходить битими стежками; у пастку його заводить лише чужий звук.
	for i in 10:
		var to := home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		var safe := true
		for a in get_tree().get_nodes_in_group("attics"):
			if not a.visible: continue
			var c := Geometry3D.get_closest_point_to_segment(a.global_position, global_position, to)
			if a.gap(c) < 0.6: safe = false
		if safe: return to
	return global_position

func _hop(dir: Vector3) -> void:
	# Човен, корч, край настилу: перелазить, якщо за перешкодою є місце.
	_jam = 0.0
	var t := global_transform
	for f in [0.9, 1.4]:
		for h in [0.7, 1.1]:
			var o: Vector3 = dir * f + Vector3(0, h, 0)
			if test_move(t, Vector3(0, h, 0)) or test_move(t.translated(o), Vector3(0, 0.01, 0)): continue
			global_position += o
			velocity = Vector3.ZERO
			return

func _avoid(dir: Vector3) -> Vector3:
	if absf(_side) > 0.05: dir = dir.rotated(Vector3.UP, _side)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.7, 0), global_position + Vector3(0, 0.7, 0) + dir * 1.6, 1)
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return dir
	for a in [0.6, -0.6, 1.1, -1.1, 1.6, -1.6]:
		var d2 := dir.rotated(Vector3.UP, a)
		q.to = q.from + d2 * 1.8
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return d2
	return dir

func _can_reach(p: Node3D) -> bool:
	# Крізь стіну не дістати.
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.3, 0), p.global_position + Vector3(0, 0.9, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _swing() -> void:
	if state != "chase": return
	var p = Game.player
	if p and not p.dead and global_position.distance_to(p.global_position) < 2.0 and _can_reach(p):
		p.damage(claw, global_position, "claw")

func take_hit(dmg: float, pos: Vector3, dir: Vector3, who: Node) -> bool:
	if state in ["dead", "lifted"]: return false
	if dmg < 2.0:
		_on_noise(pos, 99.0, null)
		return false
	var focus: bool = who == Game.player and Game.player.slow_on
	last_zone = "head" if pos.y > global_position.y + (1.37 if focus else 1.5) else "body"
	if last_zone == "head": dmg *= 2.4
	elif focus and pos.y > global_position.y + 0.65: dmg *= 1.5
	hp -= dmg
	velocity += dir * clampf(dmg * 0.03, 0.4, 3.0)
	_jerk(pos, dir, dmg)
	if last_zone == "head" and Engine.get_physics_frames() != _crack_f:
		_crack_f = Engine.get_physics_frames()
		Fx.crack(pos, dir, false)
	if hp <= 0.0:
		die(dir, Fx.shove(who, pos))
		return true
	# Дріб перериває замах один раз за постріл. Під Невпаддю ще й розвертає.
	if _windup > 0.0 or (focus and _stagger <= 0.0) or (_atk < 0.3 and dmg > 20.0):
		_windup = 0.0
		_atk = 1.55 if focus else 0.95
		if focus: _stagger = 0.8
		_anim = ""
		_play("hit")
	if who == Game.player:
		state = "chase"
		_lured = 0.0
		_lost = 0.0
		_seen = who.global_position
	return false

func _jerk(pos: Vector3, dir: Vector3, dmg: float) -> void:
	# Тулуб смикається туди, куди б'є; дробини складаються в один сильний поштовх.
	if model.get("mod") == null: return
	var back := -1.0 if dir.dot(-global_basis.z) < 0.0 else 1.0
	var side := clampf((pos - global_position).dot(global_basis.x) * 5.0, -1.0, 1.0)
	var k := clampf(dmg * 0.012, 0.08, 0.5)
	model.mod.flinch = (model.mod.flinch + Vector3(back, side * 0.8, -side * 0.5) * k).limit_length(0.85)

func die(dir := Vector3.ZERO, push := 0.0) -> void:
	state = "dead"
	velocity = Vector3.ZERO
	_fall = Fx.fall_from(self, dir, push)
	Sfx.at("zabroda_die", global_position + Vector3(0, 1.4, 0), 2.0, 1.0, 45.0)
	_anim = ""
	# Підламуються коліна. Рух починаємо з миті падіння, без стояння на початку.
	_play("die", 1.5)
	model.ap.seek(1.38, false)
	collision_layer = 0
	collision_mask = 1
	remove_from_group("liftable")
	killed.emit()

# ---------- Горище ----------
func lift_begin(_a: Node) -> void:
	state = "lifted"
	velocity = Vector3.ZERO
	collision_layer = 0
	_anim = ""
	_play("fly")
	Sfx.at("zabroda_scream_up", global_position + Vector3(0, 1.4, 0), 4.0, 1.0, 80.0)
	lifted_up.emit()

func lift_spin(r: Vector3) -> void:
	model.rotation += r * 0.6

func lift_slam() -> void:
	hp = 0.0
	model.rotation.x = PI * 0.5
	model.rotation.z = 0.0

func lift_end() -> void:
	model.rotation = Vector3(0, model.rotation.y, 0)
	state = "dead"
	remove_from_group("liftable")
	_anim = ""
	_play("die", 3.0)
	_fall = Fx.fall_from(self, Vector3.ZERO, 0.0)
	killed.emit()
