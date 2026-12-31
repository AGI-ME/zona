extends Node
# Ефекти: іскри, пил, тріски, бризки, кров, спалах, дим, трасери, гільзи, сліди куль.
# Усе з пулів: два мультимеші часток (рух рахує шейдер), мультимеш слідів, два мультимеші гільз, чотири лампи.
const N_MIX := 512
const N_ADD := 256
const N_DECAL := 160
const N_CASE := 32
const N_LIGHT := 4
const DIR := "res://player/vm/fx/"

var _now := 0.0
var _mix: MultiMesh
var _add: MultiMesh
var _dec: MultiMesh
var _mix_n: MultiMeshInstance3D
var _add_n: MultiMeshInstance3D
var _dec_n: MultiMeshInstance3D
var _mix_m: ShaderMaterial
var _add_m: ShaderMaterial
var _dec_m: ShaderMaterial
var _i_mix := 0
var _i_add := 0
var _i_dec := 0
var _dec_count := 0
var _mix_until := 1.5
var _add_until := 1.5
var _lights: Array[OmniLight3D] = []
var _l_pow: PackedFloat32Array = [0, 0, 0, 0]
var _l_dec: PackedFloat32Array = [1, 1, 1, 1]
var _i_light := 0
var _cases := []          # дві групи: латунь і пластикові набої рушниці
var _root: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_root = Node3D.new()
	_root.name = "FxRoot"
	_root.top_level = true
	add_child(_root)
	if not ResourceLoader.exists("res://shaders/fx_mix.gdshader") or not ResourceLoader.exists(DIR + "atlas.png"): return
	var at: Texture2D = load(DIR + "atlas.png")
	_mix_m = _mat("res://shaders/fx_mix.gdshader", {"atlas": at})
	_mix_m.render_priority = 2
	_add_m = _mat("res://shaders/fx_add.gdshader", {"atlas": at, "flash": load(DIR + "flash.png")})
	_add_m.render_priority = 3
	_dec_m = _mat("res://shaders/fx_decal.gdshader", {"atlas": load(DIR + "decals.png")})
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mix = _mm(q, N_MIX); _mix_n = _mmi(_mix, _mix_m)
	_add = _mm(q, N_ADD); _add_n = _mmi(_add, _add_m)
	_dec = _mm(q, N_DECAL); _dec_n = _mmi(_dec, _dec_m)
	_dec.visible_instance_count = 0
	_dec_n.visible = false
	for i in N_LIGHT:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.omni_attenuation = 1.4
		l.light_specular = 0.6
		l.light_volumetric_fog_energy = 0.6
		l.visible = false
		_root.add_child(l)
		_lights.append(l)
	_cases = [_case_group(Color(0.86, 0.6, 0.26), false), _case_group(Color(0.55, 0.05, 0.035), true)]

func _mat(p: String, par: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(p)
	for k in par: m.set_shader_parameter(k, par[k])
	return m

func _mm(mesh: Mesh, n: int, extra := true) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = extra
	m.use_custom_data = extra
	m.mesh = mesh
	m.instance_count = n
	if extra:
		for i in n: m.set_instance_custom_data(i, Color(-1000, 0, 0, 0))
	return m

func _mmi(m: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 200, 800))
	_root.add_child(n)
	return n

func _process(d: float) -> void:
	if _mix == null: return
	_now += d
	_mix_n.visible = _now < _mix_until
	_add_n.visible = _now < _add_until
	if _mix_n.visible: _mix_m.set_shader_parameter("now", _now)
	if _add_n.visible: _add_m.set_shader_parameter("now", _now)
	if _dec_n.visible: _dec_m.set_shader_parameter("now", _now)
	var rd := d / maxf(Engine.time_scale, 0.01)   # спалах і під Невпаддю лишається миттю
	for i in N_LIGHT:
		if _l_pow[i] <= 0.0: continue
		_l_pow[i] -= rd * _l_dec[i]
		_lights[i].light_energy = maxf(_l_pow[i], 0.0)
		if _l_pow[i] <= 0.0: _lights[i].visible = false
	for g in _cases: _case_step(g, minf(d, 0.05))

# --- Частки -----------------------------------------------------------------
func _p(pos: Vector3, vel: Vector3, s0: float, s1: float, grav: float, drag: float, life: float, floor_y: float, col: Color, cell: int, rnd: float, mode := 0) -> void:
	_mix.set_instance_transform(_i_mix, Transform3D(vel, Vector3(s0, s1, grav), Vector3(drag, life, floor_y), pos))
	_mix.set_instance_color(_i_mix, col)
	_mix.set_instance_custom_data(_i_mix, Color(_now, cell, rnd, mode))
	_i_mix = (_i_mix + 1) % N_MIX
	_mix_until = maxf(_mix_until, _now + life + 0.05)

func _g(pos: Vector3, vel: Vector3, s0: float, s1: float, grav: float, drag: float, life: float, floor_y: float, col: Color, cell: int, rnd: float, mode := 1) -> void:
	_add.set_instance_transform(_i_add, Transform3D(vel, Vector3(s0, s1, grav), Vector3(drag, life, floor_y), pos))
	_add.set_instance_color(_i_add, col)
	_add.set_instance_custom_data(_i_add, Color(_now, cell, rnd, mode))
	_i_add = (_i_add + 1) % N_ADD
	_add_until = maxf(_add_until, _now + life + 0.05)

func _light(pos: Vector3, col: Color, energy: float, rng: float, secs: float) -> void:
	var l := _lights[_i_light]
	l.global_position = pos
	l.light_color = col
	l.omni_range = rng
	l.light_energy = energy
	l.visible = true
	_l_pow[_i_light] = energy
	_l_dec[_i_light] = energy / secs
	_i_light = (_i_light + 1) % N_LIGHT

func _cone(n: Vector3, spread: float) -> Vector3:
	var r := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	return (n + r * spread).normalized()

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var w := get_viewport().get_world_3d()
	if w == null: return {}
	var s := w.direct_space_state
	if s == null: return {}
	return s.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func _floor(p: Vector3) -> float:
	var h := _ray(p + Vector3(0, 0.05, 0), p - Vector3(0, 6, 0))
	return h["position"].y if h.has("position") else p.y - 6.0

func _lod(pos: Vector3) -> float:
	# Далекі влучання коштують менше.
	var c := get_viewport().get_camera_3d()
	if c == null: return 1.0
	var k: float = [0.55, 0.75, 1.0, 1.3][Cfg.quality]
	return k * clampf(1.4 - c.global_position.distance_to(pos) / 45.0, 0.3, 1.0)

func _far(pos: Vector3) -> float:
	# Те, що за десять-двадцять метрів, трохи більше: інакше влучання там лише кілька пікселів.
	var c := get_viewport().get_camera_3d()
	return clampf(c.global_position.distance_to(pos) / 9.0, 1.0, 2.8) if c else 1.0

func _tint(c: Color, lo: float, hi: float) -> Color:
	var k := randf_range(lo, hi)
	return Color(c.r * k, c.g * k, c.b * k, c.a)

# --- Публічне ----------------------------------------------------------------
func pine_break(pos: Vector3, dir: Vector3, struck: bool) -> void:
	if _mix == null: return
	for i in 12:
		_p(pos, _cone(dir, 1.2) * randf_range(1.5, 6.0), randf_range(0.009, 0.019), 0.007, 9.0, 1.2, 1.1, -999, _tint(Color("563925"), 0.65, 1.1), 7, randf())
	puff(pos, Color(0.31, 0.24, 0.17, 0.38), 0.65)
	if not struck: return
	# Режим 0 не витягує іскру за швидкістю й не розширює її вдалині.
	for i in 9:
		_g(pos, _cone(dir, 1.1) * randf_range(2.0, 7.0), 0.014, 0.003, 8.0, 1.2, randf_range(0.18, 0.48), -999, Color(2.6, 1.5, 0.6), 4, randf(), 0)

var _imp_t := -1.0
func impact(pos: Vector3, normal: Vector3, surface := "concrete") -> void:
	if _mix == null: return
	var n := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	var k := _lod(pos)
	var o := pos + n * 0.03
	var fy := pos.y if n.y > 0.7 else _floor(o + n * 0.1)
	# дріб б'є дев'ятьма шротинами в один кадр: пилу на кожну менше, щоб не заливати екран прозорим
	var many := _now == _imp_t
	_imp_t = _now
	if many: k *= 0.45
	var z := _far(pos)
	var dz := lerpf(1.0, z, 0.4)
	if surface == "brick" and Game.moment == 4: surface = "plaster"   # у школі цегла під тиньком
	match surface:
		"metal":
			for i in int(20 * k) + 5:
				_g(o, _cone(n, 0.85) * randf_range(3.0, 14.0), 0.006 * z, 0.002 * z, 9.0, 1.2, randf_range(0.18, 0.75), fy, Color(1.0, randf_range(0.5, 0.8), 0.28) * randf_range(2.0, 5.0), 4, 0.022)
			_g(o, Vector3.ZERO, 0.17 * z, 0.06 * z, 0, 1, 0.07, -999, Color(1.0, 0.75, 0.4) * 2.6, 14, randf(), 3)
			for i in 3: _p(o, _cone(n, 0.3) * randf_range(0.3, 1.3), 0.05, 0.30 * z, -0.1, 2.5, randf_range(0.5, 1.0), -999, Color(0.5, 0.5, 0.51, 0.34), i, randf())
			_light(o + n * 0.15, Color(1.0, 0.7, 0.4), 1.6, 3.5, 0.09)
			decal(pos, n, 2, randf_range(0.022, 0.03) * dz)
		"wood":
			for i in int(13 * k) + 5:
				_p(o, _cone(n, 0.7) * randf_range(1.5, 7.0), randf_range(0.014, 0.04) * z, 0.014 * z, 9.0, 1.4, randf_range(0.6, 1.3), fy, _tint(Color(0.66, 0.49, 0.31), 0.6, 1.15), 7, randf())
			for i in 4: _p(o, _cone(n, 0.4) * randf_range(0.6, 2.4), 0.05, randf_range(0.3, 0.45) * z, -0.05, 3.0, randf_range(0.6, 1.3), -999, Color(0.55, 0.45, 0.34, 0.55), i, randf())
			decal(pos, n, 3, randf_range(0.05, 0.075) * dz, randf_range(0.0, 0.35))
		"mud", "leaves", "dirt":
			for i in int(15 * k) + 6:
				_p(o, _cone(n + Vector3.UP * 0.7, 0.45) * randf_range(2.0, 7.0), randf_range(0.014, 0.05) * z, 0.015 * z, 9.8, 0.7, randf_range(0.6, 1.2), fy, _tint(Color(0.16, 0.12, 0.085), 0.7, 1.3), 6 if i % 3 else 5, randf())
			# стовпчик землі, що підскакує, і важкий пил
			for i in 3: _p(o + Vector3.UP * 0.05 * i, Vector3.UP * (2.0 + i * 1.3) + _cone(n, 0.6) * 0.4, 0.05, randf_range(0.20, 0.28) * z, 6.5, 1.6, randf_range(0.45, 0.65), -999, Color(0.18, 0.145, 0.115, 0.95), i, randf())
			for i in 4: _p(o, _cone(n, 0.5) * randf_range(0.8, 2.6), 0.08, randf_range(0.4, 0.6) * z, 0.4, 2.6, randf_range(0.5, 0.85), -999, Color(0.25, 0.21, 0.17, 0.5), i, randf())
			if surface == "leaves":
				for i in int(9 * k) + 4:
					_p(o, _cone(n + Vector3.UP * 0.6, 0.8) * randf_range(1.2, 4.6), randf_range(0.022, 0.038) * z, 0.032 * z, 3.2, 2.4, randf_range(1.0, 1.9), fy, _tint(Color(0.36, 0.22, 0.09), 0.6, 1.2), 9, randf())
			decal(pos, n, 4, randf_range(0.09, 0.14) * dz)
		"water":
			splash(pos)
			_p(o, Vector3.UP * 3.4, 0.09 * z, 0.34 * z, 7.5, 0.6, 0.55, -999, Color(0.77, 0.85, 0.88, 0.82), 15, 0.0, 3)
		"glass":
			for i in int(18 * k) + 6:
				_p(o, _cone(n, 0.8) * randf_range(1.0, 5.5), randf_range(0.007, 0.024) * z, 0.007 * z, 9.8, 0.5, randf_range(0.6, 1.2), fy, Color(0.8, 0.92, 0.92, 0.8), 8, randf())
			for i in 5: _g(o, _cone(n, 0.8) * randf_range(1, 5), 0.005 * z, 0.002, 9, 1, randf_range(0.2, 0.5), fy, Color(0.6, 0.75, 0.8) * 1.1, 4, 0.01)
			for i in 2: _p(o, _cone(n, 0.4) * randf_range(0.5, 1.4), 0.04, 0.24 * z, 0.3, 3.0, 0.5, -999, Color(0.75, 0.82, 0.82, 0.3), i, randf())
			decal(pos, n, 6, randf_range(0.07, 0.11) * dz)
		"flesh":
			blood(pos, -n)
		_:
			var brick := surface == "brick"
			var plaster := surface == "plaster"
			var dark := surface == "asphalt"
			var c := Color(0.50, 0.36, 0.29) if brick else (Color(0.66, 0.63, 0.58) if plaster else (Color(0.40, 0.40, 0.39) if dark else Color(0.56, 0.55, 0.52)))
			for i in int(13 * k) + 4:
				_p(o, _cone(n, 0.75) * randf_range(1.2, 7.5), randf_range(0.008, 0.032) * z, 0.009 * z, 9.8, 0.6, randf_range(0.5, 1.2), fy, _tint(Color(0.47, 0.27, 0.19) if brick else c, 0.7, 1.15), 8, randf())
			# вузький струмінь пилу від стіни й хмарка, що осідає
			for i in (1 if many else 2): _p(o, _cone(n, 0.10) * randf_range(4.0, 7.0), 0.04, randf_range(0.26, 0.36) * z, 0.2, 5.0, randf_range(0.35, 0.55), -999, Color(c.r, c.g, c.b, 0.9), i, randf())
			# хмарка тонка й недовга: інакше після двох пострілів за нею не видно, хто стріляє
			for i in (1 if many else 2 + int(2 * k)): _p(o, _cone(n, 0.4) * randf_range(0.6, 3.4), 0.06, randf_range(0.4, 0.75) * lerpf(1.0, z, 0.5), 0.35, 3.4, randf_range(0.6, 1.25), -999, Color(c.r, c.g, c.b, 0.46 if dark else 0.52), i % 4, randf())
			for i in int(5 * k) + 1: _g(o, _cone(n, 0.8) * randf_range(2, 9), 0.005 * z, 0.001, 9, 1.5, randf_range(0.08, 0.28), fy, Color(1, 0.7, 0.35) * 2.0, 4, 0.016)
			var radius := randf_range(0.05, 0.085) * dz
			if not (brick or plaster or dark): radius *= 0.5
			decal(pos, n, 7 if brick else randi() % 2, radius, -1.0, Color(0.6, 0.6, 0.6) if dark else Color.WHITE)

func blood(pos: Vector3, dir: Vector3, big := false) -> void:
	if _mix == null: return
	var d := dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var k := _lod(pos) * (2.2 if big else 1.0)
	var fy := _floor(pos)
	var z := lerpf(1.0, _far(pos), 0.7)
	for i in int(12 * k) + 4:
		_p(pos, _cone(d, 0.55) * randf_range(0.8, 4.8) + Vector3(0, randf_range(0, 1.2), 0), randf_range(0.007, 0.02) * z, 0.007 * z, 9.8, 0.8, randf_range(0.5, 1.0), fy, _tint(Color(0.15, 0.009, 0.008), 0.7, 1.4), 5, 0.012, 1)
	for i in (4 if big else 2):
		_p(pos, _cone(d, 0.45) * randf_range(0.8, 2.4), 0.03, randf_range(0.09, 0.16) * (1.35 if big else 1.0) * z, 2.8, 3.0, randf_range(0.18, 0.34), -999, Color(0.085, 0.006, 0.006, 0.6), 10 + i % 2, randf())
	for i in (4 if big else 2):
		_p(pos, _cone(d, 0.3) * 0.8, 0.06, 0.4 * z, 0.2, 2.5, randf_range(0.4, 0.7), -999, Color(0.26, 0.045, 0.04, 0.40), i, randf())
	# пляма на стіні позаду або на землі
	var h := _ray(pos, pos + d * 2.4)
	if h.has("position"): decal(h["position"], h["normal"], 5, randf_range(0.12, 0.22) * (1.7 if big else 1.0))
	for i in (3 if big else 1):
		var f := _ray(pos + d * randf_range(0.1, 0.8), pos + d * randf_range(0.2, 1.0) - Vector3(0, 4, 0))
		if f.has("position"): decal(f["position"], f["normal"], 5, randf_range(0.08, 0.2) * (1.8 if big else 1.0))

func cloth_hit(pos: Vector3, dir: Vector3) -> void:
	if _mix == null: return
	# Темний бризк і світлий пил розходяться за силует, а не ховаються за спиною.
	var side := dir.cross(Vector3.UP).normalized()
	var scale := lerpf(0.55, 1.0, smoothstep(1.0, 2.8, _far(pos)))
	for i in 3:
		var v := side * (2.2 + i * 0.7) + Vector3.UP * (2.6 - i * 1.1) - dir * 0.6
		_p(pos, v * scale, 0.085 * scale, 0.29 * scale, 6.0, 2.2, 0.29, -999, Color(0.065, 0.006, 0.004, 0.95), 10 + i % 2, i * 0.37)
		var dust := -side * (1.8 + 0.5 * i) + Vector3.UP * (0.5 + i * 0.8) - dir * 0.45
		_p(pos, dust * scale, 0.08 * scale, 0.38 * scale, 0.2, 3.5, 0.38, -999, Color(0.81, 0.73, 0.61, 0.74), i, i * 0.4)

func shove(who: Node, pos: Vector3) -> float:
	# З якою швидкістю (м/с) постріл валить убитого: дріб зблизька кидає, здалеку вже ні.
	var p := who as Player
	if p == null: return 2.4
	match p.current:
		"shotgun": return lerpf(3.4, 1.8, smoothstep(6.0, 18.0, p.global_position.distance_to(pos)))
		"pistol": return 1.5
	return 2.7

func fall_from(b: CharacterBody3D, dir: Vector3, push: float) -> Dictionary:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var sk: Skeleton3D = b.model.get("skel")
	return {"t": 0.0, "to": b.global_basis.inverse() * flat, "v": flat * push, "lean": clampf(push * 0.13, 0.0, 0.42), "base": b.model.basis, "up": Vector3.UP, "dy": 0.0, "hip": sk.find_bone("Hips") if sk else -1}

func fall(b: CharacterBody3D, f: Dictionary, d: float) -> void:
	# Убитого валить навколо ступнів, а їде він лише тоді, як таз уже внизу: ноги не ковзають стоячи.
	# Лежачи, тіло лягає по схилу під ним.
	if f.is_empty() or f["t"] > 5.0 and b.is_on_floor(): return
	f["t"] += d
	var m: Node3D = b.model
	var at := Vector3.ZERO      # таз відносно ступнів
	if f["hip"] >= 0:
		var sk: Skeleton3D = m.skel
		at = (sk.global_transform * sk.get_bone_global_pose(f["hip"])).origin - b.global_position
	var hip := at.y - float(f["dy"])
	var down := 1.0 - smoothstep(0.45, 0.88, hip)
	var v: Vector3 = f["v"] * down
	f["v"] *= exp(-d * 6.0 * down)
	b.velocity = Vector3(v.x, b.velocity.y - 13.0 * d, v.z)
	b.move_and_slide()
	if b.is_on_floor():
		var g := _ground_up(b, Vector3(at.x, 0, at.z))
		f["up"] = (f["up"] as Vector3).lerp(Vector3(g.x, g.y, g.z), 1.0 - exp(-d * 9.0)).normalized()
		f["dy"] = lerpf(f["dy"], g.w * down, 1.0 - exp(-d * 9.0))
	var to: Vector3 = f["to"]
	var lean := Basis.IDENTITY
	if to.length_squared() > 0.5: lean = Basis(Vector3.UP.cross(to).normalized(), f["lean"] * smoothstep(0.0, 0.28, f["t"]) * (1.0 - down))
	var up: Vector3 = b.global_basis.inverse() * (f["up"] as Vector3)
	var ground := Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(up.normalized(), down).normalized()))
	var foot: Vector3 = f["base"] * Vector3(0, 0, 0.16)
	m.transform = Transform3D(ground * lean * (f["base"] as Basis), ground * (foot - lean * foot) + Vector3.UP * f["dy"])

func _ground_up(b: CharacterBody3D, c: Vector3) -> Vector4:
	# Нахил землі під лежачим (xyz) і наскільки вона під тазом вища чи нижча за площину від ступнів (w).
	var sp := b.get_world_3d().direct_space_state
	var o := b.global_position
	var at := func(s: Vector3) -> Vector3:
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + s + Vector3.UP * 0.9, o + s + Vector3.DOWN * 1.1, 1, [b.get_rid()]))
		return r["position"] if not r.is_empty() and r["normal"].y > 0.5 else o + s
	var z := b.global_basis.z.normalized() * 0.65
	var x := b.global_basis.x.normalized() * 0.4
	var n: Vector3 = (at.call(c + z) - at.call(c - z)).cross(at.call(c + x) - at.call(c - x)).normalized()
	n = Vector3.UP.lerp(n, minf(1.0, 0.6 / maxf(n.angle_to(Vector3.UP), 0.001))).normalized() if n.y > 0.1 else Vector3.UP
	var w: float = at.call(c).y - o.y + (n.x * c.x + n.z * c.z) / n.y
	return Vector4(n.x, n.y, n.z, clampf(w, -0.3, 0.3))

func crack(pos: Vector3, dir: Vector3, helmet: bool) -> void:
	# Влучання в голову: каска дзвенить і креше, без неї — короткий сухий тріск.
	Sfx.at("hit_metal" if helmet else "hit_wood", pos, 0.0 if helmet else -5.0, 1.3 if helmet else 0.72)
	if _mix == null or not helmet: return
	var z := _far(pos)
	for i in 9:
		_g(pos - dir * 0.05, _cone(Vector3.UP * 0.5 - dir, 0.9) * randf_range(2.5, 8.0), 0.006 * z, 0.002 * z, 9.0, 1.4, randf_range(0.12, 0.4), -999, Color(1.0, 0.68, 0.3) * randf_range(2.0, 4.0), 4, 0.02)

func muzzle(xform: Transform3D, kind := "rifle", first_person := false) -> void:
	if _mix == null: return
	var f := -xform.basis.z.normalized()
	var p := xform.origin
	var s := 1.0
	match kind:
		"pistol": s = 0.6
		"shotgun": s = 1.35
		"rifle_auto", "auto": s = 0.8
	var warm := Color(1.0, 0.82, 0.62)
	var br := 2.6 if first_person else 3.4
	# зірка, другий розворот і язик уперед (від першої особи їх малює сам ViewModel, приклеєними до ствола)
	if not first_person: _g(p + f * 0.05 * s, f * 0.6, 0.15 * s, 0.24 * s, 0, 1, 0.05, -999, warm * br, 16 + randi() % 3, randf(), 3)
	if not first_person: _g(p + f * 0.14 * s, f * 1.0, 0.09 * s, 0.17 * s, 0, 1, 0.042, -999, warm * br, 16 + randi() % 3, randf(), 3)
	if not first_person: _g(p + f * 0.2 * s, f * 3.0, 0.07 * s, 0.05 * s, 0, 1, 0.045, -999, warm * br, 19, 0.085 * s, 1)
	if not first_person: _g(p, Vector3.ZERO, 0.5 * s, 0.7 * s, 0, 1, 0.07, -999, Color(1.0, 0.55, 0.25) * 0.28, 13, 0, 3)
	for i in (7 if kind == "shotgun" else 4):
		_g(p, _cone(f, 0.28) * randf_range(5, 16) * s, 0.0035, 0.001, 5, 3.5, randf_range(0.06, 0.2), -999, Color(1, 0.62, 0.28) * 1.8, 4, 0.012)
	# Власний дим іде праворуч і вгору відносно прицілу, навіть при нахилі ствола.
	var cam := get_viewport().get_camera_3d()
	var aim := cam.global_basis if cam else xform.basis.orthonormalized()
	var drift := aim.x * 2.25 + aim.y * 1.55 if first_person else Vector3.ZERO
	var a := 0.085 if first_person else 0.42
	for i in (5 if kind == "shotgun" else 3):
		var jet := _cone(-aim.z if first_person else f, 0.12) * randf_range(1.0, 4.5)
		var size := randf_range(0.22, 0.42) * s
		var life := randf_range(0.5, 1.3)
		if first_person:
			size *= 0.50
			life *= 0.55
		_p(p + f * 0.05, jet + drift, 0.03, size, -0.12, 2.4 if first_person else 4.0, life, -999, Color(0.62, 0.62, 0.61, a), i % 4, randf())
	_p(p, Vector3(0, 0.25, 0) + f * 0.2 + drift * 0.7, 0.015, 0.12, -0.25, 1.5, 0.45 if first_person else 1.6, -999, Color(0.7, 0.7, 0.7, 0.07 if first_person else 0.2), randi() % 4, randf())
	var energy := (7.0 if first_person else 5.0) * s
	if first_person and kind == "shotgun" and Game.env: energy *= lerpf(1.0, 0.45, Game.env._in)
	_light(p + f * 0.25 + Vector3(0, 0.05, 0), Color(1.0, 0.72, 0.42), energy, (11.0 if first_person else 9.0) * s, 0.085)

func tracer(a: Vector3, b: Vector3) -> void:
	if _mix == null: return
	var d := b - a
	var l := d.length()
	if l < 2.0: return
	var v := d / l * 260.0
	var st := minf(l * 0.25, 5.0) / 260.0
	_g(a + v * st, v, 0.010, 0.008, 0, 0.0, maxf((l - 2.0 * st * 260.0) / 260.0, 0.02), -999, Color(1.0, 0.78, 0.5) * 0.9, 4, st, 1)

func puff(pos: Vector3, color := Color.WHITE, size := 1.0) -> void:
	if _mix == null: return
	var a := color.a if color.a < 1.0 else 0.5
	for i in 4:
		_p(pos + Vector3(randf_range(-.1, .1), randf_range(-.05, .1), randf_range(-.1, .1)) * size, _cone(Vector3.UP * 0.5, 1.0) * randf_range(0.2, 0.9) * size, 0.12 * size, randf_range(0.4, 0.75) * size, -0.05, 2.2, randf_range(0.8, 1.7), -999, Color(color.r, color.g, color.b, a), i, randf())

func splash(pos: Vector3) -> void:
	if _mix == null: return
	var k := _lod(pos)
	_p(pos + Vector3(0, 0.12, 0), Vector3(0, 1.8, 0), 0.08, 0.26, 7.0, 0.5, 0.42, -999, Color(0.55, 0.58, 0.57, 0.5), 15, 0.0, 3)
	_p(pos + Vector3(0, 0.08, 0), Vector3(0, 1.1, 0), 0.06, 0.2, 5.0, 0.5, 0.5, -999, Color(0.62, 0.66, 0.65, 0.6), 11, randf())
	for i in 2: _p(pos + Vector3(0, 0.012, 0), Vector3.ZERO, 0.04, 0.45 + i * 0.4, 0, 1, 0.8 + i * 0.4, -999, Color(0.6, 0.64, 0.64, 0.16), 12, 0, 2)
	for i in int(12 * k) + 4:
		_p(pos + Vector3(0, 0.03, 0), _cone(Vector3.UP, 0.45) * randf_range(1.2, 4.2), randf_range(0.007, 0.016), 0.006, 9.8, 0.4, randf_range(0.5, 0.9), pos.y - 0.02, Color(0.72, 0.76, 0.76, 0.8), 5, 0.012, 1)

func decal(pos: Vector3, normal: Vector3, cell: int, size: float, rot := -1.0, tint := Color.WHITE) -> void:
	# Клітинки: 0,1 бетон, 2 метал, 3 дерево, 4 земля, 5 кров, 6 скло, 7 цегла.
	if _dec == null: return
	var n := normal.normalized()
	var u := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var x := u.cross(n).normalized()
	var b := Basis(x, n.cross(x), n)
	b = b.rotated(n, rot if rot >= 0.0 else randf() * TAU)
	_put_decal(Transform3D(b.scaled_local(Vector3.ONE * size), pos + n * 0.003), cell, tint)

func _put_decal(xf: Transform3D, cell: int, tint: Color) -> void:
	_dec.set_instance_transform(_i_dec, xf)
	_dec.set_instance_color(_i_dec, tint)
	_dec.set_instance_custom_data(_i_dec, Color(_now, cell, fmod(_i_dec * 0.618034, 1.0), 0))
	_i_dec = (_i_dec + 1) % N_DECAL
	_dec_count = mini(_dec_count + 1, N_DECAL)
	_dec.visible_instance_count = _dec_count
	_dec_n.visible = true

func clear() -> void:
	if _mix == null: return
	for i in N_MIX: _mix.set_instance_custom_data(i, Color(-1000, 0, 0, 0))
	for i in N_ADD: _add.set_instance_custom_data(i, Color(-1000, 0, 0, 0))
	_mix_until = 0.0; _add_until = 0.0
	_dec_count = 0; _i_dec = 0
	_dec.visible_instance_count = 0
	_dec_n.visible = false
	for i in N_LIGHT:
		_l_pow[i] = 0.0
		_lights[i].visible = false
	for g in _cases:
		g["count"] = 0; g["i"] = 0
		g["mm"].visible_instance_count = 0
		for i in N_CASE: g["live"][i] = 0

# --- Гільзи ------------------------------------------------------------------
func _case_group(col: Color, shell: bool) -> Dictionary:
	# Гільза завдовжки 1 уздовж Y, радіус 0.5 — розміри задає масштаб екземпляра.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brass := Color(0.8, 0.56, 0.24)
	var r1 := 0.48 if shell else 0.36
	var prof := [[0.0, 0.0, brass], [0.0, 0.56, brass], [0.03, 0.56, brass], [0.05, 0.47, brass], [0.16, 0.5, brass], [0.161, 0.49, col], [0.7, 0.48, col], [0.8, r1, col], [1.0, r1, col], [1.0, r1 - 0.05, col], [0.3, 0.3, Color(0.03, 0.03, 0.03)], [0.3, 0.0, Color(0.02, 0.02, 0.02)]]
	var seg := 9
	for j in prof.size() - 1:
		for s in seg:
			var q := []
			for e in [[j, s], [j + 1, s], [j + 1, s + 1], [j, s + 1]]:
				var pr: Array = prof[e[0]]
				var an: float = TAU * (e[1] % seg) / seg
				q.append(Vector3(cos(an) * pr[1], pr[0] - 0.5, sin(an) * pr[1]))
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(prof[j + 1][2])
				st.add_vertex(q[t])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.0 if shell else 0.85
	m.roughness = 0.38
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := _mm(st.commit(), N_CASE, false)
	mm.visible_instance_count = 0
	var g := {"mm": mm, "node": _mmi(mm, m), "i": 0, "count": 0, "p": [], "v": [], "w": [], "q": [], "s": [], "fl": [], "live": []}
	for k in ["p", "v", "w", "s", "q", "fl", "live"]: g[k].resize(N_CASE)
	g["live"].fill(0)
	return g

func casing(xform: Transform3D, kind := "rifle") -> void:
	# xform: місце викиду; вилітає вбік +X і трохи вгору.
	if _cases.is_empty(): return
	var g: Dictionary = _cases[1 if kind == "shotgun" else 0]
	var i: int = g["i"]
	var b := xform.basis.orthonormalized()
	g["i"] = (i + 1) % N_CASE
	g["count"] = mini(g["count"] + 1, N_CASE)
	g["mm"].visible_instance_count = g["count"]
	g["p"][i] = xform.origin
	g["v"][i] = b.x * randf_range(1.5, 2.4) + b.y * randf_range(1.2, 2.0) + b.z * randf_range(0.0, 0.5)
	g["w"][i] = Vector3(randf_range(-9, 9), randf_range(-22, 22), randf_range(-26, 26))
	g["q"][i] = (b * Basis(Vector3.RIGHT, -PI / 2)).get_rotation_quaternion()
	g["s"][i] = {"shotgun": Vector3(0.021, 0.066, 0.021), "pistol": Vector3(0.0098, 0.019, 0.0098), "rifle_auto": Vector3(0.0105, 0.039, 0.0105)}.get(kind, Vector3(0.0122, 0.054, 0.0122))
	g["fl"][i] = _floor(xform.origin + b.x * 0.7)
	g["live"][i] = 1
	g["mm"].set_instance_transform(i, Transform3D(Basis(g["q"][i]).scaled_local(g["s"][i]), xform.origin))

var _ring_t := -1.0
func _case_ring(p: Vector3, s: Vector3) -> void:
	# Дзвін першого удару об землю: лише поруч із гравцем і не частіше, ніж вухо розбере.
	var c := get_viewport().get_camera_3d()
	if c == null or _now - _ring_t < 0.07 or c.global_position.distance_to(p) > 9.0: return
	_ring_t = _now
	var shell := s.x > 0.015
	Sfx.at("casing", p, -13.0 if shell else -6.0, randf_range(0.62, 0.7) if shell else randf_range(0.93, 1.1), 14.0)

func _case_step(g: Dictionary, d: float) -> void:
	var n: int = g["count"]
	for i in n:
		if g["live"][i] == 0: continue
		var p: Vector3 = g["p"][i]
		var v: Vector3 = g["v"][i]
		var q: Quaternion = g["q"][i]
		var s: Vector3 = g["s"][i]
		v.y -= 9.8 * d
		p += v * d
		var w: Vector3 = g["w"][i]
		if w.length_squared() > 0.01: q = (Quaternion(w.normalized(), w.length() * d) * q).normalized()
		var low: float = g["fl"][i] + s.x * 0.5
		if p.y < low:
			p.y = low
			if g["live"][i] == 1: _case_ring(p, s)
			g["live"][i] = 2
			if absf(v.y) < 0.55:
				# лягла на бік
				g["live"][i] = 0
				var ax := (Basis(q).y * Vector3(1, 0, 1)).normalized()
				if ax.length_squared() < 0.5: ax = Vector3.RIGHT
				q = Quaternion(Vector3.UP, ax)
			else:
				v = Vector3(v.x * 0.55, -v.y * 0.34, v.z * 0.55) + Vector3(randf_range(-.25, .25), 0, randf_range(-.25, .25))
				g["w"][i] = w * 0.6
		g["p"][i] = p; g["v"][i] = v; g["q"][i] = q
		g["mm"].set_instance_transform(i, Transform3D(Basis(q).scaled_local(s), p))
