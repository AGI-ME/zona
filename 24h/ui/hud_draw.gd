extends Control
# Намальовані частини HUD: приціл, стан здоров'я, набої, указівник, Невпадь.
const St := preload("res://ui/style.gd")
var kind := ""
var progress := 0.0
# приціл
var mode := "none"
var spread := 0.0
var hit := 0.0
var hit_kill := false
var hit_head := false
var hits := []           # [кут, залишок]
# стан
var health := 1.0
var ghost := 1.0         # світлий слід щойно втраченого
var flash := 0.0
var rad := 0.0
var items := [0, 0, 0]
var gift := ""
var bump := [0.0, 0.0, 0.0]
# набої
var mag := -1
var reserve := 0
var weapon := ""
# Невпадь
var have := false
var using := false
var phase := 0.0
# указівник
var rel := 0.0
var dist := -1.0
var lost := 0.0

func _init(k := "") -> void:
	kind = k

func reset() -> void:
	hits.clear()
	hit = 0.0
	mode = "none"
	queue_redraw()

func low() -> int:
	return 1 if weapon != "" and reserve + mag > 0 else 0

func add_near(a: float) -> void:
	if hits.size() > 5: hits.pop_front()
	hits.append([a, 0.45, true])

func add_damage(a: float) -> void:
	for h in hits:
		if h.size() > 2: continue
		if absf(wrapf(h[0] - a, -PI, PI)) < 0.35:
			h[1] = 1.0
			return
	if hits.size() > 5: hits.pop_front()
	hits.append([a, 1.0])

func tick(d: float) -> void:
	match kind:
		"center":
			var ch := false
			if hit > 0.0:
				hit = maxf(0.0, hit - d * (2.2 if hit_kill else 4.5))
				ch = true
			for i in range(hits.size() - 1, -1, -1):
				hits[i][1] -= d * 0.75
				if hits[i][1] <= 0.0: hits.remove_at(i)
				ch = true
			if ch: queue_redraw()
		"vitals":
			if not visible:
				ghost = health
				return
			if ghost > health or flash > 0.0 or bump[0] + bump[1] + bump[2] > 0.0:
				flash = maxf(0.0, flash - d * 1.8)
				if flash < 0.5: ghost = maxf(health, ghost - d * 0.35)
				for i in 3: bump[i] = maxf(0.0, bump[i] - d * 1.6)
				queue_redraw()
			elif ghost < health: ghost = health
		"drop":
			if using and visible:
				phase += d
				queue_redraw()

func _draw() -> void:
	match kind:
		"hold":
			var c := size * 0.5
			draw_arc(c, 39, 0, TAU, 64, Color(0.02, 0.02, 0.02, 0.8), 7, true)
			draw_arc(c, 39, -PI / 2, -PI / 2 + TAU * progress, 64, St.PALE, 4, true)
		"center": _center()
		"vitals": _vitals()
		"ammo": _ammo()
		"drop": _drop()
		"compass": _compass()

func _line(a: Vector2, b: Vector2, c: Color, w := 2.0) -> void:
	draw_line(a, b, Color(0, 0, 0, c.a * 0.55), w + 2.0, true)
	draw_line(a, b, c, w, true)

func _text(pos: Vector2, s: String, f: Font, fs: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(f, pos, s, al, w, fs, 6, Color(0.02, 0.02, 0.02, c.a * 0.5))
	draw_string(f, pos + Vector2(0, 2), s, al, w, fs, Color(0, 0, 0, c.a * 0.6))
	draw_string(f, pos, s, al, w, fs, c)

func _center() -> void:
	var c := size * 0.5
	var col := Color(0.96, 0.95, 0.90, 0.85)
	match mode:
		"dot":
			draw_circle(c, 3.4, Color(0, 0, 0, 0.35), true, -1.0, true)
			draw_circle(c, 2.1, Color(col, 0.75), true, -1.0, true)
		"gun":
			# spread — радіани; 1920 точок на ~75° → приблизно 1250 точок на радіан
			var g := 7.0 + clampf(spread * 1250.0, 0.0, 120.0)
			var l := 9.0
			for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]: _line(c + v * g, c + v * (g + l), col, 2.0)
			draw_circle(c, 1.5, Color(col, 0.7), true, -1.0, true)
	if hit > 0.0:
		var a := minf(1.0, hit * 1.6)
		var hc := Color(St.WARN, a) if hit_kill else Color(0.98, 0.97, 0.93, a)
		var r0 := 9.0 + (1.0 - hit) * (9.0 if hit_kill else 4.0)
		var ln := 13.0 if hit_kill else 8.0
		for k in 4:
			var v2 := Vector2.from_angle(PI * 0.25 + PI * 0.5 * k)
			_line(c + v2 * r0, c + v2 * (r0 + ln), hc, 2.0 if hit_kill else 1.4)
		if hit_head:
			var tip := c + Vector2(0, -r0 - 11)
			for side in [-1, 1]: _line(tip, tip + Vector2(5 * side, 4), Color(1, 0.8, 0.4, a), 1.6)
	for h in hits:
		var ang: float = -PI * 0.5 + h[0]
		var al: float = minf(1.0, h[1] * 1.5)
		if h.size() > 2:
			draw_arc(c, 196.0, ang - 0.16, ang + 0.16, 16, Color(1, 0.88, 0.63, al), 3.0, true)
			continue
		var w := 0.34
		# Дуга, що тоншає до кінців
		var n := 18
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in n + 1:
			var t := float(i) / n
			pts.append(c + Vector2.from_angle(ang + lerpf(-w, w, t)) * (209.0 + sin(t * PI) * 15.0))
			cols.append(Color(0.80, 0.13, 0.09, al * 0.85))
		for i in range(n, -1, -1):
			var t2 := float(i) / n
			pts.append(c + Vector2.from_angle(ang + lerpf(-w, w, t2)) * 208.0)
			cols.append(Color(0.55, 0.05, 0.04, al * 0.25))
		draw_polygon(pts, cols)

func _blob(r: Rect2, a: float) -> void:
	var t: Texture2D = St.tex("glow")
	if t: draw_texture_rect(t, r, false, Color(0, 0, 0, a))

func _bar(p: Vector2, w: float, v: float, col: Color, old := -1.0) -> void:
	var h := 7.0
	draw_rect(Rect2(p - Vector2(2, 2), Vector2(w + 4, h + 4)), Color(0.02, 0.02, 0.02, 0.62))
	draw_rect(Rect2(p, Vector2(w, h)), Color(0.9, 0.88, 0.8, 0.14))
	if old > v: draw_rect(Rect2(p + Vector2(w * v, 0), Vector2(w * (old - v), h)), Color(0.95, 0.90, 0.80, 0.75))
	draw_rect(Rect2(p, Vector2(w * v, h)), col)
	for i in range(1, 5): draw_rect(Rect2(p + Vector2(w * i / 5.0 - 1.0, 0), Vector2(2, h)), Color(0.02, 0.02, 0.02, 0.55))

func _icon(n: String, p: Vector2, s: float, c: Color) -> void:
	var t: Texture2D = St.tex(n)
	if t == null: return
	draw_texture_rect(t, Rect2(p + Vector2(0, 2), Vector2(s, s)), false, Color(0, 0, 0, c.a * 0.7))
	draw_texture_rect(t, Rect2(p, Vector2(s, s)), false, c)

func _vitals() -> void:
	_blob(Rect2(-520, -190, 1080, 700), 0.46)
	var y := size.y - 22.0
	var hc := Color(0.90, 0.87, 0.78) if health > 0.3 else St.WARN
	hc = hc.lerp(Color(1.0, 0.45, 0.32), flash)
	_icon("ic_heart", Vector2(0, y - 12), 32, hc)
	_bar(Vector2(44, y), 250, health, hc, ghost)
	if rad > 2.0:
		y -= 40.0
		var rc := Color(0.80, 0.84, 0.42) if rad < 60.0 else Color(0.97, 0.66, 0.22)
		_icon("ic_rad", Vector2(0, y - 12), 32, rc)
		_bar(Vector2(44, y), 250, rad / 100.0, rc)
	var x := 0.0
	y -= 60.0
	for i in 3:
		var n: String = ["ic_bandage", "ic_iodine", "ic_lid"][i]
		var c := Color(0.93, 0.91, 0.84, 1.0 if items[i] > 0 else 0.38).lerp(Color(1, 0.98, 0.9), bump[i])
		var g: float = 36.0 + sin(bump[i] * PI) * 6.0
		_icon(n, Vector2(x - (g - 36) * 0.5, y - 14 - (g - 36) * 0.5), g, c)
		_text(Vector2(x + 44, y + 14), str(items[i]), St.typed(), 29, c)
		# клавіша над значком — лише тоді, коли річ справді потрібна
		if items[i] > 0 and (i == 0 and health < 0.6 or i == 1 and rad > 30.0):
			draw_rect(Rect2(x + 2, y - 52, 32, 32), Color(0.94, 0.91, 0.83, 0.92))
			_text(Vector2(x + 2, y - 27), "H" if i == 0 else "J", St.sans(2), 25, Color(0.08, 0.07, 0.06), HORIZONTAL_ALIGNMENT_CENTER, 32)
		x += 98.0
	if gift != "": _gift_icon(Vector2(x + 18, y + 4))

func _gift_icon(p: Vector2) -> void:
	var c := Color(0.93, 0.91, 0.84)
	draw_set_transform(p)
	match gift:
		"boots":
			for x in [-12, 2]:
				_line(Vector2(x, -13), Vector2(x, 10), c, 8)
				_line(Vector2(x - 4, -12), Vector2(x + 4, -12), c, 3)
				_line(Vector2(x - 4, 11), Vector2(x + 10, 11), c, 6)
		"flask":
			_line(Vector2(0, -7), Vector2(0, 15), c, 14)
			_line(Vector2(0, -15), Vector2(0, -10), c, 11)
			_line(Vector2(10, -3), Vector2(10, 8), c, 2)
		"coat":
			for side in [-1, 1]:
				_line(Vector2(side * 5, -11), Vector2(side * 5, 14), c, 7)
				_line(Vector2(side * 9, -10), Vector2(side * 15, 7), c, 5)
				_line(Vector2(side * 6, -14), Vector2(0, -6), c, 3)
	draw_set_transform(Vector2.ZERO)

func _ammo() -> void:
	if weapon == "" and mag < 0: return
	_blob(Rect2(-60, -190, 1000, 640), 0.46)
	var w := size.x
	var pale := Color(0.94, 0.92, 0.86)
	var f: Font = St.typed()
	_text(Vector2(0, size.y - 6), weapon, St.sans(1), 25, Color(pale, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, w)
	if mag < 0: return
	var r := str(reserve)
	var rw := f.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	_text(Vector2(w - rw, size.y - 44), r, f, 32, Color(pale, 0.72))
	_line(Vector2(w - rw - 20, size.y - 40), Vector2(w - rw - 10, size.y - 72), Color(pale, 0.6), 2.0)
	_text(Vector2(0, size.y - 44), str(mag), f, 58, St.WARN if mag <= low() else pale, HORIZONTAL_ALIGNMENT_RIGHT, w - rw - 28)

func _drop() -> void:
	_blob(Rect2(-420, -110, 1000, 320), 0.36)
	var c := Vector2(24, 40)
	var col := Color(0.76, 0.90, 0.95)
	draw_circle(c, 19, Color(0.02, 0.03, 0.04, 0.6), true, -1.0, true)
	draw_circle(c, 13.0 + (sin(phase * 7.5) * 1.6 if using else 0.0), Color(col, 0.9 if using else 0.55), true, -1.0, true)
	draw_circle(c + Vector2(-4, -5), 3.4, Color(1, 1, 1, 0.9), true, -1.0, true)
	draw_arc(c, 19, 0, TAU, 40, Color(col, 0.8), 1.8, true)
	var p: Player = Game.player
	var say := "тепло тане. Q — відпустити" if using else "Q — стиснути Невпадь"
	if p and not using:
		if p.numb > 0.0 or p.cold > 0.8: say = "руки задубіли, зачекай"
		elif p.health <= 8.0: say = "замало сил для Невпаді"
		elif p.cold > 0.25: say = "Q — Невпадь. Руки гріє вогонь"
	_text(Vector2(58, 50), say, St.sans(1), 26, Color(0.90, 0.94, 0.95))

func _compass() -> void:
	if dist < 0.0: return
	var cx := size.x * 0.5
	var half := 240.0
	for s in 24:
		var x0 := -half + s * 20.0
		var a := 1.0 - absf(x0 + 10.0) / half
		draw_line(Vector2(cx + x0, 18), Vector2(cx + x0 + 20, 18), Color(0, 0, 0, 0.35 * a), 4.0)
		draw_line(Vector2(cx + x0, 18), Vector2(cx + x0 + 20, 18), Color(0.92, 0.90, 0.82, 0.55 * a), 1.6)
	draw_line(Vector2(cx, 12), Vector2(cx, 18), Color(0.92, 0.90, 0.82, 0.6), 2.0)
	var x := cx + clampf(rel / 1.35, -1.0, 1.0) * half
	var col := Color(0.95, 0.80, 0.52)
	if absf(rel) > 1.35:
		var sg := signf(rel)
		draw_colored_polygon(PackedVector2Array([Vector2(x + 9 * sg, 18), Vector2(x - 5 * sg, 10), Vector2(x - 5 * sg, 26)]), col)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(x, 9), Vector2(x + 7, 18), Vector2(x, 27), Vector2(x - 7, 18)]), Color(0, 0, 0, 0.6))
		draw_colored_polygon(PackedVector2Array([Vector2(x, 11), Vector2(x + 5.4, 18), Vector2(x, 25), Vector2(x - 5.4, 18)]), col)
	draw_rect(Rect2(x - 34, 34, 68, 32), Color(0.03, 0.03, 0.03, 0.38))
	_text(Vector2(x - 60, 58), "%d м" % int(round(dist)), St.sans(2), 27, Color(0.97, 0.94, 0.86, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 120)
