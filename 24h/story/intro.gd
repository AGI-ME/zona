extends Cutscene
# Початкова сценка: силует у світанковому тумані, чоботи на мокрій дорозі, торба, лист у руках,
# обличчя під голос із рації, вхід у селище, назва.
const SPEED := 1.3
var grip := [-95.0, 38.0, 0.066, 0.021, -0.008]   # хват листа: поворот кисті в площині паперу й нахил зап'ястя донизу (градуси), де щіпка від середини нижнього краю й наскільки позаду паперу (м)
var _man: Node3D
var _walk := 0.0
var _title: CanvasLayer
var _step_t := 0.3
var _step_snd := "step_asphalt"
var _pov := false
var _fill: OmniLight3D

func _setup() -> void:
	if Game.env: Game.env.set_mood("dawn", 0.0)
	Sfx.ambience({"amb_wind": -9.0, "amb_forest": -9.0, "amb_rain": -20.0}, 1.0)
	Sfx.music("mus_title", -12.0, 2.0)
	_man = Spawn.human("postman")
	add_child(_man)
	subject = _man
	_place(109.6, SPEED)

func _cleanup() -> void:
	_pov_off()

func _place(z: float, walk: float) -> void:
	_man.global_position = Vector3(0.3, Game.world.ground(0.3, z), z)
	_walk = walk
	_man.move(Vector3(0, 0, -walk), false, false)

func _process(d: float) -> void:
	if _man and is_instance_valid(_man) and _walk > 0.0:
		_man.global_position.z -= _walk * d
		_man.move(Vector3(0, 0, -_walk), false, false)
		_man.global_position.y = Game.world.ground(_man.global_position.x, _man.global_position.z)
		_step_t -= d
		if _step_t <= 0.0:
			_step_t = 0.52
			Sfx.at(_step_snd, _man.global_position, -5.0, randf_range(0.94, 1.04), 40.0)
	super._process(d)

func _pov_on() -> bool:
	# Погляд листоноші: власні руки гравця тримають лист.
	var p = Game.player
	if p == null or p.get("vm") == null or not p.vm.has_method("use_item") or p.get("cam") == null: return false
	_pov = true
	_man.visible = false
	p.visible = true
	p.vm.visible = true
	p.vm.equip("none", true)
	p.pitch = -0.22
	if p.has_method("_update_camera"): p._update_camera(0.0)
	p.cam.current = true
	return true

func _grip_letter(vm: Node) -> void:
	# Лист тримають за нижні кути: пальці позаду паперу, великі зверху на ньому (хват flat_* рук гравця,
	# повернутий у площині листа так, щоб кисті заходили з боків).
	var g = vm.get("_grips")
	var act = vm.get("_act")
	if not (g is Dictionary and act is Dictionary and g.has("flat_L") and g.has("flat_R") and act.has("L") and act.has("R")): return
	var b := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).inverse(), Vector3.ZERO)   # вісь, у якій vm ставить кисть на лист
	for s in ["L", "R"]:
		var k := 1.0 if s == "L" else -1.0
		var turn := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(grip[1])) * Basis(Vector3.BACK, deg_to_rad(grip[0]) * k), Vector3(-grip[2] * k, grip[3], grip[4]))
		g["post_" + s] = {"side": s, "h": b * turn * Transform3D(Basis(), Vector3(-0.022 * k, -0.022, 0.0)) * (g["flat_" + s]["h"] as Transform3D), "q": g["flat_" + s]["q"]}
		for key in act[s]:
			if key[1] is String and key[1] == "letter":
				key[2] = Vector3.ZERO
				key[3] = "post_" + s

func _pov_off() -> void:
	if not _pov: return
	_pov = false
	var p = Game.player
	if p == null or not is_instance_valid(p): return
	p.pitch = 0.0
	if p.has_method("_update_camera"): p._update_camera(0.0)
	var cur = p.get("current")
	if cur is String and cur != "": p.vm.equip(cur, true)
	if is_inside_tree() and not is_queued_for_deletion():
		p.visible = false
		p.vm.visible = false
		cam.current = true
		if _man: _man.visible = true

func _run() -> void:
	var l := ids("intro_")
	while l.size() < 6: l.append("")
	# 1. Силует проти світанку: хтось іде дорогою, за ним сонце в тумані між деревами
	shot([[0.0, Vector3(-4.6, 0.5, 110.6), Vector3(1.2, 1.55, 107.0), 38.0], [6.5, Vector3(-4.3, 0.6, 109.9), Vector3(0.9, 1.7, 102.2), 35.0]])
	await wait(3.0)
	var d := voice(l[0])
	await wait(d * 0.52)
	if not alive(): return
	# 2. Чоботи на мокрому асфальті
	_step_snd = "step_water"
	_place(112.0, SPEED)
	shot([[0.0, Vector3(-1.45, 0.13, 1.1), Vector3(0.05, 0.27, -0.45), 38.0], [6.0, Vector3(-1.2, 0.17, 1.3), Vector3(0.05, 0.29, -0.4), 36.0]], _man)
	await wait(d * 0.48 + 0.45)
	if not alive(): return
	# 3. З-за плеча: дорога в туман, попереду селище
	_step_snd = "step_asphalt"
	_place(113.5, SPEED)
	shot([[0.0, Vector3(-0.8, 1.5, 2.2), Vector3(0.3, 1.25, -8.0), 40.0], [7.0, Vector3(-0.6, 1.56, 1.7), Vector3(0.2, 1.3, -8.0), 38.0]], _man)
	await say(l[1])
	await wait(0.35)
	if not alive(): return
	# 4. Спинився. Торба
	_place(107.0, 0.0)
	_man.pose("idle", 0.0)
	Sfx.ui("cloth", -10.0)
	shot([[0.0, Vector3(-1.75, 1.18, 0.95), Vector3(-0.12, 1.03, 0.0), 36.0], [7.0, Vector3(-1.45, 1.22, 1.1), Vector3(-0.12, 1.02, 0.02), 33.0]], _man)
	await say(l[2])
	await wait(0.3)
	if not alive(): return
	# 5. Лист у руках
	_place(104.0, 0.0)
	_man.pose("idle", 0.0)
	d = voice(l[3])
	var used := 0.0
	if _pov_on():
		await wait(0.35)
		if not alive(): return
		Sfx.ui("paper", -5.0)
		Game.player.vm.use_item("letter")
		_grip_letter(Game.player.vm)
		await wait(3.15)
		if not alive(): return
		_pov_off()
		used = 3.5
	# 6. Обличчя в м'якому світлі; озивається рація
	var h: Vector3 = _man.head_pos()
	_fill = light(h + Vector3(-0.8, 0.25, -1.2), Color(1.0, 0.86, 0.72), 0.6, 3.5)
	shot([[0.0, Vector3(0.98, 1.56, 102.55), h + Vector3(-0.10, -0.05, 0), 30.0], [13.0, Vector3(0.86, 1.59, 102.85), h + Vector3(-0.07, -0.03, 0), 28.0]])
	await wait(maxf(d - used, 0.6) + 0.4)
	if not alive(): return
	Sfx.ui("radio_on", -8.0)
	await wait(0.25)
	_man.look(h + Vector3(1.5, 0.6, -6.0), 0.7)
	d = voice(l[4])
	await wait(d * 0.42)
	if not alive(): return
	# 7. Вхід у селище: постать іде до зупинки й вогнища
	_fill.queue_free()
	_man.look(h + Vector3(0, 0, -10.0), 0.0)
	_place(101.0, SPEED)
	shot([[0.0, Vector3(-1.9, 0.55, 104.4), Vector3(0.8, 1.7, 84.0), 40.0], [17.0, Vector3(-1.3, 1.2, 102.6), Vector3(0.6, 1.9, 82.0), 38.0]])
	await wait(d * 0.58 + 0.3)
	if not alive(): return
	Sfx.ui("radio_off", -8.0)
	await wait(0.4)
	for i in range(5, l.size()):
		if not alive(): return
		await say(l[i])
		await wait(0.3)
	if not alive(): return
	_show_title()
	Sfx.ui("stamp", -2.0)
	await wait(4.0)
	if not alive(): return
	Sfx.music("", -60, 4.0)
	await Game.main.fade(1.0, 0.7)
	Game.main.fade(0.0, 1.2)

func _show_title() -> void:
	_title = CanvasLayer.new()
	_title.layer = 30
	add_child(_title)
	var l := Label.new()
	l.text = "ЧОРНОТРОП"
	if ResourceLoader.exists("res://ui/theme.tres"): l.theme = load("res://ui/theme.tres")
	l.add_theme_font_size_override("font_size", 128)
	l.add_theme_color_override("font_color", Color(0.9, 0.87, 0.78))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_outline_size", 12)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	_title.add_child(l)
	create_tween().tween_property(l, "modulate:a", 1.0, 0.25)
