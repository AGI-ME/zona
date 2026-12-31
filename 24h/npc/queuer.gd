extends Zabroda

const EAST := -PI * 0.5
var phase := randf_range(0, TAU)
var turn := -1.0
var watch := 0.0
var door: Vector3
var shuffle := randf_range(4, 12)
var route: Array[Vector3] = []
var seated := false
var other := false
var switched := false
var doze := randf_range(5.0, 6.0)
var nap := doze
var rising := 0.0

func _ready() -> void:
	super()
	state = "queue"
	sight = 8.0
	rotation.y = 0.0 if seated or other else EAST
	_moan = randf_range(5, 29)
	if seated:
		# Той самий скелет, але в бібліотеці звіра сидіння немає.
		var lib := AnimationLibrary.new()
		lib.add_animation("sit", HumanModel.lib().get_animation("sit_knees"))
		model.ap.add_animation_library("bench", lib)
		model.ap.play("bench/sit")
		model.ap.advance(0)
		_anim = "sit"
		model.current = "sit"
		# Капсула над лавою, щоб тихий прохід перед колінами лишився вільним.
		var body := get_child(0) as CollisionShape3D
		body.shape.height = 1.05
		body.position = Vector3(0, 1.03, 0.35)

func _doze(d: float) -> void:
	nap -= d
	if nap <= -1.5:
		doze = randf_range(5.0, 6.0)
		nap = doze
		Sfx.at("taper_calm", global_position + Vector3.UP, -6, 0.62, 12)
	if nap <= 0.65 and nap + d > 0.65:
		Sfx.at("taper_calm", global_position + Vector3.UP, -2, 0.9, 12)
		Sfx.at("step_wood", global_position, 1, 0.66, 12)
	var nod := smoothstep(0.0, 0.65, nap) * (1.0 - smoothstep(doze - 0.7, doze, nap))
	model.mod.lean = nod * 0.32
	model.look(global_position + Vector3(sin(nap * 3.6) * (1.0 - nod), 1.25 - nod * 2.0, -1), 1)
	var p = Game.player
	if not p or p.dead: return
	var dist := global_position.distance_to(p.global_position)
	if dist < 2.15 and (nap <= 0 or not p.crouching) and _sees_player(): attack()

func _stand() -> void:
	if not seated: return
	seated = false
	var body := get_child(0) as CollisionShape3D
	body.position = Vector3.UP * 0.9
	body.shape.height = 1.8
	model.mod.lean = 0
	model.look(door, 0)
	_play("idle")

func join_line(at: Vector3, entrance: Vector3) -> void:
	switched = true
	target = at
	Sfx.at("post_shuffle", global_position)
	if other:
		other = false
		if entrance.is_finite():
			glance(entrance)
			watch = 0.85
	else:
		_stand()
		rising = 0.45

func stop_glance() -> void:
	turn = -1.0
	model.look(door, 0)

func lift_end() -> void:
	# Горище знає висоту землі, а в залі над нею ще плитка.
	global_position.y = get_parent().attic.global_position.y
	super()
	get_parent().fallen.append(self)

func glance(at: Vector3) -> void:
	door = at
	turn = 0.0
	watch = randf_range(1.6, 2.4)
	Sfx.at("cloth", global_position + Vector3.UP)
	Sfx.at("post_neck" if Sfx.has("post_neck") else "metal_groan", global_position + Vector3.UP * 1.6, -3, 1.25)

func watching() -> bool:
	return state == "queue" and turn >= 0.65

func investigate(at: Vector3, via: Array) -> void:
	_leave()
	state = "seek"
	route.assign(via)
	route.append(at)
	target = route.pop_front()
	_seek_max = 18.0
	_t = 0.0
	Sfx.at("zabroda_alert", global_position + Vector3.UP, -3)

func attack() -> void:
	if state in ["dead", "lifted"]: return
	_leave()
	state = "chase"
	_seen = Game.player.global_position
	_lost = 0.0
	_lured = 0.0
	Sfx.at("zabroda_alert", global_position + Vector3.UP)

func _leave() -> void:
	_stand()
	route.clear()
	turn = -1.0
	model.rotation.z = 0.0
	model.look(door, 0)
	_moan = randf_range(3, 7)

func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
	if state != "queue":
		if who is Lid or (who == Game.player and loud >= 40): route.clear()
		elif not route.is_empty(): return
		super(pos, loud, who)
		return
	if who is Lid:
		if global_position.distance_to(pos) > loud: return
	elif who == Game.player:
		# Кроки з вулиці та стрілянина на автобазі не будять зал.
		if loud < 6.0 or loud >= 40.0: return
		if global_position.distance_to(pos) > (9.0 if loud >= 12 else 4.0): return
		if not get_parent().inside(pos) and not _can_reach(who): return
	else: return
	_leave()
	super(pos, loud, who)

func _avoid(dir: Vector3) -> Vector3:
	# До вузького прорізу йдемо точно за мітками: звичайне обминання відвертає від одвірка.
	if not route.is_empty() and state == "seek": return dir
	return super(dir)

func _physics_process(d: float) -> void:
	if state != "queue":
		if state != "seek": route.clear()
		elif not route.is_empty() and global_position.distance_to(target) < 0.73:
			target = route.pop_front()
		super(d)
		return
	if seated:
		_doze(d)
		return
	if rising > 0:
		rising -= d
		return
	phase += d
	_moan -= d
	shuffle -= d
	if _moan < 0:
		_moan = randf_range(20, 40)
		Sfx.at("zabroda_moan", global_position + Vector3.UP, -14, 0.9, 13)
	if shuffle < 0:
		shuffle = randf_range(8, 16)
		_play("walk", 0.65)
		_t = 0.45
	_t -= d
	var step := target - global_position
	step.y = 0
	if step.length() > 0.025:
		velocity = step.limit_length(SEEK * d) / d
		move_and_slide()
		_play("walk")
	elif _t <= 0:
		velocity = Vector3.ZERO
		_play("idle")
	model.rotation.z = 0.023 * sin(phase * 1.7)
	var facing := 0.0 if other else EAST
	if step.length() > 0.025: facing = atan2(-step.x, -step.z)
	var yaw := facing + sin(phase) * 0.04
	if turn >= 0:
		turn += d
		var to := door - global_position
		if turn > 0.15: model.look(door + Vector3.UP, 1.0)
		yaw = lerp_angle(facing, atan2(-to.x, -to.z), smoothstep(0.35, 0.65, turn))
		if turn > watch + 0.65:
			turn = -1
			model.look(door, 0)
	rotation.y = rotate_toward(rotation.y, yaw, 9.0 * d)
	var p = Game.player
	if not p or p.dead: return
	var diff: Vector3 = p.global_position - global_position
	# У черзі дивляться у віконце. Збоку навприсядки можна проскочити.
	var ahead := diff.normalized().dot(Vector3.FORWARD if other else Vector3.RIGHT)
	if watching() or (turn < 0 and (diff.length() < 0.9 or ahead > (0.975 if p.crouching else 0.87))):
		if not get_parent().covered(p.global_position) and _sees_player(): attack()
