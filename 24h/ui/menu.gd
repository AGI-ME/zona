class_name Menu extends CanvasLayer
# Головне меню, перерва, моменти, налаштування, керування, автори.
# open("title"|"main"|"pause"|"moments"|"settings"|"controls"|"authors"), close(), is_open().
# Паузу дерева й миш веде main.gd; меню лише каже, що натиснули.
signal start_pressed
signal resume_pressed
signal quit_pressed
signal title_pressed        # «На початок» із перерви; якщо ніхто не слухає — Game.main.open_title()

const St := preload("res://ui/style.gd")
const Item := preload("res://ui/menu_item.gd")
const Row := preload("res://ui/menu_row.gd")
const Stamp := preload("res://ui/stamp_item.gd")
const Authors := preload("res://ui/authors.gd")

const CONTROLS := [
	[["W", "A", "S", "D"], "Іти"],
	[["Shift"], "Бігти"],
	[["Ctrl", "C"], "Присісти, іти тихо"],
	[["Пробіл"], "Перелізти або підскочити"],
	[["Пробіл"], "Тримати — пропуск сценки"],
	[["E"], "Узяти, відчинити, вкинути листа"],
	[["F"], "Ліхтар"],
	[["1", "…", "5"], "Зброя, Шептун, кришка"],
	[["Коліщатко"], "Змінити зброю"],
	[["X"], "Порожні руки"],
	[["Tab"], "Куди йти й що маю"],
	[["Esc"], "Перерва"],
	[["ЛКМ"], "Стріляти, кинути"],
	[["ПКМ"], "Цілитися"],
	[["R"], "Перезарядити"],
	[["G"], "Кинути кришку"],
	[["Q"], "Стиснути Невпадь"],
	[["H"], "Бинт"],
	[["J"], "Йод"],
	[["F1", "…", "F5"], "Одразу до моменту"],
	[["F6"], "До вогнища"],
	[["F7"], "Для запису: сховати написи"],
]

var screen := ""
var night_unlocked := false
var base := "title"         # куди вертає Esc
var _root: Control
var _bg: ColorRect
var _page: Control
var _items: Array[Control] = []
var _hint: Label
var _confirm: Control
var _rows := {}
var _saved_focus := {}
var _apply_t := -1.0
var _save_brightness := false
var _quiet := false
var _scroll: ScrollContainer
var _tw: Tween

func _init() -> void:
	layer = 70	# над затемненням
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_root = Control.new()
	add_child(_root)
	St.full(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)
	St.full(_bg)
	var m := St.shader_mat("menu_bg.gdshader")
	if m: _bg.material = m
	else: _bg.color = Color(0.02, 0.02, 0.02, 0.6)
	_root.visible = false
	get_viewport().gui_focus_changed.connect(_on_focus)

func is_open() -> bool:
	return screen != ""

func open(what: String) -> void:
	if what == "main" or what == "": what = "title"
	if what == "title" or what == "pause":
		base = what
		_saved_focus.clear()
	_show(what)

func close() -> void:
	if screen == "": return
	_flush()
	screen = ""
	_saved_focus.clear()
	_confirm = null
	if _page: _page.queue_free()
	_page = null
	if _tw: _tw.kill()
	_root.visible = false

# ---------- перехід між екранами ----------
func _show(what: String) -> void:
	_flush()
	if screen != "" and _root.visible:
		var fo := get_viewport().gui_get_focus_owner()
		if fo: _saved_focus[screen] = _items.find(fo)
	screen = what
	if _page:
		_page.visible = false
		_page.queue_free()
	_items.clear()
	_rows.clear()
	_confirm = null
	_hint = null
	_scroll = null
	_root.visible = true
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.add_child(_page)
	St.full(_page)
	if _bg.material:
		_bg.material.set_shader_parameter("blur", 0.0 if what == "title" else (2.6 if base == "pause" else 3.4))
		_bg.material.set_shader_parameter("dim", 0.0 if what == "title" else 0.62)
		_bg.material.set_shader_parameter("side", 1.0 if what == "title" else 0.0)
	match what:
		"title": _build_title()
		"pause": _build_pause()
		"moments": _build_moments()
		"settings": _build_settings()
		"calibrate": _build_calibration()
		"controls": _build_controls()
		"authors": _build_authors()
	_page.modulate.a = 0.0
	if _tw: _tw.kill()
	_tw = create_tween().set_ignore_time_scale(true)
	_tw.tween_property(_page, "modulate:a", 1.0, 0.5 if what == "title" else 0.16)
	_quiet = true
	var i: int = _saved_focus.get(what, 0)
	if not _items.is_empty(): _items[clampi(i, 0, _items.size() - 1)].grab_focus.call_deferred()
	set_deferred("_quiet", false)

func _go(what: String) -> void:
	Sfx.ui("ui_ok" if what in ["title", "pause"] else "paper", -5.0)
	_show(what)

func _back() -> void:
	if _confirm:
		_close_confirm()
		return
	if screen == "title": return
	Sfx.ui("ui_back", -5.0)
	if screen == "pause": resume_pressed.emit()
	else: _show(base)

func _on_focus(c: Control) -> void:
	if screen == "" or _quiet or not _items.has(c): return
	Sfx.ui("ui_move", -12.0)

func _input(ev: InputEvent) -> void:
	if screen == "" or not _root.visible: return
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ESCAPE or ev.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_back()
	elif screen == "calibrate" and ev is InputEventKey and ev.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_finish_calibration()
	elif _scroll and ev is InputEventKey and ev.pressed and ev.keycode in [KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]:
		_scroll.scroll_vertical += {KEY_UP: -70, KEY_DOWN: 70, KEY_PAGEUP: -500, KEY_PAGEDOWN: 500}[ev.keycode]
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed and get_viewport().gui_get_focus_owner() == null and not _items.is_empty():
		# Миша зняла вибір — клавіша повертає його.
		_items[0].grab_focus()

func _process(d: float) -> void:
	if _apply_t > 0.0:
		_apply_t = maxf(_apply_t - d / maxf(Engine.time_scale, 0.05), 0.0)
		if _apply_t == 0.0: _flush()

func _flush() -> void:
	if _apply_t < 0.0 and not _save_brightness: return
	if _apply_t >= 0.0: Cfg.apply()
	_apply_t = -1.0
	_save_brightness = false
	Cfg.save()

# ---------- цеглинки ----------
func _item(parent: Node, text: String, fs: int, paper: bool, cb: Callable, centered := false) -> Control:
	var it: Control = Item.new().setup(text, fs, paper, centered)
	parent.add_child(it)
	it.pressed.connect(cb)
	_items.append(it)
	return it

func _sheet(w: float, h: float, tilt := 0.0) -> Control:
	# Аркуш посеред екрана. Повертає вузол, у якому (0,0) — лівий верхній кут поля для письма.
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(s)
	s.anchor_left = 0.5; s.anchor_right = 0.5; s.anchor_top = 0.5; s.anchor_bottom = 0.5
	s.offset_left = -w * 0.5; s.offset_right = w * 0.5; s.offset_top = -h * 0.5; s.offset_bottom = h * 0.5
	s.pivot_offset = Vector2(w, h) * 0.5
	s.rotation = deg_to_rad(tilt)
	var sh := TextureRect.new()
	sh.texture = St.tex("glow")
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.modulate = Color(0, 0, 0, 0.75)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(sh)
	sh.position = Vector2(-90, -60)
	sh.size = Vector2(w + 180, h + 170)
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", St.box("sheet", Vector4(90, 90, 90, 90), St.PAPER))
	s.add_child(p)
	St.full(p)
	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(inner)
	St.full(inner)
	inner.offset_left = 78; inner.offset_right = -78; inner.offset_top = 56; inner.offset_bottom = -50
	return inner

func _put(parent: Node, text: String, font: Font, fs: int, pos: Vector2, col := St.INK, inked := true) -> Label:
	var l := St.label(text, font, fs, col)
	if inked: l.material = St.ink()
	parent.add_child(l)
	l.position = pos
	return l

func _rule(parent: Node, y: float, thick := 2.0) -> void:
	for k in 2:
		var r := ColorRect.new()
		r.color = Color(St.INK, 0.75)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(r)
		r.anchor_right = 1.0
		r.offset_top = y + k * 6.0; r.offset_bottom = y + k * 6.0 + (thick if k == 0 else 1.0)

func _head(inner: Control, title: String, right: String) -> void:
	# Шапка бланка: назва, подвійна лінійка, дрібний друкований номер праворуч.
	_put(inner, title, St.title(6), 66, Vector2(-2, -14))
	var r := _put(inner, right, St.typed(false), 22, Vector2.ZERO, St.INK_SOFT)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.anchor_left = 1.0; r.anchor_right = 1.0
	r.offset_left = -640; r.offset_right = 0; r.offset_top = 30; r.offset_bottom = 60
	_rule(inner, 76)

func _pic(parent: Node, tex: String, pos: Vector2, sz: Vector2, col := Color.WHITE, rot := 0.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = St.tex(tex)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = col
	parent.add_child(t)
	t.position = pos
	t.size = sz
	t.rotation = deg_to_rad(rot)
	return t

# ---------- головний ----------
func _start(night: bool) -> void:
	if night and not Cfg.night_calibrated:
		_go("calibrate")
		return
	Game.night = night
	Sfx.ui("stamp", -4.0)
	start_pressed.emit()

func _build_title() -> void:
	var left := Control.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(left)
	St.full(left)
	left.offset_left = 128
	var t := _put(left, "ЧОРНОТРОП", St.title(12), 176, Vector2(-8, 118), Color(0.945, 0.915, 0.84))
	St.shadowed(t, 0.55, 4)
	var s := _put(left, "Один лист. Глуха Вільха. Вручити особисто.", St.typed(), 32, Vector2(4, 330), Color(0.93, 0.89, 0.79), false)
	St.shadowed(s, 0.8, 2)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	left.add_child(v)
	v.position = Vector2(-34, 404 if Cfg.finished else 446)
	_item(v, "Почати", 44, false, _start.bind(false))
	if Cfg.finished: _item(v, "Поночі", 44, false, _start.bind(true))
	_item(v, "Моменти", 44, false, _go.bind("moments"))
	_item(v, "Налаштування", 44, false, _go.bind("settings"))
	_item(v, "Керування", 44, false, _go.bind("controls"))
	_item(v, "Автори", 44, false, _go.bind("authors"))
	_item(v, "Вийти", 44, false, func() -> void: Sfx.ui("ui_ok", -5.0); quit_pressed.emit())
	for it in v.get_children(): it.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if night_unlocked:
		night_unlocked = false
		St.shadowed(_put(left, "Відкрилося: Поночі", St.typed(false), 24, Vector2(4, 946), Color(St.PALE, 0.8), false), 0.8, 1)
	_letter()
	_foot(_page, "Стрілки — вибір    Enter — так", 128)

func _letter() -> void:
	# Той самий лист: лежить у кутку головного екрана.
	var e := Control.new()
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(e)
	e.anchor_left = 1.0; e.anchor_right = 1.0; e.anchor_top = 1.0; e.anchor_bottom = 1.0
	e.offset_left = -790; e.offset_top = -500
	e.rotation = deg_to_rad(-6.5)
	_pic(e, "glow", Vector2(-80, -50), Vector2(880, 620), Color(0, 0, 0, 0.8))
	_pic(e, "envelope", Vector2.ZERO, Vector2(700, 442))
	_put(e, "Куди", St.typed(false), 22, Vector2(292, 236), Color(St.BLUE, 0.7))
	_put(e, "Глуха Вільха,", St.hand(), 35, Vector2(354, 224), Color(0.13, 0.19, 0.42))
	_put(e, "Кому", St.typed(false), 22, Vector2(292, 304), Color(St.BLUE, 0.7))
	_put(e, "Орисі Вербицькій", St.hand(), 35, Vector2(354, 292), Color(0.13, 0.19, 0.42))

func _foot(parent: Node, text: String, x: float) -> void:
	var l := St.shadowed(St.label(text, St.sans(0), 23, Color(0.88, 0.86, 0.79, 0.78)), 0.8, 1)
	parent.add_child(l)
	l.anchor_top = 1.0; l.anchor_bottom = 1.0
	l.offset_left = x; l.offset_top = -66; l.offset_right = x + 900; l.offset_bottom = -34

# ---------- перерва ----------
func _build_pause() -> void:
	var p := _sheet(1330, 800)
	_head(p, "ПЕРЕРВА", "Лист чекає.")
	var m := clampi(Game.moment, 0, Game.MOMENT_NAMES.size() - 1)
	_put(p, Game.MOMENT_NAMES[m], St.typed(), 32, Vector2(0, 100))
	if Game.objective_text != "":
		var g := _put(p, Game.objective_text, St.typed(false), 27, Vector2(0, 142), St.INK_SOFT)
		g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.set_deferred("size", Vector2(1170, 64))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.position = Vector2(-38, 218)
	_item(v, "Далі", 38, true, func() -> void: Sfx.ui("ui_ok", -5.0); resume_pressed.emit())
	_item(v, "Моменти", 38, true, _go.bind("moments"))
	_item(v, "Налаштування", 38, true, _go.bind("settings"))
	_item(v, "Керування", 38, true, _go.bind("controls"))
	_item(v, "На початок", 38, true, _to_title)
	_item(v, "Вийти", 38, true, func() -> void: Sfx.ui("ui_ok", -5.0); quit_pressed.emit())
	for it in v.get_children(): it.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var r := VBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 6)
	p.add_child(r)
	r.position = Vector2(500, 226)
	r.size = Vector2(664, 260)
	_volumes(r)
	_pic(p, "postmark", Vector2(700, 500), Vector2(440, 220), Color(St.RED, 0.62), -7.0)

func _to_title() -> void:
	Sfx.ui("ui_ok", -5.0)
	if title_pressed.get_connections().size() > 0: title_pressed.emit()
	elif Game.main and Game.main.has_method("open_title"):
		Voice.stop_all()
		if Game.main.has_method("_clean"): Game.main._clean()
		Game.main.open_title()
	else:
		get_tree().paused = false
		Game.jump(0)

func _volumes(box: Node) -> void:
	var pct := func(v: float) -> String: return "%d %%" % roundi(v * 100.0)
	for a in [["Загальна гучність", "vol_master", "Master"], ["Звуки", "vol_sfx", "SFX"], ["Голоси", "vol_voice", "Voice"], ["Музика", "vol_music", "Music"]]:
		var key: String = a[1]
		var bus: String = a[2]
		var row: Control = Row.new().setup(a[0], "slider", Cfg.get(key), "").slide(0.0, 1.0, 0.05, pct)
		row.changed.connect(func(v: float) -> void:
			Cfg.set(key, v)
			Cfg._bus(bus, v))
		row.released.connect(func() -> void:
			Cfg.save()
			Sfx.ui("ui_move", -6.0))
		_add_row(box, row, key)

func _add_row(box: Node, row: Control, key: String) -> void:
	box.add_child(row)
	row.hint.connect(_on_hint)
	_rows[key] = row
	_items.append(row)

func _on_hint(t: String) -> void:
	if _hint: _hint.text = t

# ---------- моменти ----------
func _build_moments() -> void:
	var w := 1700.0
	var h := 960.0
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(s)
	s.anchor_left = 0.5; s.anchor_right = 0.5; s.anchor_top = 0.5; s.anchor_bottom = 0.5
	s.offset_left = -w * 0.5; s.offset_right = w * 0.5; s.offset_top = -h * 0.5; s.offset_bottom = h * 0.5
	_pic(s, "glow", Vector2(-120, -80), Vector2(w + 240, h + 200), Color(0, 0, 0, 0.8))
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", St.box("album", Vector4(60, 60, 60, 60), Color(0.075, 0.085, 0.08, 0.97)))
	s.add_child(p)
	St.full(p)
	_put(s, "МОМЕНТИ", St.title(8), 58, Vector2(64, 28), Color(0.90, 0.86, 0.76))
	var r := _put(s, "Постав штемпель — і ти вже там.", St.typed(false), 25, Vector2(0, 0), Color(0.90, 0.86, 0.76, 0.72))
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.position = Vector2(w - 64 - 800, 58)
	r.size = Vector2(800, 32)
	var gap := (w - 3.0 * 492.0) / 4.0
	for i in 6:
		var st: Control = Stamp.new().setup(i, Game.MOMENT_NAMES[i])
		var x := gap + (i % 3) * (492.0 + gap)
		var y := 122.0 + (i / 3) * 402.0
		s.add_child(st)
		st.position = Vector2(x, y)
		st.size = Stamp.SIZE
		st.pressed.connect(_pick)
		_items.append(st)
		# прозора смужка кляссера притримує марку знизу
		var film := _pic(s, "film", Vector2(gap * 0.5 + (i % 3) * (492.0 + gap), y + 316.0), Vector2(492.0 + gap, 46), Color(1, 1, 1, 0.55))
		film.z_index = 1
		var key := "F6" if i == 0 else "F%d" % i
		var l := _put(s, key, St.typed(false), 22, Vector2(x + 492 - 40, y + 352), Color(0.90, 0.86, 0.76, 0.55), false)
		l.size = Vector2(40, 26)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var foot := HBoxContainer.new()
	s.add_child(foot)
	foot.position = Vector2(30, h - 70)
	_item(foot, "Назад", 30, false, _back)
	if base == "pause": _saved_focus["moments"] = clampi(Game.moment, 0, 5)

func _pick(n: int) -> void:
	if Game.main: Game.jump(n)
	else: close()

# ---------- налаштування ----------
func _build_calibration() -> void:
	var p := _sheet(960, 550)
	_put(p, "Ніч темна. Налаштуй екран", St.title(), 56, Vector2(0, -6))
	_rule(p, 76)
	var box := VBoxContainer.new()
	p.add_child(box)
	box.position = Vector2(0, 108)
	box.size.x = 804
	box.add_theme_constant_override("separation", 10)
	_brightness(box, 134)
	var next := _item(box, "Далі", 36, true, _finish_calibration, true)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_foot(_page, "← → — яскравість    Enter — далі    Esc — назад", 128)

func _finish_calibration() -> void:
	Cfg.night_calibrated = true
	_save_brightness = true
	_flush()
	_start(true)

func _brightness(box: VBoxContainer, height: float) -> void:
	var row := _opt(box, "Яскравість", "brightness", "slider", "Світліші тіні вночі та в приміщеннях.")
	row.slide(Cfg.BRIGHT_MIN, Cfg.BRIGHT_MAX, Cfg.BRIGHT_STEP, func(v: float) -> String: return "%d %%" % roundi(v * 100.0))
	var strip := ColorRect.new()
	strip.color = Color.BLACK
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size.y = height
	box.add_child(strip)
	strip.draw.connect(_draw_swallows.bind(strip))
	Cfg.brightness_changed.connect(strip.queue_redraw)
	var tip := St.label("Ліву ледь видно, праву видно добре", St.typed(false), 23, St.INK)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)

func _draw_swallows(strip: ColorRect) -> void:
	var bird := PackedVector2Array([
		Vector2(-48, -20), Vector2(-25, -16), Vector2(-6, -5), Vector2(-3, -10),
		Vector2(0, -12), Vector2(3, -10), Vector2(6, -5), Vector2(25, -16),
		Vector2(48, -20), Vector2(26, -8), Vector2(19, 0), Vector2(6, 5),
		Vector2(12, 22), Vector2(0, 10), Vector2(-12, 22), Vector2(-6, 5),
		Vector2(-19, 0), Vector2(-26, -8)])
	for i in 3:
		var level: float = [0.025, 0.065, 0.15][i]
		var center := strip.size * Vector2((i + 0.5) / 3.0, 0.5)
		strip.draw_set_transform(center, 0.0, Vector2.ONE * minf(strip.size.y / 62.0, 1.7))
		# Окремий перегляд меню може працювати без ігрового світу.
		var gray := pow(level, 1.0 / Cfg.brightness)
		var color: Color = Game.env.brightness_sample(level) if Game.env else Color(gray, gray, gray)
		strip.draw_colored_polygon(bird, color)

func _reset_brightness() -> void:
	_rows["brightness"].put(1.0)
	_opt_changed(1.0, "brightness")
	_rows["brightness"].grab_focus()

func _build_settings() -> void:
	var p := _sheet(1640, 1000)
	_head(p, "НАЛАШТУВАННЯ", Cfg.gpu)
	var a := _column(p, 0.0, 700.0, "Зображення")
	var b := _column(p, 784.0, 700.0, "Звук і керування")
	for column in [a, b]: column.add_theme_constant_override("separation", 2)
	var fwd: bool = Cfg.is_forward()
	var pct := func(v: float) -> String: return "%d %%" % roundi(v * 100.0)
	_opt(a, "Якість", "quality", "choice", "Середня — для ноутбуків. Висока й Ультра перезапустять гру: інший рендер.").choice(Cfg.TIERS, [0, 1, 2, 3])
	_opt(a, "Масштаб рендера", "scale", "slider", "Менше — швидше. Понад 100 % — чіткіше, але лише для потужної відеокарти." if fwd else "Менше — швидше, але мʼякша картинка. Написи завжди чіткі.").slide(0.5, 1.5 if fwd else 1.0, 0.05, pct)
	_opt(a, "Тіні", "shadows", "choice", "Як далеко падають тіні від сонця й ліхтарів.").choice(["Нема", "Близькі", "Середні", "Далекі", "Усі"], [0, 1, 2, 3, 4])
	if fwd: _opt(a, "Туман", "fog", "choice", "Обʼємний туман дорогий, але світло в ньому справжнє.").choice(["Простий", "Клубами", "Обʼємний", "Густий"], [0, 1, 2, 3])
	else: _opt(a, "Туман", "fog", "choice", "Обʼємний туман є лише на Високій та Ультрі.").choice(["Простий", "Клубами"], [0, 1])
	_opt(a, "Рослинність", "foliage", "slider", "Густота трави, кущів і листя.").slide(0.2, 1.6, 0.05, pct)
	_opt(a, "Межа кадрів", "fps", "choice", "Рівна межа приємніша за стрибки.").choice(["Без межі", "30", "40", "60", "120"], [0, 30, 40, 60, 120])
	_opt(a, "Вертикальна синхронізація", "vsync", "toggle", "Прибирає розриви картинки.")
	_opt(a, "Тримати 40 кадрів", "keep_fps", "toggle", "Коли відеокарті важко, гра сама трохи зменшує масштаб рендера. Діє на Низькій і Середній.")
	_opt(a, "Показувати частоту кадрів", "show_fps", "toggle", "")
	_volumes(b)
	_opt(b, "Чутливість миші", "sens", "slider", "").slide(0.2, 3.0, 0.1, func(v: float) -> String: return ("%.1f" % v).replace(".", ","))
	_opt(b, "Перевернута вісь Y", "invert_y", "toggle", "Миша вгору — погляд униз.")
	_opt(b, "Субтитри", "subtitles", "toggle", "")
	_opt(b, "Поле зору", "fov", "slider", "Кут огляду по вертикалі.").slide(55.0, 85.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v))
	_brightness(b, 68)
	var reset := _item(p, "Скинути яскравість до 100 %", 26, true, _reset_brightness)
	reset.position = Vector2(-38, 704)
	_rule(p, 800)
	_hint = _put(p, "", St.typed(false), 24, Vector2(260, 826), St.INK_SOFT, false)
	_hint.size = Vector2(1224, 32)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var foot := HBoxContainer.new()
	p.add_child(foot)
	foot.position = Vector2(-38, 816)
	_item(foot, "Назад", 32, true, _back)

func _column(p: Control, x: float, w: float, title: String) -> VBoxContainer:
	_put(p, title, St.typed(), 24, Vector2(x, 100), St.RED)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.position = Vector2(x, 144)
	v.size = Vector2(w, 540)
	return v

func _opt(box: Node, title: String, key: String, kind: String, tip: String) -> Control:
	var row: Control = Row.new().setup(title, kind, Cfg.get(key), tip)
	row.changed.connect(_opt_changed.bind(key))
	_add_row(box, row, key)
	return row

func _opt_changed(v: Variant, key: String) -> void:
	if key == "quality":
		if Cfg.needs_restart(v): _ask_restart(v)
		else:
			Cfg.set_quality(v)
			for k in ["scale", "shadows", "fog", "foliage"]: _rows[k].put(Cfg.get(k))
			_later(0.05)
		return
	Cfg.set(key, v)
	if key == "brightness":
		_save_brightness = true
		return
	# Дорогі зміни — коли гравець перестав крутити.
	_later(0.3 if key in ["scale", "foliage", "sens", "fov"] else 0.05)

func _later(t: float) -> void:
	_apply_t = t

func _ask_restart(q: int) -> void:
	_confirm = Control.new()
	_page.add_child(_confirm)
	St.full(_confirm)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.add_child(dim)
	St.full(dim)
	var keep := _page
	_page = _confirm
	var p := _sheet(900, 400)
	_page = keep
	_put(p, "ПЕРЕЗАПУСТИТИ ГРУ?", St.title(4), 54, Vector2(0, -8))
	_rule(p, 62)
	var where := "Гра закриється й сама відкриється знову" + (" у цьому ж моменті." if base == "pause" else ".")
	var t := _put(p, "«%s» потребує іншого рендера. %s" % [Cfg.TIERS[q], where], St.typed(false), 27, Vector2(0, 90))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.set_deferred("size", Vector2(744, 90))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	p.add_child(h)
	h.position = Vector2(-38, 226)
	var yes: Control = Item.new().setup("Перезапустити", 34, true)
	var no: Control = Item.new().setup("Не зараз", 34, true)
	h.add_child(yes); h.add_child(no)
	# Стрілки не мають тікати з віконця на бланк під ним.
	for pair in [[yes, no], [no, yes]]:
		var me: Control = pair[0]
		var ot: NodePath = me.get_path_to(pair[1])
		me.focus_neighbor_left = ot; me.focus_neighbor_right = ot
		me.focus_neighbor_top = ot; me.focus_neighbor_bottom = ot
		me.focus_next = ot; me.focus_previous = ot
	no.pressed.connect(_close_confirm)
	yes.pressed.connect(func() -> void:
		Sfx.ui("stamp", -2.0)
		_apply_t = -1.0
		Cfg.set_quality(q)
		await get_tree().create_timer(0.35, true, false, true).timeout
		Cfg.relaunch(Game.moment if base == "pause" else -1))
	yes.grab_focus()
	Sfx.ui("paper", -5.0)

func _close_confirm() -> void:
	if _confirm == null: return
	_confirm.queue_free()
	_confirm = null
	Sfx.ui("ui_back", -5.0)
	if _rows.has("quality"):
		_rows["quality"].put(Cfg.quality)
		_rows["quality"].grab_focus()

# ---------- керування ----------
func _build_controls() -> void:
	var p := _sheet(1640, 900)
	_head(p, "КЕРУВАННЯ", "Клавіша і що вона робить")
	for i in CONTROLS.size():
		var x := 0.0 if i < 11 else 784.0
		var y := 102.0 + (i % 11) * 54.0
		var kx := x
		for k: String in CONTROLS[i][0]:
			if k == "…":
				_put(p, k, St.typed(), 30, Vector2(kx + 2, y + 12), St.INK, false)
				kx += 34.0
				continue
			kx += _key(p, k, Vector2(kx, y)) + 6.0
		_put(p, CONTROLS[i][1], St.typed(false), 24, Vector2(x + 292, y + 10), St.INK, false)
	_rule(p, 700)
	var foot := HBoxContainer.new()
	p.add_child(foot)
	foot.position = Vector2(-38, 716)
	_item(foot, "Назад", 32, true, _back)

func _key(parent: Node, k: String, pos: Vector2) -> float:
	var w := maxf(62.0, St.typed().get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 40.0)
	var c := Panel.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", St.box("key", Vector4(30, 30, 30, 30), Color(0.1, 0.1, 0.1)))
	parent.add_child(c)
	c.position = pos
	c.size = Vector2(w, 52)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var l := St.label(k, St.typed(), 27, St.PALE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	St.full(l)
	l.offset_bottom = -4
	return w

# ---------- автори ----------
func _build_authors() -> void:
	var p := _sheet(1500, 940)
	var d: Dictionary = Authors.read()
	_head(p, "АВТОРИ", "Колесо або стрілки — гортати")
	_scroll = ScrollContainer.new()
	p.add_child(_scroll)
	St.full(_scroll)
	_scroll.offset_top = 104; _scroll.offset_bottom = -76
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var bar := _scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new(); track.bg_color = Color(St.INK, 0.12); track.content_margin_left = 4; track.content_margin_right = 4
	var grab := StyleBoxFlat.new(); grab.bg_color = Color(St.INK, 0.6)
	bar.add_theme_stylebox_override("scroll", track)
	for n in ["grabber", "grabber_highlight", "grabber_pressed"]: bar.add_theme_stylebox_override(n, grab)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	_scroll.add_child(v)
	_para(v, "Моделі, шрифти й звуки з іменами авторів. Дякуємо кожному.", St.typed(), 27, St.INK)
	for e in d["by"]:
		_para(v, "%s — %s" % [e["who"], e["what"]], St.typed(), 26, St.INK, 12)
		_para(v, "%s   %s" % [e["lic"], e["url"]], St.sans(0), 21, St.INK_SOFT)
	if not d["cc0"].is_empty():
		_para(v, "Poly Haven, CC0", St.typed(), 26, St.RED, 22)
		_para(v, ", ".join(d["cc0"]), St.sans(0), 23, St.INK)
	if not d["other"].is_empty():
		_para(v, "Інше", St.typed(), 26, St.RED, 22)
		for s in d["other"]: _para(v, s, St.sans(0), 23, St.INK)
	_para(v, "Рушій Godot Engine, MIT, godotengine.org. Моделі зроблено в Blender.", St.sans(0), 23, St.INK, 22)
	var foot := HBoxContainer.new()
	p.add_child(foot)
	foot.anchor_top = 1.0; foot.anchor_bottom = 1.0
	foot.offset_left = -38; foot.offset_top = -56
	_item(foot, "Назад", 32, true, _back)

func _para(v: Node, text: String, f: Font, fs: int, c: Color, gap := 0) -> void:
	if gap > 0:
		var g := Control.new()
		g.custom_minimum_size.y = gap
		v.add_child(g)
	var l := St.label(text, f, fs, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(l)
