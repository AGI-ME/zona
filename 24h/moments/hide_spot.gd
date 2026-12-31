extends Node3D
# Схованка: E — залізти, E чи рух — вилізти. Усередині видно щілину, дивитися можна трохи, іти — ні.
# Утримуєш Ctrl — не дихаєш (AIR секунд), далі гучний вдих. Без class_name: беруть через preload.
signal entered(spot: Node3D)
signal left(spot: Node3D)
const AIR := 7.0
const IN := 0.42            # скільки триває залізання
var kind := "wardrobe"      # wardrobe, stage, coats
var face := Vector3.RIGHT   # куди дивиться щілина
var eye := Vector3.ZERO     # де очі всередині
var out := Vector3.ZERO     # де стоїть той, хто щойно виліз, і куди підходить Тапер
var eye_h := 1.35
var user: Player = null
var air := AIR
var holding := false
var _t := 0.0
var _from := Vector3.ZERO
var _hands := true          # чи були руки видимі
var _still := false         # клавіші руху вже відпущено
var _spent := false         # щойно видихнув: мусить віддихатися
var _mask: Node3D
var _coats: Node3D
var _item: Interactable
var _puff := 0.0
var _cd := 0.0

func setup(k: String, eye_: Vector3, face_: Vector3, out_: Vector3, w := 1.2, h := 2.0) -> void:
	kind = k
	eye = eye_
	face = face_
	out = out_
	global_position = Vector3(eye.x, out.y, eye.z)
	rotation.y = atan2(-face.x, -face.z)
	eye_h = eye.y - out.y if k != "stage" else 0.34
	_item = Interactable.make(self, eye + face * 0.02 - Vector3(0, 0.25 if k != "stage" else 0.0, 0), {"stage": "залізти під сцену", "coats": "стати за пальтами"}.get(k, "сховатися в шафі"), _enter, false, 2.0, 0.8)
	_item.margin = 0.6
	_build(w, h)

# ---------- вигляд ----------
static func mat(c: Color, tex := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	if tex:
		m.albedo_texture = load("res://assets/textures/wood_planks_grey/color.jpg")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.7
	return m

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	b.mesh = bm
	b.material_override = m
	if not shadow: b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(b)
	b.position = pos
	b.rotation = rot
	return b

func _build(w: float, h: float) -> void:
	# Місцеві осі: −Z — назовні. Стулки ховають полиці, щілина між ними каже: сюди можна.
	var black := mat(Color(0.012, 0.011, 0.01))
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match kind:
		"wardrobe":
			var wood := mat(Color(0.62, 0.55, 0.47), true)
			box(self, Vector3(w - 0.04, h - 0.06, 0.012), Vector3(0, h * 0.5, 0.055), black)
			for s in [-1.0, 1.0]:
				box(self, Vector3(w * 0.5 - 0.045, h - 0.05, 0.022), Vector3(s * (w * 0.25 + 0.012), h * 0.5, 0.04), wood)
				box(self, Vector3(0.018, 0.12, 0.03), Vector3(s * 0.085, h * 0.5, 0.018), mat(Color(0.2, 0.17, 0.14)))
		"stage":
			box(self, Vector3(1.0, 0.40, 0.012), Vector3(0, 0.235, 0.06), black)
			box(self, Vector3(1.25, 0.15, 0.025), Vector3(0.18, 0.09, -0.1), mat(Color(0.62, 0.55, 0.47), true), Vector3(-0.25, 0.12, 0.1))
		"coats":
			_coats = Node3D.new()
			add_child(_coats)
			var tones := [Color(0.13, 0.12, 0.12), Color(0.17, 0.13, 0.10), Color(0.10, 0.13, 0.15), Color(0.15, 0.14, 0.11)]
			for i in 4:
				var x := -0.62 + i * 0.4
				box(_coats, Vector3(0.34, 0.95, 0.09), Vector3(x, 1.0, -0.24), mat(tones[i]), Vector3(0.03, 0.12 * (i - 1.5), 0.02))
				box(_coats, Vector3(0.42, 0.10, 0.10), Vector3(x, 1.48, -0.24), mat(tones[i]), Vector3(0, 0.12 * (i - 1.5), 0))
	# темрява довкола очей: її видно лише зсередини
	_mask = Node3D.new()
	add_child(_mask)
	_mask.global_position = eye
	_mask.visible = false
	var edge := mat(Color(0.105, 0.088, 0.072), true)
	edge.uv1_scale = Vector3.ONE * 2.1  # дошка за 17 см від очей: дрібніше, щоб не була розмита
	edge.emission_enabled = true
	edge.emission_texture = edge.albedo_texture
	edge.emission = Color(0.062, 0.052, 0.043)
	for s in [-1.0, 1.0]:
		if kind == "coats":
			var cloth := mat(Color(0.12, 0.10, 0.08))
			cloth.emission_enabled = true
			cloth.emission = Color(0.03, 0.025, 0.021)
			box(_mask, Vector3(0.6, 1, 0.025), Vector3(s * 0.434, 0, -0.17), cloth, Vector3(0, 0, s * 0.1), false)
			continue
		var gap := 0.088 if kind == "wardrobe" else 0.053
		box(_mask, Vector3(1.6, 0.6, 0.005), Vector3(0, s * (0.3 + gap), -0.17), edge, Vector3.ZERO, false)
		if kind == "wardrobe":
			box(_mask, Vector3(1.6, 0.019, 0.005), Vector3(0, s * 0.043, -0.17), edge, Vector3.ZERO, false)

# ---------- усередину й назовні ----------
func can_throw() -> bool:
	if not user or _t < IN: return false
	var a := user.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(a, a + user.aim_dir() * 0.33, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _enter() -> void:
	var p := Game.player as Player
	if user or p == null or p.dead or p.lifted or p.nook or _cd > 0.0: return
	user = p
	p.nook = self
	_t = 0.0
	_from = p.global_position
	_still = false
	_spent = false
	holding = false
	air = AIR
	p.velocity = Vector3.ZERO
	p.ads = 0.0
	p.set_meta("sprinting", false)
	if p._reloading: p._reload_cancel = true
	_hands = p.vm.visible if p.vm else true
	if p.vm: p.vm.visible = false
	Sfx.ui("cloth", -8.0, 0.8)
	Sfx.at("step_wood", global_position, -12.0, 0.7, 12.0)
	entered.emit(self)

func leave(from := Vector3.INF) -> void:
	# from — звідки загрожує Тапер: вилазимо з іншого боку.
	if user == null: return
	var p := user
	var to := _exit_point(from)
	drop()
	_cd = 0.5
	p.global_position = to
	p._prev_pos = to
	p._cur_pos = to
	p.velocity = Vector3.ZERO
	p._step_acc = 0.0
	Sfx.ui("cloth", -8.0, 1.0)
	Game.make_noise(to, 2.6, p)
	left.emit(self)

func drop() -> void:
	# Просто відпустити: смерть, стрибок, кінець моменту.
	if user == null: return
	var p := user
	user = null
	holding = false
	_mask.visible = false
	if _coats: _coats.visible = true
	p.nook = null
	if p.vm: p.vm.visible = _hands

func _exit_tree() -> void: drop()

func _exit_point(from: Vector3) -> Vector3:
	var side := face.cross(Vector3.UP)
	var map := get_world_3d().navigation_map
	var best := out
	var bs := -INF
	for o in [Vector3.ZERO, side * 0.8, side * -0.8, side * 1.3, side * -1.3, face * 0.7]:
		var q: Vector3 = NavigationServer3D.map_get_closest_point(map, out + o)
		q.y = out.y + 0.03
		if q.distance_to(out) > 1.9 or not _fits(q): continue
		var s: float = -q.distance_to(out)
		if from != Vector3.INF: s += minf(Vector2(q.x - from.x, q.z - from.z).length(), 1.3) * 3.0
		if s > bs:
			bs = s
			best = q
	return best

func _fits(q: Vector3) -> bool:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.28
	sh.height = 1.0
	var pq := PhysicsShapeQueryParameters3D.new()
	pq.shape = sh
	pq.collision_mask = 1
	pq.transform = Transform3D(Basis(), q + Vector3(0, 0.56, 0))
	return get_world_3d().direct_space_state.intersect_shape(pq, 1).is_empty()

# ---------- щокадру (кличе гравець) ----------
func hold(d: float) -> void:
	var p := user
	_t += d
	var k := smoothstep(0.0, 1.0, clampf(_t / IN, 0.0, 1.0))
	p.global_position = _from.lerp(Vector3(eye.x, eye.y - eye_h, eye.z), k)
	p.velocity = Vector3.ZERO
	_mask.visible = _t > IN * 0.75
	if _coats: _coats.visible = not _mask.visible
	# подих
	var want: bool = p.pressed(KEY_CTRL) or p.pressed(KEY_C) or p.get_meta("auto_crouch", false)
	if not want: _spent = false
	var was := holding
	holding = want and not _spent and air > 0.0 and (was or air > 1.2)
	if holding and not was: Sfx.ui("cloth", -20.0, 1.4)
	if holding:
		air -= d
		if air <= 0.0: _gasp(p)
	else: air = minf(air + d * 1.3, AIR)
	_puff -= d
	if not holding and _puff <= 0.0:
		_puff = 2.4
		Sfx.ui("cloth", -27.0, 0.6)
	# вилізти: рух, натиснутий уже всередині
	var mv := Vector2.ZERO
	if p.control:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_D): mv.y = 1.0
		mv += p.get_meta("auto_move", Vector2.ZERO)
	if mv.length() < 0.1: _still = true
	elif _still and _t > IN: leave()

func _gasp(p: Player) -> void:
	holding = false
	_spent = true
	air = 0.0
	Sfx.ui("hurt", -9.0, 1.5)
	p.stamina = minf(p.stamina, 0.35)
	Game.make_noise(p.global_position, 6.0, p)

func _process(d: float) -> void:
	_cd -= d
	if user == null: return
	# Погляд прив'язано до щілини.
	var fy := atan2(-face.x, -face.z)
	var off := wrapf(user.yaw - fy, -PI, PI)
	var lim := deg_to_rad(35.0)
	var soft := 1.0 - exp(-d * 9.0)
	if _t < IN:
		user.yaw = lerp_angle(user.yaw, fy, soft)
		user.pitch = lerpf(user.pitch, 0.0, soft)
	else:
		user.yaw = fy + clampf(off, -lim, lim)
		user.pitch = clampf(user.pitch, -0.3, 0.3)
	# Голова посувається до наступного прорізу під час повороту.
	_mask.global_transform = user.cam.global_transform
