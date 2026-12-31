extends Node3D
# Сюжет: голоси, вогнище, сценки, рейки
const Lines = preload("res://src/lines.gd")
const FIRE := Vector3(-14, 0, 26)
const RAILS := Vector3(-9, 0, 16)
const TUNE := [3, 1, 4, 2, 3]
const CREDITS := """МОКРИЙ КУТ



Тиміш, Дід Бемоль, Гвіздок, Лінивий — голос «Олекса»
Орися, Зоряна — голос «Тетяна»
Гречка, Шпак, Кабачок, Тридцятий — голос «Микита»
Українські голоси Piper


Моделі, ліцензія CC BY 4.0, sketchfab.com

Боєць у спорядженні — SpatialNeglect
Солдат у камуфляжі — joneborden123
Мокляк — giantSwing
Луна — Elisey
Крук — Alexei Ostapenko
Помпова рушниця — VITALIY MARUSEV
Стара будівля, підстанція — MrUnity
Цегляна будівля, під'їзд — Abandoned Scans
Протигаз ГП-5 — MattMakesSwords
Лічильник Гейгера — Jonathan Brown
Військова радіостанція — Lyskilde
Зупинка — Tom


Текстури, небо й реквізит — Poly Haven, CC0
polyhaven.com


Рушій — Godot Engine, ліцензія MIT



Дякуємо, що слухали.
"""

class HitBody extends StaticBody3D:
	var cb: Callable
	func hit(dmg := 1.0, pos := Vector3.ZERO, dir := Vector3.ZERO, _part := ""): cb.call(dmg, pos, dir)

class UseBody extends StaticBody3D:
	var cb: Callable
	func use(): cb.call()

var goal := Vector3.ZERO          # куди веде мета
var _tok := 0
var _skip := false
var _cut := false
var _cam: Camera3D
var _keys := []
var _key_t := 0.0
var _busy_until := 0.0
var _streams := {}
var _live := []                   # програвачі голосів
var _speak := {}
var _speak_t := {}
var _done := {}                   # одноразові репліки моменту
var _found := false
var _cleared := false
var _has_key := false
var _m := 0
# вогнище
var camp: Node3D
var folk := {}                    # ім'я -> вузол
var _fire_l: OmniLight3D
var _fire_snd
var loza: Node3D
var _loza_taken := false
var _giving := false
var _camp_i := 0
var _camp_on := false
var _react := []                  # черга реакцій
var _react_t := {}
var _aim_t := 0.0
# рейки
var rails := []
var _hist := []
var _solved := false
var _hush := false
var _lid: Node3D
var _note: Node3D
var _note_body: UseBody
# маяк
var _beacon: Node3D
var _beacon_m: StandardMaterial3D
var _crow: Node3D
var _oris: Node3D
var _dawn: OmniLight3D

func build():
	_buses()
	_cam = Camera3D.new(); _cam.far = 160.0; _cam.fov = 58.0; add_child(_cam)
	_build_camp()
	_build_rails()
	_build_beacon()
	_build_way()
	_crow = _try_model("res://assets/people_creatures_props/crow.glb")
	if _crow:
		_crow.scale = Vector3.ONE*0.006; _crow.visible = false; add_child(_crow)
	_build_final()
	if G.has_signal("noise"): G.noise.connect(_on_noise)

func _try_model(p: String) -> Node3D:
	return G.model(p) if ResourceLoader.exists(p) else null

# ---------------- голоси ----------------
func _buses():
	var out := "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
	if AudioServer.get_bus_index("VoiceRadio") < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus(); AudioServer.set_bus_name(i, "VoiceRadio"); AudioServer.set_bus_send(i, out)
		var hp := AudioEffectHighPassFilter.new(); hp.cutoff_hz = 480; hp.db = AudioEffectFilter.FILTER_12DB; AudioServer.add_bus_effect(i, hp)
		var ds := AudioEffectDistortion.new(); ds.mode = AudioEffectDistortion.MODE_OVERDRIVE; ds.drive = 0.28; ds.post_gain = -2.0; AudioServer.add_bus_effect(i, ds)
		var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 2900; lp.db = AudioEffectFilter.FILTER_12DB; AudioServer.add_bus_effect(i, lp)
	if AudioServer.get_bus_index("VoiceLuna") < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus(); AudioServer.set_bus_name(i, "VoiceLuna"); AudioServer.set_bus_send(i, out)
		var ch := AudioEffectChorus.new(); ch.voice_count = 2; ch.wet = 0.45; ch.dry = 0.8; AudioServer.add_bus_effect(i, ch)
		var rv := AudioEffectReverb.new(); rv.room_size = 0.62; rv.wet = 0.4; rv.dry = 0.75; rv.damping = 0.6; AudioServer.add_bus_effect(i, rv)

func _stream(file: String) -> AudioStream:
	if _streams.has(file): return _streams[file]
	var p := "res://voice/"+file
	var s: AudioStream = null
	if ResourceLoader.exists(p): s = load(p)
	elif FileAccess.file_exists(p): s = AudioStreamWAV.load_from_file(p)
	_streams[file] = s
	return s

func say(id: String, node = null, radio := false) -> float:
	var e = Lines.L.get(id)
	if e == null: e = Lines.L.get(id+str(randi() % 3+1))
	if e == null: return 0.0
	if _live.size() > 24: _live = _live.slice(12)
	_done[id] = true
	var st := _stream(e.file)
	var pitch: float = e.pitch
	var dur: float = (st.get_length()/pitch) if st else 1.0+e.text.length()*0.062
	var is_radio: bool = radio or e.radio
	var luna: bool = e.has("luna")
	var rb := "Radio" if AudioServer.get_bus_index("Radio") >= 0 else "VoiceRadio"
	var bus := rb if is_radio else ("VoiceLuna" if luna else "Voice")
	if AudioServer.get_bus_index(bus) < 0: bus = "Master"
	if node != null and not (is_instance_valid(node) and node is Node3D and node.is_inside_tree()): node = null
	var far := 0.0
	var ps = _ppos()
	if node and ps != null: far = node.global_position.distance_to(ps)
	if st:
		var pl = null
		if G.sfx and G.sfx.has_method("play_stream"):
			if node and is_instance_valid(_speak.get(node)) and _speak[node].stream != null and _speak[node].playing and _speak_t.get(node, 0.0) > G.t: _speak[node].stop()
			pl = G.sfx.play_stream(st, node, bus, 5.0 if node else (0.0 if is_radio else 2.0))
			if pl: pl.pitch_scale = pitch
			if node: _speak[node] = pl; _speak_t[node] = G.t+dur
		else:
			pl = AudioStreamPlayer.new(); pl.stream = st; pl.pitch_scale = pitch; pl.bus = bus
			add_child(pl); pl.play(); pl.finished.connect(pl.queue_free)
		if pl: _live.append([pl, st])
	if is_radio: _sfx("radio_beep", null, -14.0)
	if node and node.has_method("talk"): node.talk(dur)
	var camp_far: bool = node != null and folk.values().has(node) and far > (10.0 if _m == 2 else 17.0)
	if far < 32.0 and not camp_far and G.hud and G.hud.has_method("subtitle"): G.hud.subtitle(e.who, e.text, dur)
	if node == null or (folk.values().has(node) and not camp_far): _busy_until = maxf(_busy_until, G.t+dur)
	return dur

func busy() -> bool: return G.t < _busy_until

func hush_voices():
	for a in _live:
		if is_instance_valid(a[0]) and a[0].stream == a[1]: a[0].stop()
	_live.clear(); _busy_until = 0.0

func _sfx(n: String, pos = null, db := 0.0, pitch := 1.0):
	if G.sfx and G.sfx.has_method("play"): return G.sfx.play(n, pos, db, pitch)
	return null

func _ppos():
	return G.player.global_position if G.player and G.player is Node3D else null

func wait(sec: float, tok: int) -> bool:
	var e: float = G.t+sec
	while G.t < e:
		if tok != _tok: return false
		if _skip: return true
		await get_tree().process_frame
	return tok == _tok

# репліки одна за одною: [id, хто говорить, пауза після]
func seq(list: Array, tok: int) -> bool:
	for x in list:
		if tok != _tok: return false
		var d := say(x[0], x[1] if x.size() > 1 else null)
		if not await wait(d+(x[2] if x.size() > 2 else 0.25), tok): return false
	return true

func _once(id: String, node = null) -> bool:
	if _done.has(id): return false
	_done[id] = true
	say(id, node)
	return true

func _obj(t: String, pos := Vector3.ZERO, col := Color(1.0, 0.55, 0.25)):
	goal = pos
	if G.hud and G.hud.has_method("objective"): G.hud.objective(t)
	if _beacon:
		_beacon.visible = pos != Vector3.ZERO
		if _beacon.visible:
			_beacon.global_position = pos
			_beacon_m.albedo_color = col

# ---------------- потік ----------------
func enter(m: int, jumped: bool):
	var was := _m
	_m = m
	if jumped or m == 0 or m == 6:
		_tok += 1; hush_voices(); _giving = false; _camp_on = false; _react.clear()
		_end_cut()
		_hush_end()
	if jumped or m == 0:
		_done.clear(); _found = m > 2; _cleared = m > 3; _has_key = m > 4
		_loza_taken = m > 1
		_hist.clear()
		if _solved and (m == 0 or not _note.visible): _reset_rails()
	elif m == 4: _has_key = false
	_skip = false
	if loza:
		loza.visible = not _loza_taken
		loza.process_mode = Node.PROCESS_MODE_DISABLED if _loza_taken else Node.PROCESS_MODE_INHERIT
	var folk_on := m < 5
	for f in folk.values(): f.visible = folk_on
	if _way: _way.visible = m == 5
	camp.visible = m != 6
	match m:
		0:
			_obj("Іди дорогою до Мокрого Кута", Vector3.ZERO)
			var tests: bool = G.game and (G.game.shot_mode or G.game.args.has("moment"))
			if not tests or G.game.args.has("intro") or G.game.args.has("cine"): _intro()
			else: _fade(0.0, 0.0)
		1:
			_obj("Пройди поміж завмертями. Кидай шишки, G", FIRE+Vector3(0, 1.0, 0))
		2:
			_loza_taken = true
			if loza: loza.visible = false; loza.process_mode = Node.PROCESS_MODE_DISABLED
			_obj("Знайди вчорашок у лузі. Стрілка «Лози» веде", Vector3.ZERO)
			if not jumped: _take("loza")
		3:
			_obj("Відбери в Просіки папери зі сховища", Vector3.ZERO)
			if not jumped and _in_hand("loza"): _take("rifle")
		4:
			_obj("Знайди ключ від сховища в дальній кімнаті. Тихо", Vector3.ZERO)
			if not jumped and G.player and G.player.has_method("light"): G.player.light(true)
			if not jumped and _in_hand("loza"): _take("shotgun")
			_later(6.2, func(): _once("amb_1"))   # спершу з темряви кличе чужий голос
		5:
			_obj("До сховища! За дорогою, на південному сході", Vector3(43.6, 2.7, 58), Color(1.0, 0.16, 0.08))
			_storm_talk()
		6: _final()
	if was != m and m != 6: _place_final(false)

func _in_hand(k: String) -> bool:
	var g = G.player.get("w") if G.player else null
	return g != null and g.get("cur") == k

func _take(k: String):
	var g = G.player.get("w") if G.player else null
	if g and g.has_method("select"): g.select(k)

func _later(sec: float, cb: Callable):
	var tok := _tok
	if await wait(sec, tok): cb.call()

func _storm_talk():
	var tok := _tok
	if not await wait(0.8, tok): return
	if not await seq([["buria_warn1", null, 0.3], ["buria_warn2", null, 2.5]], tok): return
	if _m == 5 and not _done.has("in"): say("buria_warn3")

func on_found():
	if _found: return
	_found = true
	_obj("Перейди дорогу на схід, до руїн Просіки", Vector3(19, 1.5, 0), Color(1.0, 0.45, 0.15))
	var tok := _tok
	if not await wait(1.6, tok): return
	if not busy() and not _done.has("find_take"): say("find_take")
	while busy():
		if not await wait(0.2, tok): return
	if not await wait(1.0, tok): return
	say("find_radio")

func on_squad_cleared():
	if _cleared: return
	_cleared = true
	_obj("Ключ в амбулаторії, на північному заході", Vector3(-25.6, 2.9, -50), Color(0.7, 0.9, 1.0))
	var tok := _tok
	if not await wait(2.5, tok): return
	await seq([["clear_1", null, 0.9], ["clear_2", null, 0.5]], tok)

func on_key():
	if _has_key or _m != 4: return
	_has_key = true
	_obj("Вийди з амбулаторії. Без звуку", Vector3(-25.6, 2.0, -50), Color(0.7, 0.9, 1.0))
	_later(0.6, func(): say("key_take"))

func on_storm_over():
	if _m != 5: return
	if G.game: G.game.finish()

func on_shelter():
	if _done.has("in") or _m != 5: return
	_done["in"] = true
	_obj("Перечекай бурю", Vector3.ZERO)
	var tok := _tok
	hush_voices()
	if not await wait(0.8, tok): return
	await seq([["shelter_in", null, 2.0], ["shelter_wait", null, 0.5]], tok)

func _flow(p: Vector3):
	match _m:
		0:
			if p.z < 67.0: _begin(1)
			elif p.z < 80.0 and p.z > 70.0: _once("start_1")
		1:
			if p.z < 58.5 and p.z > 48.0:
				if not _done.has("trap_hint") and not busy():
					_once("trap_hint"); _later(5.5, func(): if _m == 1 and not busy(): _once("trap_hint2"))
			if p.z < 45.0 and p.z > 36.0 and not busy(): _once("trap_moklyak")
			if p.z < 35.5 and absf(p.x) < 12.0 and not _done.has("trap_pass"):
				_once("trap_pass"); _obj("Підійди до вогнища", FIRE+Vector3(0, 1.0, 0))
			if p.distance_to(FIRE) < 6.0 and not _loza_taken and not _done.has("obj_l"):
				_done["obj_l"] = true; _obj("Візьми «Лозу» біля вогнища", Vector3.ZERO)
			if _loza_taken and (not _giving or p.x < -23.0): _begin(2)
			elif not _loza_taken and p.x < -23.0 and p.distance_to(FIRE) < 20.0 and not busy(): _once("give_wait", folk.get("Гречка"))
		2:
			if not _found and G.player.get("has_find") == true: on_found()
			if _found and p.x > 9.0 and absf(p.z) < 26.0: _begin(3)
		3:
			if _cleared and p.distance_to(Vector3(-24, p.y, -50)) < 7.0: _begin(4)
		4:
			if _has_key and p.x > -25.0: _begin(5)
		5:
			if G.interior and G.interior.has_method("is_inside") and G.interior.is_inside(p): on_shelter()
			# буря вже вдарила, а він відмотав назад: дати ще шість секунд
			var wz = G.weather
			if wz and wz.get("_hit_done") == true and float(wz.get("_lift")) < 0.0 and wz.get("sheltering") == false and wz.get("storm_on") == true and G.player.get("dead") == false and G.player.get("rewinding") == false:
				wz.storm_t = wz.HIT_T-6.0; wz._hit_done = false

func _begin(m: int):
	if G.game: G.game.begin(m)

func _process(d):
	_anim_fire()
	_anim_rails(d)
	if _beacon and _beacon.visible and _m != 6:
		var k := 0.55+0.45*sin(G.t*2.1)
		_beacon.scale = Vector3.ONE*(0.7+0.3*k)
		if _m == 5:
			var bp = _ppos()
			if bp: _beacon.scale *= clampf((bp as Vector3).distance_to(goal)*0.035, 1.0, 3.6)
		_beacon_m.albedo_color.a = 0.35+0.4*k
	_mark_tick()
	if _cut: _cam_step(d)
	if find_free: _no_price()
	var p = _ppos()
	if p == null or _cut or G.game == null or not G.game.ready_done: return
	_flow(p)
	_camp_watch(p, d)

func _input(e):
	if _cut and _m == 0 and not _skip and _key_t > 0.3 and (e is InputEventKey and e.pressed and not e.echo or e is InputEventMouseButton and e.pressed) and G.hud and G.hud.has_method("hint"):
		G.hud.hint("Пробіл — пропустити", 1.6)
	if _cut and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER]:
		if _m == 0: _skip = true
		elif _m == 6 and _key_t > 1.0 and G.hud and is_instance_valid(G.hud.get("credits_c")) and G.game: G.game.restart()

# ---------------- вогнище ----------------
func _cyl(r: float, h: float, mat: Material, parent: Node3D, pos: Vector3, rot := Vector3.ZERO, r2 := -1.0, seg := 10) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.bottom_radius = r; c.top_radius = r if r2 < 0.0 else r2; c.height = h; c.radial_segments = seg; c.rings = 1
	var mi := MeshInstance3D.new(); mi.mesh = c; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	mi.visibility_range_end = 70.0; parent.add_child(mi); return mi

func _box(s: Vector3, mat: Material, parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = s
	var mi := MeshInstance3D.new(); mi.mesh = b; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	mi.visibility_range_end = 70.0; parent.add_child(mi); return mi

func _static(parent: Node3D, shape: Shape3D, pos: Vector3, surf: String, rot := Vector3.ZERO):
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("surf", surf)
	var c := CollisionShape3D.new(); c.shape = shape; b.add_child(c); b.position = pos; b.rotation = rot; parent.add_child(b)

func _soft_tex(pw := 1.0) -> GradientTexture2D:
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.4*pw, Color(1, 1, 1, 0.45))
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 64; t.height = 64; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	return t

func _build_camp():
	camp = Node3D.new(); camp.position = FIRE+Vector3(0, G.h(FIRE.x, FIRE.z), 0); add_child(camp)
	var bark: Material = G.mat("bark_brown_02", 1.0, Color(0.55, 0.5, 0.45), 0.3)
	var char_m: StandardMaterial3D = (G.mat("bark_brown_02", 1.0) as StandardMaterial3D).duplicate(); char_m.albedo_color = Color(0.1, 0.085, 0.075); char_m.roughness = 1.0
	char_m.emission_enabled = true; char_m.emission = Color(0.0, 0.0, 0.0); char_m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD; char_m.emission_energy_multiplier = 0.9
	var en := NoiseTexture2D.new(); en.width = 64; en.height = 64; en.seamless = true; var ef := FastNoiseLite.new(); ef.frequency = 0.09; en.noise = ef
	var er := Gradient.new(); er.set_color(0, Color.BLACK); er.set_color(1, Color(1.0, 0.36, 0.06)); er.set_offset(0, 0.62); er.set_offset(1, 0.95); en.color_ramp = er; char_m.emission_texture = en
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.05, 0.05, 0.05); iron.roughness = 0.55; iron.metallic = 0.6
	# попіл і камені кільцем
	var ash := StandardMaterial3D.new(); ash.albedo_color = Color(0.09, 0.085, 0.08); ash.roughness = 1.0
	_cyl(0.62, 0.05, ash, camp, Vector3(0, 0.02, 0), Vector3.ZERO, 0.5, 16)
	var rock := SphereMesh.new(); rock.radius = 0.15; rock.height = 0.24; rock.radial_segments = 7; rock.rings = 4
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = rock; mm.instance_count = 13
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 13:
		var a := TAU*i/13.0
		var b := Basis.from_euler(Vector3(rng.randf()*3, rng.randf()*3, rng.randf()*3)).scaled(Vector3(rng.randf_range(0.7, 1.25), rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.2)))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a)*0.62, 0.05, sin(a)*0.62)))
	var rm := MultiMeshInstance3D.new(); rm.multimesh = mm; rm.material_override = G.mat("dirty_concrete", -0.9, Color(0.45, 0.42, 0.4)); rm.visibility_range_end = 60; camp.add_child(rm)
	# дрова в вогні
	for i in 6:
		var a := TAU*i/6.0+0.3
		_cyl(0.05, 0.75, char_m, camp, Vector3(cos(a)*0.17, 0.17, sin(a)*0.17), Vector3(sin(a)*-0.95, 0, cos(a)*0.95)*Vector3(-1, 1, 1), 0.04, 7)
	# тринога й казанок
	for i in 3:
		var a: float = TAU*i/3.0+0.5
		var top := Vector3(0, 1.45, 0); var bot := Vector3(cos(a)*0.72, 0, sin(a)*0.72)
		var mi := _cyl(0.014, top.distance_to(bot), iron, camp, (top+bot)*0.5)
		var y := (top-bot).normalized(); var x := y.cross(Vector3.RIGHT).normalized(); mi.basis = Basis(x, y, x.cross(y))
	_cyl(0.004, 0.62, iron, camp, Vector3(0, 1.14, 0))
	_kettle(iron, Vector3(0, 0.62, 0))
	# колоди-сидіння
	var seats := [[rad_to_deg(2.35), 2.36], [rad_to_deg(4.35), 2.36], [rad_to_deg(0.4), 2.36]]   # колоди-лави стоять у world.gd
	# полум'я
	var fs := Shader.new(); fs.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D n : repeat_enable;
uniform float ph = 0.0;
void vertex(){
	vec3 c = MODEL_MATRIX[3].xyz; vec3 v = CAMERA_POSITION_WORLD - c; v.y = 0.0; v = normalize(v);
	vec3 r = normalize(cross(vec3(0.0,1.0,0.0), v));
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 w = c + (r*VERTEX.x + vec3(0.0,1.0,0.0)*VERTEX.y)*s;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(w,1.0);
}
void fragment(){
	vec2 u = UV; float y = 1.0-u.y;
	float a = texture(n, vec2(u.x*0.8+ph, u.y*0.55+TIME*0.75+ph)).r;
	float b = texture(n, vec2(u.x*1.7-ph, u.y*1.1+TIME*1.25)).r;
	float x = (u.x-0.5)*2.0 + (a-0.5)*1.15*y;
	float w = mix(0.62, 0.04, pow(y,0.75));
	float f = smoothstep(w, w*0.25, abs(x));
	f *= smoothstep(0.0,0.10,y) * smoothstep(1.0,0.35,y + (b-0.5)*0.9);
	f *= 0.55 + 0.9*b;
	vec3 col = mix(vec3(0.95,0.16,0.02), vec3(1.0,0.62,0.18), smoothstep(0.15,0.75,f));
	col = mix(col, vec3(1.0,0.88,0.55), smoothstep(0.75,1.15,f));
	ALBEDO = col*f*1.25; ALPHA = 1.0;
}"""
	var nt := NoiseTexture2D.new(); nt.width = 128; nt.height = 128; nt.seamless = true
	var fn := FastNoiseLite.new(); fn.frequency = 0.03; fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nt.noise = fn
	for i in 3:
		var q := QuadMesh.new(); q.size = Vector2(0.75, 0.95); q.center_offset = Vector3(0, 0.45, 0)
		var sm := ShaderMaterial.new(); sm.shader = fs; sm.set_shader_parameter("n", nt); sm.set_shader_parameter("ph", 0.37*i)
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = sm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = [Vector3(0, 0.06, 0), Vector3(0.14, 0.05, 0.08), Vector3(-0.12, 0.05, -0.1)][i]; mi.scale = Vector3.ONE*[1.0, 0.7, 0.62][i]
		mi.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2, 2)); mi.visibility_range_end = 90; camp.add_child(mi)
	_particles(camp, 14, 1.6, Vector3(0, 0.3, 0), 0.02, Color(1.0, 0.5, 0.12, 1), true, 1.1, 0.25)
	_particles(camp, 16, 5.0, Vector3(0, 0.9, 0), 0.9, Color(0.4, 0.42, 0.42, 0.16), false, 0.75, 0.1)
	_fire_l = OmniLight3D.new(); _fire_l.light_color = Color(1.0, 0.6, 0.31); _fire_l.omni_range = 8.5; _fire_l.light_energy = 2.4; _fire_l.position = Vector3(0, 0.75, 0)
	_fire_l.omni_attenuation = 1.2; _fire_l.shadow_enabled = false; _fire_l.distance_fade_enabled = true; _fire_l.distance_fade_begin = 45; _fire_l.distance_fade_length = 15; camp.add_child(_fire_l)
	# ящик, гасова лампа, «Лоза»
	var cr := _try_model("res://assets/models/wooden_crate_01/wooden_crate_01.gltf")
	if cr:
		cr.position = Vector3(1.45, 0, -1.55); cr.rotation.y = 0.9; camp.add_child(cr)
		var bs := BoxShape3D.new(); bs.size = Vector3(0.83, 0.35, 0.41); _static(camp, bs, Vector3(1.45, 0.17, -1.55), "wood", Vector3(0, 0.9, 0))
	loza = Node3D.new(); loza.position = Vector3(1.45, 0.35, -1.55); loza.rotation.y = 2.4; camp.add_child(loza)
	var rd := _try_model("res://assets/people_creatures_props/army_radio.glb")
	if rd: rd.scale = Vector3.ONE*0.0085; loza.add_child(rd)
	var ub := UseBody.new(); ub.collision_layer = 16; ub.collision_mask = 0; ub.set_meta("prompt", "Взяти «Лозу»"); ub.cb = _take_loza
	var uc := CollisionShape3D.new(); var us := BoxShape3D.new(); us.size = Vector3(0.7, 0.6, 0.6); uc.shape = us; uc.position.y = 0.1; ub.add_child(uc); loza.add_child(ub)
	# люди
	var names := ["Гречка", "Дід Бемоль", "Зоряна"]
	var HS = load("res://src/human.gd") if ResourceLoader.exists("res://src/human.gd") else null
	for i in 3:
		var a := deg_to_rad(seats[i][0])
		var h: Node3D = null
		if HS and HS.can_instantiate():
			h = HS.new(); camp.add_child(h)
			if h.has_method("setup"): h.setup("plain")
			if h.has_method("gun"): h.gun(false)
			if h.has_method("mask"): h.mask(i == 2)
		else:
			h = Node3D.new(); camp.add_child(h)
		h.name = "Folk%d" % i
		h.position = Vector3(cos(a), 0, sin(a))*(seats[i][1]-0.05)
		folk[names[i]] = h
		_calm(h)
		if i < 2 and h.get("sk") is Skeleton3D:
			var wool := StandardMaterial3D.new(); wool.albedo_color = [Color(0.16, 0.13, 0.08), Color(0.1, 0.1, 0.11)][i]; wool.roughness = 1.0
			var hat := Node3D.new(); var dm := _dome(0.128, 0.15, wool); dm.position = Vector3(0, 0.115, 0.0); dm.scale = Vector3(0.92, 1.0 if i == 0 else 0.75, 1.08); dm.rotation.x = -0.12; hat.add_child(dm)
			var br := _cyl(0.124, 0.045 if i == 0 else 0.014, wool, hat, Vector3(0, 0.125, 0.0 if i == 0 else 0.06), Vector3(0.0 if i == 0 else 0.16, 0, 0), 0.128, 18); br.scale = Vector3(0.94, 1, 1.08)
			hat.scale = Vector3.ONE*0.88; hat.position = Vector3(0, 0.033, 0.002)
			_head_attach(h, hat)
		_tint(h, [Color(0.95, 0.85, 0.7), Color(0.72, 0.74, 0.82), Color(0.8, 0.95, 0.85)][i])
		if h.get("on_hit") != null:
			var hh = h; var nm: String = names[i]
			h.on_hit = func(_a, _b, _c): hh.hp = 1000.0; _folk_hit(nm)
			continue
		var hb := HitBody.new(); hb.collision_layer = 4; hb.collision_mask = 0; hb.set_meta("surf", "flesh"); hb.cb = func(_a, _b, _c): _folk_hit(names[i])
		var hc := CollisionShape3D.new(); var cs := CapsuleShape3D.new(); cs.radius = 0.32; cs.height = 1.3; hc.shape = cs; hc.position.y = 0.68; hb.add_child(hc); h.add_child(hb)

func _kettle(mat: Material, pos: Vector3):
	var prof := [[0.0, 0.0], [0.13, 0.01], [0.19, 0.08], [0.2, 0.17], [0.17, 0.25], [0.185, 0.27], [0.165, 0.27], [0.155, 0.2], [0.0, 0.19]]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for i in prof.size()-1:
		for k in 16:
			var a0 := TAU*k/16.0; var a1 := TAU*(k+1)/16.0
			var f := func(p, a): return Vector3(cos(a)*p[0], p[1], sin(a)*p[0])
			var v0: Vector3 = f.call(prof[i], a0); var v1: Vector3 = f.call(prof[i], a1); var v2: Vector3 = f.call(prof[i+1], a1); var v3: Vector3 = f.call(prof[i+1], a0)
			for v in [v0, v2, v1, v0, v3, v2]: st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.position = pos; camp.add_child(mi)
	var m2: StandardMaterial3D = mat.duplicate(); m2.cull_mode = BaseMaterial3D.CULL_DISABLED; mi.material_override = m2
	var tor := TorusMesh.new(); tor.inner_radius = 0.165; tor.outer_radius = 0.175; tor.rings = 20; tor.ring_segments = 6
	var h := MeshInstance3D.new(); h.mesh = tor; h.material_override = mat; h.position = pos+Vector3(0, 0.2, 0); h.rotation.x = PI/2; h.scale = Vector3(1.05, 1, 1.15); camp.add_child(h)

func _particles(par: Node3D, n: int, life: float, pos: Vector3, size: float, col: Color, add: bool, vel: float, spread: float):
	var g := GPUParticles3D.new(); g.amount = n; g.lifetime = life; g.position = pos; g.preprocess = life
	var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 14; pm.initial_velocity_min = vel*0.6; pm.initial_velocity_max = vel*1.3
	pm.gravity = Vector3(0.12, 0.15, 0.05); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = spread
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.5; pm.turbulence_noise_scale = 1.6; pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.14
	var sc := CurveTexture.new(); var c := Curve.new(); c.max_value = 3.0
	if add: c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0.1))
	else: c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(1, 2.2))
	sc.curve = c; pm.scale_curve = sc
	var gr := Gradient.new(); gr.set_color(0, Color(col, 0.0 if not add else col.a)); gr.add_point(0.2, col); gr.set_color(2, Color(col, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2.ONE*size
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.albedo_texture = _soft_tex()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m; g.draw_pass_1 = q; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 70; g.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8)); par.add_child(g)
	return g

func _tint(n: Node, c: Color):
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for s in mi.mesh.get_surface_count():
			var m = mi.get_active_material(s)
			if m is StandardMaterial3D and not ("mask" in String(mi.get_path()).to_lower()):
				var k: StandardMaterial3D = m.duplicate(); k.albedo_color = Color(m.albedo_color.r*c.r, m.albedo_color.g*c.g, m.albedo_color.b*c.b, m.albedo_color.a); mi.set_surface_override_material(s, k)

func _calm(h):
	if h.has_method("pose"): h.pose(["sit", "sit_warm", "sit_lean"][randi()%3])
	if h.has_method("face"): h.face(FIRE)
	h.set("look", null)

# сидячи повертають голову, а тулуб лише трохи: ноги лишаються перед колодою
func _gaze(f, p: Vector3):
	if not f.has_method("face"): return
	var to: Vector3 = FIRE-f.global_position; to.y = 0.0
	var v: Vector3 = p-f.global_position; v.y = 0.0
	if v.length() < 0.1 or to.length() < 0.1: return
	var a := clampf(to.signed_angle_to(v, Vector3.UP), -2.2, 2.2)
	f.face(f.global_position+to.rotated(Vector3.UP, clampf(a*0.35, -0.5, 0.5)))
	var g: Vector3 = f.global_position+to.normalized().rotated(Vector3.UP, a)*maxf(v.length(), 1.0); g.y = p.y
	f.set("look", g)

func _anim_fire():
	if _fire_l and camp.visible:
		var t: float = G.t
		_fire_l.light_energy = 2.9+0.4*sin(t*9.1)+0.3*sin(t*14.7+1.3)+0.2*sin(t*23.0)
		_fire_l.position = Vector3(sin(t*7.0)*0.05, 0.75+sin(t*11.0)*0.04, cos(t*8.3)*0.05)

const CAMP_ORDER := ["a1", "s1", "a5", "a2", "a4", "s2", "a3", "a6"]

func _camp_loop():
	if _camp_on: return
	_camp_on = true
	var tok := _tok
	var quiet: float = G.t+1.5
	while tok == _tok and _camp_on:
		await get_tree().process_frame
		var p = _ppos()
		if p == null or _m >= 5 or p.distance_to(FIRE) > 28.0: break
		if _giving or _hush: quiet = G.t+2.0; continue
		if not _react.is_empty():
			await _do_react(tok); quiet = G.t+2.0; continue
		if G.t < quiet or busy() or p.distance_to(FIRE) > (9.5 if _m == 2 else 25.0): continue
		var g: String = CAMP_ORDER[_camp_i % CAMP_ORDER.size()]; _camp_i += 1
		if g.begins_with("s"):
			_sfx("twig", FIRE+Vector3(randf_range(-9, -6), 0.3, randf_range(-6, 6)), 4.0)
			for f in folk.values():
				if f.has_method("pose"): f.pose("sit_scared")
				_gaze(f, FIRE+Vector3(-9, 0.8, randf_range(-5, 5)))
			await wait(0.9, tok)
		var i := 1
		while Lines.L.has("%s_%d" % [g, i]):
			if tok != _tok or _giving: break
			if _m == 2 and _ppos().distance_to(FIRE) > 13.0: break
			if not _react.is_empty(): await _do_react(tok); await wait(1.2, tok)
			var id := "%s_%d" % [g, i]
			var who = folk.get(Lines.L[id].who)
			if g == "s1" and i == 5 or g == "a3" and i == 7: await wait(1.6, tok)
			for f in folk.values():
				if f == who or not who: continue
				if randf() < 0.8: _gaze(f, who.global_position+Vector3(0, 1.15, 0))
				else: f.set("look", FIRE+Vector3(0, 0.4, 0))
			if who:      # мовець звертається до когось: до слухача або до гостя
				var pp: Vector3 = _ppos()
				var ls: Array = folk.values().filter(func(o): return o != who)
				if g.begins_with("s"): pass
				elif pp.distance_to(FIRE) < 6.0 and randf() < 0.4: _gaze(who, pp+Vector3(0, 1.6, 0))
				elif not ls.is_empty(): _gaze(who, ls[randi()%ls.size()].global_position+Vector3(0, 1.15, 0))
			var d := say(id, who)
			# живе перебивання: наступний інколи починає, поки цей ще договорює
			if not await wait(maxf(0.6, d+randf_range(-0.22, 0.45)), tok): return
			i += 1
		if tok != _tok: return
		for f in folk.values(): _calm(f)
		quiet = G.t+randf_range(2.5, 6.0)
	if tok == _tok: _camp_on = false

func _do_react(tok: int):
	var id: String = _react.pop_front()
	var who = folk.get(Lines.L[id].who)
	var p = _ppos()
	if p != null:
		for f in folk.values(): _gaze(f, p+Vector3(0, 1.6, 0))
	if id.begins_with("shot") or id.begins_with("aim"):
		for f in folk.values(): if f.has_method("pose"): f.pose("sit_scared")
	var d := say(id, who)
	await wait(d+0.35, tok)
	if tok == _tok and _react.is_empty():
		for f in folk.values(): _calm(f)

func _react_add(kind: String, gap: float, all := false):
	if G.t < _react_t.get(kind, -1.0): return
	_react_t[kind] = G.t+gap
	if all: for i in 3: _react.append("%s_%d" % [kind, i+1])
	else:
		var i: int = _done.get("n_"+kind, 0); _done["n_"+kind] = i+1
		_react.append("%s_%d" % [kind, i % 3+1])

func _camp_watch(p: Vector3, d: float):
	var dist := p.distance_to(FIRE)
	var near := dist < 45.0 and _m < 5
	for f in folk.values():
		f.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
	if G.sfx and G.sfx.has_method("loop_at") and _fire_snd == null: _fire_snd = G.sfx.loop_at("fire", FIRE+Vector3(0, 0.4, 0), -4.0)
	if _m >= 5: return
	if dist < 25.0 and not _camp_on: _camp_loop()
	if _giving: return
	if dist < 5.0 and _m < 3 and not _done.has("near"):
		_done["near"] = true; _react_add("near", 60.0, true)
	var c = G.player.get("cam")
	var rmb: bool = G.player.get("aiming") == true or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if dist < 14.0 and rmb and c is Camera3D:
		var hot := false
		for f in folk.values():
			var v: Vector3 = f.global_position+Vector3(0, 0.9, 0)-c.global_position
			if (-c.global_basis.z).dot(v.normalized()) > 0.985: hot = true
		_aim_t = _aim_t+d if hot else 0.0
		if _aim_t > 0.5: _aim_t = -3.0; _react_add("aim", 9.0)
	else: _aim_t = 0.0

func _folk_hit(_who): _react_add("shot", 4.0)

func _on_noise(pos: Vector3, loud: float):
	if loud >= 60.0 and _m < 3 and pos.distance_to(FIRE) < 24.0: _react_add("shot", 5.0)

func _take_loza():
	if _loza_taken: return
	_loza_taken = true; _giving = true
	loza.visible = false; loza.process_mode = Node.PROCESS_MODE_DISABLED
	_sfx("pickup"); _react.clear(); hush_voices()
	_obj("Знайди вчорашок у лузі за вогнищем", Vector3.ZERO)
	var tok := _tok
	var z = folk.get("Зоряна")
	for f in folk.values(): if G.player: _gaze(f, G.player.global_position+Vector3(0, 1.6, 0))
	await wait(0.4, tok)
	await seq([["give_1", z, 0.3], ["give_2", null, 0.3], ["give_3", folk.get("Дід Бемоль"), 0.3], ["give_4", folk.get("Гречка"), 0.2], ["give_5", z, 0.3]], tok)
	if tok == _tok:
		_giving = false
		for f in folk.values(): _calm(f)

# ---------------- рейки ----------------
func _build_rails():
	var root := Node3D.new(); root.position = RAILS+Vector3(0, G.h(RAILS.x, RAILS.z), 0); root.rotation.y = 0.35; root.name = "Rails"; add_child(root)
	var wood: Material = G.mat("bark_brown_02", 1.4, Color(0.6, 0.55, 0.5), 0.45)
	var rust: Material = G.mat("green_metal_rust", -1.6, Color(1.0, 0.72, 0.55), 0.3)
	var wire := StandardMaterial3D.new(); wire.albedo_color = Color(0.12, 0.1, 0.09); wire.roughness = 0.6; wire.metallic = 0.5
	for s in [-1.0, 1.0]:
		_cyl(0.085, 2.5, wood, root, Vector3(1.45*s, 1.2, 0), Vector3(0, 0, 0.03*s), 0.07, 9)
		_cyl(0.05, 1.5, wood, root, Vector3(1.45*s, 0.6, 0.42), Vector3(-0.62, 0, 0), 0.04, 7)
		var sh := CylinderShape3D.new(); sh.radius = 0.09; sh.height = 2.5; _static(root, sh, Vector3(1.45*s, 1.2, 0), "wood")
	_cyl(0.075, 3.3, wood, root, Vector3(0, 2.38, 0), Vector3(0, 0, PI/2+0.015), 0.06, 9)
	var lens := [1.5, 1.22, 0.98, 0.76]
	for i in 4:
		var l: float = lens[i]
		var piv := Node3D.new(); piv.position = Vector3(-0.99+0.66*i, 2.33, 0); root.add_child(piv)
		for s in [-1.0, 1.0]: _cyl(0.005, 0.27, wire, piv, Vector3(0.018*s, -0.13, 0), Vector3(0, 0, 0.1*s), -1.0, 5)
		var y := -0.26-l*0.5
		_box(Vector3(0.12, l, 0.018), rust, piv, Vector3(0, y, -0.055))
		_box(Vector3(0.02, l, 0.1), rust, piv, Vector3(0, y, 0))
		_box(Vector3(0.065, l, 0.035), rust, piv, Vector3(0, y, 0.055))
		var hb := HitBody.new(); hb.collision_layer = 1; hb.collision_mask = 0; hb.set_meta("surf", "metal"); hb.cb = func(dmg, _p, dir): _rail_hit(i, dmg, dir)
		var hc := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.14, l, 0.14); hc.shape = bs; hc.position.y = y; hb.add_child(hc); piv.add_child(hb)
		var ar := Area3D.new(); ar.collision_layer = 0; ar.collision_mask = 8; ar.monitorable = false
		var ac := CollisionShape3D.new(); var as2 := BoxShape3D.new(); as2.size = Vector3(0.3, l+0.1, 0.34); ac.shape = as2; ac.position.y = y; ar.add_child(ac); piv.add_child(ar)
		ar.body_entered.connect(func(b): _rail_hit(i, 6.0, b.linear_velocity if b is RigidBody3D else Vector3.FORWARD))
		rails.append({n = piv, a = 0.0, v = 0.0, t = -1.0, p = i*1.7, l = l})
	# низький ящик під рамою
	var bx := Node3D.new(); bx.position = Vector3(0.1, 0.2, 0.05); root.add_child(bx)
	var plank: Material = G.mat("bark_brown_02", 0.8, Color(0.42, 0.38, 0.34), 0.5)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.9, 0.4, 0.04), plank, bx, Vector3(0, -0.02, 0.28*s)); _box(Vector3(0.04, 0.4, 0.56), plank, bx, Vector3(0.43*s, -0.02, 0))
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.02, 0.018, 0.015); _box(Vector3(0.84, 0.02, 0.54), dark, bx, Vector3(0, 0.05, 0))
	_lid = Node3D.new(); _lid.position = Vector3(0, 0.19, -0.29); bx.add_child(_lid)
	for k in 4: _box(Vector3(0.94, 0.025, 0.142), plank, _lid, Vector3(0, 0, 0.075+0.147*k))
	_note = Node3D.new(); _note.position = Vector3(0, 0.1, 0); _note.visible = false; bx.add_child(_note)
	var paper := StandardMaterial3D.new(); paper.albedo_color = Color(0.86, 0.8, 0.66); paper.emission_enabled = true; paper.emission = Color(0.8, 0.6, 0.35); paper.emission_energy_multiplier = 0.25
	_box(Vector3(0.21, 0.004, 0.15), paper, _note, Vector3(0, 0, 0), Vector3(0.05, 0.3, 0))
	var pen := StandardMaterial3D.new(); pen.albedo_color = Color(0.12, 0.14, 0.3)
	for k in 5: _box(Vector3(0.15-0.03*(k % 3), 0.001, 0.004), pen, _note, Vector3(-0.01, 0.004, -0.045+0.022*k), Vector3(0.05, 0.3, 0))
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.7, 0.4); lamp.light_energy = 0.9; lamp.omni_range = 2.2; lamp.position.y = 0.25; lamp.distance_fade_enabled = true; lamp.distance_fade_begin = 18; _note.add_child(lamp)
	_note_body = UseBody.new(); _note_body.collision_layer = 0; _note_body.collision_mask = 0; _note_body.set_meta("prompt", "Прочитати записку"); _note_body.cb = _read_note
	var nc := CollisionShape3D.new(); var ns := BoxShape3D.new(); ns.size = Vector3(0.9, 0.4, 0.7); nc.shape = ns; _note_body.add_child(nc); _note.add_child(_note_body)

func _rail_hit(i: int, dmg := 6.0, dir := Vector3.FORWARD):
	var r = rails[i]
	if G.t-r.t < 0.22: return
	r.t = G.t
	r.v += clampf(0.5+dmg*0.02, 0.5, 2.0)*(1.0 if dir.dot(r.n.global_basis.z) > 0.0 else -1.0)
	_sfx("rail%d" % (i+1), r.n.global_position+Vector3(0, -0.8, 0), 4.0)
	if _solved: return
	if not _hist.is_empty() and G.t-_hist[-1][1] > 9.0: _hist.clear()
	_hist.append([i+1, G.t])
	while _hist.size() > TUNE.size(): _hist.pop_front()
	if _hist.size() == TUNE.size():
		for k in TUNE.size(): if _hist[k][0] != TUNE[k]: return
		_wonder()

func _anim_rails(d: float):
	if _m == 6: return
	for r in rails:
		var wind := 0.0 if _hush else sin(G.t*0.9+r.p)*0.05
		r.v += (-r.a*9.0/r.l+wind-r.v*0.55)*d
		r.a += r.v*d
		r.n.rotation.x = clampf(r.a, -0.9, 0.9)

var _lid_tw: Tween
func _reset_rails():
	if _lid_tw: _lid_tw.kill()
	_solved = false; _hist.clear(); _lid.rotation.x = 0; _note.visible = false; _note_body.collision_layer = 0
	find_free = false
	if G.player: G.player.set("find_free", false)

var find_free := false
var _mh := 100.0
var _rd := 0.0
func _no_price():      # вчорашок більше не бере плати
	var p = G.player
	if p == null or p.get("find_free") == true or p.get("max_hp") == null: return
	if p.max_hp < _mh-5.0 and p.max_hp > _mh-15.0:
		p.max_hp = _mh; p.hp = minf(p.hp+10.0, _mh); p.rad = minf(p.rad, _rd)
	_mh = p.max_hp; _rd = p.rad

var _froze := []
func _world_hush(on: bool):
	if on == _hush: return
	_hush = on
	if on:
		_froze.clear()
		for g in get_tree().root.find_children("*", "GPUParticles3D", true, false)+get_tree().root.find_children("*", "CPUParticles3D", true, false):
			_froze.append([g, g.speed_scale]); g.speed_scale = 0.0
	else:
		for x in _froze: if is_instance_valid(x[0]): x[0].speed_scale = x[1]
		_froze.clear()
	for m in [G.flora, G.weather]:
		if m and m.has_method("freeze"): m.freeze(on)
	for b in ["World", "Music"]:
		var i := AudioServer.get_bus_index(b)
		if i < 0: continue
		var norm := 0.0
		if G.sfx and G.sfx.has_method("get_volume"): norm = linear_to_db(maxf(G.sfx.get_volume(b), 0.0001))
		var tw := create_tween(); tw.tween_method(func(v): AudioServer.set_bus_volume_db(i, v), norm if on else -70.0, -70.0 if on else norm, 0.9 if on else 2.5)

func _hush_end():
	if _hush: _world_hush(false)

func _wonder():
	_solved = true
	var tok := _tok
	await wait(1.6, tok)
	if tok != _tok: return
	_react.clear(); hush_voices()
	_world_hush(true)
	await wait(2.8, tok)
	if tok != _tok: _hush_end(); return
	say("hush_1")
	await wait(1.6, tok)
	var tw := create_tween(); _lid_tw = tw; tw.tween_property(_lid, "rotation:x", -1.9, 1.6).set_trans(Tween.TRANS_SINE)
	_note.visible = true; _note_body.collision_layer = 16
	await wait(5.6, tok)
	_hush_end()

func _read_note():
	if _done.has("note"): return
	_done["note"] = true
	_note_body.collision_layer = 0
	if G.player: G.player.set("find_free", true); _mh = G.player.max_hp; _rd = G.player.rad
	find_free = true
	_sfx("cloth"); hush_voices(); say("note_1")

# ---------------- маяк ----------------
func _build_beacon():
	_beacon = Node3D.new(); _beacon.visible = false; add_child(_beacon)
	_beacon_m = StandardMaterial3D.new(); _beacon_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _beacon_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _beacon_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _beacon_m.billboard_keep_scale = true; _beacon_m.disable_fog = true; _beacon_m.albedo_texture = _soft_tex(0.5)
	var q := QuadMesh.new(); q.size = Vector2(1.5, 1.5); q.material = _beacon_m
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _beacon.add_child(mi)

# ---------------- дорога до сховища ----------------
var _way: Node3D
var _mark: Control
var _mark_l: Label
var _mark_p := Vector2.ZERO
var _mark_a := 0.0          # напрям стрілки
var _mark_edge := false

func _build_way():
	# зелені стрілки цивільної оборони на стовпчиках: від амбулаторії до бункера
	_way = Node3D.new(); _way.visible = false; add_child(_way)
	var wood := SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := SurfaceTool.new(); glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector2(-15.4, -34.4), Vector2(-4.6, -16.8), Vector2(6.6, -7.6), Vector2(11.4, 6.4), Vector2(19.0, 18.2), Vector2(25.0, 32.0), Vector2(31.0, 45.0), Vector2(36.2, 54.2)]
	for i in pts.size():
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i+1] if i+1 < pts.size() else Vector2(43.5, 58)
		var go := Vector3(b.x-a.x, 0, b.y-a.y).normalized()
		var nr := (-go).rotated(Vector3.UP, deg_to_rad(42.0))     # лице до того, хто біжить
		var rt := Vector3.UP.cross(nr)                             # праворуч для глядача
		var sg := signf(rt.dot(go))
		var o := Vector3(a.x, G.h(a.x, a.y), a.y)
		var bs := Basis(rt, Vector3.UP, nr)
		var bm := BoxMesh.new(); bm.size = Vector3(0.09, 2.1, 0.09); wood.append_from(bm, 0, Transform3D(bs, o+Vector3(0, 1.0, 0)))
		bm = BoxMesh.new(); bm.size = Vector3(1.24, 0.44, 0.03); wood.append_from(bm, 0, Transform3D(bs, o+Vector3(0, 1.78, 0)+nr*0.06))
		var f := func(x: float, y: float) -> Vector3: return o+Vector3(0, 1.78+y, 0)+nr*0.081+rt*x*sg
		var poly := [[-0.55, 0.05], [0.24, 0.05], [0.24, 0.17], [0.57, 0.0], [0.24, -0.17], [0.24, -0.05], [-0.55, -0.05]]
		for t in [[0, 1, 5], [0, 5, 6], [2, 3, 4]]:
			for j in t: glow.add_vertex(f.call(poly[j][0], poly[j][1]))
	var mi := MeshInstance3D.new(); wood.generate_normals()
	var am := wood.commit(); mi.mesh = am
	var mw := StandardMaterial3D.new(); mw.albedo_color = Color(0.085, 0.10, 0.085); mw.roughness = 0.8; mi.material_override = mw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _way.add_child(mi)
	var mg := StandardMaterial3D.new(); mg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mg.albedo_color = Color(0.16, 0.78, 0.30); mg.cull_mode = BaseMaterial3D.CULL_DISABLED; mg.disable_fog = true
	var m2 := MeshInstance3D.new(); m2.mesh = glow.commit(); m2.material_override = mg; m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _way.add_child(m2)
	# позначка на екрані: куди й скільки метрів
	var cl := CanvasLayer.new(); cl.layer = 4; add_child(cl)
	_mark = Control.new(); _mark.mouse_filter = Control.MOUSE_FILTER_IGNORE; _mark.visible = false; cl.add_child(_mark)
	_mark.draw.connect(func():
		var c := Color(1.0, 0.34, 0.20, 0.95); var x := Transform2D(_mark_a, _mark_p)
		_mark.draw_colored_polygon(x*PackedVector2Array([Vector2(19, 0), Vector2(-11, -15), Vector2(-4, 0), Vector2(-11, 15)]), Color(0, 0, 0, 0.55))
		_mark.draw_colored_polygon(x*PackedVector2Array([Vector2(16, 0), Vector2(-9, -12), Vector2(-3, 0), Vector2(-9, 12)]), c))
	_mark_l = Label.new(); _mark_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _mark_l.size = Vector2(300, 30)
	var fn := SystemFont.new(); fn.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"]); _mark_l.add_theme_font_override("font", fn)
	_mark_l.add_theme_font_size_override("font_size", 21); _mark_l.add_theme_color_override("font_color", Color(1.0, 0.62, 0.48))
	_mark_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); _mark_l.add_theme_constant_override("shadow_outline_size", 5); _mark.add_child(_mark_l)

func _mark_tick():
	if _mark == null: return
	var p = _ppos()
	var on: bool = _m == 5 and p != null and not _cut and not _done.has("in") and G.player.get("dead") != true and G.player.get("frozen") != true
	_mark.visible = on
	if not on: return
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var vs := _mark.get_viewport_rect().size; var g := Vector3(43.0, 3.6, 58)
	var l := c.global_transform.affine_inverse()*g
	var q := c.unproject_position(g) if l.z < -0.2 else Vector2(vs.x*(2.0 if l.x > 0.0 else -1.0), vs.y*0.45)
	var mx := vs.x*0.06
	if q.x < mx or q.x > vs.x-mx or l.z >= -0.2:
		var rgt := q.x > vs.x*0.5
		_mark_p = Vector2(vs.x-mx if rgt else mx, vs.y*0.42); _mark_a = 0.0 if rgt else PI
	else: _mark_p = Vector2(q.x, clampf(q.y-30.0, vs.y*0.14, vs.y*0.6)); _mark_a = PI*0.5
	var dm := int(Vector2(p.x-44.0, p.z-58.0).length())
	_mark_l.text = "СХОВИЩЕ  %d м" % dm
	_mark_l.position = Vector2(clampf(_mark_p.x-150.0, 6.0-90.0, vs.x-216.0), _mark_p.y-52.0)
	_mark.queue_redraw()

# ---------------- сценки ----------------
func _start_cut(keys: Array):
	_cut = true; _skip = false
	if G.player: G.player.set("frozen", true); G.player.visible = false
	if G.hud and G.hud.has_method("cinema"): G.hud.cinema(true)
	_shot(keys)

func _shot(keys: Array):   # [час, позиція, куди дивитись, fov]
	_keys = keys; _key_t = 0.0
	_cam_step(0.0); _cam.make_current()

func _end_cut():
	if not _cut: return
	_cut = false; _skip = false
	if G.player:
		G.player.set("frozen", false); G.player.visible = true
		var c = G.player.get("cam")
		if c is Camera3D: c.make_current()
	if G.hud and G.hud.has_method("cinema"): G.hud.cinema(false)

func _cam_step(d: float):
	if _keys.is_empty(): return
	_key_t += d
	var i := 0
	while i < _keys.size()-2 and _key_t > _keys[i+1][0]: i += 1
	var a = _keys[i]; var b = _keys[mini(i+1, _keys.size()-1)]
	var pa = _keys[maxi(i-1, 0)]; var nb = _keys[mini(i+2, _keys.size()-1)]
	var k := clampf((_key_t-a[0])/maxf(0.001, b[0]-a[0]), 0.0, 1.0)
	if _keys.size() == 2: k = smoothstep(0.0, 1.0, k)
	var pos: Vector3 = a[1].cubic_interpolate(b[1], pa[1], nb[1], k)
	var look: Vector3 = a[2].cubic_interpolate(b[2], pa[2], nb[2], k)
	var t: float = G.t
	pos += Vector3(sin(t*0.9)*0.02, sin(t*1.3+1.0)*0.018, cos(t*0.7)*0.015)
	_cam.global_position = pos
	if pos.distance_to(look) > 0.05: _cam.look_at(look, Vector3.UP)
	_cam.fov = lerpf(a[3] if a.size() > 3 else 58.0, b[3] if b.size() > 3 else 58.0, k)

func _fade(a: float, s: float, col := Color.BLACK):
	if G.hud and G.hud.has_method("fade"): G.hud.fade(a, s, col)

func _intro():
	var tok := _tok
	_fade(1.0, 0.0)
	_start_cut([[0.0, Vector3(0.6, 7.6, 101), Vector3(0.2, 2.0, 78)], [6.0, Vector3(0.0, 4.2, 95), Vector3(1.2, 1.5, 76)], [12.0, Vector3(-0.6, 2.0, 89.5), Vector3(4.0, 1.4, 76)]])
	if _crow:
		_crow.position = Vector3(2.35, G.h(2.35, 80.2)+0.52, 80.2); _crow.rotation.y = -0.9; _crow.visible = true
	_crow_anim(false)
	await get_tree().process_frame
	if tok != _tok: return
	_fade(0.0, 1.6)
	_sfx("radio_static", null, -16.0)
	if not await wait(0.6, tok): return
	_sfx("callsign", null, -5.0)
	if not await wait(2.6, tok): return
	if not _skip:
		var d := say("intro_1")
		if not await wait(maxf(d+0.4, 5.6), tok): return
	if not _skip:
		_shot([[0.0, Vector3(0.8, 0.5, 82.9), Vector3(3.5, 0.62, 79.0), 46.0], [3.0, Vector3(0.95, 0.52, 82.7), Vector3(3.4, 0.7, 79.0), 43.0], [7.6, Vector3(1.2, 0.6, 82.4), Vector3(2.6, 2.1, 76.5), 46.0]])
		say("intro_2")
		if not await wait(2.4, tok): return
		_crow_anim(true); _sfx("crow1", Vector3(2.35, 1, 80.2), 4.0)
		if not await wait(0.9, tok): return
		_sfx("crow_wings", Vector3(2.35, 1, 80.2), 4.0)
		if not await wait(3.2, tok): return
	if not _skip:
		_shot([[0.0, Vector3(-0.5, 0.35, 77), Vector3(0, 1.6, 50), 62.0], [9.0, Vector3(0.2, 1.1, 71), Vector3(0, 2.4, 40), 56.0]])
		if G.hud and G.hud.has_method("title"): G.hud.title("МОКРИЙ КУТ", "листопад, після дощу", 4.0)
		if not await wait(1.0, tok): return
		var d := say("intro_3")
		if not await wait(maxf(d+0.4, 6.4), tok): return
	if not _skip:
		_fade(1.0, 0.5)
		if not await wait(0.6, tok): return
	if not _skip:
		_fade(0.0, 1.2)
		var c = G.player.get("cam") if G.player else null
		var to: Vector3 = c.global_position if c is Camera3D else Vector3(2, 1.68, 84)
		var fw: Vector3 = -c.global_basis.z if c is Camera3D else Vector3.FORWARD
		var fv: float = c.fov if c is Camera3D else 70.0
		_sfx("cloth")
		_shot([[0.0, to+Vector3(0.5, -0.75, 0.4), to+Vector3(-0.9, -1.5, -1.2), fv], [1.8, to+Vector3(0.3, -0.55, 0.3), to+Vector3(2.5, -0.5, -3.0), fv], [4.2, to, to+fw*5.0, fv]])
		say("intro_4")
		if not await wait(4.3, tok): return
	if tok != _tok: return
	if _skip:
		hush_voices(); _fade(0.0, 0.6)
		if G.hud and G.hud.has_method("title"): G.hud.title("", "", 0.0)
	_end_cut()
	if _crow: _crow.visible = false
	_obj("Іди дорогою до Мокрого Кута", Vector3.ZERO)

func _crow_anim(fly: bool):
	if _crow == null: return
	var ap: AnimationPlayer = _crow.find_child("AnimationPlayer", true, false)
	if ap == null: return
	var n := ap.get_animation_list()[0]
	ap.play(n, 0.0, 1.15 if fly else 1.0)
	if not fly: return
	ap.seek(6.35, true)          # тут кліп починає змахи
	var tok := _tok; var t0: float = G.t; var p0 := _crow.position
	while tok == _tok and _crow.visible and G.t-t0 < 7.0:
		if ap.current_animation_position > 9.2: ap.seek(7.6, true)
		var x: float = maxf(0.0, G.t-t0-0.35)
		_crow.position = p0+Vector3(-1.5*x-0.12*x*x, 1.25*x+0.1*x*x, -2.6*x-0.75*x*x)
		var k := smoothstep(0.0, 0.9, x)
		_crow.rotation = Vector3(0.45*k*(1.0-0.5*smoothstep(1.5, 4.0, x)), lerpf(-0.9, 0.42, k), sin(x*2.0)*0.12*k)
		await get_tree().process_frame

# ---------------- фінал ----------------
func _head_attach(h, n: Node3D, bone := "Head"):
	var sk = h.get("sk")
	if not (sk is Skeleton3D): return
	var ba := BoneAttachment3D.new(); sk.add_child(ba); ba.bone_name = bone; ba.add_child(n)

func _dome(r: float, hh: float, mat: Material) -> MeshInstance3D:
	var sm := SphereMesh.new(); sm.radius = r; sm.height = hh; sm.is_hemisphere = true; sm.radial_segments = 18; sm.rings = 7
	var mi := MeshInstance3D.new(); mi.mesh = sm; mi.material_override = mat; return mi

func _hair() -> Node3D:
	var root := Node3D.new()
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.5, 0.42, 0.36); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.85; m.metallic_specular = 0.25; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cm: StandardMaterial3D = m.duplicate(); cm.vertex_color_use_as_albedo = false; cm.albedo_color = Color(0.06, 0.04, 0.028); cm.roughness = 1.0; cm.metallic_specular = 0.05
	var cap := _dome(0.118, 0.14, cm); cap.position = Vector3(0, 0.1, -0.012); cap.scale = Vector3(0.88, 1.05, 1.08); cap.rotation.x = -0.35; root.add_child(cap)
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 420:
		var a := rng.randf_range(-2.15, 2.15)      # 0 — потилиця
		var r0 := 0.108+rng.randf_range(0.0, 0.016); var len := rng.randf_range(0.3, 0.46)
		var w := rng.randf_range(0.004, 0.009); var pr := []
		var col := Color(0.36, 0.23, 0.14).lerp(Color(0.13, 0.08, 0.05), rng.randf())
		var side := Vector3(cos(a), 0, sin(a))
		var wob := rng.randf_range(-0.012, 0.012); var fr := rng.randf()*6.0
		for k in 9:
			var t := k/8.0; var pt: Vector3
			var wd := side*w*(1.0-0.6*t)
			if t < 0.4:          # від маківки по черепу
				var e := (t/0.4)*PI*0.5
				pt = Vector3(sin(a)*sin(e)*r0*0.95, 0.105+cos(e)*r0*1.12, -cos(a)*sin(e)*r0*1.14-0.012)
			else:
				var q := (t-0.4)/0.6; var aa := a*(1.0-0.2*q); var rr := r0*(1.0+0.12*q)+wob*sin(q*5.0+fr)
				pt = Vector3(sin(aa)*rr*0.95, 0.105-len*q, -cos(aa)*rr*(1.14+0.1*q)-0.012)
			pr.append([pt, wd])
		for k in 8:
			var A = pr[k]; var B = pr[k+1]
			for v in [A[0]-A[1], A[0]+A[1], B[0]+B[1], A[0]-A[1], B[0]+B[1], B[0]-B[1]]: st.set_color(col); st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; root.add_child(mi)
	return root

var _hand_mask: Node3D

func _build_final():
	var HS = load("res://src/human.gd") if ResourceLoader.exists("res://src/human.gd") else null
	if HS and HS.can_instantiate():
		_oris = HS.new(); add_child(_oris)
		if _oris.has_method("setup"): _oris.setup("plain")
		if _oris.has_method("gun"): _oris.gun(false)
		_tint(_oris, Color(0.62, 0.64, 0.66))
		_head_attach(_oris, _hair())
		_hand_mask = _try_model("res://assets/people_creatures_props/gasmask_gp5.glb")
		if _hand_mask:
			_hand_mask.scale = Vector3.ONE*0.11; _hand_mask.position = Vector3(0, -0.1, 0.06); _hand_mask.visible = false; _head_attach(_oris, _hand_mask, "RightHand")
	else: _oris = Node3D.new(); add_child(_oris)
	_dawn = OmniLight3D.new(); _dawn.light_color = Color(1.0, 0.82, 0.62); _dawn.omni_range = 7.0; _dawn.light_energy = 0.0; add_child(_dawn)
	_place_final(false)

func _place_final(on: bool):
	if _oris:
		_oris.visible = false; _oris.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		for b in _oris.find_children("*", "CollisionObject3D", true, false): b.collision_layer = 0
	if _hand_mask: _hand_mask.visible = false
	if _dawn: _dawn.visible = on; _dawn.light_energy = 0.0; _dawn.position = Vector3(39.6, 3.2, 56.6)

func _final():
	var tok := _tok
	_obj("", Vector3.ZERO)
	_place_final(true)
	var rn = G.interior.get("radio_node") if G.interior else null
	var rp := Vector3(53.1, 0.95, 57.05)
	if rn is Node3D: rp = rn.global_position+Vector3(0, 0.15, 0)
	var from := Vector3(47, 1.68, 58); var fw := Vector3(-1, 0, 0)
	var c = G.player.get("cam") if G.player else null
	if c is Camera3D and c.global_position.x > 44.6 and c.global_position.x < 53.6 and absf(c.global_position.z-58.0) < 3.6: from = c.global_position; fw = -c.global_basis.z
	var near := Vector3(51.25, 1.5, 57.75)
	_start_cut([[0.0, from, from+fw*3.0, 62.0], [2.6, from+Vector3(0, 0.02, 0), from+fw*3.0, 62.0], [6.4, near, rp, 54.0], [22.0, near+Vector3(0.35, -0.12, -0.1), rp, 40.0]])
	if G.game and G.game.shot_mode and G.game.args.has("fin"): await _final_door(tok, near+Vector3(0.35, -0.12, -0.1), rp); return
	if not await wait(1.2, tok): return
	say("shelter_over")
	if not await wait(2.6, tok): return
	_sfx("callsign", rp, 2.0)
	if not await wait(2.6, tok): return
	if not await seq([["fin_1", null, 0.5], ["fin_2", null, 0.35], ["fin_3", null, 0.9]], tok): return
	await _final_door(tok, near+Vector3(0.35, -0.12, -0.1), rp)

func _final_door(tok: int, eye: Vector3, rp: Vector3):
	var door := Vector3(43.6, 1.35, 58)
	_shot([[0.0, eye, rp, 40.0], [0.5, eye, rp, 40.0], [1.5, eye+Vector3(-0.1, 0.05, 0.1), door, 52.0], [5.0, Vector3(50.0, 1.55, 57.95), door, 48.0], [12.0, Vector3(47.2, 1.6, 57.95), door+Vector3(-0.8, 0.12, 0), 44.0]])
	for i in 3:
		_sfx("imp_metal", door, 8.0, 0.55); _sfx("door_metal", door, -10.0, 1.6)
		if not await wait(0.6, tok): return
	if not await wait(1.6, tok): return
	var g := G.h(42.4, 58)
	_oris.visible = true; _oris.position = Vector3(41.5, maxf(g, 0.02), 58)
	if _oris.has_method("mask"): _oris.mask(true)
	if _oris.has_method("pose"): _oris.pose("idle")
	if _oris.has_method("face"): _oris.face(Vector3(50, 0, 58), true)
	if G.interior and G.interior.has_method("open_door"): G.interior.open_door()
	else: _sfx("door_metal", door, 4.0)
	create_tween().tween_property(_dawn, "light_energy", 1.3, 3.0)
	if not await wait(2.7, tok): return
	if _oris.has_method("pose"): _oris.pose("walk")
	create_tween().tween_property(_oris, "position:x", 42.45, 1.3)
	for i in 2:
		_sfx("step_concrete%d" % (i+1), _oris.global_position, 0.0)
		if not await wait(0.65, tok): return
	if _oris.has_method("pose"): _oris.pose("idle")
	if not await wait(1.5, tok): return
	# із-за її плеча: знімає протигаз
	_shot([[0.0, Vector3(40.75, 1.72, 57.35), Vector3(43.2, 1.40, 58.15), 40.0], [7.0, Vector3(40.95, 1.7, 57.0), Vector3(43.0, 1.46, 58.1), 37.0]])
	_set_arms({"lh": Vector3(-0.09, 0.17, 0.15), "rh": Vector3(-0.09, 0.17, 0.15), "lfd": Vector3(-0.35, 1, -0.1), "rfd": Vector3(-0.35, 1, -0.1), "lpo": Vector3(1, -0.4, 0), "rpo": Vector3(1, -0.4, 0)})
	_sfx("cloth", _oris.global_position, 4.0)
	if not await wait(1.5, tok): return
	if _oris.has_method("mask"): _oris.mask(false)
	if _hand_mask: _hand_mask.visible = true
	_set_arms({"lh": Vector3(0.075, -0.46, 0.06), "rh": Vector3(0.06, -0.4, 0.2), "lfd": Vector3(-0.08, -1, 0.18), "rfd": Vector3(-0.08, -1, 0.3), "lpo": Vector3(0.45, -0.1, -1), "rpo": Vector3(0.45, -0.1, -1)})
	_sfx("cloth", _oris.global_position, 2.0)
	if not await wait(0.7, tok): return
	if not await seq([["fin_4", _oris, 0.4], ["fin_5", null, 0.4]], tok): return
	_set_arms({"lh": Vector3(0.02, -0.18, 0.46), "lfd": Vector3(-0.05, 0.1, 1), "ltd": Vector3(-0.4, 1, 0)})
	if G.sfx and G.sfx.has_method("music"): G.sfx.music("music_end")
	else: _sfx("music_end")
	_shot([[0.0, Vector3(40.95, 1.7, 57.0), Vector3(43.0, 1.46, 58.1), 37.0], [6.0, Vector3(37.5, 3.0, 56.5), Vector3(43.5, 1.6, 58), 48.0], [16.0, Vector3(26.0, 8.5, 60.0), Vector3(44.0, 2.0, 56.0), 56.0], [44.0, Vector3(4.0, 17.0, 72.0), Vector3(30.0, 6.0, 40.0), 60.0]])
	say("fin_6", _oris)
	if not await wait(6.0, tok): return
	if G.hud and G.hud.has_method("title"): G.hud.title("МОКРИЙ КУТ", "двадцять сьоме листопада", 4.0)
	if not await wait(7.0, tok): return
	if G.hud and G.hud.has_method("credits"): G.hud.credits(CREDITS, 28.0)
	if not await wait(25.0, tok): return
	_fade(1.0, 3.5)
	if not await wait(6.0, tok): return
	if G.game and G.game.has_method("restart"): G.game.restart()

func _set_arms(k: Dictionary):
	if _oris and _oris.get("tgt") is Dictionary: _oris.tgt.merge(k, true)
