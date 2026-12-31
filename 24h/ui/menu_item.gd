extends Control
# Пункт меню: друкований рядок; вибраний — на приклеєній телеграфній стрічці.
signal pressed
const St := preload("res://ui/style.gd")
var text := "" : set = _set_text
var fs := 40
var ink := false            # true — лежить на папері, false — просто поверх гри
var center := false
var disabled := false
var _k := 0.0
var _down := false
var _tilt := 0.0

func setup(t: String, font_size := 40, on_paper := false, centered := false) -> Control:
	fs = font_size
	ink = on_paper
	center = centered
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tilt = deg_to_rad((hash(t) % 100) / 100.0 * 1.1 - 0.55)
	_set_text(t)
	return self

func _set_text(t: String) -> void:
	text = t
	var w := St.typed().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	custom_minimum_size = Vector2(w + 76.0, fs * 1.62)
	queue_redraw()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER:
			if not has_focus() and is_visible_in_tree(): grab_focus()
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			set_process(true)

func _process(d: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	_k = move_toward(_k, to, d / maxf(Engine.time_scale, 0.05) * (7.0 if to > 0.0 else 9.0))
	queue_redraw()
	if _k == to: set_process(false)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed: _down = true
		elif _down:
			_down = false
			if Rect2(Vector2.ZERO, size).has_point(ev.position): _go()
		accept_event()
	elif ev.is_action_pressed("ui_accept") and not ev.is_echo():
		accept_event()
		_go()

func _go() -> void:
	if not disabled: pressed.emit()

func _draw() -> void:
	var f: Font = St.typed()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var h := size.y
	var e := 1.0 - pow(1.0 - _k, 3.0)
	var x := (size.x - tw - 76.0) * 0.5 if center else 0.0
	var base := h * 0.5 + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	if _k > 0.01:
		draw_set_transform(Vector2(x, h * 0.5), _tilt * e, Vector2.ONE)
		var r := Rect2(0, -h * 0.5 + 2.0, maxf(130.0, (tw + 76.0) * e), h - 4.0)
		var g: Texture2D = St.tex("glow")
		if g: draw_texture_rect(g, r.grow_individual(22, 8, 22, 18), false, Color(0, 0, 0, (0.30 if ink else 0.5) * e))
		draw_style_box(St.tape(), r)
		draw_set_transform(Vector2(x, h * 0.5), _tilt * e, Vector2.ONE)
		base -= h * 0.5
	else:
		draw_set_transform(Vector2(x, 0))
	var c: Color = (St.INK if ink else St.PALE).lerp(St.INK, e)
	if disabled: c.a = 0.4
	var p := Vector2(38.0, base)
	if not ink and _k < 0.99:
		draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.02, 0.02, 0.02, 0.45 * (1.0 - e)))
		draw_string(f, p + Vector2(0, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * (1.0 - e)))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
	draw_set_transform(Vector2.ZERO)
