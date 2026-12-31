extends Node2D
# Лицьовий бік займає верхні 1024×512 атласу, на моделі це 16×11 см.
const INK := Color("282044", 0.9)

static func apply(letter: Node3D) -> void:
	if not letter.get_child_count(): return
	var mesh := letter.get_child(0) as MeshInstance3D
	var paper := mesh.get_active_material(0) as StandardMaterial3D
	if not paper or not paper.albedo_texture: return
	# Друкуємо один раз у власну текстуру. Матеріал VmMats спільний з іншими сценами.
	var sheet := SubViewport.new()
	sheet.size = Vector2i(1024, 1024)
	sheet.disable_3d = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	letter.add_child(sheet)
	var base := Sprite2D.new()
	base.centered = false
	base.texture = paper.albedo_texture
	sheet.add_child(base)
	var mark := new()
	mark.position = Vector2(554, 151)
	mark.scale = Vector2(1.0, 8.0 / 11.0) * 0.96
	mark.material = UiStyle.ink()
	sheet.add_child(mark)
	var copy := paper.duplicate() as StandardMaterial3D
	copy.albedo_texture = sheet.get_texture()
	mesh.material_override = copy

func _draw() -> void:
	var tilt := deg_to_rad(-10.0)
	draw_set_transform(Vector2.ZERO, tilt)
	# Де обідок ледь торкнувся паперу, лишається тонший, блідіший слід.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3011
	for i in 120:
		var pressure := 1.0 - pow(rng.randf(), 5) * 0.72
		draw_arc(Vector2.ZERO, 132, i * TAU / 120, (i + 1.04) * TAU / 120, 3, Color(INK, pressure), 5 + 3 * pressure, true)
	draw_arc(Vector2.ZERO, 119, 0, TAU, 144, INK, 3, true)
	for side in [-1, 1]:
		draw_line(Vector2(-106, side * 39), Vector2(106, side * 39), INK, 5, true)
		draw_circle(Vector2(side * 102, 0), 6, INK)
	var font := UiStyle.typed()
	var width := font.get_string_size("30.11", HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	draw_string(font, Vector2(-width * 0.5, 17), "30.11", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, INK)
	for row in 4:
		var points := PackedVector2Array()
		for x in range(-445, -145, 3):
			points.append(Vector2(x, (row - 1.5) * 30 + 9 * sin(x * 0.048)))
		draw_polyline(points, Color(INK, 0.78), 6, true)
	_arc_text("ГЛУХА", -1, tilt)
	_arc_text("ВІЛЬХА", 1, tilt)

func _arc_text(word: String, side: int, tilt: float) -> void:
	for i in word.length():
		var a := tilt - side * (i - (word.length() - 1) * 0.5) * (0.36 if side < 0 else 0.30)
		var pos := Vector2(0, side * 88).rotated(a)
		draw_set_transform(pos, a)
		draw_string(UiStyle.sans(2), Vector2(-22, 15), word[i], HORIZONTAL_ALIGNMENT_CENTER, 44, 42, INK)
