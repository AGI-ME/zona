extends StaticBody3D

const X := -24.0
const Z := 9.6
const LINES := {
	"phone_see": "Дріт обірваний. А дзвонить.",
	"phone_a_1": "Глуха Вільха. Вас з’єднати?",
	"phone_a_3": "До Вербицької додзвонитесь тільки ногами.",
	"phone_b_1": "Абонент просив передати листа.",
	"phone_b_3": "Він у вас у кишені. Не загубіть.",
	"phone_c_1": "Залишайтесь на лінії.",
	"phone_c_3": "Тихіше. Вас уже слухають двоє.",
}
const REPLY := "А хто це говорить?"
static var _turn := 0

# Крокують під дзвін, але кришка, постріл і погоня важливіші.
class Listener extends Zabroda:
	var pacing := true
	var asleep := true      # доки телефон мовчить, стоять і нічого не чують
	var listening := false
	var step := -1.0
	var heard := Vector3.INF

	func _on_noise(pos: Vector3, loud: float, who: Node) -> void:
		if asleep or state in ["dead", "lifted"]: return
		if who == get_parent():
			if state in ["idle", "wander"] and _lured <= 0.0:
				pacing = true
				step *= -1.0
				state = "wander"
				target = home + Vector3.BACK * step * 1.05
				_t = 0.0
			return
		if who == Game.player and global_position.distance_to(pos) <= loud * hear:
			heard = pos
		if listening and who == Game.player and loud < 40.0: return
		super._on_noise(pos, loud, who)
		if state in ["seek", "chase"]: pacing = false

	func _sees_player() -> bool:
		return not asleep and not listening and super._sees_player()

	func _physics_process(d: float) -> void:
		super._physics_process(d)
		if state == "chase": pacing = false
		if pacing and state in ["idle", "wander"]: rotation.y = 0.0

	func listen() -> void:
		if state in ["dead", "lifted", "chase"] or _lured > 0.0: return
		listening = true
		state = "idle"
		_t = 0.0
		if heard == Vector3.INF: heard = Game.player.global_position

	func release() -> void:
		if not listening: return
		listening = false
		if state in ["dead", "lifted", "chase"] or _lured > 0.0: return
		target = heard
		state = "seek"
		_seek_max = global_position.distance_to(target) / SEEK + 4.0
		_t = 0.0

var guards: Array[Listener] = []
var lamp := OmniLight3D.new()
var ring: AudioStreamPlayer3D
var hook: Interactable
var shelf: Interactable
var answered := false
var running := false
var _leaving := false
var seen := false
var _phase := 4.2
var _release := -1.0
var _line := 0
var _delay := 0.0
var _prefix := ""
var _speaker := ""
var _voice_player: Node
var _swing := 0.0
var handset := Node3D.new()
var _hum: AudioStreamPlayer3D     # гудок у слухавці, що лишилася висіти

func _ready() -> void:
	set_meta("surface", "metal")
	for id in LINES: _register(id, LINES[id], id == "phone_see")
	for variant in ["a", "b", "c"]: _register("phone_%s_2" % variant, REPLY, true)
	_build()
	add_child(lamp)
	lamp.position = Vector3(0, 2.06, 0.14)
	lamp.light_color = Color(1, 0.66, 0.18)
	lamp.light_energy = 3.0
	lamp.omni_range = 4.8
	lamp.shadow_enabled = false
	var real := Sfx.has("phone_ring")
	ring = Sfx.attach("phone_ring" if real else "hit_metal", self, 4.0, false, 46.0)
	ring.position = Vector3(0, 1.5, -0.24)
	if ring.stream:
		# Не зациклювати удар металу в спільному кеші звуків.
		ring.stream = Sfx._looped(ring.stream.duplicate())
		ring.pitch_scale = 1.0 if real else 1.85
	hook = Interactable.make(self, to_global(Vector3(-0.19, 1.47, -0.18)), "зняти слухавку", _answer, true, 2.0)
	shelf = Interactable.make(self, to_global(Vector3(0.16, 1.09, -0.12)), "взяти 3 кришки", _take, false, 2.0)
	shelf.enabled = false
	for side in [-1, 1]:
		var z := Listener.new()
		z.position = Vector3(side * 1.22, 0.06, -1.2)
		z.step = side
		z.sight = 9.0
		z.state = "idle"
		add_child(z)
		guards.append(z)
	Game.player.died.connect(_died)
	hook.enabled = false
	lamp.visible = false

func start() -> void:
	running = true
	hook.enabled = true
	for z in guards: z.asleep = false
	_cycle(0.0)

func leave() -> void:
	# Листоноша пішов на болото. Будка лишається, вартові розходяться, коли на них не дивляться.
	_stop()
	_leaving = true

func _physics_process(_d: float) -> void:
	if not _leaving or guards.is_empty(): return
	var p := Game.player
	for z in guards.duplicate():
		var far: float = z.global_position.distance_to(p.global_position)
		if far < (32.0 if z.state in ["chase", "seek"] else 18.0): continue
		if far < 60.0 and p.cam.is_position_in_frustum(z.global_position + Vector3.UP): continue
		guards.erase(z)
		z.queue_free()

func _register(id: String, words: String, soroka: bool) -> void:
	if Voice.has(id): return
	Voice.lines[id] = {"id": id, "who": "Сорока" if soroka else "Комутатор",
		"voice": "oleksa" if soroka else "komutator", "text": words, "file": "voice/%s.ogg" % id, "fx": ""}

func _cycle(d: float) -> void:
	_phase += d
	if _phase >= 4.2:
		_phase = fmod(_phase, 4.2)
		if ring.stream: ring.play()
		Game.make_noise(global_position, 12.0, self)
	if _phase >= 1.6 and ring.playing: ring.stop()
	lamp.visible = _phase < 1.6 and fmod(_phase, 0.4) < 0.28

func tick(p: Vector3, d: float) -> void:
	var distance := p.distance_to(global_position)
	if running:
		if p.x < X - 30.0:
			_stop()
			return
		_cycle(d)
		if not seen and distance < 22.0 and not Voice.is_speaking("Сорока") and not Voice.is_speaking("Орися"):
			var cam: Camera3D = Game.player.cam
			if cam.is_position_in_frustum(lamp.global_position) and Fx._ray(cam.global_position, lamp.global_position).is_empty():
				seen = true
				_say("phone_see", true)
	if not answered: return
	_swing += d
	handset.rotation.z = sin(_swing * 4.8) * (0.045 + 0.42 * exp(-_swing * 0.8))
	if _release > 0.0:
		_release -= d
		if _release <= 0.0:
			for z in guards: z.release()
	if _line == 0: return
	if distance > 8.0:
		# Відскочити від двох Заброд природно: кришки на полиці чекають.
		_interrupt()
		_offer()
		return
	_delay -= d / maxf(Engine.time_scale, 0.05)
	if _delay > 0.0: return
	_line += 1
	if _line <= 3: _say(_prefix + str(_line), _line == 2)
	else:
		_line = 0
		_offer()

func _offer() -> void:
	shelf.enabled = true
	_lids.show()

func _say(id: String, soroka: bool) -> void:
	_speaker = Voice.lines[id].who
	_delay = Voice.say(id, null if soroka else self) + 0.25
	_voice_player = Voice._speaking[_speaker].player

func _interrupt() -> void:
	_line = 0
	if Voice.is_speaking(_speaker) and Voice._speaking[_speaker].player == _voice_player:
		Voice.stop_who(_speaker)

func _stop() -> void:
	running = false
	hook.enabled = false
	ring.stop()
	lamp.visible = false
	for z in guards: z.pacing = false

func _answer() -> void:
	if not running: return
	_stop()
	_interrupt()
	answered = true
	handset.get_child(0).queue_free()
	_receiver()
	lamp.visible = true
	Sfx.at("phone_pick", hook.global_position, 2.0, 1.0, 20.0)
	_hum = Sfx.attach("phone_line", handset, 2.0, true, 7.0)
	_release = 2.0
	for z in guards: z.listen()
	_prefix = "phone_%s_" % ["a", "b", "c"][_turn % 3]
	_turn += 1
	_line = 1
	_say(_prefix + "1", false)

func _take() -> void:
	if not shelf.enabled: return
	shelf.enabled = false
	_lids.hide()
	Game.player.lids += 3
	Sfx.ui("pickup", -4.0)

func _died(_cause: String) -> void:
	_stop()
	if _hum: _hum.stop()
	_interrupt()
	shelf.enabled = false

func _exit_tree() -> void:
	_interrupt()

# Окремі поверхні лише для різних матеріалів і рухомих частин.
var _parts := {}
var _lids: MeshInstance3D
var _bulb: MeshInstance3D
const BLUE := "green_metal_rust"
const RUST := "rust_metal"
const GLASS := "glass_dirty"

func _part(key: String, mesh: PrimitiveMesh, at: Vector3, basis_ := Basis.IDENTITY) -> void:
	if not _parts.has(key):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[key] = batch
	_parts[key].append_from(mesh, 0, Transform3D(basis_, at))

func _box(key: String, at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var b := BoxMesh.new()
	b.size = size
	_part(key, b, at, Basis(Vector3.RIGHT, tilt))

func _rod(a: Vector3, b: Vector3, r: float, key := RUST, sides := 8) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = sides
	c.rings = 0
	_part(key, c, (a + b) * 0.5, Basis(Quaternion(Vector3.UP, a.direction_to(b))))

func _merge(key: String, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	# Матеріали гри чекають UV у метрах і бруд у кольорі вершин (R відкритість, G патьоки, B волога).
	var arrays: Array = _parts[key].commit_to_arrays()
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	var tint := PackedColorArray()
	for i in pts.size():
		var v := pts[i]
		var n := nrm[i].abs()
		uv.append(Vector2(v.x, v.z) if n.y > 0.7 else Vector2(v.z, -v.y) if n.x > n.z else Vector2(v.x, -v.y))
		var inner := 1.0 if absf(v.x) > 0.44 or absf(v.z) > 0.44 or v.y > 2.28 else 0.72
		tint.append(Color(inner, clampf(0.75 - v.y * 0.42, 0.12, 0.75), clampf(0.35 - v.y * 0.6, 0.0, 0.35)))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_TANGENT] = null
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(raw, 0)
	st.generate_tangents()
	m.mesh = st.commit()
	m.material_override = Mats.get_mat(key)
	if key == GLASS: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	_parts.erase(key)
	return m

func _wall(at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	cs.shape = bounds
	cs.position = at
	add_child(cs)

func _build() -> void:
	for x in [-0.46, 0.46]:
		for z in [-0.46, 0.46]:
			_box(BLUE, Vector3(x, 1.14, z * 0.95), Vector3(0.03, 2.28, 0.076))
			_box(BLUE, Vector3(x * 0.94, 1.14, z), Vector3(0.082, 2.28, 0.025))
			_box(RUST, Vector3(x * 0.95, 0.08, z * 0.95), Vector3(0.075, 0.16, 0.075))
		_box(BLUE, Vector3(x, 0.4, 0), Vector3(0.02, 0.73, 0.85))
		for h in [0.06, 0.78, 2.15]:
			_box(BLUE, Vector3(x, h, 0), Vector3(0.03, 0.06, 0.89))
		_wall(Vector3(x, 0.4, 0), Vector3(0.03, 0.8, 0.95))
		if x < 0:
			_box(GLASS, Vector3(x, 1.47, 0), Vector3(0.008, 1.33, 0.84))
			_wall(Vector3(x, 1.5, 0), Vector3(0.03, 1.4, 0.95))
		else:
			for z in [-0.442, 0.442]: _wall(Vector3(x, 1.5, z), Vector3(0.04, 1.4, 0.065))
	_box(BLUE, Vector3(0, 0.41, -0.46), Vector3(0.87, 0.82, 0.025))
	_box(GLASS, Vector3(0, 1.48, -0.46), Vector3(0.86, 1.34, 0.008))
	_box(BLUE, Vector3(0, 1.5, -0.435), Vector3(0.12, 1.37, 0.04))
	_wall(Vector3(0, 1.12, -0.46), Vector3(0.95, 2.24, 0.03))
	_box(BLUE, Vector3(0, 2.23, 0), Vector3(0.95, 0.14, 0.95))
	_box(RUST, Vector3(0, 2.32, 0), Vector3(0.95, 0.06, 0.95))
	_box(BLUE, Vector3(0, 2.235, 0.43), Vector3(0.95, 0.035, 0.36), 0.19)
	_wall(Vector3(0, 2.25, 0), Vector3(0.95, 0.2, 0.95))
	var cable := Vector3(0.35, 2.34, 0.25)
	for end in [Vector3(0.51, 2.31, 0.24), Vector3(0.57, 2.14, 0.22), Vector3(0.54, 1.81, 0.19), Vector3(0.58, 1.67, 0.18)]:
		_rod(cable, end, 0.014)
		cable = end
	for s in [-1, 1]: _rod(cable, cable + Vector3(s * 0.023, -0.057, 0), 0.004, BLUE)
	_box(RUST, Vector3(0, 1.045, -0.28), Vector3(0.78, 0.034, 0.34))
	_box(BLUE, Vector3(0, 1.47, -0.34), Vector3(0.39, 0.56, 0.2))
	_wall(Vector3(0, 1.39, -0.29), Vector3(0.43, 0.73, 0.3))
	_box(RUST, Vector3(0.08, 1.68, -0.231), Vector3(0.096, 0.016, 0.023))
	_box(RUST, Vector3(-0.205, 1.57, -0.207), Vector3(0.13, 0.025, 0.08))
	var dial := Vector3(0.04, 1.435, -0.214)
	_rod(dial + Vector3.FORWARD * 0.03, dial, 0.124, RUST, 32)
	_rod(dial, dial + Vector3.BACK * 0.007, 0.047, BLUE, 20)
	for i in 10:
		var a := i * 0.53 - 0.7
		var hole := dial + Vector3(cos(a), sin(a), 0) * 0.091
		_rod(hole, hole + Vector3.BACK * 0.005, 0.016, BLUE)
	for key in [BLUE, RUST, GLASS]: _merge(key, self)
	add_child(handset)
	handset.position = Vector3(-0.165, 1.28, -0.146)
	_receiver()
	for i in 3:
		var base := Vector3(0.18 + 0.005 * i, 1.062 + 0.015 * i, -0.19)
		_rod(base, base + Vector3.UP * 0.014, 0.058, RUST, 20)
	_lids = _merge(RUST, self)
	_lids.hide()
	_bulb = MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = 0.095
	bulb.height = 0.145
	_bulb.mesh = bulb
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(2.6, 1.65, 0.35)
	_bulb.material_override = glow
	_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(_bulb)

func _receiver() -> void:
	var tip := Vector3(0, -0.42, 0) if answered else Vector3(-0.08, 0.04, -0.04)
	var prev := Vector3.ZERO
	for i in range(1, 97):
		var t := i / 96.0
		var at := tip * t + Vector3(sin(t * TAU * 12), 0, cos(t * TAU * 12)) * 0.012
		if not answered: at.y -= sin(t * PI) * 0.32
		_rod(prev, at, 0.0045, RUST, 5)
		prev = at
	var far := tip + Vector3.UP * (-0.285 if answered else 0.285)
	_rod(tip, far, 0.024)
	for end in [tip, far]:
		_rod(end + Vector3.BACK * 0.024, end + Vector3.FORWARD * 0.058, 0.048, RUST, 16)
		_rod(end + Vector3.FORWARD * 0.05, end + Vector3.FORWARD * 0.073, 0.061, RUST, 16)
	_merge(RUST, handset)
