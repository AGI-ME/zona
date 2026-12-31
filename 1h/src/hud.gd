extends CanvasLayer
# Інтерфейс: показники, субтитри, підказки, пауза з «Моментами»
const INK := Color(0.86, 0.87, 0.80)
const DIM := Color(0.86, 0.87, 0.80, 0.5)
const RUST := Color(0.86, 0.42, 0.20)
const MOSS := Color(0.62, 0.74, 0.42)
const NAMES := ["Початок: зупинка", "1. Завмерть", "2. Лоза", "3. Просіка в руїнах", "4. Луна в амбулаторії", "5. Зворотня злива"]
var font: SystemFont
var bold: SystemFont
var root: Control
var draw_c: Control
var sub_box: VBoxContainer
var hint_l: Label
var obj_l: Label
var obj_t: Label
var timer_l: Label
var title_l: Label
var title_s: Label
var fade_r: ColorRect
var bars: Array[ColorRect] = []
var hurt_r: TextureRect
var menu: Control
var page_main: Control
var page_moments: Control
var page_sound: Control
var hint_t := 0.0
var obj_show := 0.0
var hits := []
var subs := []
var cine := 0.0
var cine_to := 0.0
var _fade_tw: Tween
var _title_tw: Tween
var _hp := 100.0
var _flash := 0.0
var _was_captured := false
var credits_c: Control

func _init():
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

func build():
	font = SystemFont.new(); font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	bold = SystemFont.new(); bold.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"]); bold.font_weight = 700
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new(); th.default_font = font; th.default_font_size = 26; root.theme = th
	add_child(root)
	# рани по краях
	hurt_r = TextureRect.new(); hurt_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new(); g.set_color(0, Color(0.25, 0.02, 0.0, 0.0)); g.set_color(1, Color(0.22, 0.015, 0.0, 0.85)); g.set_offset(0, 0.45)
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.05, 0.5); gt.width = 128; gt.height = 128
	hurt_r.texture = gt; hurt_r.stretch_mode = TextureRect.STRETCH_SCALE; hurt_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hurt_r.mouse_filter = Control.MOUSE_FILTER_IGNORE; hurt_r.modulate.a = 0; root.add_child(hurt_r)
	draw_c = Control.new(); draw_c.set_anchors_preset(Control.PRESET_FULL_RECT); draw_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_c.draw.connect(_draw_hud); root.add_child(draw_c)
	for i in 2:
		var b := ColorRect.new(); b.color = Color.BLACK; b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_right = 1.0
		if i == 1: b.anchor_top = 1.0; b.anchor_bottom = 1.0
		root.add_child(b); bars.append(b)
	fade_r = ColorRect.new(); fade_r.color = Color(0, 0, 0, 0); fade_r.set_anchors_preset(Control.PRESET_FULL_RECT); fade_r.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade_r)
	obj_t = _label("МЕТА", 18, RUST); obj_t.position = Vector2(64, 52); root.add_child(obj_t)
	obj_l = _label("", 25, INK); obj_l.position = Vector2(64, 74); root.add_child(obj_l)
	timer_l = _label("", 54, INK); timer_l.anchor_left = 0.5; timer_l.anchor_right = 0.5; timer_l.offset_left = -200; timer_l.offset_right = 200; timer_l.offset_top = 44
	timer_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(timer_l)
	hint_l = _label("", 25, INK); hint_l.anchor_left = 0.5; hint_l.anchor_right = 0.5; hint_l.anchor_top = 0.66; hint_l.anchor_bottom = 0.66
	hint_l.offset_left = -600; hint_l.offset_right = 600; hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(hint_l)
	sub_box = VBoxContainer.new(); sub_box.anchor_left = 0.5; sub_box.anchor_right = 0.5; sub_box.anchor_top = 1.0; sub_box.anchor_bottom = 1.0
	sub_box.offset_left = -640; sub_box.offset_right = 640; sub_box.offset_top = -260; sub_box.offset_bottom = -92
	sub_box.alignment = BoxContainer.ALIGNMENT_END; sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(sub_box)
	title_l = _label("", 104, INK, true); title_l.set_anchors_preset(Control.PRESET_FULL_RECT); title_l.offset_bottom = -60
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; root.add_child(title_l)
	title_s = _label("", 32, INK); title_s.set_anchors_preset(Control.PRESET_FULL_RECT); title_s.offset_top = 110
	title_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title_s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; root.add_child(title_s)
	title_l.modulate.a = 0; title_s.modulate.a = 0
	_build_menu()
	if not G.game.shot_mode: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _label(t: String, size: int, col: Color, b := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	if b: l.add_theme_font_override("font", bold)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75)); l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ---------- публічне ----------
func enter(m: int, jumped: bool):
	hits.clear(); timer_l.text = ""; _flash = 0.0
	if jumped or m == 0 or m == 6:
		hint_t = 0.0
		for s in subs: if is_instance_valid(s.n): s.n.queue_free()
		subs.clear()
	if m != 6 and is_instance_valid(credits_c): credits_c.queue_free()
	if jumped:
		if _title_tw: _title_tw.kill()
		title_l.modulate.a = 0; title_s.modulate.a = 0
		if m != 0 and m != 6: cinema(false)
		if _fade_tw: _fade_tw.kill()
		if m != 0:
			fade_r.color = Color(0, 0, 0, 0.9); fade(0.0, 0.35)

func subtitle(who: String, text: String, sec := 3.0):
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.scroll_active = false
	r.custom_minimum_size.x = 1240; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 29); r.add_theme_font_size_override("bold_font_size", 29)
	r.add_theme_font_override("normal_font", font); r.add_theme_font_override("bold_font", bold)
	r.add_theme_color_override("default_color", INK); r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); r.add_theme_constant_override("outline_size", 7)
	r.text = "[center]%s%s[/center]" % ["[color=#%s][b]%s:[/b][/color] " % [_who_col(who).to_html(false), who] if who != "" else "", text]
	h.add_child(r); sub_box.add_child(h)
	subs.append({n = h, t = maxf(sec, 1.2)+0.35, who = who})
	while subs.size() > 3:
		var o = subs.pop_front()
		if is_instance_valid(o.n): o.n.queue_free()

func _who_col(w: String) -> Color:
	if w == "": return INK
	return Color.from_hsv(fmod(absf(float(w.hash() % 997))/997.0*0.45+0.02, 1.0), 0.38, 0.86)

func hint(text: String, sec := 3.0):
	hint_l.text = text; hint_t = sec if text != "" else 0.0

func objective(text: String):
	if obj_l.text == text: obj_show = maxf(obj_show, 3.0); return
	obj_l.text = text; obj_show = 9.0

func damage(from_pos):
	_flash = minf(_flash+0.45, 0.9)
	if from_pos is Vector3: hits.append({p = from_pos, t = 1.1})

func set_timer(sec: float):
	if sec < 0.0: timer_l.text = ""; return
	timer_l.text = "%02d:%02d" % [int(sec)/60, int(sec)%60]
	timer_l.add_theme_color_override("font_color", RUST if sec < 15.0 and fmod(sec, 1.0) > 0.5 else INK)

func fade(alpha: float, sec := 0.5, col := Color.BLACK):
	if _fade_tw: _fade_tw.kill()
	var c := col; c.a = fade_r.color.a
	fade_r.color = c; c.a = alpha
	if sec <= 0.0: fade_r.color = c; return
	_fade_tw = create_tween(); _fade_tw.tween_property(fade_r, "color", c, sec)

func cinema(on: bool): cine_to = 1.0 if on else 0.0

func title(text: String, sub := "", sec := 5.0):
	title_l.text = text; title_s.text = sub
	if _title_tw: _title_tw.kill()
	_title_tw = create_tween()
	_title_tw.tween_property(title_l, "modulate:a", 1.0, 1.4)
	_title_tw.parallel().tween_property(title_s, "modulate:a", 1.0, 2.2)
	_title_tw.tween_interval(sec)
	_title_tw.tween_property(title_l, "modulate:a", 0.0, 1.4)
	_title_tw.parallel().tween_property(title_s, "modulate:a", 0.0, 1.0)

func credits(text: String, sec := 26.0):
	if is_instance_valid(credits_c): credits_c.queue_free()
	credits_c = Control.new(); credits_c.set_anchors_preset(Control.PRESET_FULL_RECT); credits_c.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(credits_c)
	root.move_child(credits_c, menu.get_index())
	var l := _label(text, 24, INK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.anchor_left = 0.0; l.anchor_right = 1.0; l.offset_top = 1080; credits_c.add_child(l)
	await get_tree().process_frame
	if not is_instance_valid(l): return
	var tw := credits_c.create_tween(); tw.tween_property(l, "position:y", -l.size.y-60.0, sec)

func needle(_a = 0.0, _p = 0.0): pass

# ---------- малювання ----------
func _process(d):
	if draw_c == null: return
	cine = move_toward(cine, cine_to, d*1.8)
	var bh := root.size.y*0.105*cine
	bars[0].offset_bottom = bh; bars[1].offset_top = -bh
	sub_box.offset_bottom = -92.0-(bh+22.0-92.0)*cine if cine > 0.0 else -92.0
	sub_box.offset_top = sub_box.offset_bottom-168.0
	hint_t -= d; hint_l.modulate.a = clampf(hint_t*2.5, 0.0, 1.0)
	if not get_tree().paused: obj_show -= d
	var oa := clampf(obj_show, 0.0, 1.0)*(1.0-cine)
	if Input.is_key_pressed(KEY_TAB): oa = 1.0
	obj_l.modulate.a = oa; obj_t.modulate.a = oa if obj_l.text != "" else 0.0
	timer_l.modulate.a = 1.0-cine
	var i := 0
	while i < subs.size():
		var s = subs[i]
		if not get_tree().paused: s.t -= d
		if s.t <= 0.0:
			if is_instance_valid(s.n): s.n.queue_free()
			subs.remove_at(i)
		else:
			s.n.modulate.a = clampf(s.t*4.0, 0.0, 1.0); i += 1
	for x in hits: x.t -= d
	hits = hits.filter(func(x): return x.t > 0.0)
	_flash = move_toward(_flash, 0.0, d*0.9)
	var hp := float(pv("hp", 100.0))
	_hp = lerpf(_hp, hp, minf(1.0, d*6.0))
	var low := clampf((45.0-hp)/45.0, 0.0, 1.0)
	hurt_r.modulate.a = clampf(_flash+low*(0.55+0.15*sin(G.t*5.0)), 0.0, 1.0)*(1.0-cine*0.8)
	draw_c.queue_redraw()

func pv(k: String, def):
	if G.player == null: return def
	var v = G.player.get(k)
	return def if v == null else v

func _draw_hud():
	var a := 1.0-cine
	if a <= 0.01 or menu.visible: return
	var s := draw_c.size
	var c := s*0.5
	var ink := Color(INK, 0.9*a); var dim := Color(INK, 0.28*a); var sh := Color(0, 0, 0, 0.45*a)
	# приціл
	var aim := float(pv("aim_amount", 0.0))
	if not bool(pv("frozen", false)):
		var ca := Color(INK, 0.75*a*(1.0-aim))
		draw_c.draw_circle(c, 2.6, Color(0, 0, 0, 0.5*a*(1.0-aim))); draw_c.draw_circle(c, 1.6, ca)
	# здоров'я: лінія пульсу
	var x0 := 64.0; var y0 := s.y-74.0; var w := 300.0
	var mx := float(pv("max_hp", 100.0))
	var frac := clampf(_hp/100.0, 0.0, 1.0)
	draw_c.draw_rect(Rect2(x0-14, y0-34, w+112, 74), Color(0.02, 0.025, 0.02, 0.33*a))
	var pts := PackedVector2Array(); var n := 60
	for i in n+1:
		var u := float(i)/n
		var beat := fmod(u*3.0-G.t*(0.55+0.9*(1.0-frac)), 1.0); if beat < 0.0: beat += 1.0
		var y := 0.0
		if beat > 0.42 and beat < 0.58: y = -sin((beat-0.42)/0.16*TAU)*9.0
		pts.append(Vector2(x0+u*w, y0-6.0+y))
	var cut := int(n*frac)
	if cut > 0: draw_c.draw_polyline(pts.slice(0, cut+1), Color(RUST if frac < 0.35 else INK, 0.95*a), 2.2, true)
	if cut < n: draw_c.draw_polyline(pts.slice(cut), dim, 1.2, true)
	if mx < 100.0: draw_c.draw_line(Vector2(x0+w*mx/100.0, y0-22), Vector2(x0+w*mx/100.0, y0+8), Color(RUST, 0.9*a), 2.0)
	draw_c.draw_string(bold, Vector2(x0+w+18, y0+2), str(int(ceil(_hp))), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
	# радіація — поділки
	var rad := float(pv("rad", 0.0))
	for i in 25:
		var on := rad > i*4.0
		var col := Color(MOSS.lerp(RUST, i/25.0), 0.95*a) if on else Color(INK, 0.16*a)
		draw_c.draw_rect(Rect2(x0+i*12.0, y0+16, 8, 10 if on else 5), col)
	draw_c.draw_string(font, Vector2(x0+w+18, y0+27), "%d Р" % int(rad), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(MOSS, (0.4+minf(rad, 60.0)*0.01)*a))
	var st := float(pv("stamina", 1.0)); if st > 1.0: st /= 100.0
	if st < 0.98: draw_c.draw_line(Vector2(x0, y0+34), Vector2(x0+w*st, y0+34), Color(INK, 0.6*a), 2.0)
	# зброя
	var xr := s.x-64.0
	draw_c.draw_rect(Rect2(xr-250, y0-34, 264, 74), Color(0.02, 0.025, 0.02, 0.33*a))
	var wn := str(pv("weapon_name", ""))
	var mag := int(pv("ammo_mag", -1))
	if mag >= 0 and wn != "":
		var t1 := "%d" % mag
		draw_c.draw_string(bold, Vector2(xr-240, y0+6), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(RUST, a) if mag == 0 else ink)
		draw_c.draw_string(font, Vector2(xr-240+t1.length()*25+10, y0+6), "/ %d" % int(pv("ammo_reserve", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(INK, 0.6*a))
	draw_c.draw_string(font, Vector2(xr-240, y0+30), wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(INK, 0.75*a))
	draw_c.draw_string(font, Vector2(xr-150, y0-10), "шишки %d" % int(pv("cones", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 150, 20, Color(INK, 0.8*a))
	draw_c.draw_string(font, Vector2(xr-150, y0+12), "аптечки %d" % int(pv("medkits", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 150, 20, Color(INK, 0.8*a))
	if bool(pv("has_find", false)):
		var pulse := 0.65+0.35*sin(G.t*2.2)
		draw_c.draw_string(bold, Vector2(xr-150, y0-42), "Q вчорашок", HORIZONTAL_ALIGNMENT_RIGHT, 150, 19, Color(1.0, 0.72, 0.35, pulse*a))
	# напрям влучання
	if G.player and G.player is Node3D:
		var cam := get_viewport().get_camera_3d()
		if cam:
			for x in hits:
				var l: Vector3 = cam.global_transform.basis.inverse()*(x.p-cam.global_position)
				var ang := atan2(l.x, -l.z)-PI/2
				draw_c.draw_arc(c, 190.0, ang-0.28, ang+0.28, 18, Color(0.8, 0.16, 0.06, clampf(x.t, 0, 1)*0.8*a), 9.0, true)

# ---------- пауза ----------
func _btn(t: String, cb: Callable, size := 34) -> Button:
	var b := Button.new(); b.text = t; b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(INK, 0.78)); b.add_theme_color_override("font_hover_color", RUST)
	b.add_theme_color_override("font_focus_color", INK); b.add_theme_color_override("font_pressed_color", RUST)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): _snd("ui_click"); cb.call())
	b.mouse_entered.connect(func(): _snd("ui_hover"))
	return b

func _snd(n: String):
	if G.sfx and G.sfx.has_method("play"): G.sfx.play(n)

func _build_menu():
	menu = Control.new(); menu.set_anchors_preset(Control.PRESET_FULL_RECT); menu.visible = false; root.add_child(menu)
	var bg := ColorRect.new(); bg.color = Color(0.015, 0.02, 0.018, 0.82); bg.set_anchors_preset(Control.PRESET_FULL_RECT); menu.add_child(bg)
	var line := ColorRect.new(); line.color = RUST; line.position = Vector2(150, 176); line.size = Vector2(4, 720); menu.add_child(line)
	var t := _label("МОКРИЙ КУТ", 72, INK, true); t.position = Vector2(184, 160); menu.add_child(t)
	var st := _label("пауза", 24, DIM); st.position = Vector2(188, 246); menu.add_child(st)
	page_main = _page(); page_moments = _page(); page_sound = _page()
	page_main.add_child(_btn("Продовжити", close_menu))
	page_main.add_child(_btn("Моменти", func(): _show(page_moments)))
	page_main.add_child(_btn("Гучність і миша", func(): _show(page_sound)))
	page_main.add_child(_btn("Почати спочатку   F6", func(): close_menu(); G.game.jump(0)))
	page_main.add_child(_btn("Вийти з гри", func(): get_tree().quit()))
	for i in range(1, 6):
		page_moments.add_child(_btn("%s   F%d" % [NAMES[i], i], func(): close_menu(); G.game.jump(i)))
	page_moments.add_child(_btn("%s   F6" % NAMES[0], func(): close_menu(); G.game.jump(0)))
	page_moments.add_child(_btn("Назад", func(): _show(page_main), 28))
	for r in [["Загальна гучність", "Master", 1.0], ["Світ", "World", 1.0], ["Голоси", "Voice", 1.0], ["Музика", "Music", 1.0]]:
		_slider(r[0], r[2], func(v): _vol(r[1], v))
	_slider("Чутливість миші", 0.5, func(v): if G.player: G.player.set("sens", 0.0006+0.0032*v))
	page_sound.add_child(_btn("Назад", func(): _show(page_main), 28))
	var help := _label("WASD  рух     Shift  біг     Ctrl  присісти     ЛКМ  постріл     ПКМ  прицілитись     R  перезарядити\nG  кинути шишку     E  взяти     F  ліхтар     H  аптечка     Q  вчорашок     1–4  що в руках     Tab  мета", 21, DIM)
	help.anchor_top = 1.0; help.anchor_bottom = 1.0; help.offset_left = 188; help.offset_top = -130; menu.add_child(help)
	_show(page_main)

func _page() -> VBoxContainer:
	var v := VBoxContainer.new(); v.position = Vector2(176, 330); v.custom_minimum_size.x = 760; v.add_theme_constant_override("separation", 10); menu.add_child(v)
	return v

func _slider(t: String, v: float, cb: Callable):
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 24)
	var l := _label("  "+t, 27, INK); l.custom_minimum_size.x = 320; h.add_child(l)
	var s := HSlider.new(); s.min_value = 0; s.max_value = 1; s.step = 0.01; s.value = v; s.custom_minimum_size = Vector2(360, 40); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(cb); h.add_child(s); page_sound.add_child(h)

func _vol(bus: String, v: float):
	if G.sfx and G.sfx.has_method("set_volume"): G.sfx.set_volume(bus, v); return
	var i := AudioServer.get_bus_index(bus)
	if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))

func _show(p: Control):
	for q in [page_main, page_moments, page_sound]: q.visible = q == p

func open_menu():
	if menu.visible: return
	menu.visible = true; _show(page_main); get_tree().paused = true
	sub_box.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_menu():
	if not menu.visible: return
	menu.visible = false; get_tree().paused = false; sub_box.visible = true
	if not G.game.shot_mode: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(e):
	if menu == null: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not menu.visible: open_menu()
		elif page_main.visible: close_menu()
		else: _show(page_main)
	if e is InputEventMouseButton and e.pressed and not menu.visible and not G.game.shot_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(w):
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT and menu and G.game and G.game.ready_done and not G.game.shot_mode and not G.game.args.has("moment"): open_menu()
