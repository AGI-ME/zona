class_name Credits extends CanvasLayer
# Титри в кінці: play() -> сигнал finished. Пропустити: тримати Esc/Пробіл/Enter/мишу пів секунди.
signal finished
const St := preload("res://ui/style.gd")
const Authors := preload("res://ui/authors.gd")
const SPEED := 62.0
var _root: Control
var _box: VBoxContainer
var _on := false
var _y := 0.0
var _hold := 0.0
var _skip: Label
var _end := false

func _init() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_root = Control.new()
	add_child(_root)
	St.full(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.022, 0.024, 0.024)
	_root.add_child(bg)
	St.full(bg)
	_box = VBoxContainer.new()
	_root.add_child(_box)
	_box.anchor_left = 0.5; _box.anchor_right = 0.5
	_box.offset_left = -620; _box.offset_right = 620
	_box.add_theme_constant_override("separation", 8)
	_skip = St.label("Тримай Esc, щоб пропустити", St.sans(0), 23, Color(0.8, 0.78, 0.7, 0.0))
	_root.add_child(_skip)
	_skip.anchor_left = 1.0; _skip.anchor_right = 1.0; _skip.anchor_top = 1.0; _skip.anchor_bottom = 1.0
	_skip.offset_left = -480; _skip.offset_right = -48; _skip.offset_top = -72; _skip.offset_bottom = -40
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.visible = false

func _l(t: String, f: Font, fs: int, c: Color, gap := 0) -> Label:
	if gap > 0:
		var g := Control.new()
		g.custom_minimum_size.y = gap
		_box.add_child(g)
	var l := St.label(t, f, fs, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l

func _pair(a: String, b: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	_box.add_child(h)
	var x := St.label(a, St.typed(false), 28, Color(0.78, 0.75, 0.66))
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	x.size_flags_stretch_ratio = 1.0
	x.custom_minimum_size.x = 600
	h.add_child(x)
	var y := St.label(b, St.typed(), 28, St.PALE)
	y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	y.custom_minimum_size.x = 600
	h.add_child(y)

func play() -> void:
	var gold := Color(0.80, 0.70, 0.50)
	for c in _box.get_children(): c.queue_free()
	_l("ЧОРНОТРОП", St.title(14), 150, St.PALE).material = St.ink()
	_l("Лист доставлено.", St.typed(), 34, gold, 6)
	_l("ХТО ТУТ БУВ", St.title(6), 40, gold, 150)
	for r in [["Листоноша", "Данило Сорока"], ["Учителька музики", "Орися Вербицька"], ["Біля вогнища", "Бублик, Протяг, Мовчун"], ["Бригадир металістів", "Кардан"], ["Бригада", "Компот, Шплінт, Штангель, Борщ"], ["Рояль", "Тапер"]]:
		_pair(r[0], r[1])
	var s: Dictionary = Game.stats
	_l("ДОРОГА", St.title(6), 40, gold, 110)
	_pair("Кинуто кришок", str(s.get("lids", 0)))
	_pair("Пострілів", str(s.get("shots", 0)))
	_pair("З них влучних", str(s.get("hits", 0)))
	_pair("Листів у торбі", str(Game.mail.have.size()))
	_pair("Листівок вручено", "%d з 5" % Game.mail.given.size())
	_pair("Лист погашено", "так" if Game.get("stamped") == true else "ні")
	_pair("Струм подано", "так" if Game.get("power") == true else "ні")
	var fate := "лишився край дороги"
	if Game.get("guest_owed") == true:
		if Game.get("guest") == "in": fate = "дійшов до погреба"
		elif Game.get("guest") == "out": fate = "лишився за дверима"
	_pair("Рашпіль", fate)
	var gifts := {"boots": "повстяки Бублика", "flask": "термос Протяга", "coat": "куфайка Мовчуна"}
	_pair("Річ у дорогу", gifts.get(Game.get("gift"), "жодної"))
	match Game.scarf:
		"have": _pair("Шарф", "доніс Орисі")
		"given": _pair("Шарф", "лишився в школі")
	if Game.night: _l("Дійшов поночі", St.typed(), 32, gold, 24)
	if Game.mail.given.size() == 5:
		_l("Торба порожня. Вперше за тридцять років.", St.typed(), 32, gold, 32)
	var d: Dictionary = Authors.read()
	_l("ЧУЖІ РУКИ, ЯКИМ ДЯКУЄМО", St.title(6), 40, gold, 110)
	# Хто просить згадки — окремим рядком із посиланням. Хто віддав без умов — усі разом, поіменно.
	var free := {}
	for e in d["by"]:
		if e["lic"].begins_with("CC0"):
			free[e["who"]] = true
			continue
		_l("%s — %s" % [e["who"], e["what"]], St.typed(), 27, St.PALE, 10)
		_l("%s, %s" % [e["lic"], e["url"].trim_prefix("https://")], St.sans(0), 22, Color(0.62, 0.61, 0.56))
	if not free.is_empty():
		_l("Віддали без умов, CC0", St.typed(), 27, St.PALE, 40)
		_l(", ".join(free.keys()), St.sans(0), 22, Color(0.62, 0.61, 0.56))
	if not d["cc0"].is_empty():
		_l("Текстури, небо й речі: Poly Haven, CC0", St.typed(), 27, St.PALE, 40)
		_l(", ".join(d["cc0"]), St.sans(0), 22, Color(0.62, 0.61, 0.56))
	for o in d["other"]: _l(o, St.sans(0), 22, Color(0.62, 0.61, 0.56))
	_l("Рушій Godot Engine (MIT), моделі зроблено в Blender", St.sans(0), 24, Color(0.72, 0.70, 0.64), 30)
	_l("Глухої Вільхи нема на жодній карті.", St.typed(), 32, St.PALE, 170)
	_l("Але якщо маєш кому написати — напиши.", St.typed(), 32, gold)
	_y = 0.0
	_end = false
	_hold = 0.0
	_root.visible = true
	_root.modulate.a = 1.0
	_box.modulate.a = 0.0
	_box.size.y = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_box, "modulate:a", 1.0, 1.6)
	_on = true
	Sfx.music("mus_end", -6.0, 2.0)
	_place()

func _place() -> void:
	var h := _root.size.y
	# Назва стоїть посередині перші секунди, тоді все рушає вгору.
	_box.offset_top = h * 0.36 - _y

func _process(delta: float) -> void:
	if not _on: return
	var d := minf(delta / maxf(Engine.time_scale, 0.05), 0.1)
	_t += d
	var last: Control = _box.get_child(_box.get_child_count() - 1)
	# Темп такий, щоб останні рядки надійшли приблизно за 50 секунд. Розмір самої коробки тут бреше: вона не стискається назад.
	if _t > 3.2 and not _end: _y += clampf(last.position.y / 46.0, SPEED, 190.0) * smoothstep(3.2, 5.0, _t) * d
	_place()
	# Останній рядок зупиняється посеред екрана, стоїть і гасне.
	if not _end and _t > 5.0 and last.global_position.y < _root.size.y * 0.52: _finish(3.4)
	var held := Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if held and _t > 0.5:
		_hold += d
		_skip.modulate.a = 1.0
		_skip.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7, 0.9))
		if _hold > 0.55 and not _end: _finish(0.0)
	else:
		_hold = 0.0
		_skip.modulate.a = move_toward(_skip.modulate.a, 0.0, d * 0.6)

var _t := 0.0

func _finish(wait: float) -> void:
	_end = true
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(wait + 0.01)
	tw.tween_property(_box, "modulate:a", 0.0, 1.2)
	tw.tween_callback(func() -> void:
		_on = false
		finished.emit())

func _input(ev: InputEvent) -> void:
	# Доки йдуть титри, Esc не має відкривати перерву.
	if _on and ev is InputEventKey and ev.keycode == KEY_ESCAPE: get_viewport().set_input_as_handled()
