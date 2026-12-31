extends Node3D

const ORIGIN := Vector3(28, 0, -12)
const R := 4.4
const TASK := "Можна подати струм: підстанція ліворуч від дороги"
const FX := "res://moments/power_fx.gd"
const LINES := [
	"Орись, а на підстанції іскрить.",
	"То дай нам світла. Тільки ступай дрібно.",
	"Він і лежачи танцює.",
	"Ох! Навприсядки треба.",
	"Є струм. Видно?",
	"Бачу. В мене аж сіни засвітились."
]
var wire: Vector3
var outside: Vector3
var lever: Interactable
var loot: Interactable
var guard: Zabroda
var corpse: Zabroda
var fx: Node3D
var elapsed := 0.0
var grace := 0.0
var _air := false
var _exposed := {}
var _arc_in := 1.0
var _tick_in := 0.0
var _previous := ""
var _hit := false

func point(key: String, offset: Vector3) -> Vector3:
	var marker: Node3D = Game.world.marker_node("sub", key)
	if marker: return marker.global_position
	var at := ORIGIN + offset
	at.y += Game.world.ground(at.x, at.z)
	return at

func _ready() -> void:
	process_physics_priority = 1
	wire = point("wire", Vector3(0.6, 0.03, -0.3))
	outside = point("outside", Vector3(0, 0, 8))
	lever = Interactable.new()
	add_child(lever)
	lever.global_position = point("lever", Vector3(3.4, 1.3, -4.05))
	lever.prompt = "подати струм (тримай)"
	lever.once = false
	lever.enabled = not Game.power
	loot = Interactable.make(self, point("loot", Vector3(-1.5, 0.1, -4.2)), "взяти 6 набоїв до рушниці й йод", _loot)
	corpse = Zabroda.new()
	corpse.position = point("dead", Vector3(-1, 0, 0.9))
	add_child(corpse)
	corpse.hp = 0
	corpse.collision_layer = 0
	corpse.lift_end()
	corpse.model.ap.seek(corpse.model.ap.current_animation_length, true)
	if Game.power: return
	for i in LINES.size():
		var id := "sub_%d" % (i + 1)
		var radio := i in [1, 5]
		if not Voice.has(id):
			Voice.lines[id] = {"id": id, "who": "Орися" if radio else "Сорока", "text": LINES[i], "fx": "radio" if radio else ""}
	guard = Zabroda.new()
	guard.position = point("stand", Vector3(4.6, 0.05, -1.8))
	guard.state = "idle"
	guard.sight = 8
	guard._t = -600
	add_child(guard)
	if ResourceLoader.exists(FX):
		fx = load(FX).new()
		add_child(fx)
		if fx.has_method("field"): fx.field(wire, R)

func _loot() -> void:
	Game.player.res.shotgun += 6
	Game.player.iodine += 1
	Sfx.ui("pickup", -4)

func distance(p: Vector3) -> float:
	return Vector2(p.x - wire.x, p.z - wire.z).length()

func tick(p: Vector3) -> void:
	var near := distance(p) < 24 and not Game.power
	if near and Game.objective_text != TASK:
		_previous = Game.objective_text
		Game.objective(TASK)
	elif not near and Game.objective_text == TASK:
		Game.objective(_previous)
	if Game.power:
		if elapsed >= 1.6: Game.main._talk(2, "on", ["sub_5", "sub_6"])
	elif near:
		if _hit: Game.main._talk(2, "shock", ["sub_4"])
		elif distance(p) < 7: Game.main._talk(2, "gate", ["sub_3"])
		else: Game.main._talk(2, "sub", ["sub_1", "sub_2"])

func _physics_process(d: float) -> void:
	if Game.power or get_parent().is_queued_for_deletion(): return
	var p: Player = Game.player
	_arc_in -= d
	if _arc_in <= 0:
		_arc_in = randf_range(2, 5)
		_arc(wire, wire + Vector3(-0.5, 1.25, 0.2))
		Sfx.at("pow_arc" if Sfx.has("pow_arc") else "ricochet", wire, 6, 1.2, 55)
		if randf() < 0.55:
			_arc(wire, corpse.global_position + Vector3.UP * 0.15)
			var tw := create_tween()
			tw.tween_property(corpse, "rotation:x", 0.11, 0.045)
			tw.tween_property(corpse, "rotation:x", 0.0, 0.12)
	_zombies(d)
	if p.dead or p.lifted or not p.control:
		elapsed = 0
		_air = false
		return
	grace = maxf(0, grace - d)
	var gap := distance(p.global_position)
	if not p.is_on_floor():
		elapsed = 0
		if p.velocity.y < -1.5: _air = true
		return
	var landed := _air
	_air = false
	if gap <= R:
		var speed := Vector2(p.velocity.x, p.velocity.z).length() / lerpf(1.0, 0.82 / Player.SLOW, p.slow_amt)
		if grace <= 0 and (gap <= 1 or landed or (not p.crouching and speed > 1.6)):
			_strike(p, gap)
			return
		p.shake(0.1 + 0.1 * (1.0 - gap / R))
		_tick_in -= d
		if _tick_in <= 0:
			_tick_in = 0.05 + gap * 0.14
			Sfx.ui("pow_arc" if Sfx.has("pow_arc") else "geiger_tick", -23, 1.6)
	if p.shock_left > 0 or p._aim_target != lever or not (Input.is_physical_key_pressed(KEY_E) or p.get_meta("auto_use", false)):
		elapsed = 0
		lever.prompt = "подати струм (тримай)"
		return
	elapsed += d
	lever.prompt = "подати струм · %d%%" % mini(100, int(elapsed * 100 / 1.6))
	if elapsed + 0.00001 >= 1.6: _switch()

func _strike(p: Player, gap: float) -> void:
	grace = 1.15
	elapsed = 0
	_hit = true
	var dir := p.global_position - wire
	dir.y = 0
	p.shock_push = (dir.normalized() if dir.length() > 0.01 else Vector3.BACK) * (1.2 / 0.35)
	p.shock_left = 0.35
	_shock(p.global_position)
	p.shake(0.95)
	p.damage(45 if gap <= 1 else (24 if p.get_meta("sprinting", false) else 14), wire, "shock")

func _zombies(d: float) -> void:
	for z in get_tree().get_nodes_in_group("npc"):
		if not z is Zabroda: continue
		if z.state in ["dead", "lifted"] or distance(z.global_position) > R or not z.is_on_floor() or (z.state == "idle" and Vector2(z.velocity.x, z.velocity.z).length() < 0.3):
			_exposed.erase(z)
			continue
		_exposed[z] = _exposed.get(z, 0.0) + d
		if _exposed[z] < 0.5: continue
		_shock(z.global_position)
		z.hp = 0
		z._jerk(z.global_position, Vector3.UP, 60)
		z.die(wire.direction_to(z.global_position), 1.8)
		if fx and fx.has_method("burn"): fx.burn(z)

func _arc(a: Vector3, b: Vector3) -> void:
	if fx and fx.has_method("arc"): fx.arc(a, b)
	else:
		if a.distance_to(b) >= 2: Fx.tracer(a, b)
		else: Fx.impact(a, Vector3.UP, "metal")
		Fx._light(a + Vector3.UP * 0.6, Color(0.52, 0.78, 1), 8, 6, 0.13)

func _shock(at: Vector3) -> void:
	_arc(at + Vector3.UP * 0.1, wire)
	if fx and fx.has_method("shock"): fx.shock(at)
	else:
		Fx.impact(at, Vector3.UP, "metal")
		Fx.puff(at + Vector3.UP * 0.6, Color.GRAY)
	Sfx.at("pow_shock" if Sfx.has("pow_shock") else "attic_slam", at)

func _switch() -> void:
	lever.enabled = false
	elapsed = 1.6
	var at := lever.global_position
	Sfx.at("pow_lever" if Sfx.has("pow_lever") else "bolt_open", at, 3)
	Game.make_noise(at, 14, self)
	for pos in [at, wire]:
		if fx and fx.has_method("sparks"):
			if fx.get_method_argument_count("sparks") > 1: fx.sparks(pos, 24)
			else: fx.sparks(pos)
		else: Fx.impact(pos, Vector3.UP, "metal")
	if fx and fx.has_method("field_off"): fx.field_off()
	Fx.puff(wire, Color.GRAY, 1.5)
	Game.power = true
	create_tween().tween_interval(0.6).finished.connect(_light)

func _light() -> void:
	if not Game.power: return
	var lamps = Game.world.get("lamps")
	if lamps and lamps.has_method("set_power"): lamps.set_power(true, wire)
	if Sfx.has("pow_on"): Sfx.at("pow_on", wire, 4)
