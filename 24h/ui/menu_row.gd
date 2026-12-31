extends Control
# Рядок бланка налаштувань: вибір зі списку, повзунок або «так/ні». Миша, стрілки, Enter.
signal changed(v: Variant)
signal released           # повзунок відпущено (для дорогих змін)
signal hint(text: String)
const St := preload("res://ui/style.gd")
const H := 58.0
var title := ""
var kind := "choice"       # choice, slider, toggle
var options: Array = []    # підписи
var values: Array = []     # їхні значення
var value: Variant
var lo := 0.0
var hi := 1.0
var step := 0.05
var fmt := Callable()
var tip := ""
var ctl_w := 330.0
var _drag := false
var _hover := -1

func setup(t: String, k: String, v: Variant, tip_ := "") -> Control:
	title = t; kind = k; value = v; tip = tip_
	custom_minimum_size = Vector2(620, H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	return self

func choice(opts: Array, vals: Array) -> Control:
	options = opts; values = vals
	return self

func slide(a: float, b: float, s: float, f: Callable) -> Control:
	lo = a; hi = b; step = s; fmt = f
	return self

func put(v: Variant) -> void:
	value = v
	queue_redraw()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER:
			if not has_focus() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): grab_focus()
		NOTIFICATION_MOUSE_EXIT:
			_hover = -1
			queue_redraw()
		NOTIFICATION_FOCUS_ENTER:
			hint.emit(tip)
			queue_redraw()
		NOTIFICATION_FOCUS_EXIT:
			queue_redraw()

func _index() -> int:
	# Найближче значення: збережене число могло бути поза списком.
	var best := 0
	for i in values.size():
		if absf(float(values[i]) - float(value)) < absf(float(values[best]) - float(value)): best = i
	return best

func _shift(d: int) -> void:
	var old: Variant = value
	match kind:
		"choice":
			value = values[clampi(_index() + d, 0, values.size() - 1)]
		"slider":
			value = clampf(snappedf(float(value) + step * d, step), lo, hi)
		"toggle":
			value = not value
	if value != old:
		if kind != "slider": Sfx.ui("ui_move", -8.0, 1.15)
		changed.emit(value)
		released.emit()
	queue_redraw()

func _slider_rect() -> Rect2:
	return Rect2(size.x - ctl_w, size.y * 0.5, ctl_w - 92.0, 0)

func _set_x(x: float) -> void:
	var r := _slider_rect()
	var v := snappedf(lerpf(lo, hi, clampf((x - r.position.x) / r.size.x, 0.0, 1.0)), step)
	if v != value:
		value = v
		changed.emit(value)
		queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_left", true):
		accept_event(); _shift(-1)
	elif ev.is_action_pressed("ui_right", true):
		accept_event(); _shift(1)
	elif ev.is_action_pressed("ui_accept") and not ev.is_echo():
		accept_event()
		if kind == "choice":
			var i := _index()
			value = values[(i + 1) % values.size()]
			Sfx.ui("ui_move", -8.0, 1.15)
			changed.emit(value); released.emit(); queue_redraw()
		elif kind == "toggle": _shift(1)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if ev.pressed:
			if not has_focus(): grab_focus()
			if kind == "slider":
				if ev.position.x > size.x - ctl_w - 24.0:
					_drag = true
					_set_x(ev.position.x)
			elif kind == "toggle": _shift(1)
			elif ev.position.x > size.x - ctl_w: _shift(-1 if ev.position.x < size.x - ctl_w * 0.5 else 1)
		elif _drag:
			_drag = false
			released.emit()
	elif ev is InputEventMouseMotion:
		if _drag: _set_x(ev.position.x)
		elif kind == "choice":
			var h := -1 if ev.position.x < size.x - ctl_w else (0 if ev.position.x < size.x - ctl_w * 0.5 else 1)
			if h != _hover:
				_hover = h
				queue_redraw()

func _draw() -> void:
	var f: Font = St.typed()
	var on := has_focus()
	var fs := 27
	var mid := size.y * 0.5
	var base := mid + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	if on:
		draw_rect(Rect2(-18, 5, size.x + 36, size.y - 10), Color(0.42, 0.30, 0.16, 0.16))
		draw_rect(Rect2(-18, 5, 5, size.y - 10), St.RED)
	draw_string(f, Vector2(0, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, St.INK)
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cx := size.x - ctl_w
	# крапкова лінійка бланка
	var x := tw + 16.0
	while x < cx - 14.0:
		draw_rect(Rect2(x, base - 2.0, 2, 2), Color(St.INK, 0.4))
		x += 9.0
	match kind:
		"slider":
			var r := _slider_rect()
			var t := inverse_lerp(lo, hi, float(value))
			draw_line(Vector2(r.position.x, mid), Vector2(r.end.x, mid), Color(St.INK, 0.45), 2.0)
			for i in 11:
				var tx := r.position.x + r.size.x * i / 10.0
				draw_line(Vector2(tx, mid + 5), Vector2(tx, mid + (12 if i % 5 == 0 else 9)), Color(St.INK, 0.4), 1.5)
			draw_line(Vector2(r.position.x, mid), Vector2(r.position.x + r.size.x * t, mid), St.INK, 5.0)
			var hx := r.position.x + r.size.x * t
			var hc: Color = St.RED if on else St.INK
			draw_colored_polygon(PackedVector2Array([Vector2(hx - 8, mid - 14), Vector2(hx + 8, mid - 14), Vector2(hx + 8, mid + 3), Vector2(hx, mid + 13), Vector2(hx - 8, mid + 3)]), hc)
			draw_string(f, Vector2(size.x - 84.0, base), fmt.call(value), HORIZONTAL_ALIGNMENT_RIGHT, 84, fs, St.INK)
		"toggle":
			var b := Rect2(size.x - 36, mid - 16, 32, 32)
			draw_rect(b, St.INK, false, 2.5)
			if value:
				# хрестик друкарською «х», як у бланках
				draw_line(b.position + Vector2(6, 6), b.end - Vector2(6, 6), St.RED if on else St.INK, 4.0, true)
				draw_line(b.position + Vector2(26, 6), b.position + Vector2(6, 26), St.RED if on else St.INK, 4.0, true)
			draw_string(f, Vector2(cx, base), "так" if value else "ні", HORIZONTAL_ALIGNMENT_RIGHT, ctl_w - 52, fs, St.INK)
		"choice":
			var i := _index()
			draw_string(f, Vector2(cx + 30, base), options[i], HORIZONTAL_ALIGNMENT_CENTER, ctl_w - 60, fs, St.INK)
			for s in 2:
				var can := i > 0 if s == 0 else i < values.size() - 1
				var ax := cx + 14.0 if s == 0 else size.x - 14.0
				var sg := -1.0 if s == 0 else 1.0
				var ac := Color(St.RED if on and can else St.INK, (1.0 if _hover == s else 0.8) if can else 0.22)
				draw_colored_polygon(PackedVector2Array([Vector2(ax + 9 * sg, mid), Vector2(ax - 6 * sg, mid - 10), Vector2(ax - 6 * sg, mid + 10)]), ac)
