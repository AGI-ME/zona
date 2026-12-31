extends Node
# Увесь звук гри: шини, пул гравців, цикли, атмосфера, музика.
# play(name,pos=null,db,pitch); name без цифри ("step_mud") = випадковий варіант без повторів
const N3 := 24
const N2 := 14
const NV := 6
const DIR := "res://snd/"
const LOOPS := ["trap_hum", "loza_tone", "find_hum", "wind", "wind_trees", "drizzle", "rain_up", "room_dark", "fire",
	"lamp_buzz", "radio_static", "luna_crawl", "luna_breath", "siren", "storm_low", "shelter_shake", "music_menu", "music_tension"]
const VARS := {"step_mud": 4, "step_concrete": 4, "step_grass": 4, "step_metal": 2, "step_wood": 2, "step_water": 2, "hurt": 2,
	"ric": 2, "geiger": 3, "drip": 3, "crow": 2, "creak": 3, "moklyak_moan": 3, "luna_click": 3, "luna_whisper": 3, "thunder": 3}
const ONES := ["shot_rifle", "shot_shotgun", "shot_pistol", "shot_auto", "shot_far", "dry", "bolt", "pump", "reload_mag", "shell_in",
	"casing", "imp_concrete", "imp_metal", "imp_wood", "imp_mud", "imp_flesh", "whizz", "breath_run", "heart", "land", "cloth",
	"throw", "cone_land", "trap_catch", "trap_shatter", "glass1", "leaf_rustle", "twig", "loza_tick", "find_take", "rewind",
	"far_dog", "far_boom", "far_metal", "crow_wings", "owl", "door_metal", "door_wood", "radio_beep", "callsign", "moklyak_attack",
	"luna_scream", "claw", "storm_hit", "rail1", "rail2", "rail3", "rail4", "music_end", "ui_click", "ui_hover", "pickup", "bandage", "flashlight"]
# [гучність дБ, відстань повної гучності м, межа чутності м] — за початком назви, найдовший збіг
const MIX := {
	"shot": [-1.0, 16.0, 260.0], "shot_far": [-9.0, 40.0, 400.0], "dry": [-7.0, 2.5, 20.0], "bolt": [-7.0, 3.0, 30.0], "pump": [-6.0, 3.0, 35.0],
	"reload_mag": [-9.0, 3.0, 25.0], "shell_in": [-9.0, 2.5, 20.0], "casing": [-9.0, 2.0, 16.0], "ric": [-7.0, 6.0, 70.0],
	"imp": [-5.0, 5.0, 60.0], "imp_flesh": [-6.0, 5.0, 40.0], "whizz": [-4.0, 4.0, 30.0],
	"step": [-5.0, 2.6, 26.0], "step_grass": [-6.0, 2.6, 24.0], "breath_run": [-9.0, 2.0, 10.0], "heart": [-3.0, 2.0, 8.0], "hurt": [-7.0, 4.0, 35.0],
	"land": [-10.0, 3.0, 22.0], "cloth": [-8.0, 2.0, 12.0], "throw": [-8.0, 2.5, 15.0], "cone_land": [-8.0, 4.0, 40.0],
	"trap_catch": [-1.0, 8.0, 80.0], "trap_hum": [-1.0, 2.5, 14.0], "trap_shatter": [0.0, 9.0, 90.0], "glass1": [-6.0, 5.0, 50.0],
	"leaf_rustle": [-9.0, 3.0, 25.0], "twig": [-9.0, 4.0, 40.0], "loza_tick": [-3.0, 2.0, 12.0], "loza_tone": [0.0, 1.5, 10.0],
	"find_hum": [-7.0, 2.2, 16.0], "find_take": [-8.0, 4.0, 30.0], "rewind": [-3.0, 5.0, 40.0], "geiger": [-5.0, 1.6, 10.0],
	"drip": [-16.0, 3.0, 22.0], "far": [-13.0, 45.0, 400.0], "crow": [-13.0, 14.0, 160.0], "crow_wings": [-11.0, 7.0, 60.0], "owl": [-15.0, 30.0, 250.0],
	"fire": [-3.0, 3.2, 30.0], "creak": [-13.0, 5.0, 45.0], "door": [-5.0, 5.0, 50.0], "lamp_buzz": [-10.0, 1.8, 12.0],
	"radio_static": [-3.0, 1.8, 14.0], "radio_beep": [-6.0, 2.0, 14.0], "callsign": [-6.0, 3.0, 25.0],
	"moklyak_moan": [-6.0, 6.0, 60.0], "moklyak_attack": [-2.0, 6.0, 60.0], "luna_crawl": [-3.0, 3.5, 28.0], "luna_click": [-6.0, 5.0, 40.0],
	"luna_breath": [-2.0, 2.6, 18.0], "luna_scream": [0.0, 9.0, 90.0], "luna_whisper": [-9.0, 4.0, 30.0], "claw": [-3.0, 5.0, 35.0],
	"siren": [-10.0, 60.0, 500.0], "storm_low": [-9.0, 30.0, 300.0], "thunder": [-3.0, 90.0, 900.0], "storm_hit": [0.0, 60.0, 600.0],
	"shelter_shake": [-9.0, 8.0, 40.0], "rail": [-5.0, 9.0, 110.0], "music": [-19.0, 5.0, 40.0], "ui_click": [-16.0, 2.0, 9.0], "ui_hover": [-27.0, 2.0, 9.0],
	"pickup": [-10.0, 3.0, 18.0], "bandage": [-13.0, 2.5, 14.0], "flashlight": [-8.0, 2.5, 14.0]}
# фонові шари за моментами: дБ
const BEDS := {
	0: {"wind": -20.0, "wind_trees": -20.0, "drizzle": -28.0},
	1: {"wind": -21.0, "wind_trees": -23.0, "drizzle": -29.0},
	2: {"wind": -15.0, "wind_trees": -21.0, "drizzle": -30.0},
	3: {"wind": -19.0, "wind_trees": -26.0, "drizzle": -27.0},
	4: {"wind": -18.0, "wind_trees": -23.0, "drizzle": -28.0},
	5: {"wind": -11.0, "wind_trees": -16.0, "storm_low": -9.0, "rain_up": -22.0},
	6: {"wind": -24.0, "wind_trees": -27.0, "drizzle": -31.0}}
const FARS := {
	0: ["far_dog", "far_metal", "crow", "crow", "owl", "creak", "far_boom"],
	1: ["crow", "creak", "far_metal", "far_boom"],
	2: ["far_boom", "crow", "crow", "far_dog", "owl", "creak"],
	3: ["far_metal", "crow", "creak", "far_boom"],
	4: ["far_boom", "far_metal", "far_dog"],
	5: ["thunder", "thunder", "far_metal", "far_boom"],
	6: ["far_metal", "far_boom"]}
var indoor := 0.0            # 0 надворі .. 1 у приміщенні
var _st := {}                # назва -> AudioStreamWAV
var _warned := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _v3: Array[AudioStreamPlayer3D] = []
var _v2: Array[AudioStreamPlayer] = []
var _loops: Array[Dictionary] = []   # {p, name, target, db, on, kill}
var _follow := {}            # гравець -> вузол
var _last := {}
var _beds := {}              # назва -> {ps, db, goal}
var _m := 0
var _far_t := 9.0
var _quiet := 0.0
var _startle := 0.0
var _tick := 0.0
var _inside := false
var _mus: AudioStreamPlayer
var _mus_name := ""
var _mus_goal := -60.0
var _mus_db := -60.0
var _mus_hold := 0.0
var _menu: AudioStreamPlayer
var _menu_db := -60.0
var _vol := {}
var _rev: AudioEffectReverb
var _duck_t := 0.0
var _duck_len := 1.5
var _duck_d := 14.0
var _amb_i := -1

func _init():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()

func _bus(n: String, send: String) -> int:
	var i := AudioServer.get_bus_index(n)
	if i < 0:
		AudioServer.add_bus(); i = AudioServer.bus_count-1
		AudioServer.set_bus_name(i, n)
	else:
		while AudioServer.get_bus_effect_count(i) > 0: AudioServer.remove_bus_effect(i, 0)
	AudioServer.set_bus_send(i, send)
	return i

func _make_buses():
	while AudioServer.get_bus_effect_count(0) > 0: AudioServer.remove_bus_effect(0, 0)
	var li := AudioEffectHardLimiter.new(); li.ceiling_db = -0.6; li.pre_gain_db = 1.5; li.release = 0.18
	AudioServer.add_bus_effect(0, li)
	_bus("World", "Master")
	var v := _bus("Voice", "Master")
	var c := AudioEffectCompressor.new(); c.threshold = -20; c.ratio = 2.5; c.attack_us = 5000; c.release_ms = 160; c.gain = 3
	AudioServer.add_bus_effect(v, c)
	_bus("UI", "Master")
	var mu := _bus("Music", "Master")
	var am := _bus("Amb", "World")
	for b in [mu, am]:   # тло поступається голосам
		var d := AudioEffectCompressor.new(); d.sidechain = "Voice"; d.threshold = -32; d.ratio = 3.0; d.attack_us = 30000; d.release_ms = 700
		AudioServer.add_bus_effect(b, d)
	var i := _bus("Indoor", "World")
	_rev = AudioEffectReverb.new(); _rev.room_size = 0.42; _rev.damping = 0.45; _rev.wet = 0.26; _rev.dry = 0.92; _rev.spread = 0.9; _rev.hipass = 0.12; _rev.predelay_msec = 14; _rev.predelay_feedback = 0.15
	AudioServer.add_bus_effect(i, _rev)
	for s in [["AmbL", -0.8], ["AmbR", 0.8]]:
		var b := _bus(s[0], "Amb"); var pn := AudioEffectPanner.new(); pn.pan = s[1]; AudioServer.add_bus_effect(b, pn)
	var r := _bus("Radio", "Voice")
	var hp := AudioEffectHighPassFilter.new(); hp.cutoff_hz = 420; hp.db = AudioEffectFilter.FILTER_12DB
	var ds := AudioEffectDistortion.new(); ds.mode = AudioEffectDistortion.MODE_OVERDRIVE; ds.drive = 0.22; ds.pre_gain = 5; ds.post_gain = -3; ds.keep_hf_hz = 6000
	var bp := AudioEffectBandPassFilter.new(); bp.cutoff_hz = 1500; bp.resonance = 0.28
	var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 3100; lp.db = AudioEffectFilter.FILTER_12DB
	var am2 := AudioEffectAmplify.new(); am2.volume_db = 5
	for e in [hp, ds, bp, lp, am2]: AudioServer.add_bus_effect(r, e)
	for b in ["Master", "World", "Voice", "UI", "Music"]:
		if _vol.has(b): set_volume(b, _vol[b])

func set_volume(bus: String, v: float):
	_vol[bus] = clampf(v, 0.0, 1.0)
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, v*v)))
	if not (i == 0 and G.game and G.game.shot_mode): AudioServer.set_bus_mute(i, v <= 0.002)

func get_volume(bus: String) -> float: return _vol.get(bus, 1.0)

func build():
	for n in ONES + LOOPS: _get_stream(n)
	for k in VARS:
		for i in VARS[k]: _get_stream(k+str(i+1))
	for i in N3+NV:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_db = 0.0; p.attenuation_filter_cutoff_hz = 3800; p.attenuation_filter_db = -16; p.panning_strength = 1.0
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		if i < N3: _p3.append(p)
		else: _v3.append(p)
	for i in N2+4:
		var p := AudioStreamPlayer.new(); add_child(p)
		if i < N2: _p2.append(p)
		else: p.process_mode = Node.PROCESS_MODE_PAUSABLE; _v2.append(p)
	_mus = AudioStreamPlayer.new(); _mus.bus = "Music"; add_child(_mus)
	_menu = AudioStreamPlayer.new(); _menu.bus = "Music"; add_child(_menu); _menu.stream = _get_stream("music_menu")
	for n in ["wind", "wind_trees", "drizzle", "rain_up", "room_dark", "storm_low"]:
		var s = _get_stream(n)
		if s == null: continue
		var ps := []
		for j in 2:   # два зсунуті в часі примірники = широке стерео
			var p := AudioStreamPlayer.new(); p.stream = s; p.bus = ["AmbL", "AmbR"][j]; p.volume_db = -70; add_child(p); ps.append(p)
		_beds[n] = {"ps": ps, "db": -70.0, "goal": -70.0}
	if not G.noise.is_connected(_on_noise): G.noise.connect(_on_noise)
	ambience(0)

func _get_stream(n: String) -> AudioStream:
	if _st.has(n): return _st[n]
	var p := DIR+n+".wav"
	var s = null
	if ResourceLoader.exists(p): s = load(p)
	elif FileAccess.file_exists(p): s = AudioStreamWAV.load_from_file(p)
	if s == null:
		if not _warned.has(n): _warned[n] = true; push_warning("нема звуку: "+n)
		return null
	if n in LOOPS and s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0
		s.loop_end = int(round(s.get_length()*s.mix_rate))
	_st[n] = s
	return s

func _once(n: String) -> AudioStream:   # цикл, програний один раз через play()
	if _st.has(n+"#"): return _st[n+"#"]
	var s = _get_stream(n)
	if s is AudioStreamWAV: s = s.duplicate(); s.loop_mode = AudioStreamWAV.LOOP_DISABLED; _st[n+"#"] = s
	return s

func duck(sec := 1.5, depth := 14.0):   # світ на мить глухне (завмерть, удар)
	_duck_t = sec; _duck_d = depth; _duck_len = maxf(0.1, sec)

func has_sound(n: String) -> bool: return VARS.has(n) or _get_stream(n) != null
func length(n: String) -> float:
	var s = _get_stream(_pick(n)); return s.get_length() if s else 0.0

func _pick(n: String) -> String:
	if not VARS.has(n): return n
	var k: int = VARS[n]
	var i := randi() % k
	if i == _last.get(n, -1): i = (i+1+randi() % maxi(1, k-1)) % k
	_last[n] = i
	return n+str(i+1)

func _mix(n: String) -> Array:
	var best := ""; var r := [-8.0, 5.0, 50.0]
	for k in MIX:
		if k.length() > best.length() and n.begins_with(k): best = k; r = MIX[k]
	return r

func _pos_of(x) -> Vector3:
	if x is Vector3: return x
	if x is Node3D and is_instance_valid(x) and x.is_inside_tree(): return x.global_position
	var c: Node3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return c.global_position if c else Vector3.ZERO

func _near_indoor(p: Vector3) -> bool: return _room(p) != ""

func _room(p: Vector3) -> String:
	if p.x > -50.5 and p.x < -26.0 and p.z > -60.5 and p.z < -41.5: return "clinic"
	if G.interior and G.interior.has_method("is_inside") and G.interior.is_inside(p): return "shelter"
	return ""

func play(n: String, pos = null, db := 0.0, pitch := 1.0) -> Node:
	var nm := _pick(n)
	if n.begins_with("music"): music(n, db); return _mus
	var s := _once(nm) if nm in LOOPS else _get_stream(nm)
	if s == null: return null
	var mx := _mix(nm)
	var j := 1.0
	if nm.begins_with("step") or nm.begins_with("imp") or nm.begins_with("ric") or nm.begins_with("casing") or nm.begins_with("cone"): j = randf_range(0.9, 1.1); db += randf_range(-2.0, 1.0)
	elif nm.begins_with("shot") or nm.begins_with("geiger") or nm.begins_with("crow") or nm.begins_with("mok") or nm.begins_with("luna") or nm.begins_with("hurt"): j = randf_range(0.965, 1.035)
	if pos == null:
		var p := _free2()
		p.stream = s; p.volume_db = mx[0]+db; p.pitch_scale = maxf(0.05, pitch*j)
		var ui := nm.begins_with("ui_")
		p.bus = "UI" if ui else ("Music" if nm.begins_with("music") else ("Indoor" if _inside else "World"))
		p.process_mode = Node.PROCESS_MODE_ALWAYS if ui else Node.PROCESS_MODE_PAUSABLE
		p.play()
		return p
	var at := _pos_of(pos)
	var c := get_viewport().get_camera_3d()
	if c and c.global_position.distance_to(at) > mx[2]: return null
	var q := _free3()
	_follow.erase(q)
	if pos is Node3D: _follow[q] = pos
	_setup3(q, s, mx, at, mx[0]+db, pitch*j)
	q.play()
	return q

func _setup3(q: AudioStreamPlayer3D, s: AudioStream, mx: Array, at: Vector3, db: float, pitch: float):
	q.stream = s; q.volume_db = db; q.pitch_scale = maxf(0.05, pitch); q.unit_size = mx[1]; q.max_distance = mx[2]
	q.global_position = at
	var there := _near_indoor(at)
	q.bus = "Indoor" if (_inside and there) else "World"
	# крізь стіни — глухіше
	q.attenuation_filter_cutoff_hz = 1100.0 if there != _inside else 3800.0
	q.attenuation_filter_db = -28.0 if there != _inside else -16.0

func _free3() -> AudioStreamPlayer3D:
	var best := _p3[0]; var bt := -1.0
	for p in _p3:
		if not p.playing: return p
		var left := p.get_playback_position()/maxf(0.05, p.stream.get_length()) + (0.0 if p.unit_size > 10.0 else 0.4)
		if left > bt: bt = left; best = p
	best.stop(); return best

func _free2() -> AudioStreamPlayer:
	var best := _p2[0]; var bt := -1.0
	for p in _p2:
		if not p.playing: return p
		var left := p.get_playback_position()/maxf(0.05, p.stream.get_length())
		if left > bt: bt = left; best = p
	best.stop(); return best

# --- голоси: node_or_pos null -> у вухах гравця (рація, думки)
func play_stream(stream: AudioStream, node_or_pos = null, bus := "Voice", db := 0.0) -> Node:
	if stream == null: return null
	if AudioServer.get_bus_index(bus) < 0: bus = "Voice"
	if node_or_pos == null:
		var p := _v2[0]
		for x in _v2:
			if not x.playing: p = x; break
		p.stop(); p.stream = stream; p.bus = bus; p.volume_db = db; p.pitch_scale = 1.0; p.play()
		return p
	var q := _v3[0]
	for x in _v3:
		if not x.playing: q = x; break
	q.stop(); _follow.erase(q)
	if node_or_pos is Node3D: _follow[q] = node_or_pos
	q.stream = stream; q.volume_db = db; q.pitch_scale = 1.0; q.unit_size = 6.0; q.max_distance = 70.0; q.max_db = 3.0
	q.attenuation_filter_cutoff_hz = 5500; q.attenuation_filter_db = -14
	q.global_position = _pos_of(node_or_pos)+(Vector3.UP*1.5 if node_or_pos is Node3D else Vector3.ZERO); q.bus = bus
	q.play()
	return q

func stop_voices():
	for p in _v2: p.stop()
	for p in _v3: p.stop()

# --- цикли: повторний виклик із тією ж назвою й тим самим вузлом лише міняє гучність
func loop_at(n: String, node_or_pos = null, db := 0.0) -> AudioStreamPlayer3D:
	var mx := _mix(n)
	for l in _loops:
		if l.name == n and not l.kill and is_instance_valid(l.p) and _same(l.target, node_or_pos):
			l.base = mx[0]+db; return l.p
	var s := _get_stream(n)
	var p := AudioStreamPlayer3D.new()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.max_db = 0.0
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(p)
	if s == null: return p
	_setup3(p, s, mx, _pos_of(node_or_pos), -60.0, 1.0)
	p.play(randf()*s.get_length()*0.9 if n != "siren" else 0.0)
	_loops.append({"p": p, "name": n, "target": node_or_pos, "base": mx[0]+db, "amp": 0.0, "kill": false, "node": node_or_pos is Node3D})
	return p

func _same(a, b) -> bool:
	if a is Vector3 and b is Vector3: return a.distance_to(b) < 0.05
	if typeof(a) != typeof(b): return false
	if a is Object: return is_instance_valid(a) and a == b
	return a == null and b == null

# x: гравець із loop_at, назва, або вузол-носій
func stop_loop(x, _fade := 0.4):
	if x == null: return
	for l in _loops:
		var hit := false
		if x is String or x is StringName: hit = l.name == String(x)
		elif x is Object and is_instance_valid(x): hit = l.p == x or (l.node and is_instance_valid(l.target) and l.target == x)
		if hit: l.kill = true

func set_loop(p, db := 0.0, pitch := 1.0):
	for l in _loops:
		if l.p == p: l.base = _mix(l.name)[0]+db; p.pitch_scale = maxf(0.05, pitch); return

# --- музика: лише меню, перший бій, фінал
func music(n := "", db := 0.0, hold := 0.0):
	if n == "": _mus_goal = -60.0; return
	var s := _get_stream(n)
	if s == null: return
	_mus_goal = _mix(n)[0]+db; _mus_hold = hold
	if _mus_name != n or not _mus.playing:
		_mus_name = n; _mus.stream = s; _mus_db = -40.0; _mus.volume_db = -40.0; _mus.play()

func enter(m: int, jumped: bool):
	if jumped:
		for p in _p3: p.stop()
		for p in _p2: p.stop()
		stop_voices(); _follow.clear()
	_check_room()
	ambience(m)
	if m == 6 and G.story == null: music("music_end", 3.0)
	elif not (m == 3 and _mus_name == "music_tension" and not jumped): music("")
	_fight = m == 3
	_quiet = 0.0; _startle = 0.0
	if jumped:
		for n in _beds: _beds[n].db = _beds[n].goal

var _fight := false

func ambience(m: int):
	_m = m
	var want: Dictionary = BEDS.get(m, BEDS[0])
	var wl = G.weather.get("_loops") if G.weather else null
	if wl is Dictionary:   # бурю веде погода — лише направляємо її на наші шини
		for k in wl:
			if is_instance_valid(wl[k]): wl[k].bus = "Amb"
	for n in _beds:
		var g: float = want.get(n, -70.0)
		if wl is Dictionary and wl.has(n) and wl[n].stream != null: _beds[n].goal = -70.0; continue
		if _inside:
			g = maxf(-70.0, g-(17.0 if n != "storm_low" else 6.0))
			if n == "room_dark": g = -15.0
		_beds[n].goal = g
	_far_t = randf_range(5.0, 12.0) if m != 5 else randf_range(1.5, 4.0)

func _on_noise(_pos: Vector3, loud: float):
	if loud < 60.0: return
	if _quiet <= 0.0 and _m != 5 and not _inside: _startle = randf_range(0.7, 1.3)
	_quiet = 14.0
	if _fight and _mus_goal < -50.0: _fight = false; music("music_tension", 0.0, 75.0)

func _check_room():
	var was := _inside
	var c: Node3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if G.player and is_instance_valid(G.player) and G.player.is_inside_tree(): c = G.player
	var rm := _room(c.global_position) if c else ""
	_inside = rm != ""
	if _inside: _rev.room_size = 0.42 if rm == "clinic" else 0.6; _rev.wet = 0.24 if rm == "clinic" else 0.3
	if was != _inside:
		var t := _far_t; ambience(_m); _far_t = maxf(t, 4.0)
		for l in _loops:
			if is_instance_valid(l.p): _route(l)

func _route(l: Dictionary):
	var there := _near_indoor(l.p.global_position)
	l.p.bus = "Indoor" if (_inside and there) else "World"
	l.p.attenuation_filter_cutoff_hz = 900.0 if there != _inside else 3800.0
	l.p.attenuation_filter_db = -30.0 if there != _inside else -16.0
	l.wall = -7.0 if there != _inside else 0.0

func _process(d):
	if _p3.is_empty(): return
	var paused := get_tree().paused
	_tick -= d
	var slow := _tick <= 0.0
	if slow: _tick = 0.2; _check_room()
	indoor = move_toward(indoor, 1.0 if _inside else 0.0, d*2.0)
	for q in _follow.keys():
		var tr = _follow[q]
		if not q.playing or not is_instance_valid(tr) or not tr.is_inside_tree(): _follow.erase(q)
		else: q.global_position = tr.global_position+(Vector3.UP*1.5 if q in _v3 else Vector3.ZERO)
	_do_loops(d, slow, paused)
	for n in _beds:
		var b: Dictionary = _beds[n]
		var g: float = b.goal-(9.0 if paused else 0.0)
		if n == "storm_low" and _m == 5 and G.weather and "storm_t" in G.weather: g += clampf(float(G.weather.storm_t)/25.0, 0.0, 1.0)*6.0-3.0
		b.db = move_toward(b.db, g, d*(34.0 if absf(b.db-g) > 20.0 else 12.0))
		for j in 2:
			var p: AudioStreamPlayer = b.ps[j]
			if b.db < -58.0:
				if p.playing: p.stop()
			else:
				p.volume_db = b.db
				if not p.playing: p.play(p.stream.get_length()*[0.06, 0.55][j])
	_do_music(d, paused)
	if _duck_t > -1.0:
		_duck_t -= d
		var k := clampf(_duck_t/(_duck_len*0.6), 0.0, 1.0)
		if _amb_i < 0: _amb_i = AudioServer.get_bus_index("Amb")
		AudioServer.set_bus_volume_db(_amb_i, -_duck_d*k)
	if paused or (G.game and not G.game.ready_done): return
	_quiet = maxf(0.0, _quiet-d)
	if _startle > 0.0:   # постріл сполохує вороння
		_startle -= d
		if _startle <= 0.0:
			var at := _around(16.0, 34.0, 9.0); play("crow_wings", at, 3.0); play("crow", at+Vector3(3, 5, 2), 1.0)
	_far_t -= d
	if _far_t <= 0.0: _far_sound()

func _do_loops(d: float, slow: bool, paused: bool):
	var cam := get_viewport().get_camera_3d()
	for i in range(_loops.size()-1, -1, -1):
		var l: Dictionary = _loops[i]
		if not is_instance_valid(l.p): _loops.remove_at(i); continue
		var on: bool = not l.kill
		if l.node:
			if not is_instance_valid(l.target): l.kill = true; on = false
			elif l.target.is_inside_tree():
				l.p.global_position = l.target.global_position
				if not l.target.is_visible_in_tree(): on = false
			else: on = false
		elif l.target == null and cam: l.p.global_position = cam.global_position
		if slow: _route(l)
		l.amp = move_toward(l.amp, 1.0 if on else 0.0, d*(3.0 if on else 4.0))
		l.p.volume_db = l.base+l.get("wall", 0.0)+linear_to_db(maxf(0.0005, l.amp))
		if l.kill and (l.amp <= 0.0 or paused): l.p.queue_free(); _loops.remove_at(i); continue
		var far: bool = cam != null and cam.global_position.distance_to(l.p.global_position) > l.p.max_distance*1.15
		l.p.stream_paused = l.amp <= 0.0 or far

func _do_music(d: float, paused: bool):
	if _mus_hold > 0.0 and not paused:
		_mus_hold -= d
		if _mus_hold <= 0.0: _mus_goal = -60.0
	var g := -60.0 if paused else _mus_goal
	_mus_db = move_toward(_mus_db, g, d*(9.0 if g > _mus_db else 7.0))
	_mus.volume_db = _mus_db
	_mus.stream_paused = paused and _mus_db < -55.0
	if _mus.playing and _mus_goal < -55.0 and _mus_db < -55.0: _mus.stop()
	# меню (пауза або заставка)
	var mg: float = _mix("music_menu")[0]+3.0 if paused and _menu.stream else -60.0
	_menu_db = move_toward(_menu_db, mg, d*(22.0 if mg > _menu_db else 30.0))
	_menu.volume_db = _menu_db
	if _menu_db > -58.0:
		if not _menu.playing: _menu.play(0.0)
	elif _menu.playing: _menu.stop()

func _around(r0: float, r1: float, y: float) -> Vector3:
	var a := randf()*TAU; var r := randf_range(r0, r1)
	return _pos_of(null)+Vector3(cos(a)*r, y, sin(a)*r)

func _far_sound():
	var storm := _m == 5
	_far_t = randf_range(6.0, 13.0) if storm else randf_range(13.0, 34.0)   # довгі паузи тиші
	if _quiet > 0.0 and not storm: return
	if G.story and G.story.has_method("busy") and G.story.busy() and not storm: _far_t = 6.0; return
	var L: Array = FARS.get(_m, FARS[0])
	var n: String = L[randi() % L.size()]
	if _inside and _m == 4: n = ["creak", "drip", "drip", "far_metal", "drip"][randi() % 5]
	elif _inside: n = ["far_metal", "creak", "drip", "thunder" if storm else "drip"][randi() % 4]
	if n == "drip" or (_inside and n == "creak"): play(n, _around(3.0, 9.0, 1.0), -2.0)
	elif n == "crow": play(n, _around(24.0, 60.0, 14.0), 0.0)
	elif n == "creak": play(n, _around(9.0, 20.0, 5.0), -3.0)
	elif n == "thunder": play(n, _around(60.0, 180.0, 50.0), 0.0 if not _inside else -8.0)
	else: play(n, _around(60.0, 130.0, 6.0), randf_range(-5.0, 1.0)-(8.0 if _inside else 0.0))
