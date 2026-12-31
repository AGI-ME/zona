extends Control
# Поштова марка «Моментів»: зубчики й друк — у шейдері, картинка — res://ui/stamps/<n>.png|jpg.
signal pressed(n: int)
const St := preload("res://ui/style.gd")
const SIZE := Vector2(492, 338)
const TONE := [Color(0.42, 0.30, 0.18), Color(0.20, 0.31, 0.38), Color(0.24, 0.33, 0.20), Color(0.45, 0.24, 0.15), Color(0.25, 0.22, 0.34), Color(0.50, 0.14, 0.11)]
var n := 0
var _body: Control
var _pic: TextureRect
var _shadow: TextureRect
var _mark: TextureRect
var _k := 0.0
var _rest := 0.0
var _down := false
var _done := false

func setup(i: int, caption: String) -> Control:
	n = i
	custom_minimum_size = SIZE
	pivot_offset = SIZE * 0.5
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_rest = deg_to_rad([-0.9, 0.6, -0.4, 0.8, -0.7, 0.5][i % 6])
	_shadow = TextureRect.new()
	_shadow.texture = St.tex("glow")
	_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shadow.modulate = Color(0, 0, 0, 0.8)
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shadow)
	_body = Control.new()
	_body.size = SIZE
	_body.pivot_offset = SIZE * 0.5
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_pic.size = SIZE
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ext in ["png", "jpg", "webp"]:
		var p := "res://ui/stamps/%d.%s" % [i, ext]
		if ResourceLoader.exists(p):
			_pic.texture = load(p)
			break
	if _pic.texture == null:
		var im := Image.create(8, 8, false, Image.FORMAT_RGB8)
		im.fill(TONE[i % 6])
		_pic.texture = ImageTexture.create_from_image(im)
	var m: ShaderMaterial = St.shader_mat("stamp.gdshader")
	if m:
		m.set_shader_parameter("size_px", SIZE)
		m.set_shader_parameter("tone", TONE[i % 6])
		m.set_shader_parameter("paper_tex", St.tex("paper"))
		m.set_shader_parameter("seed", float(i) * 3.7)
		_pic.material = m
	_body.add_child(_pic)
	var name_l := St.label(caption, St.typed(), 25, TONE[i % 6].darkened(0.35))
	_body.add_child(name_l)
	name_l.position = Vector2(29, SIZE.y - 57)
	var cost := St.label(["лист", "1 к.", "2 к.", "3 к.", "4 к.", "5 к."][i % 6], St.typed(), 25, TONE[i % 6].darkened(0.35))
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body.add_child(cost)
	cost.position = Vector2(SIZE.x - 150, SIZE.y - 57)
	cost.size = Vector2(121, 30)
	_mark = TextureRect.new()
	_mark.texture = St.tex("postmark")
	_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mark.size = Vector2(430, 215)
	_mark.pivot_offset = Vector2(110, 108)
	_mark.position = Vector2(150, 70)
	_mark.rotation = deg_to_rad(-9.0)
	_mark.modulate = Color(0.86, 0.20, 0.13, 0.95)
	_mark.visible = false
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_mark)
	_pose()
	return self

func _pose() -> void:
	var e := smoothstep(0.0, 1.0, _k)
	_body.rotation = _rest * (1.0 - e)
	_body.scale = Vector2.ONE * (1.0 + 0.055 * e)
	_body.position = Vector2(0, -7.0 * e)
	var g := 16.0 + 26.0 * e
	_shadow.position = Vector2(-g, -g + 12.0 + 14.0 * e)
	_shadow.size = SIZE + Vector2(g, g) * 2.0
	z_index = 2 if _k > 0.0 else 0
	if _pic.material: _pic.material.set_shader_parameter("lit", e)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER:
			if not has_focus(): grab_focus()
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			set_process(true)

func _process(d: float) -> void:
	if _body == null: return
	var to := 1.0 if has_focus() else 0.0
	_k = move_toward(_k, to, d / maxf(Engine.time_scale, 0.05) * 6.0)
	_pose()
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
	if _done: return
	_done = true
	# Штемпель: згори вниз, короткий удар, марка здригається.
	_mark.visible = true
	_mark.scale = Vector2.ONE * 1.7
	_mark.modulate.a = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_mark, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_mark, "modulate:a", 0.9, 0.09)
	tw.tween_callback(func() -> void: Sfx.ui("stamp", -2.0))
	tw.tween_property(_body, "position", Vector2(0, 5), 0.04)
	tw.tween_property(_body, "position", Vector2(0, -3), 0.10)
	tw.tween_interval(0.34)
	tw.tween_callback(func() -> void: pressed.emit(n))

func show_mark() -> void:
	# Для знімків.
	_mark.visible = true
