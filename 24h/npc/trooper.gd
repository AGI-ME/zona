class_name Trooper extends CharacterBody3D
# Металіст: сидить і теревенить, лякається шурхоту, а в бою ховається, визирає, обходить, кричить своїм.
var id := "kompot"
var weapon := "rifle_auto"
var leader := false
var squad: Squad
var model: Node3D
var hp := 135.0
var last_zone := "body"
var _decoy := Vector3.ZERO
var _distracted := 0.0
var _blind := 0
var _limp := 0.0
var _arm := 0.0
var _ammo_taken := false
var _check_cover := 0.0
var _first := true
var _yield_to: Trooper
var _exposed_reload := false
var _rounds: Array[Dictionary] = []
var _fall := {}
var state := "chat"      # chat, wary, react, move, hide, cover, peek, flank, search, cower, dead, lifted
var calm_pose := "sit_talk"
var cutting := false
var porter := false
var patrol_lamp := false
var sentry := false
var _inspect := Vector3.ZERO
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _returning := false

const GUNS := {
	"rifle_auto": {"dmg": 8.0, "rate": 0.115, "burst": [3, 6], "mag": 30, "spread": 0.034, "snd": "shot_auto", "n": 1},
	"pistol": {"dmg": 11.0, "rate": 0.34, "burst": [2, 4], "mag": 8, "spread": 0.028, "snd": "shot_pistol", "n": 1},
	"shotgun": {"dmg": 6.0, "rate": 1.0, "burst": [1, 2], "mag": 6, "spread": 0.055, "snd": "shot_shotgun", "n": 7},
}
var mag := 30
var _path := PackedVector3Array()
var _pi := 0
var _goal := Vector3.ZERO
var _post := Vector3.INF
var _run := true
var _cover := -1
var _t := 0.0
var _wait := 0.0
var _burst := 0
var _shot_cd := 0.0
var _peeks := 0
var _aim := 0.0
var _aimw := 0.0
var _suppress := 0.0
var _crouch := false
var _stuck := 0.0
var _step := 0.0
var _flank_fire := 0.0
var _rear_warned_until := 0.0
var _after := "hide"
var _see_t := 0.0
var _sees := false
var _look_cd := 0.0
var _busy := 0.0
var _side := Vector3.ZERO
var _peek_home := Vector3.ZERO
var _wary_t := 0.0
var surrendered := false
var _cap: CapsuleShape3D
var _cs: CollisionShape3D
var _jam := 0
var patrol_at := 0.0
var _sweeping := false
var quiet := false         # визирає без стрільби: дивиться, показує рукою
var _stag := 0.0           # похитнувся від влучання
var _cloth_at := -1.0
var _lamp: MeshInstance3D

func _ready() -> void:
	if id in ["kardan", "borshch"]: hp = 175.0
	add_to_group("npc")
	add_to_group("liftable")
	collision_layer = 4
	collision_mask = 1 | 4
	floor_snap_length = 0.45
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.78
	cs.shape = cap
	cs.position.y = 0.89
	cs.name = "Cap"
	add_child(cs)
	_cap = cap
	_cs = cs
	model = Spawn.human(id)
	add_child(model)
	Spawn.smooth(self, model)
	model.give_weapon(weapon)
	mag = GUNS[weapon]["mag"]
	model.pose(calm_pose, 0.0)
	_dress()
	Game.noise.connect(_on_noise)
	_look_cd = randf() * 0.3

# ---------- щоб їх було видно в сутінках ----------
const LAMP := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
instance uniform float on = 1.0;
varying float f;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v = CAMERA_POSITION_WORLD - o;
	float d = length(v);
	f = smoothstep(-0.15, 0.75, dot(normalize(MODEL_MATRIX[2].xyz), v / max(d, 0.01))) * on;
	VERTEX *= 0.5 + clamp(d, 0.0, 30.0) * 0.040;
	VERTEX.z += 0.06;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float h = max(1.0 - r, 0.0);
	ALBEDO = vec3(1.0, 0.78, 0.48) * (smoothstep(0.24, 0.12, r) * 1.6 + h * h * h * 0.3) * f;
}"
static var _lamp_mat: ShaderMaterial
static var _lit := {}

func _dress() -> void:
	# Темний одяг на темному тлі губиться: трохи світліша тканина, теплий обідок по краю й налобний ліхтарик.
	if model.get("mesh") == null or model.get("skel") == null: return
	var mi: MeshInstance3D = model.mesh
	for s in mi.mesh.get_surface_count():
		var m := mi.get_surface_override_material(s) as StandardMaterial3D
		if m == null: continue
		if not _lit.has(m):
			var c: StandardMaterial3D = m.duplicate()
			var k: float = {"kardan": 1.12, "kompot": 1.12, "shplint": 1.55, "shtanhel": 1.15, "borshch": 0.92}.get(id, 1.1)
			c.albedo_color = Color(k, k * 0.95, k * 0.86)
			c.rim_enabled = true
			c.rim = 0.55
			c.rim_tint = 0.35
			c.emission_enabled = true
			c.emission_texture = m.albedo_texture
			c.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			c.emission = Color(1.0, 0.86, 0.68)
			c.emission_energy_multiplier = 0.1 if id != "shplint" else 0.17
			_lit[m] = c
		mi.set_surface_override_material(s, _lit[m])
	if _lamp_mat == null:
		_lamp_mat = ShaderMaterial.new()
		_lamp_mat.shader = Shader.new()
		_lamp_mat.shader.code = LAMP
	var at := BoneAttachment3D.new()
	at.bone_name = "Head"
	model.skel.add_child(at)
	_lamp = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	_lamp.mesh = q
	_lamp.material_override = _lamp_mat
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.position = Vector3(0, 0.15, 0.13)
	at.add_child(_lamp)
	_lamp.visible = not Game.night

# Обідок і підсвітка потрібні здалеку. Зблизька з ними людина світилася б, як привид.
var _rim_k := -1.0
var _rim_cd := 0.0
func _rim(d: float) -> void:
	_rim_cd -= d
	if _rim_cd > 0.0 or model.get("mesh") == null: return
	_rim_cd = 0.15
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var k := smoothstep(4.0, 15.0, c.global_position.distance_to(global_position))
	if absf(k - _rim_k) < 0.03: return
	_rim_k = k
	var e := 0.1 if id != "shplint" else 0.17
	for s in model.mesh.mesh.get_surface_count():
		var m := model.mesh.get_surface_override_material(s) as StandardMaterial3D
		if m == null or not m.rim_enabled: continue
		m.rim = lerpf(0.06, 0.36, k)
		m.emission_energy_multiplier = e * lerpf(0.2, 0.62, k)

func _lamp_out() -> void:
	# ліхтарик гасне разом із хазяїном: блимає двічі
	if _lamp == null or not _lamp.visible: return
	for k in [0.35, 0.0, 0.8, 0.15, 0.5, 0.0]:
		if not is_instance_valid(_lamp) or not is_inside_tree(): return
		_lamp.set_instance_shader_parameter("on", k)
		await get_tree().create_timer(randf_range(0.06, 0.22), false).timeout
	if is_instance_valid(_lamp): _lamp.visible = false

func busy() -> bool: return _busy > 0.0 or _stag > 0.0 or mag <= 2

func is_down() -> bool:
	return state in ["dead", "lifted"] or surrendered

func display_name() -> String:
	return {"kardan": "Кардан", "kompot": "Компот", "shplint": "Шплінт", "shtanhel": "Штангель", "borshch": "Борщ"}.get(id, id)

func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
	if is_down() or squad == null or Game.player.dead: return
	if who and (who == self or who.is_in_group("npc")): return
	var d := global_position.distance_to(pos)
	if who == Game.player and loud <= 18.0 and loud != 4.0: loud = squad.step_range(loud)
	# З дороги постріл глушать дощ і трансформатор: бій починається лише зблизька.
	if who == Game.player and Game.moment < 3: loud = minf(loud, 30.0)
	if d > loud: return
	if who == Game.player and loud >= 60: squad.flash_t = squad.time
	if squad.alerted:
		if who is Lid and loud >= 20 and _distracted <= 0:
			_decoy = pos
			_distracted = 2.8
			_sees = false
			if state == "hide" and not busy() and _suppress <= 0: _start_peek()
		elif who == Game.player and loud >= 60:
			if squad.time - squad.last_seen_t > 1.0: squad.last_seen = pos.snappedf(2.0)
		return
	if loud > 40.0 or (who == Game.player and d < 5.0): squad.alert(pos, self)
	else:
		if who is Lid and not squad.checks_lid(self, pos): return
		_investigate(pos)

func _investigate(pos: Vector3) -> void:
	if state not in ["chat", "stroll"]: return
	if not _returning:
		_home = global_position
		_home_yaw = rotation.y
	_returning = false
	_inspect = pos
	_move_to(pos, false)
	state = "wary"
	_wary_t = randf_range(5.0, 8.0)
	model.act("startle")
	model.pose("idle_gun", 0.4)
	squad.last_seen = pos
	Voice.interrupt()
	squad.bark(self, "alert", 1.0)

func on_alarm(delay: float) -> void:
	var walked := state == "stroll"
	state = "react"
	_wait = delay + (0.45 if walked else 0.25) + (0.75 if porter else 0.0)
	cutting = false
	sentry = false
	patrol_lamp = false
	porter = false
	_returning = false
	model.look(Vector3.ZERO, 0.0)
	model.act("point" if walked and delay <= 0.0 else "startle")
	model.pose("idle_gun", 0.3)

func stroll(to: Vector3) -> void:
	# Спокійно йде, зброя в руках, ще нікого не помітив.
	model.pose("idle_gun", 0.0)
	if _move_to(to, false): state = "stroll"

func _sight_mul(dist: float) -> float:
	if dist < 6.0 or (squad.alerted and minf(squad.time - squad.last_seen_t, squad.time - squad.flash_t) < 4.0): return 1.0
	return Game.sight_mul()

func can_see() -> bool:
	if cutting: return false
	var p = Game.player
	if p == null or p.dead: return false
	if p.global_position.x < 20.0 and global_position.x >= 27.0: return false
	var e := global_position + Vector3(0, 1.0 if _crouch else 1.6, 0)
	var t: Vector3 = p.eye_pos() - Vector3(0, 0.12, 0)
	var dist := e.distance_to(t)
	if dist > 55.0 * _sight_mul(dist) or _distracted > 0 or surrendered: return false
	if squad.alerted and (-global_basis.z).dot((t - e).normalized()) < 0.25: return false
	if sentry and (-global_basis.z).dot((t - e).normalized()) < cos(deg_to_rad(75.0)): return false
	var q := PhysicsRayQueryParameters3D.create(e, t, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _physics_process(d: float) -> void:
	if not _rounds.is_empty() and not Game.player.dead: _flight(d)
	if state == "lifted": return
	if state == "dead":
		_pickup_ammo()
		Fx.fall(self, _fall, d)
		return
	if Game.player.dead: return
	if Game.night and _lamp: _lamp.visible = (patrol_lamp or state == "flank") and not surrendered
	_t += d
	_rim(d)
	_shot_cd -= d
	_busy -= d
	_suppress = maxf(_suppress - d, 0.0)
	if _suppress <= 0: _blind = 0
	_look_cd -= d
	_stag -= d
	_distracted -= d
	_limp -= d
	_arm -= d
	_check_cover -= d
	var p = Game.player
	if _look_cd <= 0.0:
		_look_cd = 0.18
		_fit_cap()
		var was_seen := _sees
		_sees = can_see()
		if _sees and p:
			var dist: float = global_position.distance_to(p.global_position)
			var facing: float = (-global_basis.z).dot((p.global_position - global_position).normalized())
			var mul := _sight_mul(dist)
			var far := 22.0 if facing > 0.3 and not p.crouching else 9.0
			if squad.alerted or (facing > 0.0 and dist < far * mul) or (p.torch_on and facing > 0.2 and dist < 30.0 * mul):
				_see_t += 0.18
				if squad.alerted or _see_t > 0.7:
					if mul > 1.0 and dist > (55.0 if squad.alerted else far) * 0.5 and (not squad.alerted or not was_seen):
						squad.spot_light(self)
					squad.see(p.global_position, self)
				elif _see_t >= 0.36 and not squad.opening: _investigate(p.global_position)
			elif not squad.alerted: _see_t = maxf(_see_t - 0.1, 0.0)
		else: _see_t = maxf(_see_t - 0.1, 0.0)
	var face := Vector3.ZERO
	var wv := Vector3.ZERO
	var threat := _decoy if _distracted > 0 else squad.last_seen
	if _post.is_finite() and not squad.guarding:
		_post = Vector3.INF
		if state in ["guard", "move"]: _go_cover("near")
	match (state if _stag <= 0.0 else "stagger"):
		"chat": pass
		"guard":
			face = threat - global_position
			if mag <= 2 and _busy <= 0: _reload()
			elif _sees and _t > 0.65: _start_peek()
		"stagger": face = threat - global_position
		"stroll":
			wv = _follow(d)
			face = wv
		"wary":
			face = _inspect - global_position
			_wary_t -= d
			if _t > 0.45 and _pi < _path.size() and face.length() > 1.5:
				wv = _follow(d)
			if _wary_t <= 0.0:
				model.look(Vector3.ZERO, 0.0)
				_returning = true
				stroll(_home)
				if state == "wary":
					state = "stroll"
					_arrive()
		"react":
			_wait -= d
			face = threat - global_position
			if _wait <= 0.0: _go_cover("rally" if squad.holding(self) else "near")
		"move", "flank", "search":
			wv = _follow(d)
			if _sweeping and squad.time - squad.last_seen_t < 0.5:
				squad.bark(self, "see", 0.7)
				if _sees and not busy() and _suppress <= 0: _start_peek()
				else: _go_cover("near")
				_sweeping = false
				wv = Vector3.ZERO
			if _sees and state == "flank" and _shot_cd <= 0.0 and randf() < d * 1.2 and mag > 4: _fire_one(0.09)
			face = wv if wv.length() > 0.1 else threat - global_position
			if (_sees and state != "search") or _distracted > 0: face = threat - global_position
		"duck":
			face = threat - global_position
			_crouch = true
			if _t >= 0.24:
				var eye := squad.last_seen + Vector3.UP * squad.eye_height
				var q := PhysicsRayQueryParameters3D.create(eye, model.chest_pos(), 1)
				if squad.time - squad.last_seen_t < 4.0 and get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					if _cover >= 0: squad.avoid[_cover] = squad.time + 5.0
					_go_cover("near")
				else: state = "hide"
		"hide":
			_crouch = true
			_wait -= d
			face = threat - global_position
			if _blind > 0 and _suppress > 0 and _shot_cd <= 0 and _busy <= 0:
				_fire_one(0.18)
				_blind -= 1
			if mag <= 2 and _busy <= 0.0:
				_reload()
			elif _check_cover <= 0 and _busy <= 0 and _t > 0.27 and squad.time - squad.last_seen_t < 4.0 and _suppress <= 0:
				_check_cover = 0.55
				var q := PhysicsRayQueryParameters3D.create(squad.last_seen + Vector3.UP * squad.eye_height, model.chest_pos(), 1)
				if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					if _cover >= 0: squad.avoid[_cover] = squad.time + 5.0
					_go_cover("near")
			elif _wait <= 0.0 and _busy <= 0.0:
				if squad.time - squad.last_seen_t >= 4.0: _wait = 0.5
				elif squad.shooters < squad.max_shooters and _suppress <= 0.0: _start_peek()
				elif _suppress > 0: _wait = _suppress
				elif _suppress <= 0.0 and squad.lonely(): start_look(randf() < 0.4)
				else: _wait = randf_range(0.3, 0.8)
		"peek":
			face = threat - global_position
			_crouch = false
			_aim += d
			var side := _peek_home + _side - global_position
			side.y = 0.0
			if side.length() > 0.12: wv = side.normalized() * 1.7
			if _exposed_reload:
				if _busy <= 0: _end_peek()
			elif mag <= 2 and _burst == 0 and (id == "shplint" or randf() < 0.4):
				_reload()
				_exposed_reload = true
			if _busy <= 0 and _aim > 0.4 and _shot_cd <= 0.0 and _burst > 0 and mag > 0:
				if _sees or _distracted > 0 or squad.time - squad.last_seen_t < 3.0:
					_fire_one(1.0)
					_burst -= 1
					if _burst == 0: _wait = randf_range(0.14, 0.34)
				else: _burst = 0
			if not _exposed_reload and (_burst <= 0 or mag <= 0):
				_wait -= d
				if _wait <= 0.0:
					_peeks += 1
					if not quiet and _sees and mag > 6 and randf() < 0.35 and _peeks < 3:
						_burst = _new_burst()
						_aim = 0.2
						squad.bark(self, "taunt", 0.2)
					else: _end_peek()
			if state == "peek" and _suppress > 0.6: _end_peek()
		"cower":
			face = threat - global_position
	# рух
	if _limp > 0: wv *= 0.58 + 0.32 * sin(_limp * 9.0)
	elif hp < 50: wv *= 0.8
	var sp := wv.length()
	var grip := 9.0 if _stag <= 0.0 else 4.0
	velocity.x = lerpf(velocity.x, wv.x, 1.0 - exp(-d * grip))
	velocity.z = lerpf(velocity.z, wv.z, 1.0 - exp(-d * grip))
	velocity.y = -0.5 if is_on_floor() else velocity.y - 14.0 * d
	Step.up(self, velocity * d)
	move_and_slide()
	face.y = 0.0
	if face.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-d * 8.0))
	# вигляд
	if state in ["chat", "cower"]: return
	if state == "wary": model.look(_inspect + Vector3(0, 1.2, 0), 0.8)
	var lv := global_basis.inverse() * Vector3(velocity.x, 0, velocity.z)
	var aiming := _arm <= 0 and ((state == "peek" and not quiet) or (state == "flank" and _sees))
	if sp > 0.2 or lv.length() > 0.4: model.move(lv, _crouch, aiming)
	else:
		model.move(Vector3.ZERO, _crouch, aiming)
		model.pose(("crouch_aim" if aiming else "crouch") if _crouch else ("aim" if aiming else "idle_gun"), 0.22)
	_aimw = move_toward(_aimw, 1.0 if aiming else 0.0, d * 4.0)
	model.aim(threat + Vector3(0, 1.25, 0), _aimw)
	if _arm > 0:
		model.aim(global_position - global_basis.z - Vector3.UP, smoothstep(0.0, 0.15, _arm))
	if lv.length() > 0.5:
		_step += lv.length() * d
		if _step > (1.7 if lv.length() > 3.0 else 1.25):
			_step = 0.0
			Sfx.at("step_" + _surf(), global_position, 5.0 if state == "flank" else -7.0, 1.0, 32.0)

func _reload() -> void:
	_busy = maxf(1.6, model.act("reload") + 0.2)
	_wait = _busy + 0.2
	mag = GUNS[weapon]["mag"]
	squad.bark(self, "reload", 1.0, true)
	Sfx.at("mag_out", global_position + Vector3.UP, -2.0, 1.0, 32.0)

func _fit_cap() -> void:
	# Хто присів, у того й куля має летіти над головою.
	var h := clampf(model.head_pos().y - global_position.y + 0.14, 0.95, 1.78)
	if absf(h - _cap.height) < 0.04: return
	_cap.height = h
	_cs.position.y = h * 0.5

func _surf() -> String:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 0.5, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): return "mud"
	var s: String = Game.surface_of(r["collider"], r["position"])
	return s if Sfx.has("step_" + s) else "concrete"

func _follow(_d: float) -> Vector3:
	if _pi >= _path.size():
		_arrive()
		return Vector3.ZERO
	if is_instance_valid(_yield_to) and _t > 0.55:
		_yield_to = null
		if _cover >= 0:
			if _move_to(_peek_home, true): return Vector3.ZERO
	if state == "stroll": _crouch = false
	var to := _path[_pi] - global_position
	to.y = 0.0
	while to.length() < 0.45:
		_pi += 1
		if _pi >= _path.size():
			_arrive()
			return Vector3.ZERO
		to = _path[_pi] - global_position
		to.y = 0.0
	if Vector2(velocity.x, velocity.z).length() < 0.4 and _t > 0.25:
		_stuck += _d
		if _stuck > 0.48:
			_stuck = 0.0
			_jammed()
			return Vector3.ZERO
	else: _stuck = 0.0
	_crouch = state == "move" and _pi == _path.size() - 1 and to.length() < 1.25
	var sp := 4.3 if _run else (1.45 if state == "stroll" else 2.2)
	return _around(to.normalized()) * sp

func _around(dir: Vector3) -> Vector3:
	# Своїх обминає праворуч, а не впирається в них.
	for o in squad.alive_men():
		if o == self: continue
		var off: Vector3 = global_position - o.global_position
		off.y = 0.0
		var l := off.length()
		if l > 1.25 or l < 0.01 or dir.dot(-off) < -0.2: continue
		var k := (1.25 - l) / 0.65
		dir += off / l * k * 0.8 + dir.cross(Vector3.UP) * k * 0.9
	return dir.normalized()

func _jammed() -> void:
	# Застряг дорогою: це укриття поки не чіпаємо, біжимо до іншого.
	_jam += 1
	if state in ["stroll", "wary"]:
		_arrive()
		return
	if _sweeping:
		_go_cover("patrol")
		return
	if _cover >= 0:
		squad.avoid[_cover] = squad.time + 9.0
		squad.taken.erase(_cover)
		_cover = -1
	if _jam % 3 == 0: _arrive()
	else: _go_cover("near")

func _arrive() -> void:
	_path = PackedVector3Array()
	_pi = 0
	if state == "wary": return
	if _post.is_finite():
		state = "guard"
		_crouch = false
		_t = 0.0
		return
	if state == "stroll":
		state = "chat"
		model.move(Vector3.ZERO)
		if _returning:
			_returning = false
			rotation.y = _home_yaw
			model.pose(calm_pose, 0.4)
		return
	if _sweeping or (state == "flank" and squad.time - squad.last_seen_t >= 4.0):
		_go_cover("patrol")
		return
	if state == "flank" and not busy() and _suppress <= 0:
		if global_position.distance_to(Game.player.global_position) < 12.0:
			_go_cover("near")
			return
		_start_peek()
		return
	# хтось уже сидить на цьому місці — не ставати одне в одному
	_jam += 1
	if _jam % 4 != 0:
		for o in squad.alive_men():
			if o != self and o.state in ["hide", "peek"] and o.global_position.distance_to(global_position) < 1.0:
				if _cover >= 0: squad.avoid[_cover] = squad.time + 6.0
				_go_cover("near")
				return
	state = "duck"
	_crouch = true
	_t = 0.0
	_peeks = 0
	_wait = randf_range(0.65, 1.45)
	_peek_home = global_position

func _move_to(p: Vector3, run: bool) -> bool:
	_path = squad.path(global_position, p)
	_pi = 1 if _path.size() > 1 else 0
	_goal = p
	_run = run
	_t = 0.0
	return _path.size() > 0

func guard(post: Vector3) -> void:
	if not _move_to(post, true):
		_go_cover("near")
		return
	_sweeping = false
	if _cover >= 0: squad.taken.erase(_cover)
	_cover = -1
	_yield_to = null
	_post = post
	state = "move"

func _go_cover(mode: String) -> void:
	_post = Vector3.INF
	_sweeping = false
	if mode == "patrol": patrol_at = squad.time + 5.5
	_yield_to = null
	if mode == "near" and state == "hide" and _cover >= 0 and randf() < 0.18:
		for mate in squad.alive_men():
			if mate == self or mate.state != "move" or mate._cover < 0: continue
			if mate._goal.distance_to(global_position) < 4.0 or mate._goal.distance_to(global_position) > 10.0: continue
			_peek_home = global_position
			if _move_to(mate._goal, true):
				_yield_to = mate
				state = "move"
				return
	if _cover >= 0: squad.taken.erase(_cover)
	if mode == "near" and squad.time < squad.regroup_until and squad.kills >= 2:
		mode = "back"
	_cover = squad.pick_cover(self, mode)
	if _cover < 0:
		if mode != "near" and mode != "back":
			_go_cover("near")
			return
		state = "hide"
		_crouch = true
		_wait = randf_range(0.4, 0.9)
		_peek_home = global_position
		return
	squad.taken[_cover] = self
	state = "flank" if mode == "flank" else "move"
	if mode == "near": squad.bark(self, "cover", 0.25)
	elif mode == "push": squad.bark(self, "push", 0.7)
	if not _move_to(squad.covers[_cover]["p"], true): _arrive()

func start_flank() -> void:
	_yield_to = null
	var goal := squad.flank_point(self)
	if not goal.is_finite() or not _move_to(goal, true): return
	var left := (squad.last_seen - global_position).cross(goal - global_position).y > 0.0
	squad.bark(self, "flank_l" if left else "flank_r", 1.0, true)
	if _cover >= 0: squad.taken.erase(_cover)
	_cover = -1
	state = "flank"
	_flank_fire = squad.time + 3.8
	_rear_warned_until = _flank_fire + 5.0
	if squad.time - squad.last_seen_t < 4.0: squad.signal_by(self)

func pursue(lane: int) -> void:
	_yield_to = null
	if _cover >= 0: squad.taken.erase(_cover)
	_cover = -1
	var via := squad.last_seen + Vector3(0, 0, -1 if lane == 0 else 1)
	via.x = maxf(via.x, 40.0)
	if not _move_to(via, true):
		_go_cover("patrol")
		return
	# Сітка закінчується на x=38, далі рівний асфальт.
	var z := 4.0 if lane == 0 else 6.0
	_goal = Vector3(28 + lane, 0, z)
	_path.append_array(squad.path(_path[-1], Vector3(39, 0, z)))
	_path.append(_goal)
	_sweeping = true
	state = "search"

func _new_burst() -> int:
	var b: Array = GUNS[weapon]["burst"]
	if _close_rush(): return b[1] + 1
	return randi_range(b[0], b[1])

func _close_rush() -> bool:
	return squad.guarding and not squad.key_taken and global_position.distance_to(Game.player.global_position) < 14.0 and can_see()

func show_up() -> void:
	# Гравець давно нікого не бачив: визирнути звідси, а якщо звідси не видно — перебігти туди, де видно.
	if squad.in_sight(global_position + Vector3(0, 1.48, 0)):
		if squad.shooters == 0 and _suppress <= 0.0: _start_peek()
		else: start_look(false)
	else: _go_cover("show")

func start_look(sign_ := false) -> void:
	# Визирнути без стрільби: озирнутись або махнути своєму рукою.
	_start_peek()
	if state != "peek": return
	quiet = true
	_burst = 0
	_wait = randf_range(0.65, 0.95)
	if sign_: _wait = maxf(_wait, model.act("point" if randf() < 0.5 else "wave") * 0.8)

func _start_peek() -> void:
	if _suppress > 0 or busy() or squad.holding(self): return
	_exposed_reload = false
	_first = true
	state = "peek"
	quiet = false
	_aim = 0.0
	_burst = _new_burst()
	_wait = 0.4
	_peek_home = global_position
	_side = Vector3.ZERO
	# чи видно стоячи? якщо ні — крок убік
	var t := _decoy + Vector3.UP * 0.6 if _distracted > 0 else squad.last_seen + Vector3(0, 1.4, 0)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.55, 0), t, 1)
	var sp := get_world_3d().direct_space_state
	if not sp.intersect_ray(q).is_empty():
		var r := (t - global_position).cross(Vector3.UP).normalized()
		for s in [0.9, -0.9, 1.5, -1.5]:
			q.from = global_position + r * s + Vector3(0, 1.5, 0)
			if sp.intersect_ray(q).is_empty():
				var chk := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + r * s + Vector3(0, 0.9, 0), 1)
				if sp.intersect_ray(chk).is_empty():
					_side = r * s
					break
		if _side == Vector3.ZERO and squad.time >= squad.regroup_until and randf() < 0.75:
			_go_cover("push" if randf() < 0.4 else "near")

func _end_peek() -> void:
	if _post.is_finite():
		guard(_post)
		return
	state = "duck"
	_t = 0.0
	_check_cover = 0.0
	_crouch = true
	quiet = false
	_wait = randf_range(1.8, 3.1) + _suppress
	if _side != Vector3.ZERO or global_position.distance_to(_peek_home) > 0.6:
		_move_to(_peek_home, false)
		state = "move"
	if _peeks >= 4 and squad.time > squad.regroup_until:
		_peeks = 0
		_go_cover("push" if randf() < 0.45 else "near")

func _clear_shot(mz: Vector3) -> bool:
	# Не стріляти за спину й не простромлювати дулом кут стіни.
	var to := (_decoy if _distracted > 0 else squad.last_seen) - global_position
	to.y = 0.0
	if (-global_basis.z).dot(to.normalized()) < 0.65: return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.85 if _crouch else 1.35, 0), mz, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _fire_one(acc: float) -> void:
	var g: Dictionary = GUNS[weapon]
	if squad.time < maxf(_flank_fire, squad.rest_until): return
	if mag <= 0 or squad.time < 1.5 or _arm > 0: return
	if squad.holding(self): return
	if state == "flank" and global_position.distance_to(Game.player.global_position) < 12.0: return
	if squad.time >= _rear_warned_until and squad.view_ang(global_position) >= PI / 2:
		if squad.bark(self, "see", 1.0, true):
			_flank_fire = squad.time + 1.2
			_rear_warned_until = squad.time + 6.0
		return
	var mz: Transform3D = model.muzzle()
	if _blind > 0 and state == "hide":
		mz.origin.y = maxf(mz.origin.y, global_position.y + 1.38)
	if not _clear_shot(mz.origin):
		_shot_cd = 0.14
		return
	mag -= 1
	var warning := squad.warning_fire((_burst - 1) * (g["rate"] * 1.15 + 0.02) + 0.05)
	_shot_cd = g["rate"] * randf_range(0.9, 1.15)
	model.act("fire")
	Fx.muzzle(mz, weapon)
	# спалах вихоплює з сутінків самого стрільця, а не лише дуло
	var ch: Vector3 = model.chest_pos()
	Fx._light(ch.lerp(mz.origin, 0.6) - global_basis.z * 0.35 + Vector3(0, 0.25, 0), Color(1.0, 0.7, 0.4), 3.6, 4.5, 0.13)
	if randf() < 0.4 or weapon != "rifle_auto": Fx.puff(mz.origin - mz.basis.z * 0.2, Color(0.66, 0.65, 0.62, 0.3), 0.45)
	Sfx.at(g["snd"], mz.origin, 1.0, 1.0, 160.0)
	Game.make_noise(global_position, 80.0, self)
	var p = Game.player
	var live := _sees and _blind <= 0 and can_see()
	var close := live and _close_rush()
	var tgt: Vector3 = squad.last_seen + Vector3.UP
	if _distracted > 0: tgt = _decoy + Vector3.UP * 0.4
	elif live:
		tgt = squad.last_seen + Vector3.UP * (0.6 if squad.eye_height < 1.3 else 1.32)
		if close:
			# За різким прискоренням під Невпаддю ствол не встигає.
			tgt = p.eye_pos() - Vector3.UP * 0.34 - p.velocity.slide(Vector3.UP) * p.slow_amt * 0.09
	var dist := mz.origin.distance_to(tgt)
	var spread: float = g["spread"] * 1.1 / maxf(acc, 0.05)     # вони тепер ближче й частіше на виду — мажуть трохи більше
	if live:
		var speed: float = p.velocity.slide(Vector3.UP).length()
		spread *= lerpf(0.8, 2.8, p.slow_amt) if close else lerpf(0.87, 3.4, clampf(speed / 4.0, 0.0, 1.0))
		if p.crouching: spread *= 2.1
	if live and squad.player_still > 5.0 and not p.crouching and squad.kills == 0:
		var low := PhysicsRayQueryParameters3D.create(mz.origin, p.global_position + Vector3.UP * 0.65, 1)
		if get_world_3d().direct_space_state.intersect_ray(low).is_empty():
			spread *= 0.68
			_first = false
	var rushed: bool = _first and not close and (not live or squad.player_still < 2.0 or p.crouching)
	if rushed:
		tgt += (tgt - mz.origin).cross(Vector3.UP).normalized() * randf_range(0.65, 1.0)
		_first = false
	elif squad.time < 4.0: spread *= 1.45
	if squad.kills >= 2: spread *= 1.08
	spread = clampf(spread, 0.02, 0.2)
	var hits_before := squad.hits
	for i in int(g["n"]):
		var dir := (tgt - mz.origin).normalized()
		var a := randf() * TAU
		var r := sqrt(randf()) * spread
		var bx := dir.cross(Vector3.UP).normalized()
		dir = (dir + bx * cos(a) * r + bx.cross(dir) * sin(a) * r).normalized()
		if warning:
			# Перші три постріли всього загону йдуть над головою, включно з дробом.
			var offset := bx * (0.75 if squad.warning_shots % 2 == 0 else -0.75)
			dir = (p.eye_pos() + Vector3.UP * (0.85 + i * 0.06) + offset - mz.origin).normalized()
		if p.slow_amt > 0.0:
			# Трасер Fx летить 260 м/с. У Невпаді можна встигнути зійти з лінії вогню.
			var wall := PhysicsRayQueryParameters3D.create(mz.origin, mz.origin + dir * 90.0, 1 | 8)
			var stop := get_world_3d().direct_space_state.intersect_ray(wall)
			var limit: Vector3 = stop.get("position", wall.to)
			if i < 2: Fx.tracer(mz.origin, limit)
			_rounds.append({"at": mz.origin, "dir": dir, "left": mz.origin.distance_to(limit) + 0.02, "src": global_position, "first": i == 0, "mask": 9 if warning else 11})
			continue
		var q := PhysicsRayQueryParameters3D.create(mz.origin - dir * 0.3, mz.origin + dir * 90.0, 9 if warning else 11)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		var end := mz.origin + dir * 90.0
		if not h.is_empty():
			end = h["position"]
			if h["collider"] == p:
				_hit_player(global_position, dist)
				if p.dead: return
			else:
				var s: String = Game.surface_of(h["collider"], end)
				# курява від куль просто перед очима застує весь бій — лишаємо її зрідка
				if end.distance_to(p.eye_pos()) > 4.5 or randf() < 0.3: Fx.impact(end, h["normal"], s)
				if i == 0: Sfx.at("hit_" + Game.hit_sound(s), end, -3.0, 1.0, 45.0)
		if i < 2: Fx.tracer(mz.origin, end)
		if i == 0 and (h.is_empty() or h["collider"] != p):
			var c := Geometry3D.get_closest_point_to_segment(p.eye_pos(), mz.origin, end)
			if c.distance_to(p.eye_pos()) < 2.2:
				Sfx.at("whiz", c, 0.0, 1.0, 12.0)
				p.near_bullet(mz.origin)
	if rushed and not warning and p.slow_amt <= 0.0 and squad.hits == hits_before:
		squad.rushed_misses += 1

func _hit_player(src: Vector3, dist: float) -> void:
	var p: Player = Game.player
	if p.dead: return
	squad.hit_from(src)
	var off := src - p.global_position
	var angle := wrapf(atan2(-off.x, -off.z) - p.yaw, -PI, PI)
	var side := "спереду" if absf(angle) < PI / 4 else "зі спини" if absf(angle) > PI * 0.75 else "зліва" if angle > 0 else "справа"
	squad.fatal_shot = "%s, %s, з %d м" % [display_name(), side, roundi(off.length())]
	p.damage(GUNS[weapon]["dmg"] * clampf(1.18 - dist / 50.0, 0.5, 1.0), src, "bullet")
	if not p.dead: squad.fatal_shot = ""

func _flight(d: float) -> void:
	for i in range(_rounds.size() - 1, -1, -1):
		var b := _rounds[i]
		var step := minf(260.0 * d, b.left)
		var end: Vector3 = b.at + b.dir * step
		var q := PhysicsRayQueryParameters3D.create(b.at, end, b.mask)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			if hit.collider == Game.player: _hit_player(b.src, b.src.distance_to(hit.position))
			else:
				var surface := Game.surface_of(hit.collider, hit.position)
				Fx.impact(hit.position, hit.normal, surface)
				if b.first: Sfx.at("hit_" + Game.hit_sound(surface), hit.position, -3.0, 1.0, 45.0)
		elif b.first:
			var near := Geometry3D.get_closest_point_to_segment(Game.player.eye_pos(), b.at, end)
			if near.distance_to(Game.player.eye_pos()) < 2.2:
				b.first = false
				Sfx.at("whiz", near, 0.0, 1.0, 12.0)
				Game.player.near_bullet(b.src)
		b.at = end
		b.left -= step
		if not hit.is_empty() or b.left <= 0.0: _rounds.remove_at(i)

func near_shot(d: float) -> void:
	# Куля гравця пройшла поруч
	_suppress = maxf(_suppress, 1.6 - d * 0.4)
	if state == "peek":
		squad.bark(self, "suppressed", 0.5)
		_end_peek()
	if state in ["hide", "duck"] and weapon == "rifle_auto" and mag > 4 and randf() < 0.35: _blind = 2

func take_hit(dmg: float, pos: Vector3, dir: Vector3, _who: Node) -> bool:
	if state in ["dead", "lifted"]: return false
	if dmg < 2.0:
		_on_noise(pos, 30.0, null)
		return false
	last_zone = "body"
	var height: float = model.head_pos().y - global_position.y
	if pos.y > model.head_pos().y - 0.16:
		last_zone = "head"
		dmg *= 1.6 if id in ["kardan", "borshch"] else 3.65     # каска цих двох тримає перший постріл; одна дробина нікого не вбиває
	elif pos.y - global_position.y < height * 0.48:
		last_zone = "leg"
		dmg *= 0.58
		_limp = 5.0
	elif absf((pos - global_position).dot(global_basis.x)) > 0.225:
		last_zone = "arm"
		dmg *= 0.58
		_arm = 0.8
		_busy = maxf(_busy, _arm)
	_distracted = 0.0
	hp -= dmg
	if squad and squad.time >= _cloth_at:
		_cloth_at = squad.time + 0.08
		Fx.cloth_hit(pos, dir)
		if last_zone == "head": Fx.crack(pos, dir, id in ["kardan", "borshch"])
	if squad and not squad.alerted: squad.alert(pos - dir * 10.0, self)
	if hp <= 0.0 or surrendered:
		_die(dir, Fx.shove(_who, pos))
		_jerk(pos, dir)
		return true
	_burst = 0
	_blind = 0
	_suppress = 0.8 if last_zone == "arm" else 1.2
	_reel(pos, dir)
	_stag = 0.42 if last_zone == "body" else 0.22
	squad.bark(self, "hit", 0.9, true)
	if state == "peek": _end_peek()
	elif state == "flank": _go_cover("near")
	elif state == "hide" and randf() < 0.5: _go_cover("back")
	return false

func _reel(pos: Vector3, dir: Vector3) -> void:
	# Влучання видно здалеку: тіло смикається, відкидає назад, з одягу б'є порох.
	model.act("hit")
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	velocity = flat * (3.2 if last_zone == "body" else 0.65)
	_jerk(pos, dir)

func _jerk(pos: Vector3, dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var back := -1.0 if flat.dot(-global_basis.z) < 0.0 else 1.0
	var side := -1.0 if (pos - global_position).dot(global_basis.x) > 0.0 else 1.0
	if model.get("mod"): model.mod.flinch = Vector3(0.61 * back, randf_range(-0.4, 0.4), side * 0.38)

func _die(dir: Vector3, push := 2.4) -> void:
	var fwd := dir.dot(-global_basis.z) > 0.0
	state = "dead"
	surrendered = false
	Voice.stop_who(display_name())
	collision_layer = 0
	collision_mask = 1
	remove_from_group("liftable")
	velocity = Vector3.ZERO
	_fall = Fx.fall_from(self, dir, push)
	_lamp_out()
	model.aim(Vector3.ZERO, 0.0)
	var fall := "die_front" if fwd else "die_back"
	if absf(dir.dot(global_basis.x)) > 0.65: fall = "die_side"
	elif last_zone == "head": fall = "die_spin"
	model.act(fall)
	if fall == "die_back" and model.get("ap"):   # у цьому русі він пів секунди присідає стоячи: швидше
		model.ap.speed_scale = 1.65
		model.ap.seek(0.22, false)
	model.drop_weapon()
	Sfx.at("cloth", global_position + Vector3(0, 1, 0), 0.0, 0.8, 25.0)
	_thud()
	squad.on_down(self)

func _pickup_ammo() -> void:
	var p: Player = Game.player
	if _ammo_taken or p.dead or global_position.distance_squared_to(p.global_position) > 2.25: return
	var ray := PhysicsRayQueryParameters3D.create(p.eye_pos(), global_position + Vector3.UP * 0.3, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
	_ammo_taken = true
	var kind := "rifle" if weapon == "rifle_auto" else weapon
	p.res[kind] += 3 if kind == "shotgun" else 5
	Sfx.ui("pickup", -5.0)

func _thud() -> void:
	await get_tree().create_timer(0.75, false).timeout
	if is_inside_tree(): Sfx.at("body_fall", global_position, -5.0, 1.0, 30.0)

func last_one() -> void:
	# Останній може кинути зброю.
	if not is_down():
		_busy = 2.5
		_burst = 0
		await get_tree().create_timer(1.6, false).timeout
		if not is_inside_tree() or Game.player.dead or not is_instance_valid(squad): return
		while squad.men.any(func(m): return is_instance_valid(m) and not m._rounds.is_empty()):
			await get_tree().physics_frame
			if not is_inside_tree() or Game.player.dead or not is_instance_valid(squad): return
		if state in ["dead", "lifted"]: return
		surrendered = true
		state = "cower"
		collision_layer = 4
		model.aim(Vector3.ZERO, 0.0)
		model.drop_weapon()
		model.pose("cower", 0.4)
		squad.bark(self, "surrender", 1.0, true)
		squad._pending_win = true


# ---------- Горище ----------
func lift_begin(_a: Node) -> void:
	state = "lifted"
	velocity = Vector3.ZERO
	collision_layer = 0
	model.aim(Vector3.ZERO, 0.0)
	model.act("fly")
	Sfx.at("hurt", global_position + Vector3(0, 1.4, 0), 6.0, 0.9, 80.0)

func lift_spin(r: Vector3) -> void:
	model.rotation += r * 0.6

func lift_slam() -> void:
	model.rotation.x = PI * 0.5
	model.rotation.z = 0.0

func lift_end() -> void:
	model.rotation = Vector3(0, model.rotation.y, 0)
	state = "lifted"
	hp = 0.0
	remove_from_group("liftable")
	model.act("die_front")
	model.drop_weapon()
	_lamp_out()
	if squad: squad.on_down(self)
	_fall = Fx.fall_from(self, Vector3.ZERO, 0.0)
	state = "dead"
