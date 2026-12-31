class_name ViewModel extends Node3D
# Руки від першої особи, зброя, Шептун, кришка, Невпадь. Дитина камери.
# Кисті ставляться на предмет за готовими хватами (player/vm/grips.json), лікті рахує двокісткова ІК,
# рухи — ключі «де кисть у цю мить» (простір зброї або камери) плюс пружини віддачі й інерції.
signal event(name: String)

const FN := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const FLASH := 0.055       # спалах, с
const UL := 0.30
const FL := 0.262
const SHOULDER := {"L": Vector3(-0.27, -0.50, 0.02), "R": Vector3(0.20, -0.235, 0.10)}
const POLE := {"L": Vector3(-0.55, -1.0, 0.1), "R": Vector3(0.6, -1.0, 0.15)}
# hip/ads: положення гачка в просторі камери; поворот у градусах; eye: відстань ока до цілика.
# У прицілі око стоїть далі за прикладом, а кут огляду зброї вужчий (fov): ближні частини не роздуває, мушка більша.
const ITEMS := {
	"rifle": {"hip": Vector3(0.105, -0.150, -0.285), "rot": Vector3(1.0, 3.0, -4.0), "rear": Vector3(0, 0.0840, -0.255), "front": Vector3(0, 0.0812, -0.856), "eye": 0.60, "fov": 29.0, "muz": Vector3(0, 0.066, -0.888), "port": Vector3(0.012, 0.066, -0.10), "run": Vector3(-5, 27, 12), "L": "rifle_L", "R": "rifle_R", "kick": 1.0},
	"shotgun": {"hip": Vector3(0.105, -0.158, -0.255), "rot": Vector3(1.0, 3.0, -4.0), "rear": Vector3(0, 0.0900, -0.10), "front": Vector3(0, 0.0775, -0.798), "eye": 0.46, "fov": 35.0, "muz": Vector3(0, 0.060, -0.812), "port": Vector3(0.018, 0.045, -0.13), "run": Vector3(-5, 26, 12), "L": "shotgun_L", "R": "shotgun_R", "kick": 1.35},
	"pistol": {"hip": Vector3(0.072, -0.112, -0.375), "rot": Vector3(1.5, 3.0, -3.0), "rear": Vector3(0, 0.0510, 0.053), "front": Vector3(0, 0.0512, -0.112), "eye": 0.52, "fov": 44.0, "muz": Vector3(0, 0.040, -0.124), "port": Vector3(0.012, 0.045, 0.0), "run": Vector3(-28, 16, 8), "L": "pistol_L", "R": "pistol_R", "kick": 0.75},
	"device": {"hip": Vector3(0.105, -0.108, -0.345), "rot": Vector3(-14, 10, -5), "run": Vector3(-18, 14, -14), "R": "device_R", "kick": 0.0},
	"lid": {"hip": Vector3(-0.105, -0.115, -0.375), "rot": Vector3(16, -24, 12), "run": Vector3(-14, -10, 8), "L": "lid_L", "kick": 0.0},
	"none": {"hip": Vector3(0, -0.3, -0.3), "rot": Vector3.ZERO, "run": Vector3.ZERO, "kick": 0.0},
}

var cur := "none"
var _guns := {}
var _gun: Node3D
var _sk: Skeleton3D
var _bi := {}
var _brest := {}
var _grips := {}
var _parts := {}          # назва -> [вузол, спокій у просторі зброї, матриця батька^-1]
var _par := {"bolt": 0.0, "boltr": 0.0, "slide": 0.0, "pump": 0.0, "mag": 0.0, "trig": 0.0}
var _act := {}
var _hand := {"L": Transform3D(), "R": Transform3D()}
var _fing := {"L": [], "R": []}
var _elbow := {"L": Vector3.ZERO, "R": Vector3.ZERO}
var _off_pos := Vector3.ZERO
var _off_rot := Vector3.ZERO
var _low := 1.0           # 1 — предмет опущений під кадр
var _low_to := 0.0
var _act_low := 0.0       # опущений, бо руки бинтують чи тримають листа
var _next := ""
var _ads := 0.0
var _sprint := 0.0
var _t := 0.0
var _bob := 0.0
var _amp := 0.0
var _air := 0.0
var _vy := 0.0
var _floor_was := true
var _sw := Vector2.ZERO
var _sw_v := Vector2.ZERO
var _move := Vector3.ZERO
var _rec := Vector3.ZERO  # метри назад, градуси підйому й крену
var _rec_v := Vector3.ZERO
var recoil_scale := 1.0
var _moved := false
var _open := false        # затвор карабіна відкрито
var _props := {}
var _held := {}           # що в щіпці: {"L": вузол, "R": вузол}
var _drop: Node3D
var _drop_on := 0.0
var _drop_to := 0.0
var _squeeze := 0.0
var _dev_ang := 0.0
var _dev_str := 0.0
var _needle := 0.0
var _needle_v := 0.0
var _hand_light: OmniLight3D
var _torch := false
var _flash := 0.0          # скільки ще горить спалах, с
var _fl: MeshInstance3D
var _fl_m: ShaderMaterial
var _fl_f := 0
var _w_over := {"L": 0.0, "R": 0.0}

func _ready() -> void:
	var a: Node = load("res://player/vm/arms2.glb").instantiate()
	_sk = a.find_children("*", "Skeleton3D", true, false)[0]
	_sk.get_parent().remove_child(_sk)
	_sk.owner = null
	add_child(_sk)
	_sk.transform = Transform3D()
	a.queue_free()
	VmMats.dress(_sk)
	for i in _sk.get_bone_count():
		_bi[_sk.get_bone_name(i)] = i
		_brest[i] = _sk.get_bone_rest(i).basis.get_rotation_quaternion()
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://player/vm/grips.json"))
	for k in j:
		var h: Array = j[k]["h"]
		var q := []
		for v in j[k]["q"]: q.append(Quaternion(v[0], v[1], v[2], v[3]).normalized())
		_grips[k] = {"side": j[k]["side"], "h": Transform3D(Vector3(h[0], h[1], h[2]), Vector3(h[3], h[4], h[5]), Vector3(h[6], h[7], h[8]), Vector3(h[9], h[10], h[11])), "q": q}
	_load_props()
	_load_guns()
	_hand_light = OmniLight3D.new()
	_hand_light.light_cull_mask = 1 << 10
	_hand_light.omni_range = 1.6
	_hand_light.omni_attenuation = 0.8
	_hand_light.light_energy = 0.55
	_hand_light.light_color = Color(1.0, 0.93, 0.8)
	_hand_light.position = Vector3(0.06, 0.10, -0.02)
	_hand_light.visible = false
	add_child(_hand_light)
	_drop = load("res://player/vm/drop.tscn").instantiate()
	_drop.set("first_person", true)
	add_child(_drop)
	_drop.visible = false
	_make_flash()
	for s in ["L", "R"]:
		_hand[s] = _off(s)
		_fing[s] = _grips["relax_" + s]["q"]
	_show(cur)
	_step(0.0)

# --- Завантаження ------------------------------------------------------------
func _load_props() -> void:
	var p: Node = load("res://player/vm/props.glb").instantiate()
	for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		var n := MeshInstance3D.new()
		n.mesh = m.mesh
		n.name = m.name
		_props[str(m.name)] = n
		n.set_meta("at", m.position)
	p.free()
	for n in ["bandage", "bandage_wrap", "bandage_tail", "iodine", "letter", "round_rifle", "round_shotgun"]:
		add_child(_props[n])
		_props[n].visible = false
	# нитка на кришці в руці висить донизу
	for n in _props:
		var w := Node3D.new()
		w.add_child(_props[n].duplicate())
		VmMats.dress(w)
		for s in _props[n].mesh.get_surface_count(): _props[n].set_surface_override_material(s, w.get_child(0).get_surface_override_material(s))
		VmMats.mark(_props[n])
		w.free()

func _load_guns() -> void:
	for n in ITEMS:
		var g := Node3D.new()
		g.name = "item_" + n
		add_child(g)
		_guns[n] = g
	_import("rifle", "res://assets/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.01, -0.2885)), ["scope", "bullet"])
	_part("bolt_a", "rifle", "_62_bolt_a"); _part("bolt_b", "rifle", "_62_bolt_b")   # саме «bolt_a» є в назві кожного меша (bolt_action…)
	_import("shotgun", "res://assets/people_creatures_props/shotgun_mr133.glb", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.004), Vector3(37.78, 19.8, -116.6) * 0.004), ["Object001"])
	_part("pump", "shotgun", "Object129")
	_import("pistol", "res://assets/models/service_pistol/service_pistol.gltf", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.026, 0.052)), ["pistol_b", "slide_b", "hammer_b", "trigger_b", "magazine_empty", "bullet"])
	_part("slide", "pistol", "slide_a"); _part("mag", "pistol", "magazine_loaded")
	_parts["mag"][1] = Transform3D(Basis(), Vector3(0, 0, -0.1)) * _parts["mag"][1]
	# світла цятка на мушці карабіна: у сутінках чорна мушка на чорному губиться
	var t := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.0019, 0.0026, 0.0008)
	t.mesh = tb
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.86, 0.80, 0.62); tm.roughness = 0.7
	tm.emission_enabled = true; tm.emission = Color(0.86, 0.80, 0.62); tm.emission_energy_multiplier = 0.05
	t.material_override = VmMats.fp(tm)
	VmMats.mark(t)
	t.position = Vector3(0, 0.0800, -0.8490)
	_guns["rifle"].add_child(t)
	# латунна мушка на рушниці
	var b := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.0027; sp.height = 0.0054; sp.radial_segments = 10; sp.rings = 5
	b.mesh = sp
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.85, 0.62, 0.28); bm.metallic = 0.6; bm.roughness = 0.35
	b.material_override = VmMats.fp(bm)
	VmMats.mark(b)
	b.position = Vector3(0, 0.0758, -0.798)
	_guns["shotgun"].add_child(b)
	# Шептун
	for n in ["device", "device_needle", "device_bulb", "device_glass"]:
		_guns["device"].add_child(_props[n])
		_props[n].position = _props[n].get_meta("at")
	# кришка
	_guns["lid"].add_child(_props["lid"])
	var th := Node3D.new()
	th.position = Vector3(0, 0.010, 0.040)
	_guns["lid"].add_child(th)
	th.add_child(_props["lid_thread_world"])
	_props["lid_thread_world"].position = Vector3(0, -0.010, -0.040)
	_props["thread_pivot"] = th

func _import(n: String, path: String, x: Transform3D, hide: Array) -> void:
	var s: Node3D = load(path).instantiate()
	var h := Node3D.new()
	h.transform = x
	h.add_child(s)
	_guns[n].add_child(h)
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		for w in hide:
			if str(m.name).contains(w): m.visible = false
	VmMats.dress_import(h)

func _rel(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D()
	var c: Node = n
	while c != top:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

func _part(key: String, gun: String, pat: String) -> void:
	for m: MeshInstance3D in _guns[gun].find_children("*", "MeshInstance3D", true, false):
		if str(m.name).contains(pat) and m.visible:
			_parts[key] = [m, _rel(m, _guns[gun]), _rel(m.get_parent(), _guns[gun]).affine_inverse()]
			return
	push_warning("нема частини " + pat)

func _set_part(key: String, d: Transform3D) -> void:
	var p: Array = _parts[key]
	p[0].transform = p[2] * d * p[1]

func _show(n: String) -> void:
	for k in _guns: _guns[k].visible = k == n
	cur = n
	_gun = _guns[n]
	_low_to = 0.0

# --- Публічне -----------------------------------------------------------------
func equip(name_: String, instant := false) -> void:
	if not ITEMS.has(name_): name_ = "none"
	if not _throw.is_empty(): _lid_back()
	_open = false
	if instant or _act.is_empty():
		_act = {}
		for k in _par: _par[k] = 0.0
	else: _play({"dur": 0.16})   # руки не стрибають, а за мить вертаються на стару зброю, поки та опускається
	for s in _held.values(): s.visible = false
	_held.clear()
	for n in ["bandage", "bandage_wrap", "bandage_tail", "iodine", "letter"]: _props[n].visible = false
	if instant:
		_flash = 0.0
		_ads = 0.0
		_sprint = 0.0
		_drop_on = 0.0
		_thr_t = 0.0
		_next = ""
		_show(name_)
		_low = 0.0
		_act_low = 0.0
		_off_pos = Vector3.ZERO; _off_rot = Vector3.ZERO
		_rec = Vector3.ZERO; _rec_v = Vector3.ZERO
		_w_over = {"L": 1.0, "R": 1.0}
		_step(0.0)
	else:
		_next = name_
		_low_to = 1.0

func fire() -> void:
	if not ITEMS.has(cur) or ITEMS[cur]["kick"] == 0.0: return
	var back := 0.055
	var rise := 5.5
	if cur == "pistol":
		back = 0.044
		rise = 4.5
	elif cur == "shotgun":
		back = 0.049
		rise = 10.0
	# Пік через 51 мс, перший переліт близько 9%.
	_rec_v += Vector3(back, rise, randf_range(-1.6, 0.9)) * 46.25 * recoil_scale * lerpf(1.0, 0.5, _ads)
	_flash = FLASH * lerpf(1.0, 0.45, _ads)     # крізь приціл спалах коротший: видно, як смикнулась ціль
	_fl_f = 0
	if cur == "pistol":
		_play({"dur": 0.22, "par": {"slide": [[0.0, 0.0], [0.035, 1.0], [0.06, 1.0], [0.12, 0.0]], "trig": [[0.0, 1.0], [0.1, 1.0], [0.2, 0.0]]}, "keep": true,
			"ev": [[0.03, _eject.bind("pistol")]]})
	else:
		_play({"dur": 0.2, "par": {"trig": [[0.0, 1.0], [0.08, 1.0], [0.18, 0.0]]}, "keep": true})

func _make_flash() -> void:
	# дві зірки, навхрест два язики вперед і сяйво; розмір 1 = радіус зірки
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(o: Vector3, x: Vector3, y: Vector3, k: float) -> void:
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(c * 0.5 + Vector2(0.5, 0.5))
			st.set_uv2(Vector2(k, 0))
			st.add_vertex(o + x * c.x + y * c.y)
	add.call(Vector3(0, 0, -0.05), Vector3.RIGHT, Vector3.UP, 0.0)
	add.call(Vector3(0, 0, -0.55), Vector3.RIGHT * 0.6, Vector3.UP * 0.6, 1.0)
	add.call(Vector3(0, 0, -0.95), Vector3.FORWARD, Vector3.UP * 0.55, 2.0)
	add.call(Vector3(0, 0, -0.95), Vector3.FORWARD, Vector3.RIGHT * 0.55, 2.0)
	add.call(Vector3(0, 0, -0.10), Vector3.RIGHT * 2.6, Vector3.UP * 2.6, 3.0)
	_fl_m = ShaderMaterial.new()
	_fl_m.shader = load("res://shaders/vm_flash.gdshader")
	_fl_m.render_priority = 4
	_fl_m.set_shader_parameter("flash", load("res://player/vm/fx/flash.png"))
	_fl_m.set_shader_parameter("zclip", VmMats.ZCLIP)
	_fl_m.set_shader_parameter("power", 0.0)
	_fl = MeshInstance3D.new()
	_fl.mesh = st.commit()
	_fl.material_override = _fl_m
	VmMats.mark(_fl)
	add_child(_fl)
	_fl.visible = false

func _pose_flash(d: float) -> void:
	# Перший кадр завжди видно цілим, хоч би який довгий; далі гасне так швидко, щоб на третьому ціль уже було видно.
	var it: Dictionary = ITEMS[cur]
	if _fl_f > 0: _flash -= d
	if _flash <= 0.0 or not it.has("muz"):
		_fl.visible = false
		return
	var k := minf(_flash / (FLASH * lerpf(1.0, 0.45, _ads)), 1.0)
	var s: float = {"shotgun": 0.30, "pistol": 0.15}.get(cur, 0.23) * lerpf(1.0, 0.62, _ads) * (lerpf(0.55, 0.85, k) if cur == "shotgun" else 0.85 + 0.35 * (1.0 - k)) * randf_range(0.9, 1.1)
	_fl.transform = Transform3D(_gun.transform.basis.orthonormalized() * Basis().scaled(Vector3(s, s, s)), _gun.transform * (it["muz"] as Vector3))
	var power := (5.0 * k * k + 0.4) * (0.5 if Cfg.is_forward() else 1.0)
	if cur == "shotgun" and Game.env: power *= lerpf(1.0, 0.45, Game.env._in)
	_fl_m.set_shader_parameter("power", power)
	_fl_m.set_shader_parameter("seed", Vector3(randi() % 3, randi() % 3, randf() * TAU))
	_fl_m.set_shader_parameter("fov", VmMats.fov)
	_fl.visible = true
	_fl_f += 1

func cycle() -> float:
	if cur == "shotgun":
		# pump.wav: клац назад на 0.11 с, уперед на 0.44 с
		_play({"dur": 0.60, "par": {"pump": [[0.0, 0.0], [0.03, 0.0], [0.13, 1.0], [0.25, 1.0], [0.45, 0.0]]},
			"pos": [[0.13, Vector3(0.0, -0.012, 0.026)], [0.27, Vector3(0.0, -0.014, 0.020)], [0.45, Vector3(0, 0.004, -0.012)], [0.60, Vector3.ZERO]],
			"rot": [[0.13, Vector3(5, 1, -7)], [0.27, Vector3(5.5, 1, -8)], [0.45, Vector3(-1.5, 0, 2)], [0.60, Vector3.ZERO]],
			"ev": [[0.01, "pump"], [0.13, _eject.bind("shotgun")]]})
		return 0.52
	if cur == "rifle":
		_open = false
		# bolt_open.wav: рукоятка на 0.09 с, упор на 0.36 с; bolt_close.wav: рушив на 0.10 с, замкнув на 0.34 с
		_play({"dur": 0.92, "R": _bolt_keys(0.0) + _close_keys(0.45),
			"par": {"boltr": _BR + [[0.60, 1.0], [0.68, 0.0]], "bolt": _BP + [[0.45, 1.0], [0.60, 0.0]]},
			"pos": [[0.12, Vector3(-0.010, -0.022, 0.006)], [0.40, Vector3(-0.014, -0.028, 0.034)], [0.60, Vector3(-0.012, -0.022, -0.006)], [0.90, Vector3.ZERO]],
			"rot": [[0.12, Vector3(3, 1, 7)], [0.40, Vector3(6, 0, 11)], [0.60, Vector3(1, 1, 6)], [0.90, Vector3.ZERO]],
			"ev": [[0.06, "bolt_open"], [0.34, "bolt_close"], [0.38, _eject.bind("rifle")]]})
		return 0.80
	return 0.1

const _BR := [[0.0, 0.0], [0.10, 0.0], [0.17, 1.0]]
const _BP := [[0.0, 0.0], [0.18, 0.0], [0.41, 1.0]]

func _knob(rot: float, pull: float) -> Vector3:
	# Кулька рукоятки затвора: обертається навколо осі затвора й їде назад.
	var c := Vector3(0, 0.0607, 0)
	var k := Vector3(0.0345, 0.0330, -0.0640) - c
	return c + Basis(Vector3.BACK, rot * 1.15) * k + Vector3(0, 0, pull * 0.082)

func _bolt_keys(t: float) -> Array:
	var f := Vector3(-0.62, 0.05, -0.78)
	var n := Vector3(-0.72, -0.68, 0.1)
	var n2 := Vector3(-0.35, -0.93, 0.1)
	return [[t + 0.10, "gun", _knob(0, 0), f, n, "pinch_R"], [t + 0.18, "gun", _knob(1, 0), f, n2, "pinch_R"], [t + 0.41, "gun", _knob(1, 1), f, n2, "pinch_R"]]

func _close_keys(t: float) -> Array:
	var f := Vector3(-0.62, 0.05, -0.78)
	return [[t, "gun", _knob(1, 1), f, Vector3(-0.35, -0.93, 0.1), "pinch_R"], [t + 0.15, "gun", _knob(1, 0), f, Vector3(-0.35, -0.93, 0.1), "pinch_R"], [t + 0.23, "gun", _knob(0, 0), f, Vector3(-0.72, -0.68, 0.1), "pinch_R"], [t + 0.45, "grip"]]

func reload(_count := 1) -> float:
	match cur:
		"rifle":
			var t := 0.0
			var a := {"hold": true, "R": [], "ev": [], "par": {}, "pos": [[0.25, Vector3(-0.030, -0.040, -0.050)]], "rot": [[0.25, Vector3(15, 9, 18)]]}
			if not _open:
				_open = true
				a["R"] = _bolt_keys(0.0)
				a["par"] = {"boltr": _BR.duplicate(), "bolt": _BP.duplicate()}
				a["ev"] = [[0.06, "bolt_open"]]
				t = 0.42
			var f := Vector3(-0.78, 0.10, -0.62)
			var n := Vector3(-0.30, -0.95, 0.10)
			a["R"] += [[t + 0.17, "cam", Vector3(0.17, -0.34, -0.30), Vector3(-0.7, 0.2, -0.7), n, "pinch_R"], [t + 0.33, "gun", Vector3(0.004, 0.108, -0.070), f, n, "pinch_R"], [t + 0.43, "gun", Vector3(0.0, 0.066, -0.070), f, n, "pinch_R"], [t + 0.50, "gun", Vector3(0.012, 0.100, -0.078), f, n, "pinch_R"]]
			a["ev"] += [[t + 0.15, _hold.bind("R", "round_rifle")], [t + 0.27, "shell_in"], [t + 0.44, _unhold.bind("R")]]
			a["dur"] = t + 0.50
			_play(a)
			return a["dur"]
		"shotgun":
			var f2 := Vector3(0.90, 0.10, -0.40)
			var n2 := Vector3(0.05, 1, 0.1)
			_play({"hold": true, "dur": 0.56, "pos": [[0.22, Vector3(-0.030, 0.045, -0.005)], [0.42, Vector3(-0.030, 0.048, -0.012)], [0.52, Vector3(-0.030, 0.045, -0.005)]], "rot": [[0.22, Vector3(16, 10, 26)], [0.42, Vector3(17.5, 10, 25)], [0.52, Vector3(16, 10, 26)]],
				"L": [[0.18, "cam", Vector3(-0.13, -0.33, -0.33), Vector3(0.5, 0.3, -0.8), n2, "pinch_L"], [0.34, "gun", Vector3(0.0, -0.050, -0.070), f2, n2, "pinch_L"], [0.45, "gun", Vector3(0.0, 0.000, -0.122), f2, n2, "pinch_L"], [0.56, "gun", Vector3(-0.01, -0.060, -0.085), f2, n2, "pinch_L"]],
				"ev": [[0.16, _hold.bind("L", "round_shotgun")], [0.29, "shell_in"], [0.45, _unhold.bind("L")]]})
			return 0.56
		"pistol":
			var ax := Vector3(0, -1, 0.27).normalized()
			var mp := Vector3(0, -0.075, 0.070)
			var f3 := Vector3(0.72, 0.42, -0.55)
			var n3 := Vector3(0.25, 0.95, 0.10)
			_play({"dur": 1.62, "pos": [[0.20, Vector3(-0.012, 0.030, 0.035)], [1.02, Vector3(-0.012, 0.030, 0.035)], [1.09, Vector3(-0.012, 0.046, 0.032)], [1.25, Vector3(-0.004, -0.080, -0.070)], [1.42, Vector3(-0.004, -0.070, -0.060)], [1.60, Vector3.ZERO]],
				"rot": [[0.20, Vector3(14, 12, -20)], [1.02, Vector3(15, 12, -20)], [1.09, Vector3(19, 12, -18)], [1.25, Vector3(6, 8, -4)], [1.60, Vector3.ZERO]],
				"par": {"mag": [[0.0, 0.0], [0.24, 0.0], [0.42, 1.0], [0.78, 1.0], [0.86, 0.42], [1.00, 0.10], [1.05, 0.0]], "slide": [[1.20, 0.0], [1.34, 1.0], [1.40, 1.0], [1.45, 0.0]]},
				"L": [[0.20, "gun", mp + ax * 0.012, f3, n3, "pinch_L"], [0.42, "cam", Vector3(-0.10, -0.40, -0.30), f3, n3, "pinch_L"], [0.70, "cam", Vector3(-0.10, -0.40, -0.30), f3, n3, "pinch_L"], [0.86, "gun", mp + ax * 0.066, f3, n3, "pinch_L"], [1.00, "gun", mp + ax * 0.022, f3, n3, "pinch_L"], [1.05, "gun", mp + ax * 0.006, f3, n3, "pinch_L"], [1.20, "gun", Vector3(0, 0.052, 0.060), Vector3(0.78, 0.22, -0.58), Vector3(0.15, -1, -0.1), "pinch_L"], [1.34, "gun", Vector3(0, 0.052, 0.092), Vector3(0.78, 0.22, -0.58), Vector3(0.15, -1, -0.1), "pinch_L"], [1.60, "grip"]],
				"ev": [[0.11, "mag_out"], [0.88, "mag_in"], [1.10, "bolt_close"]]})
			return 1.6
	return 0.5

func cancel_reload() -> void:
	_open = false
	_unhold("L")
	_unhold("R")
	_play({"dur": 0.15})

func reload_end() -> void:
	if cur == "rifle" and _open:
		_open = false
		_play({"dur": 0.64, "R": _close_keys(0.18), "par": {"boltr": [[0.33, 1.0], [0.41, 0.0]], "bolt": [[0.18, 1.0], [0.33, 0.0]]}, "pos": [[0.62, Vector3.ZERO]], "rot": [[0.62, Vector3.ZERO]], "ev": [[0.07, "bolt_close"]]})
	elif cur == "shotgun":
		_play({"dur": 0.34, "L": [[0.32, "grip"]], "pos": [[0.34, Vector3.ZERO]], "rot": [[0.34, Vector3.ZERO]]})

func set_ads(t: float) -> void:
	_ads = t

func motion(vel: Vector3, on_floor: bool, sprint: bool, look: Vector2, delta: float) -> void:
	_moved = true
	var sp := Vector2(vel.x, vel.z).length()
	_sprint = lerpf(_sprint, 1.0 if sprint and on_floor and sp > 2.5 else 0.0, 1.0 - exp(-delta * (9.0 if sprint else 26.0)))
	_amp = lerpf(_amp, clampf(sp / 5.0, 0.0, 1.15) if on_floor else 0.0, 1.0 - exp(-delta * 7.0))
	if on_floor: _bob += sp * delta * lerpf(2.15, 1.75, _sprint)
	_move = _move.lerp(vel, 1.0 - exp(-delta * 6.0))
	if on_floor and not _floor_was: _rec_v.y -= clampf(-_vy * 8.0, 0.0, 60.0)
	_air = lerpf(_air, 0.0 if on_floor else clampf(vel.y * 0.10, -0.5, 0.5), 1.0 - exp(-delta * 8.0))
	_floor_was = on_floor
	_vy = vel.y
	# look — радіани або пікселі миші: беремо як радіани й обрізаємо
	_sw_v += Vector2(clampf(look.x, -0.12, 0.12), clampf(look.y, -0.12, 0.12)) * 9.0
	_step(delta)

func throw_lid() -> float:
	var from_hand := cur == "lid"
	var f := Vector3(0.10, 0.25, -0.96)
	var n := Vector3(0.75, -0.60, -0.1)
	_props["lid"].visible = true
	_thr_t = 0.55
	_play({"dur": 0.74, "keep": true, "L": [[0.09, "cam", Vector3(-0.215, -0.035, -0.255), Vector3(0.25, 0.85, -0.3), Vector3(0.5, 0.25, -0.85), "lid_L"], [0.17, "cam", Vector3(-0.13, 0.005, -0.42), Vector3(0.2, 0.45, -0.87), n, "lid_L"], [0.22, "cam", Vector3(-0.075, -0.045, -0.53), f, n, "open_L"], [0.34, "cam", Vector3(-0.02, -0.16, -0.50), Vector3(0.3, -0.4, -0.86), n, "open_L"], [0.50, "off"], [0.74, "grip" if from_hand else "grip"]],
		"rot": [[0.10, Vector3(1.5, -2, 2)], [0.22, Vector3(-2.5, 2.5, -2)], [0.5, Vector3.ZERO]],
		"ev": [[0.0, _lid_vis.bind(true)], [0.18, _lid_vis.bind(false)], [0.52, _lid_back]]})
	return 0.18
var _throw := {}
var _thr_t := 0.0     # поки летить кришка, Невпадь ховається: ліва рука одна

func _lid_vis(on: bool) -> void:
	if on and cur != "lid":
		_props["lid"].reparent(self, false)
		_props["thread_pivot"].reparent(self, false)
		_props["thread_pivot"].visible = true
		_held["lid"] = _props["lid"]
	_props["lid"].visible = on
	_props["thread_pivot"].visible = on
	_throw["vis"] = on

func _lid_back() -> void:
	_held.erase("lid")
	if _props["lid"].get_parent() == self:
		_props["lid"].reparent(_guns["lid"], false)
		_props["thread_pivot"].reparent(_guns["lid"], false)
	_props["lid"].transform = Transform3D()
	_props["thread_pivot"].position = Vector3(0, 0.010, 0.040)
	_props["lid"].visible = true
	_props["thread_pivot"].visible = true
	_throw = {}

func set_drop(on: bool, squeeze := 0.0) -> void:
	_drop_to = 1.0 if on else 0.0
	_squeeze = squeeze

func set_device(angle: float, strength: float) -> void:
	_dev_ang = angle
	_dev_str = clampf(strength, 0.0, 1.0)

func set_torch(on: bool) -> void:
	# Ліхтар гравця б'є впритул і випалює руки, тож руки з-під нього виводимо й підсвічуємо м'яко самі.
	_torch = on
	if _hand_light: _hand_light.light_color = Color(1.0, 0.93, 0.8) if on else Color(0.70, 0.80, 1.0)
	if get_parent():
		for c in get_parent().get_children():
			if c is SpotLight3D: c.light_cull_mask = c.light_cull_mask & ~(1 << 10)

func use_item(name_: String) -> float:
	match name_:
		"bandage":
			_play({"dur": 1.85, "low": [0.0, 1.62], "over": "bandage",
				"L": [[0.24, "cam", Vector3(0.050, -0.115, -0.395), Vector3(0.86, 0.36, -0.34), Vector3(0.15, -0.75, -0.62), "relax_L"], [1.45, "cam", Vector3(0.060, -0.105, -0.390), Vector3(0.88, 0.34, -0.30), Vector3(0.20, -0.75, -0.60), "hook_L"], [1.72, "off"], [1.85, "grip"]],
				"R": [[0.24, "wind", 0.0], [0.34, "wind", 0.0], [1.40, "wind", 3.0], [1.60, "off"], [1.85, "grip"]],
				"ev": [[0.10, _hold.bind("R", "bandage")], [0.30, _vis.bind("bandage_wrap", true)], [1.55, _unhold.bind("R")], [1.74, _vis.bind("bandage_wrap", false)]]})
			return 1.85
		"iodine":
			_play({"dur": 1.30, "low": [0.0, 1.08], "L": [[0.2, "off"], [1.1, "off"], [1.30, "grip"]],
				"R": [[0.26, "cam", Vector3(0.045, -0.085, -0.335), Vector3(-0.30, 0.62, -0.72), Vector3(-0.55, -0.45, -0.70), "pinch_R"], [0.62, "cam", Vector3(0.040, -0.080, -0.325), Vector3(-0.30, 0.66, -0.69), Vector3(-0.55, -0.45, -0.70), "pinch_R"], [0.84, "cam", Vector3(0.015, -0.065, -0.150), Vector3(-0.55, 0.80, -0.1), Vector3(-0.3, -0.2, 0.9), "pinch_R"], [1.02, "off"], [1.30, "grip"]],
				"ev": [[0.0, _hold.bind("R", "iodine")], [0.98, _unhold.bind("R")]]})
			return 1.25
		"letter":
			_props["letter"].visible = true
			_play({"dur": 3.40, "low": [0.0, 3.05], "over": "letter",
				"L": [[0.0, "letter", Vector3(-0.062, 0.030, 0.0), "lid_L"], [3.0, "letter", Vector3(-0.062, 0.030, 0.0), "lid_L"], [3.38, "grip"]],
				"R": [[0.0, "letter", Vector3(0.062, 0.030, 0.0), "lid_R"], [3.0, "letter", Vector3(0.062, 0.030, 0.0), "lid_R"], [3.38, "grip"]],
				"par": {"letter": [[0.0, 1.0], [0.38, 0.0], [2.72, 0.0], [3.02, 1.0]]}, "ev": [[3.03, _vis.bind("letter", false)]]})
			return 3.3
	return 0.6

func muzzle() -> Transform3D:
	# Руки мають свій кут огляду, тож дуло для світу треба посунути, щоб спалах ліг точно на ствол.
	if not is_inside_tree(): return Transform3D()
	var it: Dictionary = ITEMS[cur]
	var g := _gun.transform
	return global_transform * _to_world_fov(Transform3D(g.basis.orthonormalized(), g * (it["muz"] as Vector3) if it.has("muz") else Vector3(0.05, -0.08, -0.7)))

func _to_world_fov(x: Transform3D) -> Transform3D:
	var c := get_parent() as Camera3D
	var k := tan(deg_to_rad(c.fov if c else 72.0) * 0.5) / tan(deg_to_rad(VmMats.fov) * 0.5)
	return Transform3D(x.basis, Vector3(x.origin.x * k, x.origin.y * k, x.origin.z))

func _eject(kind: String) -> void:
	if not is_inside_tree() or not ITEMS[cur].has("port"): return   # зброю вже змінили
	var g := _gun.transform
	Fx.casing(global_transform * _to_world_fov(Transform3D(g.basis.orthonormalized(), g * (ITEMS[cur]["port"] as Vector3) + g.basis.x * 0.02)), kind)

func _vis(n: String, on: bool) -> void:
	_props[n].visible = on

func _hold(side: String, n: String) -> void:
	_held[side] = _props[n]
	_props[n].visible = true

func _unhold(side: String) -> void:
	if _held.has(side):
		_held[side].visible = false
		_held.erase(side)

# --- Рушій дій ----------------------------------------------------------------
func _play(a: Dictionary) -> void:
	# keep: не чіпати рук і зміщення, яких дія не згадує
	if a.has("keep") and not _act.is_empty() and _act.has("dur") and not a.has("L"):
		# дрібна дія поверх (спуск, затвор пістолета) — просто замінює стару
		pass
	if not _throw.is_empty(): _lid_back()     # кидок перервано — кришка не має лишитись у руці
	a["t"] = 0.0
	a["i"] = 0
	for s in ["L", "R"]:
		# руку, яку лишила на півдорозі попередня дія, нова м'яко вертає на місце
		if a.has(s): a[s] = [[0.0, "snap", _hand[s], _fing[s]]] + a[s]
		elif _act.has(s): a[s] = [[0.0, "snap", _hand[s], _fing[s]], [0.15, "grip"]]
	for k in ["pos", "rot"]:
		var v0 := _off_pos if k == "pos" else _off_rot
		a[k] = [[0.0, v0]] + a.get(k, [[0.12, Vector3.ZERO]])
	var pr: Dictionary = a.get("par", {})
	for k in _par:
		if not pr.has(k) and _par[k] != 0.0 and not (k in ["bolt", "boltr"] and _open): pr[k] = [[0.0, _par[k]], [0.08, 0.0]]
	a["par"] = pr
	a["ev"] = a.get("ev", [])
	_act = a

func _curve(keys: Array, t: float):
	if t <= keys[0][0]: return keys[0][1]
	for i in range(1, keys.size()):
		if t < keys[i][0]:
			var a: float = keys[i - 1][0]
			var f := smoothstep(0.0, 1.0, (t - a) / maxf(keys[i][0] - a, 0.0001))
			return lerp(keys[i - 1][1], keys[i][1], f)
	return keys[-1][1]

func _fn(f: Vector3, n: Vector3) -> Basis:
	# пальці вздовж f, долоня дивиться на n
	var z := -f.normalized()
	var y := -n
	y = (y - z * y.dot(z)).normalized()
	return Basis(y.cross(z), y, z)

func _off(s: String) -> Transform3D:
	var k := -1.0 if s == "L" else 1.0
	return Transform3D(_fn(Vector3(-0.2 * k, 0.35, -0.9), Vector3(-0.3 * k, -0.9, 0)), Vector3(0.20 * k, -0.50, -0.16)) * _grips["relax_" + s]["h"]

func _default(s: String) -> Array:
	var it: Dictionary = ITEMS[cur]
	if it.has(s):
		var g: Dictionary = _grips[it[s]]
		var x := _gun.transform
		if cur == "shotgun" and s == "L": x = x * Transform3D(Basis(), Vector3(0, 0, _par["pump"] * 0.088))
		if s == "R" and _ads > 0.0 and cur != "pistol":
			# у прицілі кисть з'їжджає довкола шийки приклада вниз, щоб не застувати
			var c := Vector3(0, 0.012, 0.06)
			var rb := Basis(Vector3.BACK, -0.62 * _ads)
			x = x * Transform3D(rb, c - rb * c + Vector3(0.0, -0.012, 0.0) * _ads)
		return [x * g["h"], g["q"]]
	return [_off(s), _grips["relax_" + s]["q"]]

func _key(k: Array, s: String) -> Array:
	match k[1]:
		"snap": return [k[2], k[3]]
		"grip": return _default(s)
		"off": return [_off(s), _grips["relax_" + s]["q"]]
		"gun", "cam":
			var g: Dictionary = _grips[k[5]]
			var x := Transform3D(_fn(k[3], k[4]), k[2])
			if k[1] == "gun": x = _gun.transform * x
			return [x * g["h"], g["q"]]
		"letter":
			var g2: Dictionary = _grips[k[3]]
			return [_props["letter"].transform * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), k[2]) * g2["h"], g2["q"]]
		"wind":
			# рулон бинта ходить колами навколо лівого передпліччя
			var w: Vector3 = _hand["L"].origin
			var ax: Vector3 = (_elbow["L"] - w).normalized()
			var an: float = k[2] * TAU + 0.6
			var u := ax.cross(Vector3(0, 0, 1)).normalized()
			var c: Vector3 = w + ax * (0.045 + 0.017 * k[2]) + (u * cos(an) + ax.cross(u) * sin(an)) * 0.082
			var g3: Dictionary = _grips["pinch_R"]
			return [Transform3D(_fn(Vector3(-0.72, 0.15, -0.60), Vector3(-0.55, -0.70, -0.25)), c) * g3["h"], g3["q"]]
	return _default(s)

func _mix(a: Array, b: Array, f: float) -> Array:
	var x: Transform3D = a[0]
	var y: Transform3D = b[0]
	var q := []
	for i in 15: q.append((a[1][i] as Quaternion).slerp(b[1][i], f))
	return [Transform3D(Basis(x.basis.get_rotation_quaternion().slerp(y.basis.get_rotation_quaternion(), f)), x.origin.lerp(y.origin, f)), q]

func _hand_at(s: String) -> Array:
	if not _act.has(s): return _default(s)
	var ks: Array = _act[s]
	var t: float = _act["t"]
	if t >= ks[-1][0]: return _key(ks[-1], s)
	for i in range(1, ks.size()):
		if t < ks[i][0]:
			var t0: float = ks[i - 1][0]
			var f := smoothstep(0.0, 1.0, (t - t0) / maxf(ks[i][0] - t0, 0.0001))
			if ks[i][1] == "wind" and ks[i - 1][1] == "wind": return _key([0, "wind", lerpf(ks[i - 1][2], ks[i][2], (t - t0) / (ks[i][0] - t0))], s)
			return _mix(_key(ks[i - 1], s), _key(ks[i], s), f)
	return _default(s)

func _process(d: float) -> void:
	if _moved:
		_moved = false
		return
	motion(Vector3.ZERO, true, false, Vector2.ZERO, d / maxf(Engine.time_scale, 0.01))
	_moved = false

func _step(d: float) -> void:
	if _sk == null: return
	_t += d
	# зміна предмета
	_low = move_toward(_low, _low_to, d * (7.5 if _low_to > 0.5 else 3.2))
	if _next != "" and _low >= 0.99:
		_show(_next)
		_next = ""
	var low_to := 0.0
	# дія
	if not _act.is_empty():
		_act["t"] += d
		var t: float = _act["t"]
		_off_pos = _curve(_act["pos"], t)
		_off_rot = _curve(_act["rot"], t)
		for k in _act["par"]: _par[k] = _curve(_act["par"][k], t)
		var ev: Array = _act["ev"]
		var me := _act
		while me["i"] < ev.size() and t >= ev[me["i"]][0]:
			var e = ev[me["i"]][1]
			me["i"] += 1
			if e is Callable: e.call()
			else: event.emit(e)
			if _act != me: break
		if me.has("low"):
			low_to = smoothstep(me["low"][0], me["low"][0] + 0.2, t) * (1.0 - smoothstep(me["low"][1], me["low"][1] + 0.22, t))
		if _act == me and t >= me["dur"] and me["i"] >= ev.size() and not me.has("hold"): _act = {}
	else:
		# дію обірвано (зміна зброї посеред заряджання): зброя спокійно вертається на місце
		_off_pos = _off_pos.lerp(Vector3.ZERO, 1.0 - exp(-d * 12.0))
		_off_rot = _off_rot.lerp(Vector3.ZERO, 1.0 - exp(-d * 12.0))
	_act_low = move_toward(_act_low, low_to, d * 7.5)   # і тоді, коли дію перебила інша
	# пружини: крок дрібний, щоб не вибухали на низьких к/с
	var n := clampi(ceili(d / 0.008), 1, 12)
	var h := minf(d, 0.1) / n
	for i in n:
		_sw_v += (-_sw * 190.0 - _sw_v * 20.0) * h
		_sw += _sw_v * h
	# Точний крок загаслої пружини, однаковий на всіх частотах кадрів.
	var c := cos(18.0 * d)
	var s := sin(18.0 * d) / 18.0
	var decay := exp(-14.0 * d)
	var old := _rec
	_rec = (old * (c + 14.0 * s) + _rec_v * s) * decay
	_rec_v = (_rec_v * (c - 14.0 * s) - old * (520.0 * s)) * decay
	_light_hands()
	_set_fov()
	_pose_gun(d, _act_low)
	_pose_parts()
	_pose_hands(d)
	_pose_props(d)
	_pose_flash(d)

func _light_hands() -> void:
	# без ліхтаря в кімнаті руки не чорні діри: ледь помітний холодний відсвіт
	var k: float = 0.55 if _torch else (0.30 * float(Game.env._in) if Game.env else 0.0)
	_hand_light.visible = k > 0.01
	_hand_light.light_energy = k

func _set_fov() -> void:
	var f := lerpf(VmMats.FOV, ITEMS[cur].get("fov", VmMats.FOV), _ads)
	if absf(f - VmMats.fov) < 0.01: return
	VmMats.set_fov(f)
	_drop.call("set_fov", f)

func _pose_gun(_d: float, act_low: float) -> void:
	var it: Dictionary = ITEMS[cur]
	var a := _ads if it.has("rear") else 0.0
	var free := 1.0 - a
	var hip := Transform3D(Basis.from_euler(it["rot"] * (PI / 180.0)), it["hip"])
	var x := hip
	if a > 0.0:
		var r: Vector3 = it["rear"]
		var fr: Vector3 = it["front"]
		var dir := (fr - r).normalized()
		var b := Basis(Quaternion(dir, Vector3.FORWARD))
		var aim := Transform3D(b, Vector3(0, 0, -it["eye"]) - b * r)
		x = Transform3D(Basis(hip.basis.get_rotation_quaternion().slerp(aim.basis.get_rotation_quaternion(), a)), hip.origin.lerp(aim.origin, a) + Vector3(0, -0.022, 0.0) * sin(a * PI))
	# хода: вісімка, на бігу ширше
	var am := _amp * lerpf(1.0, 0.10, a)
	var run := _sprint * free
	var s1 := sin(_bob)
	var c2 := cos(_bob * 2.0)
	var p := Vector3(s1 * 0.0085 * (1.0 + run * 1.9), (c2 * 0.0060 - 0.005) * (1.0 + run * 1.5), absf(s1) * 0.006) * am
	var ro := Vector3(c2 * 0.55 * (1.0 + run), s1 * 0.9 * (1.0 + run * 1.6), s1 * -1.5 * (1.0 + run)) * am
	# дихання
	var br := lerpf(1.0, 0.22, a)
	p += Vector3(sin(_t * 0.83) * 0.0011, sin(_t * 1.55) * 0.0022, 0) * br
	ro += Vector3(sin(_t * 1.55 + 0.7) * 0.28, sin(_t * 0.71) * 0.22, sin(_t * 0.93) * 0.25) * br
	# інерція від миші та руху вбік
	var sw := _sw * lerpf(1.0, 0.28, a)
	p += Vector3(-sw.x * 0.10, sw.y * 0.09, 0)
	ro += Vector3(-sw.y * 26.0, -sw.x * 30.0, -sw.x * 34.0)
	ro.z += -_move.x * 0.9 * free
	p.x += -_move.x * 0.0022 * free
	p.y += -_air * 0.05 * free
	ro.x += _air * 9.0 * free
	# біг: зброя навскоси
	if run > 0.001:
		ro += (it["run"] as Vector3) * run
		p += Vector3(-0.018, -0.030, 0.030) * run
	# віддача
	# У рушниці зап'ястя ближче до ока, особливо на ходу.
	p.z += minf(_rec.x, 0.05 if cur == "shotgun" else 0.075)
	p.y += _rec.y * 0.0007 * free
	ro.x += _rec.y
	ro.z += _rec.z
	ro.y += _rec.z * 0.35
	# дії
	p += _off_pos
	ro += _off_rot
	# сховано
	var lw := maxf(smoothstep(0.0, 1.0, _low), act_low)
	p += Vector3(0.02, -0.34, 0.06) * lw
	ro += Vector3(-34, 14, 10) * lw
	# оберт навколо точки біля плеча, щоб ствол ходив, а приклад стояв
	var piv := x * Vector3(0, -0.02, 0.10)
	var rb := Basis.from_euler(ro * (PI / 180.0))
	x = Transform3D(rb * x.basis, piv + rb * (x.origin - piv) + p)
	_gun.transform = x

func _pose_parts() -> void:
	if cur == "rifle":
		var c := Vector3(0, 0.0607, 0)
		var rb := Basis(Vector3.BACK, _par["boltr"] * 1.15)
		var pull := Vector3(0, 0, _par["bolt"] * 0.082)
		_set_part("bolt_a", Transform3D(rb, c - rb * c + pull))
		_set_part("bolt_b", Transform3D(Basis(), pull))
	elif cur == "shotgun":
		_set_part("pump", Transform3D(Basis(), Vector3(0, 0, _par["pump"] * 0.088)))
	elif cur == "pistol":
		_set_part("slide", Transform3D(Basis(), Vector3(0, 0, _par["slide"] * 0.036)))
		var m: float = _par["mag"]
		_set_part("mag", Transform3D(Basis(Vector3.RIGHT, m * m * 0.35), Vector3(0, -1, 0.27).normalized() * m * 0.16 + Vector3(0, -m * m * 0.25, 0)))
		_parts["mag"][0].visible = m < 0.98

func _pose_hands(d: float) -> void:
	if _props["letter"].visible:
		var l: float = _par.get("letter", 0.0)
		_props["letter"].transform = Transform3D(Basis.from_euler(Vector3(-0.20 + sin(_t * 1.1) * 0.012 - l * 0.9, sin(_t * 0.7) * 0.02 - 0.04, 0.03)), Vector3(0.0 + sin(_t * 0.8) * 0.002, -0.060 - l * 0.33 + sin(_t * 1.5) * 0.002, -0.315))
	for s in ["L", "R"]:
		var r := _hand_at(s)
		if s == "L":
			_thr_t = maxf(_thr_t - d, 0.0)
			_drop_on = 0.0 if _thr_t > 0.0 else move_toward(_drop_on, _drop_to, d * 3.4)
			var w := smoothstep(0.0, 1.0, _drop_on)
			if w > 0.001:
				var g: Dictionary = _grips["open_L"]
				var sq: Array = _grips["squeeze_L"]["q"]
				var tr := sin(_t * 21.0) * 0.0009 * _squeeze
				var x := Transform3D(_fn(Vector3(0.34, 0.30, -0.89), Vector3(0.10, 1.0, 0.26)), Vector3(-0.150 + sin(_t * 0.9) * 0.002, -0.158 - (1.0 - w) * 0.30 + sin(_t * 1.4) * 0.003 + tr, -0.300 * lerpf(1.0, tan(deg_to_rad(VmMats.FOV * 0.5)) / tan(deg_to_rad(VmMats.fov * 0.5)), 0.85)))
				# grips: open_L уже повернута долонею вгору, тому рамка тут — самої кисті
				var hb := _wrist(Vector3(0.34, 0.30, -0.89), Vector3(0.10, 1.0, 0.26))
				var q := []
				for i in 15: q.append((g["q"][i] as Quaternion).slerp(sq[i], _squeeze * 0.62 + sin(_t * 1.3 + i) * 0.012))
				r = _mix(r, [Transform3D(hb, x.origin), q], w)
		_hand[s] = r[0]
		_fing[s] = r[1]
		_solve(s, r[0], r[1])
	# обмотка сидить на лівому передпліччі
	if _props["bandage_wrap"].visible:
		var wr: Transform3D = _hand["L"]
		var y: Vector3 = (wr.origin - _elbow["L"]).normalized()
		var z: Vector3 = (wr.basis.z - y * wr.basis.z.dot(y)).normalized()
		var k := clampf(((_act.get("t", 9.0) as float) - 0.30) / 1.05, 0.05, 1.0) if _act.has("over") else 1.0
		_props["bandage_wrap"].transform = Transform3D(Basis(y.cross(z), y, z) * Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -k, 0)), wr.origin - y * 0.026 * (1.0 - k))

func _wrist(f: Vector3, n: Vector3) -> Basis:
	# базис самої кісткі кисті: Y — пальці, Z — тильний бік
	var y := f.normalized()
	var z := -n
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

func _solve(s: String, w: Transform3D, q: Array) -> void:
	var sh: Vector3 = SHOULDER[s]
	if s == "R" and cur != "pistol": sh = sh.lerp(Vector3(0.13, -0.47, 0.16), _ads)
	elif cur == "pistol": sh += Vector3(0.05 if s == "R" else -0.05, -0.22, 0.04) * _ads
	else: sh += Vector3(0.0, -0.26, 0.0) * _ads     # у прицілі ліве передпліччя йде вниз, а не вбік через кадр
	var dv := w.origin - sh
	var l := dv.length()
	var mx := (UL + FL) * 0.985
	if l > mx:
		sh = w.origin - dv / l * mx
		l = mx
	var dir := (w.origin - sh) / l
	var ca := clampf((UL * UL + l * l - FL * FL) / (2.0 * UL * l), -1.0, 1.0)
	var pole: Vector3 = POLE[s]
	if s == "R" and cur != "pistol": pole = pole.lerp(Vector3(0.25, -1.0, 0.3), _ads)
	# лікоть тягнеться туди, куди дивиться зап'ястя, щоб кисть не ламалась
	var back := -w.basis.y
	back.y = minf(back.y, 0.0)
	pole = pole.normalized() + back * 0.35
	var pp := pole - dir * pole.dot(dir)
	pp = pp.normalized() if pp.length_squared() > 0.0001 else Vector3.DOWN
	var e := sh + dir * UL * ca + pp * UL * sqrt(maxf(0.0, 1.0 - ca * ca))
	_elbow[s] = e
	var fy := (w.origin - e).normalized()
	var hz := w.basis.z
	var tz := (hz - fy * hz.dot(fy)).normalized()
	var tb := Basis(fy.cross(tz), fy, tz)
	var uy := (e - sh).normalized()
	var uz := (tz - uy * tz.dot(uy)).normalized()
	_bone("Upper_" + s, Transform3D(Basis(uy.cross(uz), uy, uz), e - uy * UL))
	_bone("Fore_" + s, Transform3D(tb, w.origin - fy * FL))
	_bone("Twist_" + s, Transform3D(tb, w.origin - fy * FL * 0.4))
	_bone("Hand_" + s, w)
	var trig: float = _par["trig"] if s == "R" else 0.0
	for i in 15:
		var b: int = _bi["%s%d_%s" % [FN[i / 3], i % 3 + 1, s]]
		var r: Quaternion = q[i]
		if trig > 0.0 and i == 4: r = r * Quaternion(Vector3.RIGHT, -0.20 * trig)
		_sk.set_bone_pose_rotation(b, _brest[b] * r)

func _bone(n: String, x: Transform3D) -> void:
	var b: int = _bi[n]
	_sk.set_bone_pose_position(b, x.origin)
	_sk.set_bone_pose_rotation(b, x.basis.get_rotation_quaternion())

func _pose_props(d: float) -> void:
	for s in ["L", "R"]:
		if _held.has(s):
			var o: Node3D = _held[s]
			var fr: Transform3D = _hand[s] * _grips["pinch_" + s]["h"].affine_inverse()
			if o == _props["bandage"]: o.transform = fr
			elif o == _props["iodine"]: o.transform = fr * Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(0, 0, -0.030))
			else: o.transform = Transform3D(_gun.transform.basis.orthonormalized(), fr.origin)   # набій завжди вздовж ствола
	# кришка
	if cur == "lid" or _held.has("lid"):
		var lx: Transform3D = _hand["L"] * _grips["lid_L"]["h"].affine_inverse()
		if _held.has("lid"):
			_props["lid"].transform = lx
			_props["thread_pivot"].position = lx * Vector3(0, 0.010, 0.040)
		elif _throw.has("vis"):
			_props["lid"].transform = _gun.transform.affine_inverse() * lx
			_props["thread_pivot"].position = _props["lid"].transform * Vector3(0, 0.010, 0.040)
		# нитка висить донизу й відстає від руки
		var par: Transform3D = Transform3D() if _held.has("lid") else _gun.transform
		var down := (Vector3(0, -1, 0) + Vector3(-_sw.x * 1.6 - _move.x * 0.05 + sin(_t * 1.7) * 0.05, 0, _sw.y * 1.2 + _move.z * 0.05 + sin(_t * 1.2) * 0.04)).normalized()
		var dl := (par.basis.inverse() * (global_basis.inverse() * Vector3.DOWN * 0.8 + down * 0.4)).normalized() if is_inside_tree() else down
		var x := Vector3.UP.cross(dl)
		if x.length_squared() < 0.001: x = Vector3.RIGHT
		x = x.normalized()
		_props["thread_pivot"].basis = Basis(x, dl.cross(x), dl)
	# Шептун
	if cur == "device":
		var tr := (1.0 - _dev_str) * 0.35 + 0.02
		var goal := _dev_ang + sin(_t * 23.0) * 0.025 * (0.4 + _dev_str) + (sin(_t * 3.1) + sin(_t * 5.3 + 1.0) * 0.7 + sin(_t * 1.17) * 1.4) * tr
		var e := wrapf(goal - _needle, -PI, PI)
		for i in 4:
			_needle_v += (e * 90.0 - _needle_v * 9.0) * d * 0.25
			_needle += _needle_v * d * 0.25
			e = wrapf(goal - _needle, -PI, PI)
		_props["device_needle"].rotation.z = -_needle
		var bl: StandardMaterial3D = VmMats.mat("vm_bulb")
		var pulse := pow(maxf(0.0, sin(_t * lerpf(3.0, 16.0, _dev_str))), 3.0)
		bl.emission_energy_multiplier = 0.1 + pulse * lerpf(0.5, 5.0, _dev_str)
		(VmMats.mat("vm_dial") as StandardMaterial3D).emission_energy_multiplier = 0.05 + 0.10 * _dev_str
	# Невпадь
	_drop.visible = _drop_on > 0.02
	if cur == "lid": _guns["lid"].visible = not _drop.visible     # одна долоня — одна річ
	if _drop.visible:
		var hx: Transform3D = _hand["L"]
		var c := hx * Vector3(-0.004, 0.078, -0.064 - sin(_t * 1.1) * 0.003 + _squeeze * 0.012)
		_drop.position = _drop.position.lerp(c, 1.0 - exp(-d * 22.0)) if _drop.position.distance_to(c) < 0.25 else c
		_drop.call("set_squeeze", _squeeze, smoothstep(0.35, 1.0, _drop_on))
