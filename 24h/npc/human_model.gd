class_name HumanModel extends Node3D
# Людина: тіло (npc/models/<вигляд>.glb, один меш і один атлас), рухи (npc/anim/human.res), зброя в руках.
# Обличчям до -Z, ноги в y=0. Усе описано в _docs/API.md.

const LOOKS := ["kardan", "kompot", "shplint", "shtanhel", "borshch", "bublyk", "protiah", "movchun", "orysia", "postman"]
const POSES := {
	"idle": "idle", "idle_gun": "idle_gun", "aim": "aim", "crouch": "crouch", "crouch_aim": "crouch_aim", "sit": "sit", "sit_talk": "sit_talk",
	"sit_warm": "sit_warm", "lean": "lean", "cower": "cower", "fold": "idle_fold", "listen": "idle_listen", "stand_talk": "idle_talk", "sit_ground": "sit_ground",
	"kneel": "kneel", "hurt": "hurt", "shiver": "shiver", "idle_b": "idle_b", "fly": "fly",
	"pockets": "idle_pockets", "belt": "idle_belt", "clasp": "idle_clasp", "idle_gun_b": "idle_gun_b", "sit_knees": "sit_knees", "sit_mug": "sit_mug", "sit_gun": "sit_gun"}
# у кожного своя постава: та сама назва пози — інший рух
const OWN := {
	"kardan": {"idle": "idle_belt"}, "kompot": {"idle": "idle_fold", "idle_gun": "idle_gun_b"}, "shplint": {"idle": "idle_pockets"}, "shtanhel": {"idle": "idle_b"},
	"borshch": {"idle": "idle_belt", "idle_gun": "idle_gun_b"}, "bublyk": {"idle": "idle_clasp"}, "protiah": {"idle": "idle_pockets"}, "movchun": {"idle": "idle_fold"}, "orysia": {"idle": "idle_clasp"}}
# разові дії: [рух, швидкість, входження, вихід]; тіло цілком — окремо
const ACTS := {
	"fire": ["fire", 1.35, 0.03, 0.18], "reload": ["reload", 1.0, 0.16, 0.3], "hit": ["hit", 1.0, 0.04, 0.2], "hit_head": ["hit_head", 1.0, 0.04, 0.2], "throw": ["throw", 1.15, 0.12, 0.3],
	"talk": ["talk", 1.0, 0.3, 0.45], "laugh": ["laugh", 1.0, 0.15, 0.35], "drink": ["drink", 1.0, 0.3, 0.35], "startle": ["startle", 1.0, 0.03, 0.4], "wave": ["wave", 1.0, 0.2, 0.35],
	"point": ["point", 1.0, 0.12, 0.3], "yes": ["yes", 1.2, 0.2, 0.3], "no": ["no", 1.3, 0.2, 0.35], "insult": ["insult", 1.0, 0.15, 0.3],
	"palm": ["g_palm", 1.0, 0.05, 0.05, "R"], "shrug": ["g_shrug", 1.0, 0.05, 0.05, "LR"], "wave_off": ["g_wave", 1.0, 0.05, 0.05, "R"], "finger": ["g_finger", 1.0, 0.05, 0.05, "R"],
	"chest": ["g_chest", 1.0, 0.05, 0.05, "R"], "feed": ["feed", 1.0, 0.25, 0.35], "palm_l": ["g_palm_l", 1.0, 0.05, 0.05, "L"], "finger_l": ["g_finger_l", 1.0, 0.05, 0.05, "L"], "wave_off_l": ["g_wave_l", 1.0, 0.05, 0.05, "L"], "point_sit": ["point", 1.0, 0.12, 0.3, "R"]}
const WHOLE := {"die_front": "die_front", "die_back": "die_back", "die_side": "die_b", "die_spin": "die_c", "fly": "fly", "land": "land", "stand_up": "stand_up"}
# смерть: [рух, з якої миті починати, швидкість] — без довгого хитання на місці
const FALLS := {"die_front": [["die_front", 1.45, 1.35], ["die_front", 1.6, 1.5], ["die_c", 0.12, 1.15]], "die_back": [["die_back", 0.08, 1.25]], "die_side": [["die_b", 0.45, 1.2]], "die_spin": [["die_c", 0.12, 1.15]]}

static var _lib: AnimationLibrary
static var _mats := {}
static var _weapons := {}

var look_id := ""
var weapon := ""
var skel: Skeleton3D
var mesh: MeshInstance3D
var ap: AnimationPlayer
var mod: BodyMod
var hips_h := 1.0
var dead := false

var _pose := "idle"
var _cur := ""
var _base_anim := ""
var _vel := Vector3.ZERO
var _moving := false
var _att: BoneAttachment3D
var _gun: Node3D
var _muzzle: Node3D
var _grip: Node3D
var _aim_req := 0.0
var _fire_t := 0.0
var _grip_block := 0.0
var _yaw := 0.0

static func lib() -> AnimationLibrary:
	if _lib == null: _lib = load("res://npc/anim/human.res")
	return _lib

static func preload_all() -> void:
	# Заздалегідь (на екрані завантаження): рухи, тіла, матеріали, зброя — щоб не смикало посеред гри.
	lib()
	for l in LOOKS: _materials(_body_of(l))
	for w in ["rifle_auto", "pistol", "shotgun"]: _weapon_scene(w)

static func _body_of(look: String) -> String:
	for l in [look, "bublyk", "kardan"]:
		if raw and FileAccess.file_exists("res://npc/models/%s_c.png" % l): return l
		if ResourceLoader.exists("res://npc/models/%s.glb" % l): return l
	return ""

static var raw := false     # перевірка без імпорту: читати .glb/.png з диска напряму

static func _tex(p: String) -> Texture2D:
	if raw:
		var im := Image.load_from_file(ProjectSettings.globalize_path(p))
		if im == null: return null
		im.generate_mipmaps()
		return ImageTexture.create_from_image(im)
	return load(p) if ResourceLoader.exists(p) else null

static func _scene(p: String) -> Node3D:
	if raw:
		var d := GLTFDocument.new(); var st := GLTFState.new()
		if d.append_from_file(ProjectSettings.globalize_path(p), st) == OK: return d.generate_scene(st)
	return load(p).instantiate()

static func _materials(body: String) -> Array:
	if _mats.has(body): return _mats[body]
	var p := "res://npc/models/" + body
	var out := []
	for cut in [false, true]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = _tex(p + "_c.png")
		m.normal_enabled = true; m.normal_texture = _tex(p + "_n.png")
		m.roughness_texture = _tex(p + "_r.png"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
		m.metallic_specular = 0.42
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if cut:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.42
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		out.append(m)
	_mats[body] = out
	return out

func setup(look: String) -> void:
	look_id = look
	for c in get_children(): c.queue_free()
	_box = null
	_cur = ""; dead = false; _gun = null; weapon = ""
	var body := _body_of(look)
	var scene: Node3D = _scene("res://npc/models/%s.glb" % body)
	scene.rotation.y = PI     # у скелеті модель дивиться на +Z
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mats := _materials(body)
	for s in mesh.mesh.get_surface_count():
		var mm := mesh.mesh.surface_get_material(s)
		mesh.set_surface_override_material(s, mats[1] if mm and mm.resource_name.begins_with("cut") else mats[0])
	mesh.extra_cull_margin = 0.6
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	hips_h = skel.get_bone_global_rest(skel.find_bone("Hips")).origin.y
	skel.motion_scale = hips_h
	skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	ap = AnimationPlayer.new()
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	add_child(ap)
	ap.root_node = ap.get_path_to(skel)
	ap.add_animation_library("", lib())
	ap.playback_default_blend_time = 0.25
	mod = BodyMod.new()
	skel.add_child(mod)
	mod.bind(skel)
	_att = BoneAttachment3D.new()
	_att.bone_name = "RightHand"
	skel.add_child(_att)
	_apply(0.0)
	ap.seek(randf() * ap.current_animation_length, true)
	_hips_i = skel.find_bone("Hips")
	_ground_blob()

# ---------- рух ----------
func pose(name: String, blend := 0.25) -> void:
	if dead: return
	if not POSES.has(name): push_warning("HumanModel: нема пози " + name); return
	_pose = name
	_seat()
	if not _moving: _apply(blend)

var _box: Node3D
func _seat() -> void:
	# озброєні сідають не на повітря, а на ящик; устали — ящик лишається на місці
	var sits := _pose.begins_with("sit") and _pose != "sit_ground" and weapon != ""
	if sits and _box == null:
		_box = load("res://assets/models/wooden_crate_01/wooden_crate_01.gltf").instantiate()
		add_child(_box)
		var bb := AABB()
		for m in _box.find_children("*", "MeshInstance3D", true, false): bb = bb.merge((m as MeshInstance3D).transform * (m as MeshInstance3D).get_aabb())
		var k := Vector3(0.52 / maxf(bb.size.x, 0.05), 0.42 / maxf(bb.size.y, 0.05), 0.40 / maxf(bb.size.z, 0.05))
		_box.scale = k
		_box.position = Vector3(0, -bb.position.y * k.y, 0.362 * hips_h + 0.02) - Vector3(bb.get_center().x * k.x, 0, bb.get_center().z * k.z)
		for m in _box.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).visibility_range_end = 55.0
			if m.name != "wooden_crate_01": (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif not sits and _box and is_instance_valid(_box) and _box.get_parent() == self:
		var host := get_parent().get_parent() if get_parent() else null
		if host is Node3D and is_inside_tree(): _box.reparent.call_deferred(host, true)

func move(local_vel: Vector3, crouched := false, aiming := false) -> void:
	# local_vel — швидкість в осях самої людини: -Z уперед, +X праворуч, м/с
	if dead: return
	_vel = Vector3(local_vel.x, 0, local_vel.z)
	if _box and _vel.length() > 0.08 and is_instance_valid(_box) and _box.get_parent() == self and get_parent() and get_parent().get_parent() is Node3D: _box.reparent(get_parent().get_parent(), true)
	var sp := _vel.length()
	var was := _moving
	_moving = sp > 0.08
	if not _moving:
		mod.brace = false
		mod.lean = 0.0
		if was: _apply(0.22)
		mod.hips_yaw = lerpf(mod.hips_yaw, 0.0, 0.2)
		return
	var armed := weapon != "" and weapon != "pistol"
	var a := ""
	var fwd := -_vel.z; var side := _vel.x
	var base_yaw := 0.0       # куди йдуть ноги в самому русі
	if crouched:
		a = "crouch_walk_aim" if aiming else "crouch_walk"
	elif sp > 4.6 and not aiming: a = "sprint" if not armed else "run_gun"
	elif sp > 2.3: a = "run_gun" if armed or aiming else "run"
	elif absf(side) > absf(fwd) * 1.4:
		a = "right" if side > 0 else "left"; base_yaw = PI * 0.5 if side > 0 else -PI * 0.5
		if armed: a += "_aim" if aiming else "_gun"
	elif fwd < 0:
		a = "back"; base_yaw = PI
		if armed: a += "_aim" if aiming else "_gun"
	elif aiming: a = "walk_aim" if armed else ("walk_pistol_aim" if lib().has_animation("walk_pistol_aim") else "walk_pistol")
	elif armed: a = "walk_gun"
	elif weapon == "pistol": a = "walk_pistol"
	else: a = "walk_cautious" if _pose == "hurt" else "walk"
	# швидкість кроку під швидкість руху
	var an: Animation = lib().get_animation(a)
	var v: Vector2 = an.get_meta("speed", Vector2(0, 1))
	var k := sp / maxf(v.length() * hips_h, 0.2)
	mod.aiming = aiming
	mod.brace = aiming and armed and a == "run_gun"
	mod.lean = 0.0 if crouched else clampf((fwd - 1.8) * 0.16, 0.0, 0.42 if not aiming else 0.2)
	if mod.brace and mod.brace_anim == null: mod.set_brace(lib().get_animation("aim"))
	_play(a, clampf(k, 0.45, 1.9), 0.22)
	# ноги довертаємо в бік руху (діагональ)
	var yaw := wrapf(atan2(side, fwd) - base_yaw, -PI, PI)   # праворуч +
	mod.hips_yaw = lerp_angle(mod.hips_yaw, clampf(-yaw, -1.0, 1.0), 0.18)

func _apply(blend: float) -> void:
	var a: String = POSES[_pose]
	if OWN.has(look_id): a = OWN[look_id].get(_pose, a)
	if weapon != "" and weapon != "pistol":
		if a in ["sit", "sit_warm", "sit_knees", "sit_mug"]: a = "sit_gun"       # зброя лежить на колінах
		elif a == "sit_talk": a = "sit_talk_gun"
		elif a in ["lean", "idle_belt", "idle_fold", "idle_pockets"]: a = "idle_gun_b"
	if weapon == "pistol":
		if a == "idle_gun": a = "idle_pistol"
		elif a == "aim": a = "aim_pistol"
		elif a == "crouch_aim" and lib().has_animation("crouch_pistol"): a = "crouch_pistol"
	mod.aiming = a.begins_with("aim") or a.ends_with("_aim") or a == "crouch_pistol"
	# пістолет у спокої — за поясом
	if _gun and weapon == "pistol": _gun.visible = not (a.begins_with("sit") or a in ["lean", "idle_b", "idle_belt", "idle_fold", "idle_pockets"])
	_play(a, 1.0, blend)

func _play(a: String, speed: float, blend: float) -> void:
	if a != _cur:
		_cur = a
		ap.play(a, blend)
	ap.speed_scale = speed

func act(name: String) -> float:
	if dead and name != "stand_up": return 0.0
	if WHOLE.has(name):
		var a: String = WHOLE[name]
		dead = name.begins_with("die")
		mod.stop_act(); mod.grip_w = 0.0; mod.aim_w = 0.0; mod.look_w = 0.0; mod.hips_yaw = 0.0; mod.aiming = false; mod.brace = false; mod.lean = 0.0
		if dead:
			var fl: Array = FALLS[name].pick_random()
			a = fl[0]
			_play(a, fl[2], 0.16)
			ap.seek(fl[1], false)
			return (lib().get_animation(a).length - fl[1]) / float(fl[2])
		_play(a, 1.0, 0.12)
		if name == "fly": _pose = "fly"
		return lib().get_animation(a).length / ap.speed_scale
	if not ACTS.has(name): push_warning("HumanModel: нема дії " + name); return 0.0
	var d: Array = ACTS[name]
	var n: String = d[0]
	if weapon == "pistol" and (n == "fire" or n == "reload"): n += "_pistol"
	if n.begins_with("fire"):
		# стрільба: віддача кодом, рух рук лише коли зброя вже піднята
		mod.recoil = 1.0 if weapon != "shotgun" else 1.8
		_fire_t = 0.12
		return 0.12
	var an: Animation = lib().get_animation(n)
	if name == "hit":
		mod.flinch = Vector3(randf_range(-0.10, -0.25), randf_range(-0.3, 0.3), randf_range(-0.12, 0.12))
	mod.play_act(an, false, d[1], d[2], d[3], d[4] if d.size() > 4 else "")
	var dur: float = an.length / float(d[1])
	if name in ["reload", "throw", "wave", "drink", "point", "startle", "laugh"]: _grip_block = dur
	return dur

func aim(target: Vector3, weight: float) -> void:
	mod.aim_to = target; mod.aim_w = 0.0 if dead else clampf(weight, 0.0, 1.0)

func look(target: Vector3, weight: float) -> void:
	mod.look_to = target; mod.look_w = 0.0 if dead else clampf(weight, 0.0, 1.0)

func nod(amp := 1.0) -> void:
	# кивок: голова двічі хилиться й вертається
	mod.nod_t = 0.0; mod.nod_a = amp

func hold(item: Node3D) -> void:
	# річ у правій долоні (кухоль, гілка): середина речі — у долоні, вісь +Y речі — угору з кулака, +X — до долоні
	var k := hips_h / 0.9167
	item.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), Vector3(0, 0.088, -0.052) * k)
	_att.add_child(item)

func hand_pos() -> Vector3: return (skel.global_transform * (mod.out_hand if mod.ran else skel.get_bone_global_pose(mod.arm_r[2]))) * Vector3(0, 0.085, -0.04)

func say_mouth(level: float) -> void:
	if mod: mod.mouth = clampf(level, 0.0, 1.0)

# Темна пляма під ногами: на Низькій і Середній нема SSAO, і без неї люди ніби висять над землею.
var _blob: MeshInstance3D
var _hips_i := 0
static var _blob_m: StandardMaterial3D
func _ground_blob() -> void:
	if Cfg.is_forward(): return
	if _blob_m == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.62))
		g.add_point(0.35, Color(0, 0, 0, 0.42))
		g.set_color(g.get_point_count() - 1, Color(0, 0, 0, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_blob_m = StandardMaterial3D.new()
		_blob_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_m.albedo_texture = t
		_blob_m.render_priority = -2
		_blob_m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		_blob_m.distance_fade_min_distance = 45.0
		_blob_m.distance_fade_max_distance = 30.0
	_blob = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.15, 1.15)
	q.material = _blob_m
	_blob.mesh = q
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)

func _process(delta: float) -> void:
	if mod == null: return
	if _blob:
		var h: Vector3 = (skel.global_transform * skel.get_bone_global_pose(_hips_i)).origin
		_blob.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (1.5 if dead else 1.0)), Vector3(h.x, global_position.y + 0.025, h.z))
		_blob.visible = is_visible_in_tree() and h.y - global_position.y < 1.6
	_grip_block = maxf(_grip_block - delta, 0.0)
	var want := 1.0 if _gun and _grip and not dead and _grip_block <= 0.0 and _pose != "fly" and (not _cur.begins_with("sit") or _cur == "sit_gun") and not _cur.begins_with("die") else 0.0
	mod.grip_w = move_toward(mod.grip_w, want, delta * 5.0)
	if dead: mod.mouth = 0.0

# ---------- точки ----------
func head_pos() -> Vector3:
	if skel == null: return global_position + Vector3(0, 1.65, 0)
	var t := skel.global_transform * (mod.out_head if mod.ran else skel.get_bone_global_pose(mod.i_head))
	return t.origin + t.basis.y.normalized() * 0.09

func chest_pos() -> Vector3:
	if skel == null: return global_position + Vector3(0, 1.3, 0)
	return (skel.global_transform * (mod.out_chest if mod.ran else skel.get_bone_global_pose(mod.i_sp[2]))).origin

func muzzle() -> Transform3D:
	# -Z — куди летить куля
	if _muzzle and _muzzle.is_inside_tree(): return _muzzle.global_transform.orthonormalized()
	return Transform3D(global_basis, chest_pos())

# ---------- зброя ----------
static func _weapon_scene(kind: String) -> PackedScene:
	if not _weapons.has(kind):
		var p := "res://npc/models/w_%s.glb" % kind
		_weapons[kind] = load(p) if ResourceLoader.exists(p) else null
	return _weapons[kind]

func give_weapon(kind: String) -> void:
	if _gun: _gun.queue_free(); _gun = null; _muzzle = null; _grip = null
	weapon = kind
	if kind == "" or skel == null: _apply(0.2); return
	var ps := _weapon_scene(kind)
	if ps == null: push_warning("HumanModel: нема зброї " + kind); return
	_gun = ps.instantiate()
	_att.add_child(_gun)
	# у файлі зброї: ствол до -Z, верх +Y, початок координат — там, де долоня на руків'ї
	var g: Dictionary = lib().get_meta("grips")["pistol" if kind == "pistol" else "rifle"]
	var q := Quaternion(g["q"][0], g["q"][1], g["q"][2], g["q"][3])
	var b := Basis(q)                                  # осі моделі (вперед +Z) у системі кисті
	_gun.transform = Transform3D(b * Basis(Vector3.UP, PI), Vector3(0.0, 0.075, -0.035))
	mod.weapon_fwd = b * Vector3.BACK
	_muzzle = _gun.find_child("muzzle", true, false)
	_grip = _gun.find_child("grip_l", true, false)
	if _muzzle == null: _muzzle = _gun
	if _grip:
		var t := _grip.transform
		var p2 := _grip.get_parent()
		while p2 != _gun and p2 is Node3D: t = (p2 as Node3D).transform * t; p2 = p2.get_parent()
		if kind == "shotgun": t.origin += t.basis.z.normalized() * 0.09     # за задній край цівки: далі рука не дістає
		_grip.set_meta("in_hand", _gun.transform * t)
		mod.grip_node = _grip
		mod.grip_rot = Quaternion(Vector3.UP, PI) * Quaternion(g["lq"][0], g["lq"][1], g["lq"][2], g["lq"][3])
	elif kind == "pistol" and g.has("hands"):
		# пістолет обіруч: ліва кисть — як у вихідній позі прицілювання, відносно правої
		_grip = Node3D.new(); _gun.add_child(_grip)
		var ho := Vector3(g["hands"][0], g["hands"][1], g["hands"][2]) * hips_h
		_grip.set_meta("in_hand", Transform3D(b * Basis(Quaternion(g["lq"][0], g["lq"][1], g["lq"][2], g["lq"][3])), b * ho))
		mod.grip_node = _grip; mod.grip_rot = Quaternion.IDENTITY
	else: mod.grip_node = null
	for m in _gun.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	_apply(0.2)

func drop_weapon() -> void:
	# зброя випадає з руки й лежить на землі
	if _gun == null: return
	var g := _gun
	var t := g.global_transform
	_gun = null; _muzzle = null; _grip = null; weapon = ""; mod.grip_node = null; mod.grip_w = 0.0
	var world: Node = null
	if get_tree(): world = Game.main.temp if Game.main and Game.main.get("temp") else get_tree().current_scene
	if world == null: g.queue_free(); return
	var rb := RigidBody3D.new()
	rb.collision_layer = 8; rb.collision_mask = 1; rb.mass = 3.0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.06, 0.16, 0.75 if not g.has_meta("small") else 0.2)
	cs.shape = bx; cs.position = Vector3(0, 0.04, -0.2 if not g.has_meta("small") else -0.05); rb.add_child(cs)
	world.add_child(rb)
	rb.global_transform = t.orthonormalized()
	g.get_parent().remove_child(g); rb.add_child(g); g.transform = Transform3D.IDENTITY
	rb.linear_velocity = global_basis * Vector3(randf_range(-0.6, 0.6), 0.6, -0.7)
	rb.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3))
	Spawn.smooth(rb)
	if get_parent() is Trooper and world == Game.main.temp: return
	var cleanup := rb.create_tween()
	cleanup.tween_interval(40.0)
	cleanup.tween_callback(rb.queue_free)
