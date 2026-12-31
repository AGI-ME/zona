class_name BeastModel extends Node3D
# Істоти: "zabroda" (той, хто заблукав), "taper" (сліпий, повзає), "crow" (ворона). Обличчям до -Z. Опис: _docs/API.md.

const CLIPS := {
	"zabroda": {"idle": "z_idle", "walk": "z_walk", "walk_b": "z_walk_b", "walk_c": "z_walk_c", "run": "z_run", "attack": "z_attack", "hit": "z_hit", "die": "z_die", "die_b": "z_die_b",
		"fly": "z_fly", "listen": "z_listen", "yell": "z_yell", "rise": "z_rise"},
	"taper": {"idle": "t_idle", "walk": "t_crawl", "run": "t_run", "attack": "t_attack", "hit": "t_hit", "die": "t_die", "fly": "z_fly", "listen": "t_listen", "yell": "t_yell"},
}
const ONCE := ["attack", "hit", "die", "die_b", "yell", "rise"]

static var _lib: AnimationLibrary
static var _mats := {}

var kind := ""
var skel: Skeleton3D
var mesh: MeshInstance3D
var ap: AnimationPlayer
var mod: BodyMod
var tmod: TaperMod             # лише в тапера: шия, голова, щелепа
var current := ""
var speed_mps := 1.0          # з якою швидкістю (м/с) іде поточний рух при speed = 1; 0 — стоїть
var _back := ""
var _crow_head := -1

static func lib() -> AnimationLibrary:
	if _lib == null: _lib = load("res://npc/anim/beast.res")
	return _lib

static func preload_all() -> void:
	lib()
	_material("zabroda")
	_taper_skin()
	var t: Node3D = HumanModel._scene("res://npc/models/taper.glb")
	_taper_mesh(t); t.free()
	load("res://assets/people_creatures_props/crow.glb")

static func _material(k: String) -> StandardMaterial3D:
	if _mats.has(k): return _mats[k]
	var p := "res://npc/models/" + k
	var m := StandardMaterial3D.new()
	m.albedo_texture = HumanModel._tex(p + "_c.png")
	m.normal_enabled = true; m.normal_texture = HumanModel._tex(p + "_n.png")
	m.roughness_texture = HumanModel._tex(p + "_r.png"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_specular = 0.45
	m.vertex_color_use_as_albedo = true
	_mats[k] = m
	return m

func setup(what: String) -> void:
	kind = what
	for c in get_children(): c.queue_free()
	current = ""; mod = null; tmod = null; mesh = null
	if what == "crow": _setup_crow(); return
	var scene: Node3D = HumanModel._scene("res://npc/models/%s.glb" % what)
	scene.rotation.y = PI
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var cut: Material = null
	for s in mesh.mesh.get_surface_count():
		var mm := mesh.mesh.surface_get_material(s)
		if mm and mm.resource_name.begins_with("cut"):
			cut = _material(what).duplicate(); cut.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; cut.alpha_scissor_threshold = 0.42; cut.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.set_surface_override_material(s, cut)
		else: mesh.set_surface_override_material(s, _material(what) if what != "taper" else null)
	if what == "taper": _dress_taper()
	mesh.extra_cull_margin = 1.0
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	skel.motion_scale = skel.get_bone_global_rest(skel.find_bone("Hips")).origin.y
	ap = AnimationPlayer.new(); add_child(ap)
	ap.root_node = ap.get_path_to(skel)
	ap.add_animation_library("", lib())
	mod = BodyMod.new(); skel.add_child(mod); mod.bind(skel)
	if what == "taper":
		tmod = TaperMod.new(); skel.add_child(tmod); tmod.bind(skel)
	ap.animation_finished.connect(_done)
	play("idle", 1.0, 0.0)
	ap.seek(randf() * ap.current_animation_length, true)

func play(name: String, speed := 1.0, blend := 0.2) -> void:
	if ap == null: return
	if kind == "crow": _crow_play(name, speed, blend); return
	var a: String = CLIPS[kind].get(name, "")
	if a == "" or lib() == null or not lib().has_animation(a): push_warning("BeastModel: нема руху " + name); return
	if name in ONCE:
		if not (current in ONCE): _back = current
		if name.begins_with("die"): _back = ""
	elif current == name and ap.is_playing():
		ap.speed_scale = speed; return
	current = name
	ap.speed_scale = speed
	if name in ONCE: ap.stop(true)
	ap.play(a, blend)
	var v: Vector2 = lib().get_animation(a).get_meta("speed", Vector2.ZERO)
	speed_mps = v.length() * skel.motion_scale

func length(name: String) -> float:
	# тривалість руху при speed = 1
	if kind == "crow": return 1.0
	var a: String = CLIPS[kind].get(name, "")
	return lib().get_animation(a).length if lib().has_animation(a) else 0.0

func walk_at(mps: float, blend := 0.25) -> void:
	# зручність: сам обирає ходу чи біг і темп під швидкість руху, щоб ноги не ковзали
	if mps < 0.05: play("idle", 1.0, blend); return
	# із запасом, щоб на межі швидкостей рух не смикався туди-сюди
	var edge := 2.2 if kind == "zabroda" else (1.35 if current == "run" else 1.7)
	var n := "run" if mps > edge else "walk"
	play(n, 1.0, blend)
	ap.speed_scale = clampf(mps / maxf(speed_mps, 0.1), 0.35, 2.6)

func _done(_a: StringName) -> void:
	if current.begins_with("die"): return
	if _back != "": var b := _back; _back = ""; play(b, 1.0, 0.3)

func look(target: Vector3, weight: float) -> void:
	if tmod: tmod.look_to = target; tmod.look_w = clampf(weight, 0.0, 1.0)
	elif mod: mod.look_to = target; mod.look_w = clampf(weight, 0.0, 1.0)

func say_mouth(level: float) -> void:
	if mod: mod.mouth = clampf(level, 0.0, 1.0)

func head_pos() -> Vector3:
	if skel == null: return global_position + Vector3(0, 0.3 if kind == "crow" else 1.6, 0)
	if kind == "crow": return (skel.global_transform * skel.get_bone_global_pose(_crow_head)).origin
	var t := skel.global_transform * skel.get_bone_global_pose(mod.i_head)
	return t.origin + t.basis.y.normalized() * 0.09

# ---------- ворона ----------
const CROW := {"idle": [0.0, 6.55], "walk": [2.6, 5.8], "takeoff": [6.62, 7.74], "fly": [7.80, 8.62], "run": [7.80, 8.62], "glide": [9.0, 9.7], "land": [9.75, 10.5]}
const CROW_SCALE := 0.0086      # розмах крил ~0.9 м
var _seg := [0.0, 6.55]
var _crow_clip := ""

func _setup_crow() -> void:
	var scene: Node3D = load("res://assets/people_creatures_props/crow.glb").instantiate()
	# у файлі лапи стоять на y=-65.6, тіло зсунуте на z=+21, дивиться на +Z
	scene.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * CROW_SCALE), Vector3(0, 65.6, 21.0) * CROW_SCALE)
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	if not _mats.has("crow"):
		var m: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.4
		m.albedo_color = Color(0.55, 0.56, 0.6)
		_mats["crow"] = m
	mesh.set_surface_override_material(0, _mats["crow"])
	ap = scene.find_children("*", "AnimationPlayer", true, false)[0]
	_crow_clip = ap.get_animation_list()[0]
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).contains("Head"): _crow_head = i; break
	play("idle")
	ap.seek(randf() * 6.0, true)

func _crow_play(name: String, speed := 1.0, blend := 0.2) -> void:
	if current == name and ap.is_playing(): ap.speed_scale = speed; return
	current = name
	_seg = CROW.get(name, CROW["idle"])
	ap.play(_crow_clip, blend)
	ap.speed_scale = speed
	ap.seek(_seg[0], true)

func _process(_d: float) -> void:
	if kind != "crow" or ap == null: return
	if ap.current_animation_position > _seg[1] or not ap.is_playing():
		if current == "takeoff": _crow_play("fly", ap.speed_scale)
		elif current == "land": _crow_play("idle")
		else: ap.play(_crow_clip); ap.seek(_seg[0], true)

# ---------- тапер ----------
# Бліда воскова шкіра, ребра й хребет, чорні западини замість очей, руки по лікоть у сажі. Лишки концертного вбрання:
# комірець із метеликом і манжети. Усе рахується від положення тіла в спокої (CUSTOM0), тож візерунок не пливе під час руху.
const SKIN := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap;
uniform sampler2D tex_r : filter_linear_mipmap;
varying vec3 r;
void vertex() { r = CUSTOM0.xyz; }
void fragment() {
	vec3 t = texture(tex_c, UV).rgb;
	float l = dot(t, vec3(0.34, 0.42, 0.24));
	float ax = abs(r.x);
	// бліде тіло, плями лишаються
	vec3 a = mix(vec3(l), t, 0.55) * vec3(5.0, 4.75, 4.5) + vec3(0.02, 0.022, 0.024);
	a = a / (1.0 + a * 0.75) * 0.72;
	// давній бруд і синці: плями темнішають, жилки проступають
	a *= mix(vec3(0.42, 0.40, 0.44), vec3(1.0), smoothstep(0.012, 0.045, l));
	a *= 1.0 - 0.45 * smoothstep(1.72, 1.9, r.y) * smoothstep(0.045, 0.02, l);
	float torso = smoothstep(0.215, 0.17, ax) * smoothstep(1.13, 1.2, r.y) * smoothstep(1.5, 1.4, r.y);
	float back = smoothstep(0.02, -0.03, r.z);
	// ребра: спадають наперед, на спині йдуть до хребта
	float ph = (r.y + r.z * 0.28 + ax * 0.10) / 0.034;
	float rib = 0.5 + 0.5 * sin(ph * 6.2832);
	float rm = torso * smoothstep(0.022, 0.06, ax);
	// хребці
	float sm = back * exp(-pow(r.x / 0.017, 2.0)) * smoothstep(1.05, 1.1, r.y) * smoothstep(1.66, 1.58, r.y);
	float ver = 0.5 + 0.5 * sin(r.y / 0.037 * 6.2832);
	// лопатки
	float sh = back * smoothstep(0.012, 0.0, abs(length(vec2((ax - 0.095) * 1.25, r.y - 1.43)) - 0.062)) * step(r.y, 1.52);
	float h = rib * rm * 0.0052 + (0.35 + 0.65 * ver) * sm * 0.0085 + sh * 0.004;
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL); vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - clamp(g, vec3(-abs(det) * 1.2), vec3(abs(det) * 1.2)));
	a *= 1.0 - (1.0 - rib) * rm * 0.55;
	a *= 1.0 - (1.0 - ver) * sm * 0.35;
	// живіт запав
	a *= 1.0 - 0.35 * smoothstep(1.2, 1.1, r.y) * smoothstep(0.98, 1.06, r.y) * step(ax, 0.2);
	// обличчя: порожні очниці, тіні під вилицями, чорний рот із патьоками
	float face = smoothstep(0.075, 0.10, r.z) * step(1.58, r.y);
	float eye = smoothstep(1.35, 0.55, length(vec2((ax - 0.0315) / 0.0215, (r.y - 1.768) / 0.0165))) * face;
	float cheek = smoothstep(1.0, 0.2, length(vec2((ax - 0.05) / 0.018, (r.y - 1.712) / 0.03))) * smoothstep(0.05, 0.08, r.z) * step(1.58, r.y);
	float lips = smoothstep(1.25, 0.8, length(vec2(r.x / 0.032, (r.y - 1.677) / 0.022))) * face;
	float drip = smoothstep(0.034, 0.012, ax + 0.006 * sin(r.y * 160.0 + r.x * 90.0)) * smoothstep(1.685, 1.665, r.y) * smoothstep(1.53, 1.64, r.y) * smoothstep(0.03, 0.09, r.z);
	a = mix(a, vec3(0.006, 0.005, 0.006), clamp(eye * 1.1, 0.0, 1.0));
	a *= 1.0 - 0.6 * cheek;
	a = mix(a, vec3(0.022, 0.012, 0.011), max(lips, drip * 0.8));
	// сажа й чорнило: від пальців до ліктя, стопи
	float soot = smoothstep(0.40, 0.60, ax + (t.r - 0.15) * 0.5) * step(r.y, 1.35);
	soot = max(soot, smoothstep(0.34, 0.06, r.y + (t.r - 0.15) * 0.8));
	a = mix(a, vec3(0.016, 0.0155, 0.018), soot * 0.93);
	float wet = texture(tex_r, UV).r;
	ALBEDO = a * COLOR.rgb;
	NORMAL_MAP = texture(tex_n, UV).xyz;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = clamp(0.40 + wet * 0.55 + eye * 0.3 - lips * 0.25 - soot * 0.08, 0.3, 1.0);
	SPECULAR = 0.38 - eye * 0.3;
	RIM = 0.22;
	RIM_TINT = 0.3;
}
"""
static var _tmesh: ArrayMesh
static var _tparts := {}

static func _taper_skin() -> ShaderMaterial:
	if _mats.has("taper_skin"): return _mats["taper_skin"]
	var sh := Shader.new(); sh.code = SKIN
	var m := ShaderMaterial.new(); m.shader = sh
	for k in ["c", "n", "r"]: m.set_shader_parameter("tex_" + k, HumanModel._tex("res://npc/models/taper_%s.png" % k))
	_mats["taper_skin"] = m
	return m

static func _taper_mesh(scene: Node3D) -> ArrayMesh:
	# Те саме тіло, але виснажене: тонші кінцівки, запалий живіт, порожні очниці. Рахується один раз під час завантаження.
	if _tmesh: return _tmesh
	var src: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	_tmesh = ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var mm := src.surface_get_material(s)
		var body: bool = not (mm and mm.resource_name.begins_with("cut"))
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var rest := PackedFloat32Array(); rest.resize(v.size() * 3)
		for i in v.size():
			var p := v[i]
			rest[i * 3] = p.x; rest[i * 3 + 1] = p.y; rest[i * 3 + 2] = p.z
			if not body: continue
			var x := absf(p.x)
			var q := p
			if p.y > 1.58:
				if p.z > 0.07:
					var e := Vector2((x - 0.0315) / 0.016, (p.y - 1.768) / 0.012).length_squared()
					q.z -= 0.017 * exp(-e * 0.8)
					var c := Vector2((x - 0.05) / 0.017, (p.y - 1.712) / 0.026).length_squared()
					q -= Vector3(signf(p.x) * 0.008, 0, 0.007) * exp(-c)
			elif x > 0.21 and p.y > 0.98 or x > 0.5:
				var w := smoothstep(0.21, 0.27, x) * smoothstep(0.575, 0.52, x)      # рука, крім кисті
				var j := exp(-pow((x - 0.375) / 0.035, 2.0))                       # лікоть лишається вузлом
				q -= nn[i] * (0.0135 * w * (1.0 - 0.65 * j))
			elif p.y < 0.97:
				var w := smoothstep(0.10, 0.2, p.y)
				var j := exp(-pow((p.y - 0.51) / 0.05, 2.0))
				q -= nn[i] * (lerpf(0.011, 0.021, smoothstep(0.45, 0.8, p.y)) * w * (1.0 - 0.7 * j))
			else:
				var b := smoothstep(1.0, 1.1, p.y) * smoothstep(1.30, 1.16, p.y)
				if p.z > 0.0: q.z -= 0.045 * b
				q.x *= 1.0 - 0.16 * b
			v[i] = q
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_CUSTOM0] = rest
		_tmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS))
		_tmesh.surface_set_material(s, mm)
	return _tmesh

func _dress_taper() -> void:
	var tm := _taper_mesh(self)
	mesh.mesh = tm
	for s in tm.get_surface_count():
		var mm := tm.surface_get_material(s)
		if not (mm and mm.resource_name.begins_with("cut")): mesh.set_surface_override_material(s, _taper_skin())
	# кисті завеликі, як у піаніста, що не вставав тридцять років; шия довша, голова вужча
	for b in ["LeftHand", "RightHand"]: skel.set_bone_pose_scale(skel.find_bone(b), Vector3(1.16, 1.24, 1.16))
	var ih := skel.find_bone("Head")
	skel.set_bone_pose_position(ih, skel.get_bone_rest(ih).origin * 1.5)
	skel.set_bone_pose_scale(ih, Vector3(0.94, 1.05, 1.0))
	if _tparts.is_empty(): _make_parts()
	for k in _tparts:
		var bone := skel.find_bone(k)
		var at := BoneAttachment3D.new()
		skel.add_child(at)
		at.bone_name = k
		var rest := skel.get_bone_global_rest(bone).affine_inverse()
		for pr in _tparts[k]:
			var mi := MeshInstance3D.new()
			mi.mesh = pr[0]; mi.transform = rest * (pr[1] as Transform3D)
			if k.ends_with("ForeArm"):      # манжет сидить на передпліччі: вісь від ліктя до зап'ястка
				var w := skel.get_bone_rest(skel.find_bone(k.replace("ForeArm", "Hand"))).origin
				var ax := w.normalized()
				var bx := ax.cross(Vector3.BACK).normalized()
				mi.transform = Transform3D(Basis(bx, ax, bx.cross(ax)), w * 0.76)
			mi.material_override = pr[2]
			mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
			at.add_child(mi)

static func _cloth(c: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic_specular = 0.2; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	return m

static func _band(rx0: float, rz0: float, rx1: float, rz1: float, h: float, gap: float, sd: int) -> ArrayMesh:
	# смужка тканини кільцем: брудна, край пожований, спереду розріз
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rn := RandomNumberGenerator.new(); rn.seed = sd
	var n := 26
	var top := []; var bot := []; var cc := []
	for i in n + 1:
		var a := PI * 0.5 + gap + (TAU - gap * 2.0) * i / n
		var e := 1.0 - 0.35 * rn.randf() * float(rn.randf() < 0.4)
		bot.append(Vector3(cos(a) * rx0, 0, sin(a) * rz0)); top.append(Vector3(cos(a) * rx1, h * e, sin(a) * rz1)); cc.append(rn.randf_range(0.45, 1.0))
	for i in n:
		for q in [[bot[i], cc[i] * 0.6], [top[i], cc[i]], [top[i + 1], cc[i + 1]], [bot[i], cc[i] * 0.6], [top[i + 1], cc[i + 1]], [bot[i + 1], cc[i + 1] * 0.6]]:
			st.set_color(Color(q[1], q[1] * 0.95, q[1] * 0.86)); st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()

static func _make_parts() -> void:
	var white := _cloth(Color(0.50, 0.48, 0.43))
	var black := _cloth(Color(0.02, 0.019, 0.022), 0.6)
	# метелик: два крила й вузол, одне крило обвисло
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	for s in [-1.0, 1.0]:
		var dr := -0.012 if s > 0.0 else 0.0
		var a := Vector3(s * 0.006, 0.008, 0.004); var b := Vector3(s * 0.006, -0.008, 0.004)
		var c := Vector3(s * 0.058, 0.026 + dr * 1.4, 0.0); var d := Vector3(s * 0.056, -0.024 + dr * 1.8, -0.002); var m := Vector3(s * 0.034, dr * 0.6, 0.017)
		for t in [[a, c, m], [c, d, m], [d, b, m], [b, a, m]]:
			for q in t: st.add_vertex(q)
	st.generate_normals()
	var bow := st.commit()
	var knot := BoxMesh.new(); knot.size = Vector3(0.016, 0.02, 0.016)
	var nb := Transform3D(Basis(Vector3.RIGHT, 0.30), Vector3(0, 1.578, 0.034))
	_tparts["Neck"] = [[_band(0.070, 0.074, 0.066, 0.070, 0.046, 0.16, 3), nb, white],
		[bow, Transform3D(Basis(Vector3.RIGHT, -0.15).rotated(Vector3.BACK, 0.16), Vector3(0.002, 1.572, 0.112)), black],
		[knot, Transform3D(Basis.IDENTITY, Vector3(0.002, 1.572, 0.114)), black]]
	for S in [["LeftForeArm", 1.0, 5], ["RightForeArm", -1.0, 9]]:
		# від ліктя до зап'ястка (положення в спокої)
		var e := Vector3(S[1] * 0.385, 1.27, 0.045); var w := Vector3(S[1] * 0.553, 1.085, 0.262)
		var ax: Vector3 = (w - e).normalized()
		var bx := ax.cross(Vector3.UP).normalized()
		_tparts[S[0]] = [[_band(0.033, 0.030, 0.039, 0.036, 0.062, 0.1, S[2]), Transform3D(Basis(bx, ax, bx.cross(ax)), e.lerp(w, 0.70)), white]]

class TaperMod extends SkeletonModifier3D:
	# Голова повертається туди, звідки звук: спершу ривком, тоді завмирає. Дрібні судомні смики.
	var look_to := Vector3.ZERO
	var look_w := 0.0
	var snap := 5.0            # швидкість повороту голови
	var jaw := 0.0             # 0..1 — наскільки роззявлений рот
	var nerves := 1.0          # як часто смикається
	var _q := Quaternion.IDENTITY
	var _tw := Quaternion.IDENTITY
	var _tt := 1.0
	var _jaw := 0.0
	var i_neck := -1
	var i_head := -1
	var i_jaw := -1
	var jaw_rest := Quaternion.IDENTITY
	func bind(sk: Skeleton3D) -> void:
		i_neck = sk.find_bone("Neck"); i_head = sk.find_bone("Head"); i_jaw = sk.find_bone("Jaw")
		if i_jaw >= 0: jaw_rest = sk.get_bone_rest(i_jaw).basis.get_rotation_quaternion()
	func _turn(sk: Skeleton3D, b: int, q: Quaternion) -> void:
		var pq := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(b, (pq.inverse() * q * pq * sk.get_bone_pose_rotation(b)).normalized())
	func _process_modification_with_delta(d: float) -> void:
		var sk := get_skeleton()
		if sk == null or i_head < 0: return
		var hg := sk.get_bone_global_pose(i_head)
		var want := Quaternion.IDENTITY
		if look_w > 0.01:
			var face := (hg.basis.orthonormalized() * Vector3.BACK).normalized()
			var to := (sk.global_transform.affine_inverse() * look_to - hg.origin).normalized()
			var q := Quaternion(face, to) if face.dot(to) > -0.98 else Quaternion(Vector3.UP, 1.2)
			var an := q.get_angle()
			if an > 0.02: want = Quaternion(q.get_axis().normalized(), minf(an, 1.25) * look_w)
		_q = _q.slerp(want, 1.0 - exp(-d * snap))
		_tt -= d * nerves
		if _tt <= 0.0:
			_tt = randf_range(0.5, 3.4)
			_tw = Quaternion.from_euler(Vector3(randf_range(-0.12, 0.12), randf_range(-0.3, 0.3), randf_range(-0.38, 0.38)))
		_tw = _tw.slerp(Quaternion.IDENTITY, 1.0 - exp(-d * 11.0))
		var all := (_tw * _q).normalized()
		_turn(sk, i_neck, Quaternion.IDENTITY.slerp(all, 0.4))
		_turn(sk, i_head, Quaternion.IDENTITY.slerp(all, 0.6))
		_jaw = lerpf(_jaw, jaw, 1.0 - exp(-d * 14.0))
		if i_jaw >= 0: sk.set_bone_pose_rotation(i_jaw, jaw_rest * Quaternion(Vector3.RIGHT, _jaw * 0.42))
