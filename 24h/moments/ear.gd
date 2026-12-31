extends Control
# Наскільки тебе чути: дуги довкола крапки. Бліді — ти просто шумиш; руді — він почув; червоні — іде сюди.
# У схованці замість дуг тане кільце — запас подиху. Жодних чисел.
var loud := 0.0         # 0..1, свіжий шум листоноші
var heard := 0.0        # 0..1, чи почув Тапер
var alarm := 0.0        # 0..1, підозра
var air := -1.0         # запас подиху 0..1, −1 — не в схованці
var holding := false
var shown := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func noise(l: float) -> void: loud = maxf(loud, clampf(sqrt(l / 60.0), 0.0, 1.0))

func tick(d: float, on: bool) -> void:
	loud = move_toward(loud, 0.0, d * (0.55 if loud > 0.45 else 0.35))
	heard = move_toward(heard, 0.0, d * 0.7)
	shown = move_toward(shown, 1.0 if on else 0.0, d * 3.0)
	visible = shown > 0.01
	if visible: queue_redraw()

func _draw() -> void:
	var s := size
	var c := Vector2(s.x * 0.5, s.y - 96.0)
	var pale := Color(0.80, 0.77, 0.68)
	var hot := pale.lerp(Color(0.86, 0.50, 0.18), clampf(heard * 1.6, 0.0, 1.0)).lerp(Color(0.80, 0.16, 0.10), clampf(maxf(alarm - 0.35, 0.0) * 1.6, 0.0, 1.0))
	if air >= 0.0:
		draw_arc(c, 17.0, 0.0, TAU, 40, Color(0, 0, 0, 0.35 * shown), 5.0, true)
		draw_arc(c, 17.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(air, 0.001), 40, Color(hot, (0.95 if holding else 0.5) * shown), 3.0, true)
		draw_circle(c, 3.0 if holding else 5.0, Color(hot, 0.8 * shown))
		return
	draw_circle(c, 3.2, Color(0, 0, 0, 0.4 * shown))
	draw_circle(c, 2.4, Color(hot, (0.55 + 0.45 * maxf(loud, heard)) * shown))
	for i in 4:
		var k := clampf(loud * 4.4 - i, 0.0, 1.0)
		var base := 0.10 if i < 3 else 0.0
		var a := maxf(base, k * 0.95) * shown
		if a <= 0.01: continue
		var r := 13.0 + i * 10.0
		for side in [0.0, PI]:
			draw_arc(c, r, side - 0.62, side + 0.62, 14, Color(0, 0, 0, a * 0.4), 5.0, true)
			draw_arc(c, r, side - 0.62, side + 0.62, 14, Color(hot, a), 2.6, true)
