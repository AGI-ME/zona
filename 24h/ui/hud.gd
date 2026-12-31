class_name Hud extends CanvasLayer
# Показники гри. Усе ховається саме, коли нічого не міняється.
# damage_from(angle): 0 — удар спереду, + — ліворуч (радіани, як rotation.y): кут на ворога мінус yaw гравця.
# set_ammo: weapon може бути ключем зброї (rifle, device…) — українську назву підставимо самі.
# compass(player_yaw, target_angle, dist): обидва кути — як rotation.y у Godot; target_angle = atan2(-dx, -dz). dist < 0 — сховати.
const St := preload("res://ui/style.gd")
const HudDraw := preload("res://ui/hud_draw.gd")

const WHO := {
	"bublyk": "Бублик", "protiah": "Протяг", "movchun": "Мовчун", "kardan": "Кардан", "kompot": "Компот",
	"shplint": "Шплінт", "shtanhel": "Штангель", "orysia": "Орися", "postman": "Данило", "danylo": "Данило",
	"zabroda": "Заброда", "radio": "Рація", "borshch": "Борщ",
}
const WHO_COLOR := {
	"Бублик": Color(0.95, 0.76, 0.48), "Протяг": Color(0.64, 0.84, 0.70), "Мовчун": Color(0.72, 0.78, 0.92),
	"Кардан": Color(0.96, 0.56, 0.42), "Компот": Color(0.93, 0.62, 0.68), "Шплінт": Color(0.88, 0.74, 0.44),
	"Штангель": Color(0.76, 0.82, 0.56), "Борщ": Color(0.92, 0.52, 0.52), "Орися": Color(0.90, 0.82, 0.98),
	"Данило": Color(0.97, 0.93, 0.80), "Заброда": Color(0.66, 0.76, 0.66), "Рація": Color(0.62, 0.84, 0.86),
}
const WEAPON := {"rifle": "Карабін", "shotgun": "Рушниця", "pistol": "Пістолет", "device": "Шептун", "lid": "Кришка", "none": ""}
const SUB_W := 1180.0

var root: Control
var _game: Control          # усе, що зникає під час сценок
var center: Control
var vitals: Control
var ammo: Control
var drop: Control
var comp: Control
var _vis := {}              # вузол -> скільки секунд ще видно
var _bars: Array[ColorRect] = []
var _fade: ColorRect
var _fade_tw: Tween
var _lb_tw: Tween
var _subs: VBoxContainer
var _sub_rows := []         # {"who","node","left","a"}
var _prompt: PanelContainer
var _prompt_key: Label
var _prompt_text: Label
var _prompt_on := false
var _ring: HudDraw
var _obj: PanelContainer
var _obj_label: Label
var _obj_text := ""
var _gift_hint := false
var _obj_t := 0.0
var _tab: Label
var _tab_t := -1.0
var _stalled := 0.0
var _absent := 0.0
var _best := INF
var _reminding := false
var _timer: PanelContainer
var _timer_label: Label
var _timer_v := -1.0
var _banner: Control
var _ban_title: Label
var _ban_sub: Label
var _ban_tw: Tween
var _death: Control
var _death_tw: Tween
var _danger := false
var _death_text: Label
var _skip: Label
var _progress: ColorRect
var _fps: Label
var _fps_t := 0.0

func _init() -> void:
	layer = 10

func _ready() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	St.full(root)
	_game = _layer_node()
	center = HudDraw.new("center"); _corner(center, Control.PRESET_CENTER, Rect2(-300, -300, 600, 600))
	comp = HudDraw.new("compass"); _corner(comp, Control.PRESET_CENTER_TOP, Rect2(-300, 20, 600, 70))
	vitals = HudDraw.new("vitals"); _corner(vitals, Control.PRESET_BOTTOM_LEFT, Rect2(44, -190, 460, 150))
	ammo = HudDraw.new("ammo"); _corner(ammo, Control.PRESET_BOTTOM_RIGHT, Rect2(-464, -150, 420, 110))
	drop = HudDraw.new("drop"); _corner(drop, Control.PRESET_BOTTOM_LEFT, Rect2(44, -290, 460, 80))
	for c in [comp, vitals, ammo, drop]: _hidden(c)
	_make_objective()
	_make_timer()
	_make_prompt()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	root.add_child(_fade)
	St.full(_fade)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if i == 0 else Control.PRESET_BOTTOM_WIDE)
		b.offset_top = 0.0; b.offset_bottom = 0.0
		b.visible = false
		_bars.append(b)
	_make_death()
	_skip = St.shadowed(St.label("", St.sans(1), 24, St.PALE), 0.9, 1)
	root.add_child(_skip)
	_skip.position = Vector2(48, 34)
	_progress = ColorRect.new()
	_progress.position.y = 38
	_progress.color = St.PALE
	_skip.add_child(_progress)
	_skip.hide()
	_make_banner()
	_subs = VBoxContainer.new()
	_subs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subs.alignment = BoxContainer.ALIGNMENT_END
	_subs.add_theme_constant_override("separation", 6)
	root.add_child(_subs)
	_subs.anchor_left = 0.5; _subs.anchor_right = 0.5; _subs.anchor_top = 1.0; _subs.anchor_bottom = 1.0
	_subs.offset_left = -650; _subs.offset_right = 650; _subs.offset_top = -420; _subs.offset_bottom = -76
	_fps = St.shadowed(St.label("", St.sans(1), 24, Color(0.86, 0.92, 0.80)), 0.9, 1)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_fps)
	_fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps.offset_left = -220; _fps.offset_right = -24; _fps.offset_top = 14; _fps.offset_bottom = 46
	_fps.visible = Cfg.show_fps
	Cfg.changed.connect(func() -> void: show_fps(Cfg.show_fps))
	Voice.subtitle.connect(subtitle)
	Game.objective_changed.connect(objective)
	Game.moment_changed.connect(_new_moment)
	if Game.hud == null: Game.hud = self
	if Game.objective_text != "": objective(Game.objective_text)

func _layer_node() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	return St.full(c)

func _corner(c: Control, preset: int, r: Rect2) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(c)
	c.set_anchors_preset(preset)
	c.offset_left = r.position.x; c.offset_top = r.position.y
	c.offset_right = r.end.x; c.offset_bottom = r.end.y

func _hidden(c: Control) -> void:
	c.modulate.a = 0.0
	c.visible = false

func _wake(c: Control, secs: float) -> void:
	_vis[c] = maxf(_vis.get(c, 0.0), secs)

# ---------- показники ----------
func set_health(v: float, max_v: float) -> void:
	var f := clampf(v / maxf(max_v, 1.0), 0.0, 1.0)
	if absf(f - vitals.health) < 0.0005: return
	var lost: bool = f < vitals.health - 0.004
	vitals.health = f
	if lost:
		vitals.flash = 1.0
		_wake(vitals, 6.0)
	elif f >= 0.999 or f < 0.4: _wake(vitals, 2.5)
	vitals.queue_redraw()

func set_radiation(v: float) -> void:
	v = clampf(v, 0.0, 100.0)
	if absf(v - vitals.rad) < 0.2: return
	if v > vitals.rad + 0.2 or v > 40.0: _wake(vitals, 4.0)
	vitals.rad = v
	vitals.queue_redraw()

func set_ammo(mag: int, reserve: int, weapon: String) -> void:
	weapon = WEAPON.get(weapon, weapon)
	if ammo.mag == mag and ammo.reserve == reserve and ammo.weapon == weapon: return
	ammo.mag = mag; ammo.reserve = reserve; ammo.weapon = weapon
	if weapon == "" and mag < 0: _vis[ammo] = 0.0
	else: _wake(ammo, 7.0)
	ammo.queue_redraw()

func set_items(bandages: int, iodine: int, lids: int) -> void:
	var n := [bandages, iodine, lids]
	if vitals.items == n and vitals.gift == Game.gift: return
	vitals.gift = Game.gift
	for i in 3:
		if n[i] != vitals.items[i]: vitals.bump[i] = 1.0
	vitals.items = n
	_wake(vitals, 5.0)
	vitals.queue_redraw()

func set_drop(have: bool, using: bool) -> void:
	if drop.have == have and drop.using == using: return
	if have and not drop.have: _wake(drop, 9.0)
	drop.have = have; drop.using = using
	if using: _wake(drop, 1.0)
	elif not have: _vis[drop] = 0.0
	drop.queue_redraw()

func keep(objective_too := false) -> void:
	# Викликають щокадру там, де компас не має гаснути (буря).
	_wake(comp, 0.5)
	if objective_too and _obj_text != "": _obj_t = maxf(_obj_t, 0.4)

func show_vitals(secs := 5.0) -> void:
	_reminding = false
	_stalled = 0.0
	# Показати все на вимогу (наприклад, коли гравець тримає Tab).
	_wake(vitals, secs)
	if ammo.weapon != "": _wake(ammo, secs)
	if drop.have: _wake(drop, secs)
	if _obj_text != "": _obj_t = maxf(_obj_t, secs)
	_wake(comp, secs)

# ---------- мета ----------
func _make_objective() -> void:
	_obj = PanelContainer.new()
	_obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox = St.tape().duplicate()
	sb.tex = St.tex("tape")
	sb.content_margin_left = 40; sb.content_margin_right = 44; sb.content_margin_top = 15; sb.content_margin_bottom = 16
	_obj.add_theme_stylebox_override("panel", sb)
	_obj_label = St.label("", St.typed(), 29, St.INK)
	_obj_label.material = St.ink()
	_obj_label.add_theme_constant_override("line_spacing", -2)
	_obj_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_obj.add_child(_obj_label)
	_game.add_child(_obj)
	_obj.position = Vector2(48, 44)
	_obj.rotation = deg_to_rad(-0.7)
	_hidden(_obj)
	_tab = St.shadowed(St.label("Tab — нагадати завдання", St.sans(1), 26, St.PALE), 0.8, 2)
	var tb := StyleBoxFlat.new()
	tb.bg_color = Color(0.03, 0.03, 0.03, 0.42)
	tb.content_margin_left = 12.0
	tb.content_margin_right = 12.0
	tb.content_margin_top = 2.0
	tb.content_margin_bottom = 3.0
	_tab.add_theme_stylebox_override("normal", tb)
	_game.add_child(_tab)
	_tab.position = Vector2(56, 58)
	_hidden(_tab)

static func _two_lines(t: String) -> String:
	# Довге завдання — у два рядки, щоб стрічка не накривала компаса.
	if t.length() <= 32: return t
	var best := -1
	for i in t.length():
		if t[i] == " " and (best < 0 or absi(i - t.length() / 2) < absi(best - t.length() / 2)): best = i
	return t if best < 0 else t.substr(0, best) + "\n" + t.substr(best + 1)

func gift_hint(on: bool) -> void:
	if _gift_hint == on: return
	_gift_hint = on
	_objective_label()
	if on:
		_obj_t = maxf(_obj_t, 7.0)
		_tab_t = 0.0

func _objective_label() -> void:
	_obj_label.text = _two_lines(_obj_text) + ("\nМожеш узяти одну річ у дорогу" if _gift_hint else "")
	_obj.reset_size()

func objective(text: String) -> void:
	if text == _obj_text: return
	_restart_watch()
	if _tab_t > 0.0: _tab_t = 0.0
	_obj_text = text
	if text == "":
		_obj_t = 0.0
		return
	_objective_label()
	_obj_label.visible_ratio = 0.0
	_obj_t = 8.0 + text.length() * 0.03
	_wake(comp, _obj_t)
	Sfx.ui("objective" if Sfx.has("objective") else "paper", -6.0)

func _restart_watch() -> void:
	_best = INF
	_absent = 0.0
	_stalled = 0.0
	_reminding = false

func _new_moment(_n: int) -> void:
	_restart_watch()
	_tab_t = -1.0
	_hidden(_tab)
	_danger = false

func _busy() -> bool:
	if not Game.playing or _death.visible or Game.player.nook or Game.moment == 5: return true
	var m = Game.main.moments[Game.moment]
	if Game.moment == 1:
		for z in m.beasts:
			if is_instance_valid(z) and z.state == "chase": return true
	if Game.moment == 2 and m.state == "active" and m._risen and not m._all_down(): return true
	if Game.moment == 3 and m._tension: return true
	if Game.moment == 4 and (m._wiring or _danger): return true
	var road = Game.main._events
	return road != null and is_instance_valid(road.walker) and road.walker.state in ["chase", "attack"]

func _remind(d: float) -> void:
	if _obj_text == "" or _busy():
		if _reminding: _obj_t = 0.0
		_restart_watch()
		if _tab_t > 0.0: _tab_t = 0.0
		return
	if comp.dist < 0.0 or comp.dist < _best - 0.5:
		_best = comp.dist if comp.dist >= 0.0 else INF
		_stalled = 0.0
	else: _stalled += d
	if _obj_t > 0.0:
		_absent = 0.0
		return
	_absent += d
	if _tab_t < 0.0 and _obj.modulate.a < 0.05: _tab_t = 4.0
	if _stalled < 12.0 and _absent < 14.0 or comp.dist >= 0.0 and comp.dist < 6.0: return
	_restart_watch()
	_reminding = true
	_obj_t = 4.0
	_tab_t = 0.0
	_hidden(_tab)
	_wake(comp, 4.0)

# ---------- субтитри ----------
var _view := 0

func next_view() -> void:
	# Для запису відео: усе, лише субтитри, чистий кадр.
	_view = (_view + 1) % 3
	_game.visible = _view == 0
	_subs.visible = _view < 2
	if _view > 0: _banner.hide()
	if _view == 1: subtitle("F7", "Лишилися самі субтитри. Ще раз — чистий кадр, утретє — усе назад", 2.2)

func _cut_radio() -> void:
	if not Game.playing or not Game.main: return
	# У погребі Орися говорить наживо.
	if Game.moment == 5 and Game.main.moments[5].shelter_t > 0.0: return
	Voice.stop_who("Орися")
	for m in Game.main.moments:
		for id in m._line.duplicate():
			if Voice.lines[id].get("fx", "") == "radio": m._line.erase(id)

func _urgent() -> bool:
	var m = Game.main.moments[Game.moment]
	if Game.moment == 4 and m.beast:
		return m.beast.state in ["attack", "break"]      # сам біг радіо не рве: у ньому сюжет
	if Game.moment == 5 and m.front and not m.inside:
		return m.time > 0.0 and m.front.gap <= m.front.EDGE
	return false

func _who(w: String) -> String:
	return WHO.get(w.to_lower(), w)

func _camp_far(who: String) -> bool:
	var speaker = Game.main.moments[0].men.get(who)
	return not is_instance_valid(speaker) or Game.player.global_position.distance_to(speaker.global_position) > 20.0

func subtitle(who: String, text: String, secs: float, dist: float = 0.0) -> void:
	if _death.visible and text != "": return
	if text == "" and who == "":
		for r in _sub_rows: r["left"] = 0.0
		return
	var nm := _who(who)
	var camp := nm in ["Бублик", "Протяг", "Мовчун"]
	if text != "" and camp and (_camp_far(nm) or dist > 5.0 and _sub_rows.any(func(r): return not r.camp)): return
	for r in _sub_rows.duplicate():
		if (r["who"] == nm and nm != "") or (text != "" and r.camp):
			r["node"].queue_free()
			_sub_rows.erase(r)
	if text == "" or not Cfg.subtitles: return
	while _sub_rows.size() >= 2:
		_sub_rows[0]["node"].queue_free()
		_sub_rows.pop_front()
	var far := clampf((dist - 14.0) / 26.0, 0.0, 1.0)
	var fs := int(lerpf(33.0, 27.0, far))
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.032, 0.03, 0.66)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 20; sb.content_margin_right = 20; sb.content_margin_top = 6; sb.content_margin_bottom = 9
	p.add_theme_stylebox_override("panel", sb)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("normal_font", St.sans(0))
	t.add_theme_font_override("bold_font", St.sans(2))
	t.add_theme_font_size_override("normal_font_size", fs)
	t.add_theme_font_size_override("bold_font_size", fs)
	t.add_theme_color_override("default_color", Color(0.95, 0.94, 0.91).lerp(Color(0.72, 0.72, 0.70), far))
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	t.add_theme_constant_override("shadow_offset_y", 2)
	t.add_theme_constant_override("line_separation", 2)
	var clean := text.replace("[", "[lb]")
	var col: Color = WHO_COLOR.get(nm, Color(0.86, 0.84, 0.76))
	col = col.lerp(Color(0.62, 0.62, 0.6), far * 0.5)
	t.text = clean if nm == "" else "[b][color=#%s]%s[/color][/b]  %s" % [col.to_html(false), nm, clean]
	var w := St.sans(0).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if nm != "": w += St.sans(2).get_string_size(nm + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w + 6.0 > SUB_W:
		# Рівні рядки замість довгого й короткого хвоста.
		var lines := ceilf((w + 6.0) / SUB_W)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = minf(SUB_W, w / lines + 110.0)
	else:
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		t.custom_minimum_size.x = w + 4.0
	p.add_child(t)
	p.modulate.a = 0.0
	_subs.add_child(p)
	_sub_rows.append({"who": nm, "camp": camp, "node": p, "left": maxf(secs, 0.8), "a": 0.0})

# ---------- підказка дії ----------
func _make_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox = St.box("key", Vector4(30, 30, 30, 30), Color(0.1, 0.1, 0.1, 0.9)).duplicate()
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 8; sb.content_margin_bottom = 10
	cap.add_theme_stylebox_override("panel", sb)
	cap.custom_minimum_size = Vector2(60, 60)
	cap.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_prompt_key = St.label("E", St.typed(), 28, St.PALE)
	_prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(_prompt_key)
	_ring = HudDraw.new("hold")
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_key.add_child(_ring)
	St.full(_ring)
	_ring.hide()
	h.add_child(cap)
	_prompt_text = St.shadowed(St.label("", St.sans(1), 30, St.PALE), 0.85, 2)
	_prompt_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_prompt_text)
	_prompt.add_child(h)
	_game.add_child(_prompt)
	_prompt.anchor_left = 0.5; _prompt.anchor_right = 0.5; _prompt.anchor_top = 0.5; _prompt.anchor_bottom = 0.5
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.offset_top = 236; _prompt.offset_bottom = 296
	_hidden(_prompt)

func prompt(text: String) -> void:
	_prompt_on = text != ""
	if not _prompt_on: _ring.hide()
	if text == "" or text == _prompt.get_meta("src", ""): return
	_prompt.set_meta("src", text)
	var i := text.find(" — ")
	var key := text.substr(0, i) if i > 0 and i <= 8 else ""
	_prompt_key.get_parent().visible = key != ""
	_prompt_key.text = key
	_prompt_text.text = text.substr(i + 3) if key != "" else text
	_prompt.offset_left = 0; _prompt.offset_right = 0

func _hold_progress() -> void:
	var f := 0.0
	if _prompt_on and Game.playing and Game.moment in [3, 4, 5]:
		var m = Game.main.moments[Game.moment]
		var it = Game.player._aim_target
		if is_instance_valid(it) and it.enabled:
			if Game.moment == 3:
				if it == m._key_item: f = m._turn / m.UNSCREW
			elif Game.moment == 4:
				if it == m._wire_item: f = m._wire / m.WIRE
				for shelf in m.shelves:
					if it == shelf.item: f = shelf.t / 0.6
			elif it == m._lock: f = m._turn / 1.6
			elif it == m._brace: f = m._held / 2.0
			elif it == m._wick: f = m._held / 1.3
	_ring.visible = f > 0.0
	if _ring.visible:
		_ring.progress = minf(f, 1.0)
		_ring.queue_redraw()

# ---------- приціл, влучання ----------
func hitmark(kill: bool) -> void:
	shot_mark(kill, false)

func shot_mark(kill: bool, head: bool) -> void:
	center.hit_head = head
	center.hit = 1.0
	center.hit_kill = kill
	center.queue_redraw()

func damage_from(angle: float) -> void:
	center.add_damage(-angle)

func near_from(angle: float) -> void:
	center.add_near(-angle)

func crosshair(mode: String, spread: float) -> void:
	if center.mode == mode and absf(center.spread - spread) < 0.0004: return
	center.mode = mode
	center.spread = spread
	center.queue_redraw()

# ---------- відлік ----------
func _make_timer() -> void:
	_timer = PanelContainer.new()
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox = St.tape().duplicate()
	sb.tex = St.tex("tape")
	sb.content_margin_left = 44; sb.content_margin_right = 44; sb.content_margin_top = 6; sb.content_margin_bottom = 8
	_timer.add_theme_stylebox_override("panel", sb)
	_timer_label = St.label("0:00", St.typed(), 50, St.INK)
	_timer_label.material = St.ink()
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.add_child(_timer_label)
	_game.add_child(_timer)
	_timer.anchor_left = 0.5; _timer.anchor_right = 0.5
	_timer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_timer.offset_top = 92
	_hidden(_timer)

func timer(secs: float) -> void:
	if secs < 0.0:
		_timer_v = -1.0
		return
	var s := int(ceilf(secs))
	if s != int(ceilf(_timer_v)) or _timer_v < 0.0:
		_timer_label.text = "%d:%02d" % [s / 60, s % 60]
		_timer_label.add_theme_color_override("font_color", St.INK if s > 15 else St.RED)
	_timer_v = secs

# ---------- назва моменту ----------
func _make_banner() -> void:
	_banner = _layer_node()
	var shade := TextureRect.new()
	shade.texture = St.tex("glow")
	shade.modulate = Color(0, 0, 0, 0.34)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(shade)
	shade.anchor_left = 0.5; shade.anchor_right = 0.5; shade.anchor_top = 0.235; shade.anchor_bottom = 0.235
	shade.offset_left = -900; shade.offset_right = 900; shade.offset_top = -210; shade.offset_bottom = 250
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	_banner.add_child(v)
	v.anchor_left = 0.0; v.anchor_right = 1.0; v.anchor_top = 0.235; v.anchor_bottom = 0.235
	v.offset_top = -110; v.offset_bottom = 130
	_ban_title = St.shadowed(St.label("", St.title(18), 118, St.PALE), 0.85, 4)
	_ban_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ban_title.material = St.ink()
	v.add_child(_ban_title)
	_ban_sub = St.shadowed(St.label("", St.typed(), 32, Color(0.90, 0.86, 0.76)), 0.8, 2)
	_ban_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_ban_sub)
	_hidden(_banner)

func banner(title: String, sub := "") -> void:
	if _ban_tw: _ban_tw.kill()
	_ban_title.text = title.to_upper()
	_ban_sub.text = sub
	_ban_sub.visible_ratio = 0.0
	_banner.visible = _view == 0
	_banner.modulate.a = 0.0
	_ban_tw = create_tween().set_ignore_time_scale(true)
	_ban_tw.tween_property(_banner, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	_ban_tw.tween_property(_ban_sub, "visible_ratio", 1.0, clampf(sub.length() * 0.045, 0.1, 2.2))
	_ban_tw.tween_interval(1.5)
	_ban_tw.tween_property(_banner, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	_ban_tw.tween_callback(_banner.hide)

# ---------- затемнення, кіношні смуги ----------
func fade(to: float, secs: float) -> void:
	if _fade_tw: _fade_tw.kill()
	_fade.visible = true
	if secs <= 0.0:
		_fade.color.a = to
		_fade.visible = to > 0.001
		return
	_fade_tw = create_tween().set_ignore_time_scale(true)
	_fade_tw.tween_property(_fade, "color:a", to, secs).set_trans(Tween.TRANS_SINE)
	if to <= 0.001: _fade_tw.tween_callback(_fade.hide)

func skip_hint(progress: float, key := 0) -> void:
	_skip.visible = progress >= 0.0
	if not _skip.visible: return
	_skip.text = "Тримай %s — пропустити" % {KEY_E: "E", KEY_ENTER: "Enter"}.get(key, "пробіл")
	_progress.size = Vector2(300.0 * progress, 3.0)

func letterbox(on: bool) -> void:
	if not on: skip_hint(-1.0)
	if _lb_tw: _lb_tw.kill()
	_lb_tw = create_tween().set_parallel(true).set_ignore_time_scale(true)
	var h := 112.0 if on else 0.0
	for b in _bars: b.visible = true
	_lb_tw.tween_property(_bars[0], "offset_bottom", h, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lb_tw.tween_property(_bars[1], "offset_top", -h, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lb_tw.tween_property(_game, "modulate:a", 0.0 if on else 1.0, 0.5)
	_lb_tw.tween_property(_subs, "offset_bottom", -26.0 if on else -76.0, 0.9)
	if not on:
		_lb_tw.chain().tween_callback(_bars_off)

func _bars_off() -> void:
	for b in _bars: b.visible = false

func show_fps(on: bool) -> void:
	_fps.visible = on and not _death.visible

func compass(player_yaw: float, target_angle: float, dist: float) -> void:
	if dist < 0.0:
		_vis[comp] = 0.0
		comp.dist = -1.0
		return
	var rel := wrapf(player_yaw - target_angle, -PI, PI)
	# Нагадує про себе, коли гравець довго йде не туди.
	if absf(rel) > 1.7: comp.lost += get_process_delta_time()
	else: comp.lost = 0.0
	if comp.lost > 7.0:
		comp.lost = 0.0
		_wake(comp, 4.0)
	if absf(rel - comp.rel) > 0.004 or absf(dist - comp.dist) > 0.4:
		comp.rel = rel
		comp.dist = dist
		if comp.visible: comp.queue_redraw()

# ---------- смерть ----------
func _make_death() -> void:
	_death = _layer_node()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.016, 0.014, 0.72)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(bg)
	St.full(bg)
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox = St.box("sheet", Vector4(90, 90, 90, 90), St.PAPER).duplicate()
	sb.content_margin_left = 84; sb.content_margin_right = 84; sb.content_margin_top = 60; sb.content_margin_bottom = 64
	paper.add_theme_stylebox_override("panel", sb)
	_death.add_child(paper)
	paper.anchor_left = 0.5; paper.anchor_right = 0.5; paper.anchor_top = 0.5; paper.anchor_bottom = 0.5
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH; paper.grow_vertical = Control.GROW_DIRECTION_BOTH
	paper.custom_minimum_size = Vector2(980, 0)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 20)
	paper.add_child(v)
	var head := St.label("АДРЕСАТ ВИБУВ", St.title(10), 78, St.RED)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.material = St.ink()
	v.add_child(head)
	_death_text = St.label("", St.typed(), 32, St.INK)
	_death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_text.custom_minimum_size.x = 780
	_death_text.material = St.ink()
	v.add_child(_death_text)
	var again := St.label("Будь-яка клавіша — спробувати ще раз", St.sans(0), 25, St.INK_SOFT)
	again.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(again)
	_death.set_meta("paper", paper)
	_hidden(_death)

func death(text: String) -> void:
	if _death_tw: _death_tw.kill()
	_death_tw = create_tween().set_ignore_time_scale(true)
	# Порожній рядок — прибрати.
	if text == "":
		_death_tw.tween_property(_death, "modulate:a", 0.0, 0.4)
		_death_tw.tween_callback(reset)
		return
	if _lb_tw: _lb_tw.kill()
	Voice.stop_all()
	_skip.hide()
	_bars_off()
	_fps.hide()
	_death_tw.set_parallel(true)
	for c in [_game, _subs]:
		_death_tw.tween_property(c, "modulate:a", 0.0, 0.3)
	if _ban_tw: _ban_tw.kill()
	_banner.hide()
	_death_text.text = text
	# Рівні рядки без самотнього слова в кінці.
	var w := St.typed().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	_death_text.custom_minimum_size.x = minf(800.0, w / ceilf(w / 760.0) + 70.0)
	_death_text.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_death.visible = true
	_death.modulate.a = 0.0
	var paper: Control = _death.get_meta("paper")
	paper.offset_left = 0; paper.offset_right = 0; paper.offset_top = 0; paper.offset_bottom = 0
	paper.rotation = deg_to_rad(-1.4)
	_death_tw.tween_property(_death, "modulate:a", 1.0, 0.5)
	Sfx.ui("stamp", -4.0)

func reset() -> void:
	# Стрибок на інший момент: усе зникає одразу, без згасання.
	clear()
	for c in [vitals, ammo, drop, comp, _obj, _prompt, _timer, _tab]: _hidden(c)
	vitals.flash = 0.0
	vitals.ghost = vitals.health
	for r in _sub_rows: r["node"].queue_free()
	_sub_rows.clear()

func clear() -> void:
	# Між моментами: прибрати все тимчасове.
	_restart_watch()
	_tab_t = -1.0
	comp.dist = -1.0
	comp.lost = 0.0
	_danger = false
	if _death_tw:
		_death_tw.kill()
		_death_tw = null
		_game.modulate.a = 1.0
		_subs.modulate.a = 1.0
		_fps.visible = Cfg.show_fps
	for c in _vis: _vis[c] = 0.0
	prompt("")
	timer(-1.0)
	_obj_t = 0.0
	_obj_text = ""
	_gift_hint = false
	center.reset()
	for r in _sub_rows: r["left"] = 0.0
	if _ban_tw: _ban_tw.kill()
	_banner.hide()
	_death.hide()

# ---------- щокадру ----------
func _process(delta: float) -> void:
	var d := minf(delta / maxf(Engine.time_scale, 0.05), 0.1)
	var urgent := Game.playing and not _death.visible and _urgent()
	if urgent and (not _danger or Voice.is_speaking("Орися")): _cut_radio()
	_danger = urgent
	if vitals.health < 0.3 or vitals.rad > 60.0: _wake(vitals, 0.5)
	if ammo.weapon != "" and ammo.mag >= 0 and ammo.mag <= ammo.low(): _wake(ammo, 0.5)
	var who: Player = Game.player
	if drop.using: _wake(drop, 0.8)
	elif drop.have and who and not who.dead and (who.numb > 0.0 or who.cold > 0.25): _wake(drop, 0.8)
	if _vis.get(drop, 0.0) > 0.0: drop.queue_redraw()     # підпис залежить від холоду й здоров'я
	for c in _vis:
		_vis[c] = maxf(_vis[c] - d, 0.0)
		_ease(c, _vis[c] > 0.0, d, 5.0, 1.6)
	_hold_progress()
	_ease(_prompt, _prompt_on, d, 9.0, 9.0)
	_ease(_timer, _timer_v >= 0.0, d, 5.0, 3.0)
	if _obj_t > 0.0:
		_obj_t -= d
		if _obj_label.visible_ratio < 1.0:
			_obj_label.visible_ratio = minf(1.0, _obj_label.visible_ratio + d * 34.0 / maxf(_obj_text.length(), 1.0))
	_remind(delta)
	_ease(_obj, _obj_t > 0.0, d, 6.0, 1.6)
	var pk := move_toward(_obj.modulate.r, 0.83 if Game.moment >= 4 else 0.93, d * 0.5)     # у темряві папір не світить в очі
	_obj.modulate = Color(pk, pk * 0.985, pk * 0.975, _obj.modulate.a)
	_timer.modulate = Color(pk, pk * 0.985, pk * 0.975, _timer.modulate.a)
	if _tab_t > 0.0: _tab_t = maxf(_tab_t - d, 0.0)
	_ease(_tab, _tab_t > 0.0 and _obj_t <= 0.0 and _obj.modulate.a < 0.05, d, 3.0, 2.0)
	var i := 0
	while i < _sub_rows.size():
		var r: Dictionary = _sub_rows[i]
		if r.camp and _camp_far(r.who):
			r.node.queue_free()
			_sub_rows.remove_at(i)
			continue
		r["left"] -= d
		var n: Control = r["node"]
		r["a"] = move_toward(r["a"], 1.0 if r["left"] > 0.0 else 0.0, d * (8.0 if r["left"] > 0.0 else 4.0))
		n.modulate.a = r["a"]
		if r["left"] <= 0.0 and r["a"] <= 0.0:
			n.queue_free()
			_sub_rows.remove_at(i)
			continue
		i += 1
	center.tick(d)
	vitals.tick(d)
	drop.tick(d)
	if _fps.visible:
		_fps_t -= d
		if _fps_t <= 0.0:
			_fps_t = 0.25
			_fps.text = "%d к/с" % Engine.get_frames_per_second()

func _ease(c: Control, on: bool, d: float, fast: float, slow: float) -> void:
	var a := c.modulate.a
	if on:
		if not c.visible:
			c.visible = true
			c.queue_redraw()
		if a < 1.0: c.modulate.a = minf(1.0, a + d * fast)
	elif c.visible:
		a -= d * slow
		c.modulate.a = maxf(a, 0.0)
		if a <= 0.0: c.visible = false
