extends Node
# Звук: пул просторових і плоских програвачів, шини, випадкові варіанти, приглушення за стіною.
const DIR := "res://audio/"
const POOL3D := 40
const POOL2D := 14

var _lib := {}          # назва -> Array[AudioStream]
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _pm: Array[AudioStreamPlayer] = []   # звуки меню: лунають і в паузі
var _im := 0
var _i3 := 0
var _i2 := 0
var _last := {}
var _loops := {}        # назва -> AudioStreamPlayer
var missing := {}
var _speech_trim := {}
var _shout_mix := 0.0
var _shot_left := 0.0

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for b in ["SFX", "Voice", "Music", "Ambience", "World", "Speech", "Shouts", "Effects", "Weapon"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for bus in ["Ambience", "World", "Effects", "Weapon"]:
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus), "SFX")
	for bus in ["Speech", "Shouts"]:
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus), "Voice")
	# Вирівнюємо тихі склади за самим голосом, незалежно від пострілів.
	var shout := AudioEffectCompressor.new()
	shout.threshold = -24.0
	shout.ratio = 5.0
	shout.attack_us = 200.0
	shout.release_ms = 16.0
	shout.gain = 24.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Shouts"), shout)
	var cap := AudioEffectHardLimiter.new()
	cap.pre_gain_db = 5.0
	cap.ceiling_db = -0.5
	cap.release = 0.012
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Shouts"), cap)
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.55; rv.wet = 0.0; rv.dry = 1.0; rv.damping = 0.6; rv.hipass = 0.15
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), rv)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), lp)
	var lpa := AudioEffectLowPassFilter.new()
	lpa.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), lpa)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.2
	AudioServer.add_bus_effect(0, lim)
	# Поки хтось говорить, решта світу трохи поступається: у бою й у бурі слова мають бути чутні.
	var duck := AudioEffectCompressor.new()
	duck.sidechain = "Speech"
	duck.threshold = -32.0
	duck.ratio = 3.0
	duck.attack_us = 20000.0
	duck.release_ms = 400.0
	duck.gain = 0.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), duck)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), duck.duplicate())
	for bus in ["Music", "World", "SFX", "Weapon", "Effects", "Ambience"]:
		var trim := AudioEffectAmplify.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), trim)
		_speech_trim[bus] = trim
	_scan()

func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.05)
	_shot_left = maxf(0.0, _shot_left - dt)
	var speaking := false
	var shouting := false
	for entry in Voice._speaking.values():
		if not is_instance_valid(entry.player) or not entry.player.playing: continue
		if entry.player.bus == &"Shouts": shouting = true
		else: speaking = true
	_shout_mix = move_toward(_shout_mix, float(shouting), dt / (0.04 if shouting else 0.25))
	for bus in _speech_trim:
		var trim: AudioEffectAmplify = _speech_trim[bus]
		var target := 0.0
		if speaking and Game.moment == 5 and bus in ["Music", "SFX"]: target = -5.0
		if speaking and Game.moment == 3 and bus in ["Music", "World"]: target = -8.0
		if bus == "Ambience":
			# Фон змінюється повільно на весь бій, не в такт словам.
			var fight: bool = Game.moment == 3 and _loops.has("mus_tension") and _loops.mus_tension.playing
			trim.volume_db = move_toward(trim.volume_db, -6.0 if fight else 0.0, dt * 3.0)
			continue
		if _shout_mix > 0.0 and target == 0.0 and bus != "SFX":
			trim.volume_db = (-2.4 if bus == "Weapon" else -6.0) * _shout_mix
			continue
		if trim.volume_db != target:
			var speed := 320.0 if target < trim.volume_db else 24.0
			trim.volume_db = move_toward(trim.volume_db, target, dt * speed)

func shot_pause() -> float:
	return _shot_left

func _scan() -> void:
	var d := DirAccess.open(DIR)
	if d == null: return
	for f in d.get_files():
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if not (fn.ends_with(".wav") or fn.ends_with(".ogg")): continue
		var base := fn.get_basename()
		var key := base
		var us := base.rfind("_")
		if us > 0 and base.substr(us + 1).is_valid_int(): key = base.substr(0, us)
		if not _lib.has(key): _lib[key] = []
		var p := DIR + fn
		if not _lib[key].has(p): _lib[key].append(p)

func _ready() -> void:
	for i in POOL3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "World"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 7000.0
		p.attenuation_filter_db = -14.0
		add_child(p)
		_p3.append(p)
	for i in POOL2D:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_pm.append(p)

func has(n: String) -> bool:
	return _lib.has(n)

func stream(n: String) -> AudioStream:
	if not _lib.has(n):
		missing[n] = true
		return null
	var a: Array = _lib[n]
	var i := randi() % a.size()
	if a.size() > 1 and _last.get(n, -1) == i: i = (i + 1) % a.size()
	_last[n] = i
	if a[i] is String: a[i] = load(a[i]) if ResourceLoader.exists(a[i]) else null
	return a[i]

func preload_all() -> void:
	for n in _lib:
		var a: Array = _lib[n]
		for i in a.size():
			if a[i] is String: a[i] = load(a[i]) if ResourceLoader.exists(a[i]) else null

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0, max_dist := 60.0) -> AudioStreamPlayer3D:
	var s := stream(n)
	if s == null: return null
	var p := _p3[_i3]
	for k in POOL3D:
		_i3 = (_i3 + 1) % POOL3D
		if not _p3[_i3].playing:
			p = _p3[_i3]
			break
	p.stop()
	p.stream = s
	p.global_position = pos
	p.volume_db = db
	# Поблизу супротивник не перекриває зброю в руках гравця.
	p.max_db = -3.0 if n.begins_with("shot_") else 3.0
	p.pitch_scale = clampf(pitch * randf_range(0.96, 1.04), 0.1, 4.0)
	p.max_distance = max_dist
	p.unit_size = 7.0 if n.begins_with("piano_") else clampf(max_dist * 0.09, 1.5, 24.0)
	p.play()
	return p

func ui(n: String, db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	var s := stream(n)
	if s == null: return null
	var p: AudioStreamPlayer
	if n.begins_with("ui_") or get_tree().paused:
		_im = (_im + 1) % _pm.size()
		p = _pm[_im]
	else:
		_i2 = (_i2 + 1) % POOL2D
		p = _p2[_i2]
	p.stop()
	p.stream = s
	p.volume_db = db
	var weapon := n.begins_with("shot_")
	if weapon: _shot_left = 0.30
	p.bus = "Weapon" if weapon or (n == "land" and _shot_left > 0.0) else "Effects"
	if n.begins_with("step_"): p.volume_db -= 6.0
	if weapon: p.volume_db += 3.0
	p.pitch_scale = pitch
	p.play()
	return p

func _looped(s: AudioStream) -> AudioStream:
	if s is AudioStreamOggVorbis: s.loop = true
	elif s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		var bytes := 2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1
		s.loop_end = int(s.data.size() / bytes / (2 if s.stereo else 1)) if s.format != AudioStreamWAV.FORMAT_IMA_ADPCM and s.format != AudioStreamWAV.FORMAT_QOA else int(s.get_length() * s.mix_rate)
	return s

func attach(n: String, node: Node3D, db := 0.0, loop := true, max_dist := 40.0) -> AudioStreamPlayer3D:
	# Програвач, прив'язаний до вузла. Його гучністю й висотою керує той, хто створив.
	var s := stream(n)
	var p := AudioStreamPlayer3D.new()
	p.bus = "World"
	p.max_distance = max_dist
	p.unit_size = clampf(max_dist * 0.09, 1.0, 20.0)
	p.volume_db = db
	node.add_child(p)
	if s:
		p.stream = _looped(s) if loop else s
		if loop: p.play()
	return p

func loop2d(n: String, db := 0.0, fade := 1.0, bus := "Ambience") -> AudioStreamPlayer:
	# Фонова петля: один програвач на назву, плавно виходить на гучність.
	var p: AudioStreamPlayer = _loops.get(n)
	if p == null:
		var s := stream(n)
		if s == null: return null
		p = AudioStreamPlayer.new()
		p.stream = _looped(s)
		p.bus = bus
		p.volume_db = -60.0
		add_child(p)
		_loops[n] = p
	if not p.playing: p.play(randf() * maxf(p.stream.get_length() - 1.0, 0.0) if bus == "Ambience" else 0.0)
	if n == "siren": db -= 6.0
	if n == "mus_tension" and Game.moment == 4: db -= 8.0
	_fade(p, db, fade)
	return p

func stop_loop(n: String, fade := 1.0) -> void:
	var p: AudioStreamPlayer = _loops.get(n)
	if p and p.playing: _fade(p, -60.0, fade)

func _fade(p: AudioStreamPlayer, db: float, t: float) -> void:
	if p.has_meta("tw"):
		var old = p.get_meta("tw")
		if old is Tween and old.is_valid(): old.kill()
	if t <= 0.01:
		p.volume_db = db
		if db <= -59.0: p.stop()
		return
	var tw := create_tween()
	p.set_meta("tw", tw)
	# Гучність у децибелах тягнеться нерівно, тому вгору — швидко, вниз — повільно.
	tw.tween_property(p, "volume_db", db, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if db > p.volume_db else Tween.EASE_IN)
	if db <= -59.0: tw.tween_callback(p.stop)

func ambience(set_: Dictionary, fade := 1.5) -> void:
	# {"amb_wind": -12, ...}: решта фонових петель стихає.
	for n in _loops:
		if _loops[n].bus == "Ambience" and not set_.has(n): stop_loop(n, fade)
	var trim := -16.0 if set_.has("amb_school") else 0.0
	for n in set_: loop2d(n, set_[n] + trim, fade)

func music(n: String, db := -8.0, fade := 2.0) -> void:
	for k in _loops:
		if _loops[k].bus == "Music" and k != n: stop_loop(k, fade)
	if n != "": loop2d(n, db, fade, "Music")

func room(wet: float, muffle_hz := 20000.0) -> void:
	# Луна приміщення й приглушення зовнішнього світу.
	var w := AudioServer.get_bus_index("World")
	(AudioServer.get_bus_effect(w, 0) as AudioEffectReverb).wet = wet
	(AudioServer.get_bus_effect(AudioServer.get_bus_index("Ambience"), 0) as AudioEffectLowPassFilter).cutoff_hz = muffle_hz

func slow(on: float) -> void:
	# Невпадь: увесь світ глухне.
	var w := AudioServer.get_bus_index("World")
	(AudioServer.get_bus_effect(w, 1) as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, 900.0, pow(on, 0.4))
	AudioServer.playback_speed_scale = 1.0

func stop_all() -> void:
	# Після стрибка не має лишитися нічого, крім фону й музики (ними керує main.gd).
	_shot_left = 0.0
	_shout_mix = 0.0
	for trim in _speech_trim.values(): trim.volume_db = 0.0
	for p in _p3: p.stop()
	for p in _p2: p.stop()
	for n in _loops:
		if _loops[n].bus not in ["Ambience", "Music"]: stop_loop(n, 0.0)
