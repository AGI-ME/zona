extends Moment
# Момент 3. Перестрілка з металістами в руїнах автобази.
const CREW := [["kardan", "rifle_auto", true], ["kompot", "shotgun", false], ["shplint", "rifle_auto", false], ["shtanhel", "pistol", false], ["borshch", "rifle_auto", false]]
var squad: Squad
var names := {}
var _said := {}
var _key: Node3D
var _key_taken := false
const UNSCREW := 2.5
var _key_item: Interactable
var _turn := 0.0
var _hits := 0
var _lamp: OmniLight3D
var _lamp_time := 0.0
var _tension := false
const DepotScene := preload("res://moments/depot_scene.gd")
var depot := 1
var _last_depot := 0
var _work: DepotScene
var _jumped := false
var _flood: SpotLight3D
var _power_chat := false
var _power_wait := 0.0

func death_text(cause: String) -> String:
	if cause == "bullet" and squad and not squad.fatal_shot.is_empty(): return squad.fatal_shot
	return {"attic": "Горище забрало листоношу", "fall": "Розбився при падінні",
		"radiation": "Згубила радіація", "bullet": "Застрелили в депо",
		"zabroda": "Дістала Заброда"}.get(cause, super.death_text(cause))

func spawn_xf() -> Transform3D:
	var p: Vector3 = Game.world.marker("depot", "player_start", Vector3(-24, 0, 0)) if Game.world else Vector3(46, 0, 5)
	return at(p, Vector3(70, 0, 5))
func loadout() -> Dictionary: return {"rifle": 25, "shotgun": 24, "pistol": 32, "device": 1, "lids": 6, "bandages": 4, "iodine": 2, "drop": true, "hold": "rifle"}
func region_has(p: Vector3) -> bool: return p.x > 16.0 and p.z > -30.0 and p.z < 40.0
func goal() -> Vector3: return _key.global_position if _key and is_instance_valid(_key) and not _key_taken else Vector3(-38, 0, -50)

func _reset() -> void:
	_work = null
	_jumped = false
	_flood = null
	_power_chat = false
	_power_wait = 0.0
	squad = null
	names.clear()
	_said.clear()
	_key = null
	_key_taken = false
	_key_item = null
	_turn = 0.0
	_hits = 0
	_lamp = null
	_lamp_time = 0.0
	_tension = false

func _prepare() -> void:
	# Прогрів шейдерів теж викликає prepare. Рахуємо лише розпочаті спроби.
	depot = _last_depot % 3 + 1
	if Game.main._retrying and _last_depot > 0: depot = _last_depot
	var forced := int(Cfg.args.get("depot", 0))
	if forced in [1, 2, 3]: depot = forced
	var w: World = Game.world
	squad = Squad.new()
	add_child(squad)
	squad.covers = w.covers.get("m3", [])
	var fire := w.marker("depot", "fire", Vector3(6, 0, 3))
	var f := preload("res://moments/campfire.gd").new()
	f.size = 0.7
	add_child(f)
	f.global_position = fire
	for i in CREW.size():
		var t := Trooper.new()
		t.id = CREW[i][0]
		t.weapon = CREW[i][1]
		t.leader = CREW[i][2]
		t.calm_pose = ["sit_talk", "sit", "idle_gun", "sit_warm", "lean"][i] if depot == 1 else "idle_gun"
		var p := w.marker("depot", "enemy_%d" % (i + 1), Vector3([4, 8, -4, 7, 14][i], 0, [1, 2, -8, 6, -6][i]))
		p.y = maxf(w.ground(p.x, p.z), 0.0) if p.y < 0.6 else p.y
		t.position = p
		add_child(t)
		var d := fire - p
		if d.length() < 4.5: t.rotation.y = atan2(-d.x, -d.z)
		else: t.rotation.y = randf() * TAU
		squad.add(t)
		names[t.display_name()] = t
	squad.alarm.connect(_on_alarm)
	squad.wiped.connect(_on_wiped)
	if Game.get("power") == true: _floodlight()
	# ключ від музичної школи — на столі в боксі
	_key = Node3D.new()
	add_child(_key)
	_key.global_position = w.marker("depot", "loot_1", Vector3(9, 0.9, 4))
	_light_box(_key.global_position - Vector3.UP * 0.02)
	var km := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.012, 0.13)
	km.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.8, 0.62, 0.3)
	mt.metallic = 0.55
	mt.roughness = 0.35
	km.material_override = mt
	_key.add_child(km)
	var screw := MeshInstance3D.new()
	var head := CylinderMesh.new()
	head.top_radius = 0.018
	head.bottom_radius = 0.018
	head.height = 0.016
	head.radial_segments = 6
	screw.mesh = head
	screw.position = Vector3(0, 0.01, 0.045)
	_key.add_child(screw)
	_key_item = Interactable.make(_key, _key.global_position + Vector3(0, 0.1, 0), "відкрутити ключ (тримай)", _try_key, false, 2.7, 0.8)
	for i in [2, 3]:
		var lp := w.marker_node("depot", "loot_%d" % i)
		if lp:
			var box: Node3D = load("res://assets/models/wooden_crate_01/wooden_crate_01.gltf").instantiate()
			add_child(box)
			box.global_position = lp.global_position
			Interactable.make(box, lp.global_position + Vector3(0, 0.3, 0), "обшукати ящик", _loot, true, 2.2, 0.8)

func _floodlight() -> void:
	const Box := preload("res://moments/hide_spot.gd")
	var rust := Mats.get_mat("rust_metal")
	# Біля південної опори крана, за штабелем плит.
	var pole := Vector3(90.8, 0, 3.6)
	Box.box(self, Vector3(0.14, 7.0, 0.14), pole + Vector3.UP * 3.5, rust)
	Box.box(self, Vector3(0.68, 0.09, 0.09), pole + Vector3(-0.3, 6.85, 0), rust)
	_flood = SpotLight3D.new()
	_flood.shadow_enabled = false
	_flood.spot_range = 23.0
	_flood.spot_angle = 24.0
	_flood.spot_angle_attenuation = 0.65
	_flood.spot_attenuation = 0.55
	_flood.light_energy = 12.0
	_flood.light_color = Color(1.0, 0.84, 0.55)
	add_child(_flood)
	_flood.global_position = pole + Vector3(-0.65, 6.85, 0)
	_flood.look_at(Vector3(80.0, 0, 5.8))
	Box.box(_flood, Vector3(0.78, 0.52, 0.36), Vector3(0, 0, 0.20), rust, Vector3.ZERO, false)
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(5.0, 3.9, 1.9)
	Box.box(_flood, Vector3(0.69, 0.43, 0.04), Vector3.ZERO, glass, Vector3.ZERO, false)
	if Sfx.has("pow_hum"): Sfx.attach("pow_hum", _flood, -8.0, true, 52.0)

func _light_box(table: Vector3) -> void:
	var oil: Node3D = preload("res://assets/models/vintage_oil_lamp/vintage_oil_lamp.gltf").instantiate()
	add_child(oil)
	oil.global_position = table + Vector3(-0.46, 0, -0.06)
	oil.scale = Vector3.ONE * 0.65
	for mesh in oil.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.72, 0.43)
	_lamp.light_energy = 2.2
	_lamp.omni_range = 5.7
	_lamp.light_volumetric_fog_energy = 0.25
	_lamp.shadow_enabled = Cfg.quality >= 2
	add_child(_lamp)
	_lamp.global_position = oil.to_global(Vector3.UP * 0.5)
	# Зброя в руках за пів метра від гніту вигорала б добіла: для неї окреме, м'якше світло.
	_lamp.light_cull_mask &= ~(1 << 10)
	var near := OmniLight3D.new()
	near.light_color = _lamp.light_color
	near.light_energy = 0.32
	near.omni_range = 4.5
	near.omni_attenuation = 0.5
	near.light_volumetric_fog_energy = 0.0
	near.light_cull_mask = 1 << 10
	add_child(near)
	near.global_position = _lamp.global_position
	# Розсіяне світло від бічного пролому дістає до підлоги за столом.
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.71, 0.80, 0.95)
	fill.light_energy = 0.48
	fill.light_specular = 0.0
	fill.light_volumetric_fog_energy = 0.0
	fill.omni_range = 6.4
	fill.omni_attenuation = 0.55
	fill.shadow_enabled = false
	add_child(fill)
	fill.global_position = table + Vector3(0.45, 1.45, 4.15)

func _loot() -> void:
	var p = Game.player
	p.res["rifle"] += 8
	p.res["shotgun"] += 8
	if not p.have["pistol"]:
		p.have["pistol"] = true
		p.mag["pistol"] = 8
	p.res["pistol"] += 8
	p.bandages += 1
	Sfx.ui("pickup", -4.0)

func _begin(jumped: bool) -> void:
	_last_depot = depot
	_jumped = jumped
	Game.objective("Забери в металістів ключ від музичної школи")
	var my := run_id
	if jumped:
		squad.opening = true
		# Бій починається одразу: хтось уже помітив листоношу.
		# Для стрибка лишаємо ту саму дистанцію до першого укриття.
		for t in squad.men: t.model.pose("idle_gun", 0.0)
		var scout: int = [1, 4, 3][depot - 1]
		var walk := [[scout, Vector3(62.83, 0, 5.8), Vector3(61.4, 0, 2.8)]]
		var map := get_world_3d().navigation_map
		while NavigationServer3D.map_get_iteration_id(map) == 0:
			await get_tree().physics_frame
			if not alive(my): return
		if not alive(my): return
		for w in walk:
			var t: Trooper = squad.men[w[0]]
			var a := NavigationServer3D.map_get_closest_point(map, w[1])
			if a.distance_to(w[1]) > 2.5: continue
			t.global_position = a
			t.rotation.y = atan2(-(w[2].x - a.x), -(w[2].z - a.z))
			t.stroll(NavigationServer3D.map_get_closest_point(map, w[2]))
		await wait(1.0)
		if alive(my) and not squad.alerted: squad.alert(spawn_xf().origin, squad.men[scout])
	elif not squad.alerted and depot == 1 and Game.get("power") != true:
		var ids := []
		for k in ["m3_idle_1_", "m3_idle_2_"]:
			for l in Voice.lines:
				if l.begins_with(k): ids.append(l)
			ids.append(4.0)
		Voice.play_dialog(ids, names, 0.4)

func _on_alarm() -> void:
	if _work: _work.stop()
	if depot != 1: squad.rally()
	Sfx.music("mus_tension", -5.0, 1.0)
	_tension = true

func _on_wiped() -> void:
	if Game.player.dead: return
	Sfx.music("", -60, 3.0)
	_tension = false
	if state == "active" and not _key_taken:
		_key_item.prompt = "узяти ключ від музичної школи"
		Game.objective("Забери ключ зі столу в боксі")

func _try_key() -> void:
	if squad.alive_men().is_empty(): _take_key()

func _hold_key(d: float) -> void:
	var p: Player = Game.player
	var hit := _hits != squad.hits
	_hits = squad.hits
	if hit or p.dead or not p.control or p._aim_target != _key_item or not (Input.is_physical_key_pressed(KEY_E) or p.get_meta("auto_use", false)):
		_turn = 0.0
		return
	_turn += d / Engine.time_scale
	if _turn >= UNSCREW or squad.alive_men().is_empty(): _take_key()

func _take_key() -> void:
	if Game.player.dead or state != "active" or _key_taken: return
	_key_taken = true
	squad.key_taken = true
	_key_item.enabled = false
	_turn = 0.0
	_key.visible = false
	Sfx.ui("pickup", -4.0)
	var chase := not squad.alive_men().is_empty()
	Game.objective("Ключ у тебе. Тікай до школи!" if chase else "Іди до музичної школи, на північний захід")
	cue("m4_radio_01", true)
	finish()
	if not chase: return
	var my := run_id
	while alive(my) and Game.moment == 3 and not squad.alive_men().is_empty():
		await wait(0.25)
		if not alive(my) or Game.moment != 3: return
		var spotted := squad.alerted and squad.time - squad.last_seen_t < 4.0
		if spotted == _tension: continue
		_tension = spotted
		if spotted: Sfx.music("mus_tension", -5.0, 1.0)
		else: Sfx.stop_loop("mus_tension", 3.0)

func _tick(_d: float) -> void:
	if state == "off" or squad == null: return
	# Автобаза вже готова, коли листоноша ще тільки береться за рубильник.
	if not _flood and Game.get("power") == true: _floodlight()
	if not _jumped and (depot != 1 or _flood) and not squad.alerted and Game.playing and not Game.player.dead:
		if not _work:
			_work = DepotScene.new()
			add_child(_work)
			_work.setup(squad, depot)
		if _flood and not _power_chat and state == "active" and _work.can_talk(Game.player.global_position):
			_power_chat = true
			_work.watch_light(_flood.global_position)
			var lines := []
			if Voice.has("m3_power_1") and Voice.has("m3_power_2"):
				_power_wait = Voice.length("m3_power_1") + Voice.length("m3_power_2") + 1.0
				lines = ["m3_power_1", "m3_power_2"]
			if depot == 1:
				lines.append(4.0)
				for id in Voice.lines:
					if id.begins_with("m3_idle_2_"): lines.append(id)
			if not lines.is_empty(): Voice.play_dialog(lines, names, 0.4)
		_power_wait -= _d
		_work.tick(_d, state == "active" and (not _flood or (_power_chat and _power_wait <= 0.0)), names)
	if state == "active" and not _key_taken: _hold_key(_d)
	_lamp_time += _d
	_lamp.light_energy = 2.2 + 0.065 * sin(_lamp_time * 6.1) + 0.035 * sin(_lamp_time * 14.3)
	if _lamp.shadow_enabled != (Cfg.quality >= 2): _lamp.shadow_enabled = Cfg.quality >= 2
	for n in names:
		var t = names[n]
		if is_instance_valid(t) and t.state == "chat" and t.model.has_method("say_mouth"):
			t.model.say_mouth(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02) if Voice.is_speaking(n) else 0.0)
