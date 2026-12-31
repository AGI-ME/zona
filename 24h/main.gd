extends Node3D
# Чорнотроп. Головна сцена: завантаження, меню, перебіг моментів, миттєві стрибки F1–F6.
var world: World
var player: Player
var hud: Node
var menu: Node
var temp: Node3D
var moments: Array = []
var ready_ := false
var cut: Node = null            # поточна сценка
var in_menu := false
var solved := false
var _jump_ms := 0
var _load: CanvasLayer
var _load_bar: ColorRect
var _load_text: Label
var _load_ms := 0
var _load_what := "підготовка"
const WARM_FROM := 0.55        # звідси смужка йде за прогрівом
const SHADERS_MAX := 90.0     # довше за весь запуск не чекаємо, хай краще один довгий кадр
var _shaders_ms := 0           # скільки вже чекали разом
var _bar_from := WARM_FROM     # докіль смужка дійшла, поки чекали на шейдери
var _fade: ColorRect
var _dead_t := -1.0
var _retry_to := 0              # який момент почнеться після смерті
var _amb := ""
var _far_t := 6.0
var _fade_tw: Tween
var _school_lock: Interactable
var _events: Node3D
var mail: Node
var _retrying := false
var _retry_road := -1
const House := preload("res://moments/house.gd")
var _retry_house := false
var house: House          # стоїть у світі від площі й до кінця, незалежно від подій дороги
var _launching := true
var _lever_move: Tween

func _ready() -> void:
	Game.main = self
	Voice.subtitle.connect(_heard_radio)
	get_tree().root.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF     # згладжуємо лише тіла, що самі просять: Spawn.smooth
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Cfg.args.has("drive") or Cfg.args.has("offscreen"):
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	_make_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	await _wake_shaders()
	var pre := Preloader.new()
	for n in World.PLACE: pre.add("res://world/geo/%s.glb" % n)
	pre.add("res://world/geo/mailbox.glb")
	pre.add("res://world/geo/swallow.glb")
	for p in World.PROPS: pre.add("res://assets/" + p[0])
	for d in ["Barrel_01", "SchoolChair_01", "barrel_03", "old_tyre", "wooden_crate_01", "dry_branches_medium_01"]: pre.add("res://assets/models/%s/%s.gltf" % [d, d])
	pre.add_dir("res://assets/sky", ["hdr", "exr"])
	pre.add_dir("res://assets/textures", ["jpg", "png"], true)
	if Cfg.quality >= 2: pre.add_dir("res://assets/hq", ["jpg", "png"], true)
	pre.add_dir("res://npc/models", ["glb", "scn", "res"])
	pre.add_dir("res://npc/anim", ["glb", "res"])
	pre.add_dir("res://world/plants", ["glb", "png", "jpg", "res", "scn"])
	pre.add_dir("res://player/vm", ["glb", "tscn", "png", "res"], true)
	pre.add_dir("res://audio", ["wav", "ogg"])
	await pre.run(get_tree(), func(t): _load_bar.size.x = maxf(_load_bar.size.x, 170.0 * t))
	await _shaders_ready(0.4)
	HumanModel.preload_all()
	BeastModel.preload_all()
	if Cfg.args.has("drive") or Cfg.args.has("timing"): print("  %5d мс  ресурси (%d)" % [Time.get_ticks_msec() - t0, pre.kept.size()])
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.progress.connect(func(t, w):
		_load_bar.size.x = maxf(_load_bar.size.x, 170.0 + 116.0 * t)
		if Cfg.args.has("drive") or Cfg.args.has("timing"): print("  %5d мс  %s" % [Time.get_ticks_msec() - t0, w]))
	await world.build()
	var lever := world.marker_node("sub", "lever")
	if lever:
		var down := lever.rotation.x
		Game.power_changed.connect(func(on):
			if _lever_move: _lever_move.kill()
			if on:
				_lever_move = lever.create_tween()
				_lever_move.tween_property(lever, "rotation:x", down + PI, 0.15)
			else: lever.rotation.x = down)
	temp = Node3D.new()
	temp.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(temp)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.died.connect(_on_died)
	if ResourceLoader.exists("res://ui/hud.gd"):
		hud = load("res://ui/hud.gd").new()
		hud.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(hud)
		Game.hud = hud
		Voice.subtitle.connect(func(who, text, secs, dist): if Cfg.subtitles: hud.subtitle(who, text, secs, dist))
		Game.objective_changed.connect(func(t): hud.objective(t))
	if ResourceLoader.exists("res://ui/menu.gd"):
		menu = load("res://ui/menu.gd").new()
		menu.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(menu)
		menu.start_pressed.connect(start_game)
		menu.resume_pressed.connect(resume)
		menu.quit_pressed.connect(quit)
		if menu.has_signal("title_pressed"): menu.title_pressed.connect(open_title)
	for f in ["m0_camp", "m1_attic", "m2_search", "m3_fight", "m4_hunt", "m5_storm"]:
		var m: Moment = load("res://moments/%s.gd" % f).new()
		m.index = moments.size()
		m.name = f
		m.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(m)
		moments.append(m)
	mail = preload("res://moments/mail.gd").new()
	mail.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(mail)
	var t1 := Time.get_ticks_msec()
	Sfx.preload_all()
	print("  звуки й голоси: ", Time.get_ticks_msec() - t1, " мс")
	await _warm_up()
	print("завантажено за ", Time.get_ticks_msec() - t0, " мс")
	ready_ = true
	Voice.preload_in_background()
	_load.queue_free()
	var road := int(Cfg.args.get("road", -1))
	if road in [0, 1, 2, 3]:
		Game.power = Cfg.args.has("power")
		Game.stamped = Cfg.args.has("stamped")
		var pos := str(Cfg.args.get("road-pos", "")).split_floats(",")
		_return_to_road(road, Vector3(pos[0], pos[1], pos[2]) if pos.size() == 3 else Vector3.INF)
	elif Cfg.args.has("jump"):
		jump(int(Cfg.args["jump"]))
	elif Cfg.args.has("drive"):
		jump(0, true)
	else:
		open_title()
		Game.night = Cfg.args.has("night")
	_launching = false
	if Cfg.args.has("selftest"): _selftest()
	if Cfg.args.has("drive"):
		var dn: Node = load(str(Cfg.args["drive"])).new()
		dn.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(dn)

func _selftest() -> void:
	# --selftest=0,1,2: проходить стрибками названі моменти й виходить (для перевірки перед копіюванням).
	for i in str(Cfg.args["selftest"]).split(","):
		jump(int(i))
		await get_tree().create_timer(2.0, true, false, true).timeout
	print("самоперевірку пройдено")
	get_tree().quit()

func _make_loading() -> void:
	_load = CanvasLayer.new()
	_load.layer = 100
	add_child(_load)
	var bg := ColorRect.new()
	bg.color = Color(0.028, 0.032, 0.032)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load.add_child(bg)
	var l := Label.new()
	l.text = "ЧОРНОТРОП"
	if ResourceLoader.exists("res://ui/theme.tres"): l.theme = load("res://ui/theme.tres")
	l.add_theme_font_size_override("font_size", 44)
	l.add_theme_color_override("font_color", Color(0.72, 0.68, 0.58))
	l.position = Vector2(120, 880)
	_load.add_child(l)
	var line := ColorRect.new()
	line.color = Color(0.2, 0.2, 0.18)
	line.position = Vector2(120, 960)
	line.size = Vector2(520, 2)
	_load.add_child(line)
	_load_bar = ColorRect.new()
	_load_bar.color = Color(0.62, 0.2, 0.14)
	_load_bar.position = Vector2(120, 960)
	_load_bar.size = Vector2(4, 2)
	_load.add_child(_load_bar)
	_load_text = Label.new()
	_load_text.theme = l.theme
	_load_text.text = "Завантажую"
	_load_text.add_theme_font_size_override("font_size", 20)
	_load_text.add_theme_color_override("font_color", Color(0.55, 0.53, 0.47))
	_load_text.position = Vector2(120, 972)
	_load.add_child(_load_text)
	var fl := CanvasLayer.new()
	fl.layer = 60
	add_child(fl)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(_fade)

func _load_step(what: String, t: float) -> void:
	# Смужка й напис після кожного кроку: перше завантаження на новому комп'ютері довге, а вікно не має здаватися завислим.
	var n := Time.get_ticks_msec()
	if Cfg.args.has("drive") or Cfg.args.has("timing"): print("  прогрів %5d мс  %s" % [n - _load_ms, _load_what])
	_load_ms = n
	_load_what = what
	_load_bar.size.x = 520.0 * lerpf(_bar_from, 1.0, t)
	_load_text.text = what
	if Cfg.args.has("shots") and what.begins_with("Готую місце 4"): get_viewport().get_texture().get_image().save_png("res://_tmp/cold/load.png")

func _frames(n: int) -> void:
	for i in n:
		var t := Time.get_ticks_msec()
		await get_tree().process_frame
		_long_frame(t)

func _long_frame(t: int) -> void:
	t = Time.get_ticks_msec() - t
	if t > 1000 and (Cfg.args.has("drive") or Cfg.args.has("timing")): print("  кадр прогріву %d мс  %s" % [t, _load_what])

func _wake_shaders() -> void:
	# Повний набір шейдерів сцени рушій вмикає з першим кадром, де є мокрий блиск чи рух, і тоді збирає його для всіх
	# матеріалів одразу: хвилина в одному кадрі. Вмикаємо його крихітним кадром, доки матеріалів ще нема,
	# і далі кожен новий матеріал збирається у фоні від самого завантаження.
	if not Cfg.is_forward() or DisplayServer.get_name() == "headless": return
	var t := Time.get_ticks_msec()
	var v := SubViewport.new()
	v.size = Vector2i(64, 64)
	v.own_world_3d = true
	v.use_taa = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Camera3D.new()
	c.environment = Environment.new()
	c.environment.ssr_enabled = true
	v.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.position.z = -3.0
	v.add_child(m)
	add_child(v)
	c.current = true
	m.hide()     # спершу порожній кадр: черга рушає, а чекати ні на що
	await _frames(2)
	await _shaders_ready(0.2)
	m.show()
	await _frames(2)
	v.queue_free()
	if Cfg.args.has("drive") or Cfg.args.has("timing"): print("  набір шейдерів: %d мс" % (Time.get_ticks_msec() - t))

func _shaders_ready(to := 0.88) -> void:
	# Рушій збирає шейдери у фонових потоках, а перший кадр із матеріалом стоїть, доки той не готовий.
	# Тож до нього малюємо лише екран завантаження. Порожнє завдання в кінці тієї самої черги скаже, коли вона спорожніла.
	var t0 := Time.get_ticks_msec()
	var from := _load_bar.size.x / 520.0
	var calm := 0
	while calm < 2 and _shaders_ms < SHADERS_MAX * 1000.0:
		var polls := 0        # рахуємо кадри, а не мілісекунди: на Ультрі сам кадр буває довгий
		var id := WorkerThreadPool.add_task(func(): pass, true)
		while not WorkerThreadPool.is_task_completed(id):
			var t := Time.get_ticks_msec()
			polls += 1
			if _shaders_ms > SHADERS_MAX * 1000.0:
				print("  шейдери у фоні: не дочекалися")
				return
			await get_tree().process_frame
			_long_frame(t)
			_shaders_ms += Time.get_ticks_msec() - t
			var s := (t - t0) / 1000.0
			if s > 0.7:
				_load_text.text = "Готую шейдери. Це лише вперше, 1–2 хвилини"
				_load_bar.size.x = 520.0 * lerpf(from, maxf(from, to), 1.0 - exp(-s / 20.0))
		WorkerThreadPool.wait_for_task_completion(id)
		calm = calm + 1 if polls <= 2 else 0
	if Cfg.args.has("drive") or Cfg.args.has("timing"): print("  шейдери у фоні: %d мс" % (Time.get_ticks_msec() - t0))

func _compiled() -> int:
	var n := 0
	for i in 5: n += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + i)
	return n

func _warm_up() -> void:
	# Готуємо всі моменти й показуємо їх камері за екраном завантаження, щоб перший стрибок не смикався.
	if Cfg.args.has("fast"): return
	_load_ms = Time.get_ticks_msec()
	var mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	# Моменти по одному: новий матеріал чекає лише на свої шейдери, а не на всю чергу.
	get_viewport().disable_3d = true
	await _shaders_ready(0.7)
	for i in moments.size():
		moments[i].prepare()
		await _frames(1)
		await _shaders_ready(0.7 + 0.03 * i)
	_bar_from = maxf(WARM_FROM, _load_bar.size.x / 520.0)
	_load_step("Готую світло", 0.0)
	await _frames(2)
	get_viewport().disable_3d = false
	var c := Camera3D.new()
	c.far = 1.0
	add_child(c)
	c.current = true
	await _warm_light()
	for i in moments.size():
		var xf: Transform3D = moments[i].spawn_xf()
		var eye := xf.origin + Vector3(0, 1.6, 0)
		_load_step("Готую місце %d з %d" % [i + 1, moments.size()], 0.1 + 0.08 * i)
		c.global_transform = Transform3D(xf.basis, eye)
		# Перше місце відкриваємо потроху: інакше всі нові матеріали збираються в один кадр на десятки секунд.
		for far in ([6.0, 14.0, 30.0, 70.0, 260.0] if i == 0 else [25.0, 260.0]):
			c.far = far
			await _frames(1)
		await _frames(1)
		c.global_transform = Transform3D(xf.basis.rotated(Vector3.UP, PI), eye)
		await _frames(2)
	await _warm_storm(c)
	await _warm_post(c)
	await _warm_house(c)
	await _warm_sub(c)
	await _warm_cellar(c)
	await _warm_hands()
	# Рушій добирає швидші варіанти у фоні: чекаємо, доки перестане, та не довше кількох секунд.
	_load_step("Ще мить", 0.96)
	var till := Time.get_ticks_msec() + 6000
	var seen := -1
	while seen != _compiled() and Time.get_ticks_msec() < till:
		seen = _compiled()
		await _frames(2)
	_load_step("", 1.0)
	c.queue_free()
	Fx.clear()
	for m in moments: m.reset()
	Sfx.stop_all()
	Voice.stop_all()
	AudioServer.set_bus_mute(0, mute)

func _warm_light() -> void:
	# Найдовший кадр на новому комп'ютері — найперший: усі шейдери світла разом. Вмикаємо їх по одному, поки світ схований.
	var e: Environment = world.env.e
	var on := []
	for k in ["ssr_enabled", "ssao_enabled", "ssil_enabled", "sdfgi_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		if e.get(k): on.append(k)
		e.set(k, false)
	world.visible = false
	await _frames(2)
	for i in on.size():
		_load_step("Готую %s" % {"sdfgi_enabled": "відбите світло", "volumetric_fog_enabled": "туман", "ssr_enabled": "мокрий блиск"}.get(on[i], "тіні й сяйво"), 0.015 * (i + 1))
		e.set(on[i], true)
		await _frames(1)
	_load_step("Збираю матеріали", 0.1)
	await _frames(1)     # щоб напис устиг з'явитися перед довгим кадром
	world.visible = true
	await _frames(1)

func _warm_storm(c: Camera3D) -> void:
	# Те, що досі з'являлося вперше просто в грі: фронт, його знак на землі, уламки, блискавка, кільце листя Горища.
	_load_step("Готую бурю", 0.6)
	await _frames(1)
	var f := preload("res://moments/storm_front.gd").new()
	add_child(f)
	var at := c.global_position - c.global_basis.z * 8.0
	f.setup(at, at - c.global_basis.z * 60.0, 30.0)
	f.global_position = at
	f.hide()
	await _frames(1)
	await _shaders_ready()
	f.show()
	for n in [f._mark, f._leaves, f._litter, f._streaks]:
		n.show()
		n.global_position = at
	for g in [f._litter, f._streaks]:
		for i in g.multimesh.instance_count: g.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(i * 0.2 - 2.0, 0, 0)))
	world.env._show_bolt(at - c.global_basis.z * 30.0, true)
	for i in 3:
		world.env._flash = 1.0     # тримає і блискавку, і її світло
		await _frames(1)
	f.queue_free()
	world.env._flash = 0.0
	for a in moments[1].attics.slice(0, 2):     # матеріал у всіх один
		var ring: bool = a._ring.visible
		a._ring.visible = true
		c.global_position = a.global_position + Vector3(0, 1.6, a.radius + 2.0)
		c.global_basis = Basis()
		await _frames(1)
		a._ring.visible = ring
	# погріб насосної: побілка, лампа, господиня
	c.global_position = world.marker("pump", "player_end", Vector3(0.5, -2.6, 0)) + Vector3(0, 1.6, 0)
	if is_instance_valid(moments[5].orysia): c.look_at(moments[5].orysia.global_position + Vector3.UP)
	await _frames(2)

func _warm_post(c: Camera3D) -> void:
	# Зал пошти з листами, лампою й кнопкою: інакше перший погляд на них смикнув би гру.
	if not world.geo.has("post"): return
	var post := preload("res://moments/post.gd").new()
	add_child(post)
	c.global_position = post.cover + Vector3(0.2, 1.6, -0.9)
	c.look_at(post.bell)
	await _frames(1)
	await _shaders_ready()
	await _frames(2)
	c.look_at(post.button.global_position)
	await _frames(1)
	remove_child(post)
	post.queue_free()

func _warm_house(c: Camera3D) -> void:
	if not world.geo.has("house"): return
	var house := House.new()
	add_child(house)
	c.global_position = House.ORIGIN + Vector3(0.8, 4.9, 2.35)
	c.look_at(House.ORIGIN + Vector3(3.8, 5.4, 1.55))
	await _frames(2)
	if house.look and house.look.has_method("warm"): await house.look.warm(c)
	await _shaders_ready()
	c.global_position = House.ORIGIN + Vector3(4.8, 4.9, -1.75)
	c.look_at(house.scarf.global_position)
	await _frames(2)
	remove_child(house)
	house.queue_free()

func _warm_sub(c: Camera3D) -> void:
	# Двір підстанції: калюжа, дуги, пара й дим, а тоді ліхтарі під струмом.
	if not world.geo.has("sub"): return
	var at: Vector3 = world.PLACE["sub"]
	var fx := preload("res://moments/power_fx.gd").new()
	add_child(fx)
	var low := at + Vector3(0.6, 0.1, -0.3)
	c.global_position = at + Vector3(1.0, 1.6, 3.6)
	c.look_at(low)
	fx.field(low, 4.4)
	fx.shock(low)
	fx.sparks(low + Vector3.UP * 0.4)
	fx.burn(low)
	world.lamps.set_power(true, Vector3.INF, 0.0)
	await _frames(2)
	await _shaders_ready()
	await _frames(2)
	c.look_at(at + Vector3(-16, 3, 18))
	await _frames(3)
	world.lamps.restore()
	remove_child(fx)
	fx.queue_free()

func _warm_cellar(c: Camera3D) -> void:
	# Щілини в дверях погреба, бинт, три речі й іскри: усе, що вперше з'являється посеред подій.
	var m = moments[5]
	if not is_instance_valid(m._leaf) or not m.knocks: return
	var at: Vector3 = m.knocks.latch.global_position
	var show_ := Node3D.new()
	add_child(show_)
	var view := preload("res://moments/cellar_view.gd").new()
	show_.add_child(view)
	view.setup(m._leaf, at)
	view.knock("alive")
	var i := 0
	for sh in ["bandage", "bandage_strip", "storm_spark"]:
		var q := MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/%s.gdshader" % sh)
		q.material_override = mat
		show_.add_child(q)
		q.scale = Vector3.ONE * 0.3
		q.global_position = at + Vector3(0.7, 0.2, 0.4 * (i - 1))
		q.rotation.y = PI * 0.5
		i += 1
	if ResourceLoader.exists("res://world/geo/gifts.glb"):
		var gifts: Node3D = load("res://world/geo/gifts.glb").instantiate()
		Mats.apply(gifts)
		show_.add_child(gifts)
		gifts.global_position = at + Vector3(0.7, -0.6, 0)
	c.global_position = at + Vector3(2.3, 0.3, 0)
	c.look_at(at)
	await _frames(1)
	await _shaders_ready()
	await _frames(2)
	remove_child(show_)
	show_.queue_free()

func _warm_hands() -> void:
	var cam := player.cam
	cam.current = true
	player.set_torch(true, true)
	var ahead := cam.global_position - cam.global_basis.z * 3.0
	for w in ["rifle", "shotgun", "pistol", "device", "lid", "none"]:
		_load_step("Готую руки й зброю", 0.75)
		if player.vm: player.vm.equip(w, true)
		if player.vm and player.WEAPONS.has(w):
			player.vm.fire()
			Fx.muzzle(cam.global_transform.translated_local(Vector3(0, 0, -2)), w, w != "pistol")
			Fx.casing(cam.global_transform.translated_local(Vector3(0, 0, -1)), w)
		await _frames(2)
	_load_step("Готую Невпадь", 0.88)
	player.set_torch(false, true)
	if player.vm: player.vm.set_drop(true, 0.0)
	world.env.freeze_drops(cam.global_position, 9.0)
	Fx.blood(ahead, Vector3.UP, true)
	Fx.splash(ahead)
	moments[2].warm(ahead)
	for s in ["concrete", "metal", "wood", "mud"]: Fx.impact(ahead, Vector3.UP, s)
	await _frames(4)
	world.env.freeze_drops(cam.global_position, 0.0)
	if player.vm: player.vm.set_drop(false, 0.0)

# ---------- стани ----------
func fade(to: float, secs: float) -> void:
	if _fade_tw and _fade_tw.is_valid(): _fade_tw.kill()
	_fade_tw = create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_fade_tw.tween_property(_fade, "color:a", to, secs)
	await _fade_tw.finished

func _drop_fade(a := 0.0) -> void:
	# Старе затемнення не має прокинутися вже в іншій сцені: разом із ним зникає й усе, що на нього чекало.
	if _fade_tw and _fade_tw.is_valid(): _fade_tw.kill()
	_fade.color.a = a

func _reset_choices(restore_args := false) -> void:
	House.state = {}
	Game.gift = Cfg.gift_arg() if restore_args else ""
	Game.scarf = Cfg.scarf_arg() if restore_args else ""
	moments[4].taper_dead = false
	Game.set("guest_owed", restore_args and _launching and Cfg.args.has("guest"))
	Game.set("guest", "")
	if restore_args and _launching and Cfg.args.has("heard"):
		for id in str(Cfg.args["heard"]).split(",", false):
			if Voice.has(id) and id not in Game.heard: Game.heard.append(id)

func open_title() -> void:
	_reset_choices()
	Game.power = false
	Game.stamped = false
	Game.night = false
	_drop_fade()
	_stop_cut()
	_clean()
	in_menu = true
	Game.playing = false
	player.restore()
	player.quiet()
	player.control = false
	player.inside = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if world.env: world.env.inside(false)
	if hud and hud.has_method("reset"): hud.reset()
	moments[0].prepare()
	if hud: hud.visible = false
	if menu: menu.open("title")
	cut = load("res://story/title.gd").new()
	add_child(cut)
	Sfx.music("mus_title", -6.0, 2.0)

func start_game() -> void:
	_reset_choices()
	Game.power = false
	Game.stamped = false
	moments[1].new_run(false)
	in_menu = false
	if menu: menu.close()
	await fade(1.0, 0.6)
	_stop_cut()
	_clean()
	mail.reset(0)
	Game.moment = 0
	moments[0].prepare()
	player.restore()
	_start_loadout(moments[0])
	player.teleport(moments[0].spawn_xf())
	cut = load("res://story/intro.gd").new()
	add_child(cut)
	cut.finished.connect(func():
		_stop_cut()
		_begin_play(0, false)
		fade(0.0, 0.5))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	fade(0.0, 1.2)
	cut.play()

func _stop_cut() -> void:
	if cut and is_instance_valid(cut): cut.queue_free()
	cut = null
	if hud: hud.letterbox(false)

func _clean() -> void:
	# Старе освітлення має повернути матеріали шибок до створення нового дому.
	if is_instance_valid(house) and house.look: house.look.clear()
	house = null
	mail.clear_transient()
	get_tree().paused = false
	Voice.stop_all()
	Sfx.stop_all()
	Fx.clear()
	for m in moments: m.reset()
	for c in temp.get_children(): c.queue_free()
	_events = null
	_school_lock = null
	_retry_road = -1
	_retry_house = false
	Game.solved_lullaby = false
	_road_said.clear()
	_road_t = 0.0
	_road_busy = false
	_fire_silence = 0.0
	_radio_heard = false
	if world.env: world.env.snow_cover = -1.0	# сніг із кінцевої сценки лишається в ній
	Game.objective_text = ""
	_dead_t = -1.0

func _start_loadout(m: Moment) -> void:
	var kit := m.loadout()
	if Game.night and not kit.has("torch"): kit["torch"] = true
	player.set_loadout(kit)

func jump(n: int, silent := false) -> void:
	# Миттєвий стрибок: усе вже в пам'яті, лише розставляємо.
	if not ready_: return
	var t0 := Time.get_ticks_usec()
	n = clampi(n, 0, moments.size() - 1)
	in_menu = false
	if menu: menu.close()
	_drop_fade(1.0)
	_stop_cut()
	_clean()
	if not _retrying:
		_reset_choices(true)
		Game.power = _launching and Cfg.args.has("power")
		mail.reset(n)
		if _launching: Game.stamped = Cfg.args.has("stamped")
		elif n != 5: Game.stamped = false
	if n == 0 and not _retrying: moments[1].new_run(true)
	player.restore()
	var m: Moment = moments[n]
	m.prepare()
	if n > 0: _place_house()
	player.teleport(m.spawn_xf())
	_start_loadout(m)
	player.lids += mail.extra("lids")
	player.bandages += mail.extra("bandages")
	if player.have.get("rifle", false): player.res["rifle"] += mail.extra("rifle")
	if hud and hud.has_method("reset"): hud.reset()
	_begin_play(n, true, silent)
	fade(0.0, 0.25)
	_jump_ms = int((Time.get_ticks_usec() - t0) / 1000.0)
	print("стрибок ", n, ": ", _jump_ms, " мс")

func _retry() -> void:
	# Спроба після смерті. Розгадана в школі загадка лишається розгаданою, якщо школа вже позаду.
	# Загинув дорогою після завершеного моменту — пройдений бій не повторюється, далі йде наступний.
	var to := maxi(_retry_to, Game.moment)
	var solved: bool = Game.solved_lullaby and to > 4
	_retrying = true
	if _retry_house: _revive_at_house()
	elif _retry_road >= 0: _return_to_road(_retry_road)
	else: jump(to, true)
	_retrying = false
	player.set_meta("trigger", true)     # клацання, що повернуло до життя, — ще не постріл
	Game.solved_lullaby = solved

func _return_to_road(n: int, pos := Vector3.INF) -> void:
	if not _retrying: _reset_choices(true)
	var keep := _retrying and n == 2
	var looted: bool = keep and not _events.sub.loot.enabled
	var said := _road_said.duplicate() if keep else {}
	in_menu = false
	if menu: menu.close()
	_stop_cut()
	_clean()
	player.restore()
	if keep: player.equip(player.current, true)
	else:
		_start_loadout(moments[n + 1])
		_top_up(moments[n + 1].loadout())
	Game.moment = n
	if n == 1: moments[1].prepare()     # телефон належить площі
	moments[n].state = "done"
	if n == 3: moments[3]._key_taken = true
	if n == 2: moments[2].found = true
	_lock_school()
	if pos == Vector3.INF:
		pos = [Vector3(0, 0, 82), Vector3(-20, 0, 12), Vector3(28, 0, -4), Vector3(-8.7, 0, -19.5)][n]
	player.teleport(Moment.at(pos, moments[n + 1].spawn_xf().origin))
	advance(n)
	_road_said.merge(said)
	if looted: _events.sub.loot.enabled = false
	if n == 2 and _events.sub.distance(pos) < 12:
		player.teleport(Moment.at(_events.sub.outside, _events.sub.wire))
		_events._shots = true
	elif n == 3 and _events.post and _events.post.near(pos):
		_events._called = true
		_road_said["3"] = true
		player.teleport(Moment.at(_events.post.outside, _events.post.front))
	player.control = true
	player.cam.current = true
	Game.playing = true
	_amb = ""
	if world.env: world.env.set_mood("day", 0)
	if not Cfg.args.has("drive"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hud:
		hud.visible = true
		hud.reset()
	Game.objective(["Перейди площу Торфовиків", "Зійди на болото, ліворуч від розвилки", "Повернись до розвилки. Автобаза — на сході", "Іди до музичної школи"][n])
	if n == 3 and _events.post: _events.post.tick(player.global_position, true)
	Game.moment_changed.emit(n)
	_drop_fade(1.0)
	fade(0, 0.25)

func _begin_play(n: int, jumped: bool, silent := false) -> void:
	Game.playing = true
	player.control = true
	player.cam.current = true
	if hud:
		hud.visible = true
		hud.letterbox(false)
	if not Cfg.args.has("drive"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.music("", -60.0, 1.5)
	_amb = ""
	if world.env and n < 5: world.env.set_mood({2: "swamp", 4: "school"}.get(n, "day"), 0.0 if jumped else 2.0)
	if hud and n > 0 and not silent: hud.banner(Game.MOMENT_NAMES[n], "")
	moments[n].begin(jumped)
	if n < 4: _lock_school()

func _lock_school() -> void:
	var door := StaticBody3D.new()
	door.name = "SchoolDoor"
	door.set_meta("surface", "wood")
	temp.add_child(door)
	door.global_position = Vector3(-38, 1.36, -53.94)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.76, 2.5, 0.12)
	cs.shape = box
	door.add_child(cs)
	for side in [-1, 1]:
		var leaf := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.87, 2.5, 0.12)
		mesh.material = Mats.get_mat("wood_old")
		leaf.mesh = mesh
		leaf.position.x = side * 0.44
		door.add_child(leaf)
	_school_lock = Interactable.make(door, door.global_position + Vector3.BACK * 0.09,
		"Замкнено. Ключ у металістів", _unlock_school, false, 2.8, 0.45)

func _unlock_school() -> void:
	if moments[3].state != "done":
		Sfx.ui("metal_groan", -12.0)
		return
	Sfx.at("door_open", _school_lock.global_position)
	_school_lock.enabled = false
	_school_lock.get_parent().queue_free()
	_school_lock = null

func _revive_at_house() -> void:
	# Дорога лишається, якою була: телефон, ящики й мертві вже мають свою долю. Вертається тільки листоноша.
	_retry_house = false
	_retry_road = -1
	_dead_t = -1.0
	_road_busy = false
	Voice.stop_all()
	player.restore()
	player.equip(player.current, true)
	player.lids = maxi(2, player.lids)
	for z in get_tree().get_nodes_in_group("npc"):
		if not z is Zabroda or z.state in ["dead", "lifted"] or z in house.neighbours: continue
		if z.state in ["chase", "seek", "attack"] or z.global_position.distance_to(House.PORCH) < 9.0:
			z.state = "wander"
			z.target = z.home
			z._t = 0.0
			z._windup = 0.0
			if z.global_position.distance_to(House.PORCH) < 14.0 and z.home.distance_to(House.PORCH) > 5.0: z.global_position = z.home
	house.recover()
	player.teleport(Moment.at(House.PORCH, House.ORIGIN))
	player.control = true
	player.cam.current = true
	Game.playing = true
	if hud:
		hud.visible = true
		hud.reset()
	Game.objective(Game.objective_text)
	_drop_fade(1.0)
	fade(0, 0.25)

func _place_house() -> void:
	if is_instance_valid(house) or not world.geo.has("house"): return
	house = House.new()
	temp.add_child(house)

func _prepare_depot() -> void:
	moments[3].prepare()
	for action in moments[3]._key.get_children():
		if action is Interactable: action.enabled = moments[3].state == "active"

func advance(n: int) -> void:
	# Момент завершено: готуємо наступний і показуємо, куди йти.
	if n + 1 < moments.size():
		moments[n + 1].prepare()
	if n == 3 and _school_lock: _school_lock.prompt = "відімкнути школу"
	_place_house()
	if n in [1, 2, 3]:
		_events = preload("res://moments/road.gd").new()
		temp.add_child(_events)
		_events.setup(n)
	if n == 0:
		for a in moments[1].attics:
			if a.gap(player.global_position) < 0.5: a.sleep()

func finale() -> void:
	# Кінцева сценка, титри, головне меню.
	if player.dead: return
	player.stop_slow(true)
	player.quiet()
	Game.playing = false
	player.control = false
	await fade(1.0, 1.2)
	cut = load("res://story/outro.gd").new()
	add_child(cut)
	cut.finished.connect(_credits)
	if hud: hud.visible = true
	fade(0.0, 1.5)
	cut.play()

func _credits() -> void:
	await fade(1.0, 1.5)
	_stop_cut()
	if hud: hud.visible = false
	if ResourceLoader.exists("res://ui/credits.gd"):
		var c: Node = load("res://ui/credits.gd").new()
		add_child(c)
		_drop_fade()
		cut = c
		c.finished.connect(func():
			if cut != c: return
			if not Cfg.finished:
				Cfg.finished = true
				Cfg.save()
				if menu: menu.night_unlocked = true
			open_title())
		c.play()
	else: open_title()

func _notification(what: int) -> void:
	# Гравець перемкнувся на інше вікно: гра чекає, миша вільна.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not Cfg.args.has("drive") and is_inside_tree() and not get_tree().paused: pause()

func pause() -> void:
	if in_menu or not ready_ or menu == null: return
	if cut is Cutscene: cut.skip_input(cut._skip_key, false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.open("pause")

func resume() -> void:
	get_tree().paused = false
	if menu: menu.close()
	if not Cfg.args.has("drive"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func quit() -> void:
	Cfg.save()
	get_tree().quit()

func _on_died(cause: String) -> void:
	if _dead_t >= 0.0: return
	_dead_t = 0.0
	var m: Moment = moments[Game.moment]
	_retry_to = Game.moment
	if m.state == "done" and is_instance_valid(_events):
		if _events.post and _events.post.near(player.global_position): _retry_road = 3
		if _events.sub and _events.sub.distance(player.global_position) < 10: _retry_road = 2
		if is_instance_valid(house) and House.near(player.global_position):
			_retry_house = true
			_retry_road = Game.moment
	if m.state == "done" and Game.moment + 1 < moments.size(): _retry_to += 1
	if hud: hud.death(m.death_text(cause) if _retry_to == Game.moment else _road_death(m, cause))
	var l := Voice.pick("death")
	var my := m.run_id
	await get_tree().create_timer(0.9, false, false, true).timeout
	if m.run_id == my and _dead_t >= 0.0 and l != "" and not in_menu: Voice.say(l)

func _road_death(m: Moment, cause: String) -> String:
	if _retry_house:
		if cause == "attic": return "Горище вдихнуло. Дивись на порох"
		if cause == "claw": return "Сусіди почули гуркіт. Слухай сходи"
		return "У квартирі тісно. Є ще вікно"
	if _retry_road == 3: return "Горище забрало без черги" if cause == "attic" else "Черга не любить, коли лізуть"
	if _retry_road == 2:
		if cause == "shock": return "Не бери дріт руками" if _events.sub.distance(player.global_position) <= 1 else "Крок завеликий"
		return "Заброда перестрів у дворі"
	var t: String = {"claw": "Заброда перестрів на дорозі", "attic": "Горище перетяло дорогу", "fall": "Розбився при падінні",
		"radiation": "Радіація наздогнала в дорозі"}.get(cause, m.death_text(cause))
	return "%s. Далі — «%s»" % [t, Game.MOMENT_NAMES[_retry_to]]

func _input(ev: InputEvent) -> void:
	if not ready_: return
	if ev is InputEventKey and not ev.echo:
		var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		if cut is Cutscene and not in_menu and not get_tree().paused and k in [KEY_SPACE, KEY_ENTER, KEY_E]:
			cut.skip_input(k, ev.pressed)
			return
		if not ev.pressed: return
		if k >= KEY_F1 and k <= KEY_F5:
			jump(k - KEY_F1 + 1)
			get_viewport().set_input_as_handled()
		elif k == KEY_F6:
			jump(0)
			get_viewport().set_input_as_handled()
		elif k == KEY_F7:
			if hud: hud.next_view()
			get_viewport().set_input_as_handled()
		elif k == KEY_ESCAPE and not get_tree().paused and not in_menu:
			if menu == null:
				quit()
				return
			pause()
			get_viewport().set_input_as_handled()
		elif get_tree().paused: return
	if _dead_t >= 2.2 and (ev is InputEventMouseButton or ev is InputEventKey) and ev.is_pressed() and not ev.is_echo() and not get_tree().paused:
		_retry()

func _process(d: float) -> void:
	if not ready_: return
	if hud and hud.has_method("show_fps"): hud.show_fps(Cfg.show_fps)
	if in_menu or get_tree().paused: return
	if _dead_t >= 0.0:
		_dead_t += d / maxf(Engine.time_scale, 0.05)
		return
	if not Game.playing: return
	# підхід до наступного моменту
	var n := Game.moment
	if Game.night and n <= 1: _night_lines(moments[n], d)
	if n < 3 and moments[3].state == "off" and player.global_position.x > 22.0 and absf(player.global_position.z - 5.0) < 50.0:
		_prepare_depot()
	if moments[1].state in ["ready", "active"]:
		for a in moments[1].attics:
			if not a.visible and a.gap(player.global_position) > 2.0: a.wake()
	# Двір підстанції не зникає, доки гравець біля нього. Стрілянина з металістами починає бій одразу.
	var before_depot: bool = n == 2 and not (is_instance_valid(moments[3].squad) and moments[3].squad.alerted) and (player.global_position.x < 37.0
		or is_instance_valid(_events) and _events.sub and _events.sub.distance(player.global_position) < 14.0)
	if not player.dead and not before_depot and not (n == 3 and _school_lock != null) and n + 1 < moments.size() and moments[n].state == "done" and moments[n + 1].state == "ready" and moments[n + 1].region_has(player.global_position):
		_begin_next(n + 1)
	if hud:
		var g: Vector3 = moments[n].goal() if moments[n].state == "active" else (moments[n + 1].spawn_xf().origin if n + 1 < moments.size() else Vector3.INF)
		if is_instance_valid(_events) and _events.post and _events.post.guiding: g = _events.post.front
		if g != Vector3.INF:
			var to := g - player.global_position
			hud.compass(player.yaw, atan2(-to.x, -to.z), to.length())
		else: hud.compass(0.0, 0.0, -1.0)     # веде лише Шептун
	_road(d)
	_ambience(d)

var _fire_silence := 0.0
var _radio_heard := false

func _heard_radio(who: String, line: String, _secs: float, _dist: float) -> void:
	if Game.night and Game.moment == 1 and who == "Орися" and line != "" and Voice.has("m1_radio_01"):
		if line == Voice.lines["m1_radio_01"]["text"]: _radio_heard = true

func _night_lines(m: Moment, d: float) -> void:
	if m.state != "active": return
	if m.index == 1:
		if m.time >= 12.0 and not m._cued.has("n_radio"):
			if _radio_heard and m._line.is_empty() and Voice._speaking.is_empty(): m.cue("n_radio", true)
			m._cued["n_radio"] = true
		return
	if m.time >= 5.0 and not m._cued.has("n_start"): m.cue("n_start")
	if not Voice.has("n_fire") or m._cued.has("n_fire"): return
	var camp = moments[0]
	if player.global_position.distance_to(camp.fire_pos) < 6.0: m._cued["near_fire"] = true
	if not m._cued.has("near_fire"): return
	# Паузи між репліками біля вогню тривають до пів секунди.
	_fire_silence = _fire_silence + d if Voice._speaking.is_empty() else 0.0
	if _fire_silence < 0.65: return
	m._cued["n_fire"] = true
	var duration := Voice.say("n_fire", camp.men["Бублик"])
	camp._quiet = maxf(camp._quiet, duration + 0.4)

# Довгі переходи між моментами: рація говорить, болотна зелень лишається на болоті.
var _road_t := 0.0
var _road_said := {}
var _road_busy := false
func _road(d: float) -> void:
	var n := Game.moment
	if is_instance_valid(house) and n > 0 and not player.dead: house.tick(n, player.global_position, moments[1].phone if is_instance_valid(moments[1].phone) else null)
	if moments[n].state != "done" or player.dead:
		_road_t = 0.0
		return
	_road_t += d
	if is_instance_valid(_events): _events.tick(n, player.global_position)
	var x := player.global_position.x
	if n == 2:
		if x > -50.0 and world.env and world.env.base_mood == "swamp": world.env.set_mood("day", 8.0)
		if x > -24.0 and x < 11.0: _talk(n, "2b", ["road_2_05", "road_2_06", "road_2_07"])
		elif _road_t > 2.0 and x > -68.0 and x < -24.0: _talk(n, "2a", ["road_2_01", "road_2_02", "road_2_03", "road_2_04"])
	elif n == 3 and is_instance_valid(_events) and not _events.talking():
		if _events.post and _events.post.guiding and Voice.has("post_r1"):
			_talk(n, "3", ["post_r1", "post_r2", "post_r3", "post_r4"])
		elif _road_t > 6.0 and x < 34.0 and (not _events.post or not Voice.has("post_r1")):
			_talk(n, "3", ["road_3_01", "road_3_02"])

func _talk(n: int, key: String, ids: Array) -> void:
	if _road_busy or _road_said.has(key) or not Voice.has(ids[0]) or Voice.is_speaking("Сорока") or Voice.is_speaking("Орися") or Voice.is_speaking("Компот"): return
	_road_said[key] = true
	var m: Moment = moments[n]
	var my := m.run_id
	_road_busy = true
	for id in ids:
		if not Voice.has(id): continue
		if Voice.lines[id]["fx"] == "radio": m.radio(id)
		else: Voice.say(id)
		await get_tree().create_timer(Voice.length(id) + 0.4, false, false, true).timeout
		if my != m.run_id: return     # стрибок уже скинув прапорець
		if Game.moment != n or player.dead: break
	_road_busy = false

func _begin_next(n: int) -> void:
	if n == 2 and is_instance_valid(moments[1].phone): moments[1].phone.leave()
	if is_instance_valid(_events):
		_events.queue_free()
		_events = null
	if world.env and n < 5: world.env.set_mood({2: "swamp", 4: "school"}.get(n, "day"), 3.0)
	if hud: hud.banner(Game.MOMENT_NAMES[n], "")
	_top_up(moments[n].loadout())
	moments[n].begin(false)
	if n == 3: _prepare_depot()

func _top_up(d: Dictionary) -> void:
	# Хто дійшов живим, не має бути біднішим за того, хто загинув і почав момент спочатку.
	for k in player.have:
		if not d.has(k): continue
		player.have[k] = true
		if not player.WEAPONS.has(k): continue
		if player.current == k and player._reloading: player._interrupt_reload()
		player.mag[k] = player.WEAPONS[k]["max"]
		player.res[k] = maxi(player.res[k], d[k] + mail.extra(k))
	player.bandages = maxi(player.bandages, d.get("bandages", 0) + mail.extra("bandages"))
	player.iodine = maxi(player.iodine, d.get("iodine", 0))
	player.lids = maxi(player.lids, d.get("lids", 0) + mail.extra("lids"))

func in_school(p: Vector3) -> bool:
	return p.x > -51.2 and p.x < -24.8 and p.z > -70.2 and p.z < -53.8

func in_cellar(p: Vector3) -> bool:
	return p.y < -0.8 and absf(p.x - 62.0) < 7.0 and absf(p.z + 78.0) < 7.0

func in_pump(p: Vector3) -> bool:
	return absf(p.x - 62.0) < 3.4 and absf(p.z + 78.0) < 2.9

func _ambience(d: float) -> void:
	var p := player.global_position
	var z := "town"
	if in_school(p): z = "school"
	elif world.geo.has("house") and House.inside(p): z = "post"
	elif world.geo.has("post") and absf(p.x + 3) < 7 and absf(p.z + 27) < 4.5 and p.y < 3.7: z = "post"
	elif in_cellar(p) or in_pump(p): z = "shelter"
	elif p.x < -45 and p.z > -10: z = "swamp"
	elif p.z < -50 or p.z > 72: z = "forest"
	var storming: bool = moments[5].state == "active"
	if storming and z not in ["shelter", "school", "post"]: z = "storm"
	if z != _amb:
		_amb = z
		player.inside = z in ["school", "shelter", "post"]
		if world.env: world.env.inside(player.inside)
		match z:
			"town": Sfx.ambience({"amb_town": -2.5, "amb_wind": -6.5, "amb_rain": -14.0})
			"forest": Sfx.ambience({"amb_forest": -1.5, "amb_wind": -7.5, "amb_rain": -14.0})
			"swamp": Sfx.ambience({"amb_swamp": -1.0, "amb_wind": -10.0, "amb_rain": -14.0})
			"school": Sfx.ambience({"amb_school": -4.0, "amb_wind": -20.0}, 0.8)
			"post": Sfx.ambience({"amb_school": -11.0, "amb_wind": -23.0}, 0.8)
			"shelter": Sfx.ambience({"amb_shelter": -4.0, "amb_wind": -12.0} if storming else {"amb_shelter": -4.0}, 0.8)
			"storm": Sfx.ambience({"amb_wind": 0.0, "amb_rain": -10.0}, 1.0)
		Sfx.room(0.32 if z == "school" else (0.2 if z == "shelter" else 0.04), 3200.0 if player.inside else 20000.0)
	# поодинокі далекі звуки
	_far_t -= d
	if _far_t <= 0.0 and not storming:
		_far_t = randf_range(7.0, 19.0)
		var pool := ["far_dog", "far_metal", "far_crow", "far_branch", "far_shot", "far_train"]
		if z in ["school", "post"]: pool = ["drip", "drip", "metal_groan", "far_metal"]
		elif z == "swamp": pool = ["far_crow", "far_branch", "drip", "far_dog"]
		elif z == "shelter": pool = ["drip"]
		var a := randf() * TAU
		Sfx.at(pool.pick_random(), p + Vector3(cos(a) * 28.0, 5.0, sin(a) * 28.0), -2.0, 1.0, 90.0)
