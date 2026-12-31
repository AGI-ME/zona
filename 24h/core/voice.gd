extends Node
# Голоси й субтитри. Рядки в data/lines.json: {"id","who","text","file"}.
signal subtitle(who: String, text: String, secs: float, dist: float)

var lines := {}
var _stream := {}
var _speaking := {}      # who -> {player, until, node}
var _dialog_id := 0
var muted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	reload()

func reload() -> void:
	lines.clear()
	if not FileAccess.file_exists("res://data/lines.json"): return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/lines.json"))
	if j is Array:
		for l in j: lines[l["id"]] = l

func preload_in_background() -> void:
	# Репліки читає окремий потік, коли гра вже йде: головний лише забирає готове, по одній за кадр.
	var wait_ids := []
	for id in lines.keys():
		if _stream.has(id): continue
		var p: String = "res://" + str(lines[id].get("file", "voice/%s.ogg" % id))
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK: wait_ids.append([id, p])
	while not wait_ids.is_empty():
		for w in wait_ids:
			if ResourceLoader.load_threaded_get_status(w[1]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			if not _stream.has(w[0]): _stream[w[0]] = ResourceLoader.load_threaded_get(w[1])
			wait_ids.erase(w)
			break
		await get_tree().process_frame

func _get_stream(id: String) -> AudioStream:
	if _stream.has(id): return _stream[id]
	var p: String = "res://" + str(lines[id].get("file", "voice/%s.ogg" % id))
	var s: AudioStream = load(p) if ResourceLoader.exists(p) else null
	_stream[id] = s
	return s

func has(id: String) -> bool:
	return lines.has(id)

func pick(prefix: String) -> String:
	# Випадковий рядок із групи prefix_1..n без повторів поспіль.
	var c := []
	for id in lines:
		if id.begins_with(prefix + "_") and id.substr(prefix.length() + 1).is_valid_int(): c.append(id)
	if c.is_empty(): return prefix if lines.has(prefix) else ""
	c.shuffle()
	if c.size() > 1 and get_meta("last_" + prefix, "") == c[0]: c[0] = c[1]
	set_meta("last_" + prefix, c[0])
	return c[0]

func length(id: String) -> float:
	if not lines.has(id): return 0.0
	var s := _get_stream(id)
	return s.get_length() if s else clampf(str(lines[id]["text"]).length() * 0.07, 1.2, 9.0)

func say(id: String, node: Node3D = null, db := 0.0, max_dist := 45.0) -> float:
	if id == "" or not lines.has(id):
		if id != "": push_warning("нема рядка " + id)
		return 0.0
	var l: Dictionary = lines[id]
	var who: String = l.get("who", "")
	stop_who(who)
	var s := _get_stream(id)
	var dur := length(id)
	var pl: Node = null
	var dist := 0.0
	var delay := 0.0
	if node and is_instance_valid(node) and node.is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam: dist = cam.global_position.distance_to(node.global_position)
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Speech"
		p3.max_distance = max_dist
		p3.unit_size = 5.0
		p3.volume_db = db + 1.0
		p3.max_db = clampf(db - 3.0, -4.0, 5.0)     # впритул розмова не гучніша за розмову
		# Гучний вигук зблизька перетискав навіть власний постріл через sidechain.
		if id.begins_with("b_"):
			# Далекий вигук підсилюємо до тієї ж межі, що й зблизька.
			if Game.moment != 3: p3.volume_db -= 9.0
			p3.max_db = -6.0
		if s and dist > 10.0 and dist < max_dist and (id.begins_with("b_") or id.begins_with("n_light_")):
			p3.bus = "Shouts"
			delay = Sfx.shot_pause()
		p3.attenuation_filter_cutoff_hz = 9000.0
		p3.stream = s
		node.add_child(p3)
		p3.position = Vector3(0, 1.6, 0)
		if s and delay == 0.0: p3.play()
		pl = p3
	else:
		var p := AudioStreamPlayer.new()
		p.bus = "Speech"
		p.volume_db = db - 4.5
		# Шепіт у школі губився під ударами по клавішах і кроками Тапера.
		if who == "Сорока" and id.begins_with("m4_") and db < 0.0:
			p.volume_db += minf(3.0, -db)
		p.stream = s
		add_child(p)
		if s: p.play()
		pl = p
	_speaking[who] = {"player": pl, "until": Time.get_ticks_msec() / 1000.0 + dur + delay, "node": node, "left": dur, "delay": delay}
	var caption := str(l["text"]) if dist < max_dist * 0.75 else ""
	if delay > 0.0:
		_speaking[who].caption = caption
		_speaking[who].dist = dist
	elif caption != "": subtitle.emit(who, caption, dur + 0.5, dist)
	return dur + delay

func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.05)
	for who in _speaking.keys():
		var s: Dictionary = _speaking[who]
		if not is_instance_valid(s["player"]):
			_speaking.erase(who)
			continue
		# Очікування живе разом з реплікою, stop_who та стрибок скасовують його.
		if s.delay > 0.0:
			s.delay -= dt
			if s.delay > 0.0: continue
			s.player.play()
			if s.caption != "": subtitle.emit(who, s.caption, s.left + 0.5, s.dist)
			continue
		s["left"] -= dt
		if s["left"] <= -0.1:
			s["player"].queue_free()
			_speaking.erase(who)

func stop_who(who: String) -> void:
	if who != "": subtitle.emit(who, "", 0.0, 0.0)
	if _speaking.has(who):
		if is_instance_valid(_speaking[who]["player"]): _speaking[who]["player"].queue_free()
		_speaking.erase(who)

func is_speaking(who: String) -> bool:
	return _speaking.has(who)

func stop_all() -> void:
	_dialog_id += 1
	for who in _speaking.keys(): stop_who(who)
	subtitle.emit("", "", 0.0, 0.0)

func play_dialog(ids: Array, nodes := {}, gap := 0.35) -> bool:
	# Послідовна розмова. Повертає true, якщо доведена до кінця (її могли перебити).
	_dialog_id += 1
	var my := _dialog_id
	for id in ids:
		if id is float or id is int:
			await get_tree().create_timer(float(id), false, false, true).timeout
			if my != _dialog_id: return false
			continue
		if not lines.has(id): continue
		var who: String = lines[id].get("who", "")
		var n = nodes.get(who)
		if n != null and not is_instance_valid(n): return false
		var d := say(id, n)
		await get_tree().create_timer(d + gap, false, false, true).timeout
		if my != _dialog_id: return false
	return true

func interrupt() -> void:
	_dialog_id += 1
