extends Control

const St := preload("res://ui/style.gd")
const NOTES := [
	"Тату, в нас море. Кімната з вікном на схід, байки твої тут слухатимуть. Кришок не бери.\nОля",
	"Ганно, синю нитку дістав, цілу бобіну. На Покрову привезу.\nСтепан",
	"Миколо, не ходи по ту краплю. Краще приїдь застуджений, ніж ніякий.\nВіра",
	"Андрію, вертай без грошей. Хата стоїть, нога загоїться.\nМама",
	"Остапе Григоровичу, я вже граю двома руками. Ліва запізнюється, як у вас.\nКатруся, 3-Б"
]
const TO := ["Бубликові,\nбіля вогнища", "Комірниці Ганні", "Миколі з насосної", "Андрієві,\nавтобаза", "О. Г. Вербицькому,\nшкола"]
var left := 0.0
var note: Label
var address: Label

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(980, 620)
	pivot_offset = size * 0.5
	rotation = -0.026
	note = _writing(Vector2(63, 68), Vector2(438, 480), 41)
	address = _writing(Vector2(566, 302), Vector2(362, 210), 36)
	get_viewport().size_changed.connect(_place)
	_place()
	hide()

func _writing(at: Vector2, area: Vector2, fs: int) -> Label:
	var l := St.label("", St.hand(), fs, St.BLUE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = at
	l.size = area
	add_child(l)
	return l

func _place() -> void:
	var view := get_viewport_rect().size
	scale = Vector2.ONE * minf(view.y * 0.6 / size.y, view.x * 0.94 / size.x)
	position = (view - size) * 0.5

func open(id: int) -> void:
	note.text = NOTES[id - 1]
	address.text = TO[id - 1]
	left = 6.0
	show()

func _input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_E or ev.keycode == KEY_E):
		hide()
		get_viewport().set_input_as_handled()

func _process(d: float) -> void:
	if not visible: return
	left -= d
	if left <= 0.0 or Game.player.dead or not Game.playing: hide()

func _draw() -> void:
	draw_texture_rect(St.tex("glow"), Rect2(-95, -60, 1170, 760), false, Color(0, 0, 0, 0.82))
	draw_style_box(St.box("sheet", Vector4(90, 90, 90, 90), St.PAPER), Rect2(Vector2.ZERO, size))
	var line := Color(St.BLUE, 0.4)
	draw_line(Vector2(529, 64), Vector2(529, 550), line, 2)
	for y in [353, 410, 467]:
		draw_line(Vector2(562, y), Vector2(915, y), line, 1.5)
	draw_string(St.typed(false), Vector2(566, 278), "Кому", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, St.BLUE)
	var stamp := Rect2(796, 60, 117, 142)
	draw_rect(stamp, St.PALE)
	draw_rect(stamp.grow(-7), St.RED)
	draw_rect(stamp.grow(-13), St.PAPER, false, 2)
	for i in 14:
		for x in [796, 913]: draw_circle(Vector2(x, 66 + i * 10), 3, St.PAPER)
	draw_string(St.title(), Vector2(816, 138), "5", HORIZONTAL_ALIGNMENT_CENTER, 76, 60, St.PALE)
	draw_string(St.typed(), Vector2(816, 174), "ПОШТА", HORIZONTAL_ALIGNMENT_CENTER, 76, 22, St.PALE)
	draw_string(St.typed(false), Vector2(566, 556), "E — сховати", HORIZONTAL_ALIGNMENT_RIGHT, 349, 22, Color(St.INK, 0.62))
	draw_texture_rect(St.tex("postmark"), Rect2(611, 88, 303, 152), false, Color(St.INK, 0.78))
