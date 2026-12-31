extends Cutscene
# Кінцева сценка: погріб після бурі, лист у руках Орисі; потім двері навстіж і перший сніг.
# Другий варіант (загадку розгадано): темна школа вдалині, у ній світиться, чути колискову.
var orysia: Node3D
var o2: Node3D
var _lull: AudioStreamPlayer3D
var _letter: Node3D
var _scarf: Node3D
var _stamped := false
var _powered := false
var _bulb: OmniLight3D
var _porch: OmniLight3D
var _key: OmniLight3D
var _rim: OmniLight3D
var _man: Node3D
var _guest: Node3D
var _snow_trail: Node3D
var _dir := Vector3.ZERO
var _walk := 0.0
var _step_t := 0.4
var _prints: MultiMeshInstance3D
var _walked := 0.0
var _env_touched := false
var _flakes: CPUParticles3D
const STEP := 0.4

func _setup() -> void:
	var w: World = Game.world
	Game.env.storm = 0.0
	Game.env.set_mood("shelter", 0.0)
	Sfx.ambience({"amb_shelter": -10.0}, 1.0)
	orysia = Game.main.moments[5].orysia
	if orysia == null or not is_instance_valid(orysia):
		orysia = Spawn.human("orysia")
		add_child(orysia)
		orysia.global_position = w.marker("pump", "seat_orysia", Vector3(-1.5, -2.6, -1))
		orysia.rotation.y = PI * 0.5
		orysia.pose("sit", 0.0)
	var h: Vector3 = orysia.head_pos()
	var f: Vector3 = -orysia.global_basis.z
	var r: Vector3 = orysia.global_basis.x
	# тепле ключове спереду й трохи збоку, слабке холодне контрове ззаду згори: очі живуть, обличчя не чорне
	_key = light(h + f * 1.25 - r * 0.45 + Vector3(0, 0.3, 0), Color(1.0, 0.8, 0.6), 1.0 if Cfg.is_forward() else 1.25, 3.6)
	_rim = light(h - f * 0.55 + r * 0.55 + Vector3(0, 0.5, 0), Color(0.55, 0.68, 1.0), 0.35, 2.0)
	_powered = Game.get("power") == true
	if _powered:
		_bulb = _lamp(Vector3(68.0, -0.82, -79.15), false)
	# лист у її руках: нижній край до себе, лицем до очей
	_letter = prop_letter()
	add_child(_letter)
	_stamped = Game.get("stamped") == true
	if _stamped: preload("res://ui/postmark.gd").apply(_letter)
	var x := -r
	var y := (-f * 0.85 + Vector3(0, 0.5, 0)).normalized()
	_letter.global_transform = Transform3D(Basis(x, y, x.cross(y)), _hands() + f * 0.09 + Vector3(0, 0.07, 0))
	_letter.visible = false
	if Game.get("guest") == "in": _seat_guest()

func _seat_guest() -> void:
	_guest = Game.main.moments[5].get("guest_model")
	if not is_instance_valid(_guest):
		_guest = Spawn.human("shplint")
		add_child(_guest)
	_guest.global_position = Vector3(66.21, -2.57, -78.58)
	_guest.global_rotation = Vector3(0, -0.10, 0)
	_guest.pose("sit_ground", 0.0)
	_guest.look(Game.world.marker("pump", "player_end", Vector3.ZERO) + Vector3.UP * 1.45, 0.55)
	_guest.show()
	var sk := _guest.get("skel") as Skeleton3D
	if sk and not sk.has_node("Dressing"):
		preload("res://moments/wounded.gd").dress_leg(_guest)

func _guest_shot() -> void:
	var p := _guest.global_position
	orysia.look(p + Vector3.UP * 0.85, 0.85)
	light(p + Vector3(-0.65, 1.26, -1.1), Color(1.0, 0.77, 0.55), 1.35, 2.6)
	shot([[0.0, p + Vector3(-0.84, 0.96, -2.14), p + Vector3(0, 0.46, -0.2), 43.0],
		[9.5, p + Vector3(-0.56, 0.87, -1.63), p + Vector3(0, 0.59, -0.15), 40.0]])

func _lamp(at: Vector3, outside: bool) -> OmniLight3D:
	var lamp := light(at, Color(1.0, 0.74, 0.44), 1.45 if outside else 0.92, 3.8 if outside else 3.0)
	var glass := SphereMesh.new()
	glass.radius = 0.085 if outside else 0.048
	glass.height = glass.radius * 2.35
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(3.0, 1.85, 0.92)
	glass.material = glow
	var bulb := MeshInstance3D.new()
	bulb.mesh = glass
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(bulb)
	_fitting(lamp, 0.032, 0.032, 0.08, 0.082)
	if outside:
		_fitting(lamp, 0.065, 0.16, 0.085, 0.115)
		var bracket := _fitting(lamp, 0.019, 0.019, 0.4, 0.15)
		bracket.rotation.x = PI * 0.5
		bracket.position.z = -0.19
	else:
		_fitting(lamp, 0.006, 0.006, 0.32, 0.27)
	return lamp

func _fitting(parent: Node3D, top: float, bottom: float, height: float, y: float) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 12
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.14, 0.12, 0.1)
	cylinder.material = metal
	var part := MeshInstance3D.new()
	part.mesh = cylinder
	parent.add_child(part)
	part.position.y = y
	return part

func _hands() -> Vector3:
	var sk = orysia.get("skel")
	if sk is Skeleton3D and sk.find_bone("LeftHand") >= 0 and sk.find_bone("RightHand") >= 0:
		var a: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftHand"))).origin
		var b: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))).origin
		return (a + b) * 0.5
	return orysia.head_pos() + Vector3(0, -0.58, 0) - orysia.global_basis.z * 0.05

func _cleanup() -> void:
	if _env_touched and Game.env and is_instance_valid(Game.env): Game.env.snow_cover = -1.0

func _process(d: float) -> void:
	if _man and is_instance_valid(_man) and _walk > 0.0:
		_man.global_position += _dir * _walk * d
		_man.global_position.y = Game.world.ground(_man.global_position.x, _man.global_position.z)
		_man.move(Vector3(0, 0, -_walk), false, false)
		_walked += _walk * d
		if _prints: _prints.multimesh.visible_instance_count = clampi(int(_walked / STEP), 0, _prints.multimesh.instance_count)
		_step_t -= d
		if _step_t <= 0.0:
			_step_t = 0.62
			Sfx.at("step_leaves", _man.global_position, -9.0, 0.8, 50.0)
	super._process(d)
	if _flakes: _flakes.global_position = cam.global_position - cam.global_basis.z * 7.0 + Vector3(0, 5.5, 0)
	if orysia and is_instance_valid(orysia) and orysia.has_method("say_mouth"):
		orysia.say_mouth(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02) if Voice.is_speaking("Орися") else 0.0)
	if is_instance_valid(_guest):
		_guest.say_mouth(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02) if Voice.is_speaking("Рашпіль") else 0.0)

func _line(id: String) -> void:
	await say(id, orysia if Voice.lines[id]["who"] == "Орися" else null)

func _make_scarf() -> Node3D:
	const FILE := "res://world/geo/house_props.glb"
	if ResourceLoader.exists(FILE):
		var props: Node = load(FILE).instantiate()
		var wool := props.find_child("scarf", true, false) as Node3D
		if wool: wool.get_parent().remove_child(wool)
		props.free()
		if wool:
			Mats.apply(wool)
			return wool
	return _cloth(false)

func _cloth(on_table: bool) -> MeshInstance3D:
	var cloth := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	# Дві нерівні поли з рубчиком, двома темними смугами й розпущеними китицями.
	for side: int in [-1, 1]:
		for i in 16:
			for j in (12 if on_table else 36):
				for corner: int in [0, 2, 1, 1, 2, 3]:
					var u := (i + (corner % 2)) / 16.0
					var t := (j + (corner >> 1)) / 36.0
					var fold := u * 13.0 + t * 2.0 + side
					var x := side * (0.055 + 0.037 * t) + (u - 0.5) * 0.158 + sin(t * 8.0) * 0.009
					var y := -t * (0.61 + side * 0.054)
					var z := side * 0.018 + 0.012 * sin(fold) + 0.012 * sin(t * 7.0)
					if j >= 34:
						x += (0.5 - (corner % 2)) * 0.004
						y -= (t - 0.944) * (0.24 + 0.18 * sin(i * 17.0))
					var shade := 0.64 if j in [28, 29, 31] else 1.0
					mesh.surface_set_color(Color(0.49, 0.51, 0.54) * (shade * (0.93 + 0.07 * cos(i * PI))))
					var normal := Vector3(-cos(fold), 0.0, 1.0).normalized()
					if on_table:
						var bend := smoothstep(0.0, 0.08, t)
						y = (0.012 * sin(fold) + side * 0.006) * bend
						z = lerpf(z, -t * 0.69, bend)
						normal = normal.rotated(Vector3.RIGHT, -PI * 0.5 * bend)
					mesh.surface_set_normal(normal)
					mesh.surface_add_vertex(Vector3(x, y, z))
	mesh.surface_end()
	cloth.mesh = mesh
	return cloth

func _fold(parent: Node3D, at: Vector3) -> void:
	# Два витки навколо шиї, нижній ширший і лежить на плечах.
	for k in 2:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.062 + 0.018 * k
		ring.outer_radius = 0.142 + 0.034 * k
		var loop := MeshInstance3D.new()
		loop.name = "scarf_ring_%d" % k
		loop.mesh = ring
		parent.add_child(loop)
		loop.position = at + Vector3(0.008 * k, -0.045 * k, 0.012 * k)
		loop.rotation = Vector3(-0.3 + 0.1 * k, 0.0, 0.1 - 0.16 * k)
		loop.scale = Vector3(1.0, 0.95, 0.94)
		Mats.apply(loop)
		var knit: ShaderMaterial = loop.material_override.duplicate()
		knit.set_shader_parameter("ring", true)
		loop.material_override = knit

func _scarf_shot(h: Vector3, f: Vector3, r: Vector3, guest: Vector3) -> void:
	var lines := ["outro_scarf_1", "outro_scarf_2"]
	if Game.scarf == "given":
		lines = ["outro_scarf_3", "outro_scarf_4"]
		if not Game.main.moments[4].taper_dead: lines.append("outro_scarf_5")
	var duration := 0.0
	for id in lines: duration += Voice.length(id) + 0.25
	if Game.scarf == "have":
		var p: Vector3 = Game.world.marker("pump", "table", Vector3(6.72, -1.82, -1.55)) + Vector3(-0.39, 0.02, 0.38)
		_scarf = _make_scarf()
		add_child(_scarf)
		_scarf.global_position = p
		_scarf.rotation.y = -PI * 0.5
		var top := _cloth(true)
		add_child(top)
		top.global_transform = _scarf.global_transform
		orysia.look(p, 0.85)
		Sfx.ui("cloth", -7.0)
		shot([[0.0, p + Vector3(-0.95, 0.32, 0.53), p + Vector3.DOWN * 0.26, 43.0],
			[duration, p + Vector3(-0.85, 0.22, 0.42), p + Vector3.DOWN * 0.3, 41.0]])
	else:
		orysia.look(guest, 0.8)
		shot([[0.0, h + f * 1.1 - r * 0.25, h - Vector3.UP * 0.1, 35.0],
			[duration, h + f * 0.9 - r * 0.14, h - Vector3.UP * 0.05, 32.0]])
	for id in lines:
		await _line(id)
		if not alive(): return
		await wait(0.25)
		if not alive(): return

func _run() -> void:
	var w: World = Game.world
	var l := ids("outro_")
	l = l.filter(func(x): return x.trim_prefix("outro_").is_valid_int())
	var h: Vector3 = orysia.head_pos()
	var f: Vector3 = -orysia.global_basis.z
	var r: Vector3 = orysia.global_basis.x
	var guest := w.marker("pump", "player_end", h + f * 2.0) + Vector3(0, 1.6, 0)
	var lpos := _letter.global_position + Vector3(0, 0.03, 0) - f * 0.04
	Sfx.music("mus_end", -11.0, 3.0)
	var half := mini(6, l.size())
	if Cfg.args.has("cin_out"): half = 0
	# 1. Погріб загалом: вона під лампою, банки, тиша після бурі
	orysia.look(guest, 0.7)
	_room_shot(h)
	await wait(1.5 if half > 0 else 0.1)
	for i in mini(2, half):
		if not alive(): return
		await _line(l[i])
		await wait(0.4)
	if not alive(): return
	if half > 0: await _cellar(l, half, h, f, r, guest, lpos)
	if not alive(): return
	# 6. Надворі: тиша й перший сніг
	await _yard(l, half)

func _room_shot(h: Vector3) -> void:
	var lift := 0.29 if _powered else 0.0
	shot([[0.0, Vector3(64.75, -1.2, -78.7), h + Vector3(0.1, -0.35 + lift, -0.1), 50.0],
		[12.0, Vector3(65.45, -1.25, -78.95), h + Vector3(0.1, -0.3 + lift, -0.1), 46.0]])

func _cellar(l: Array, half: int, h: Vector3, f: Vector3, r: Vector3, guest: Vector3, lpos: Vector3) -> void:
	var w: World = Game.world
	# 2. Лист у її руках: адресою до того, хто приніс
	_letter.visible = true
	Sfx.ui("paper", -4.0)
	orysia.look(lpos, 0.9)
	var post := []
	var duration := 9.0
	if _stamped:
		for id in ["outro_post_1", "outro_post_2"]:
			if Voice.has(id) and Voice._get_stream(id):
				post.append(id)
				duration += Voice.length(id) + 0.4
	shot([
		[0.0, lpos + f * 0.62 + r * 0.14 + Vector3(0, 0.4, 0), lpos, 19.0 if _stamped else 40.0],
		[duration, lpos + f * 0.5 + r * 0.1 + Vector3(0, 0.34, 0), lpos, 15.5 if _stamped else 37.0]
	])
	if half > 2: await _line(l[2])
	for id in post:
		if not alive(): return
		await wait(0.4)
		if not alive(): return
		await _line(id)
	if not alive(): return
	await wait(0.4)
	if not alive(): return
	# 3. Обличчя: тепле світло, очі на листі
	if Game.scarf in ["have", "given"]:
		await _scarf_shot(h, f, r, guest)
		if not alive(): return
		orysia.look(lpos, 0.9)
	shot([[0.0, h + f * 1.0 + r * 0.34 + Vector3(0, -0.06, 0), h + Vector3(0, -0.05, 0), 32.0], [10.0, h + f * 0.8 + r * 0.26 + Vector3(0, -0.05, 0), h + Vector3(0, -0.03, 0), 29.0]])
	if half > 3: await _line(l[3])
	await wait(0.5)
	if not alive(): return
	# 4. Рація й лампа на столі
	var radio := w.marker("pump", "radio", h - f * 0.9)
	shot([[0.0, Vector3(67.7, -1.3, -78.4), radio + Vector3(0, 0.02, -0.1), 36.0], [6.0, Vector3(67.9, -1.33, -78.45), radio + Vector3(0, 0.02, -0.15), 34.0]])
	await wait(1.2)
	if half > 4: await _line(l[4])
	await wait(0.9)
	if not alive(): return
	# 5. Вона підводить очі; банки на полицях позаду камери праворуч
	orysia.look(guest, 0.9)
	shot([[0.0, Vector3(66.35, -1.2, -81.1), h + Vector3(0, -0.12, 0), 38.0], [9.0, Vector3(66.6, -1.18, -80.85), h + Vector3(0, -0.08, 0), 35.0]])
	if half > 5: await _line(l[5])
	if not alive(): return
	if _powered:
		var wide := false
		for id in ["outro_power_1", "outro_power_2"]:
			if not Voice.has(id) or not Voice._get_stream(id): continue
			await wait(0.4)
			if not alive(): return
			if not wide:
				_room_shot(h)
				wide = true
			await _line(id)
			if not alive(): return
	if is_instance_valid(_guest):
		await wait(0.25)
		if not alive(): return
		_guest_shot()
		await _exchange("outro_guest_", _guest, orysia, 4.5)
		if not alive(): return
		await wait(0.35)
	else: await wait(0.6)

func _exchange(prefix: String, first: Node3D, second: Node3D, minimum: float) -> void:
	var start := _elapsed
	await say(prefix + "1", first)
	if not alive(): return
	await wait(0.25)
	if not alive(): return
	await say(prefix + "2", second)
	if alive() and _elapsed - start < minimum: await wait(minimum - (_elapsed - start))

func _yard(l: Array, half: int) -> void:
	var w: World = Game.world
	var h: Vector3 = orysia.head_pos()
	var f: Vector3 = -orysia.global_basis.z
	Sfx.at("door_open", h + f * 3.0, -4.0, 0.9, 30.0)
	await Game.main.fade(1.0, 0.8)
	if not alive(): return
	_outside()
	Sfx.ambience({}, 0.8)          # тиша перед снігом
	await wait(1.1)
	if not alive(): return
	Sfx.ambience({"amb_wind": -21.0}, 3.0)
	Game.main.fade(0.0, 1.8)
	await wait(2.0)
	if not alive(): return
	if Game.get("guest") == "out":
		_trail_shot()
		await _exchange("outro_out_", null, o2, 5.6)
		if not alive(): return
		_wide()
	if not Game.solved_lullaby:
		_walk = 0.85
		if is_instance_valid(_guest): _guest.act("wave")
		for i in range(half, l.size()):
			if not alive(): return
			await say(l[i])
			if not alive(): return
			await wait(0.5)
			if not alive(): return
			if i == half and is_instance_valid(_guest): _wide()
	elif alive():
		# Загадку розгадано: здалеку, зі школи, чути колискову.
		await wait(1.5)
		if not alive(): return
		var sp := w.marker("school", "door_main", Vector3(-38, 0.15, -54))
		var lp := Node3D.new()
		add_child(lp)
		lp.global_position = sp + Vector3(0, 1.8, -3.0)
		_lull = Sfx.attach("piano_lullaby", lp, 1.0, false, 220.0)
		_lull.unit_size = 30.0
		_lull.play()
		Sfx.music("", -60, 2.0)
		await wait(2.2)
		if not alive(): return
		# темна школа, у вестибюлі хтось засвітив
		_school_shot(sp)
		var bl := ids("outro_b")
		for i in bl.size():
			if not alive(): return
			if i == 2:
				# назад до насосної: двоє слухають, сніг іде
				subject = _man
				companion = o2
				shot([[0.0, _pump_cam(0.35), _pump_look(0.35), 44.0], [22.0, _pump_cam(1.0), _pump_look(1.0), 42.0]])
			await say(bl[i])
			await wait(0.6)
		await wait(6.0)
	await wait(3.0)

func _school_shot(sp: Vector3) -> void:
	subject = null
	companion = null
	_window(sp + Vector3(2.9, 5.47, -0.19))   # між рамою (-0.16) і чорною площиною порожнечі (-0.21)
	if Game.scarf == "given" and not Game.main.moments[4].taper_dead:
		_scarf = _make_scarf()
		add_child(_scarf)
		_scarf.global_position = sp + Vector3(3.28, 4.62, 0.1)
	shot([[0.0, sp + Vector3(3.4, 1.3, 17.5), sp + Vector3(1.2, 3.4, 0), 37.0], [16.0, sp + Vector3(2.9, 1.42, 15.4), sp + Vector3(1.3, 3.5, 0), 34.0]])

func _window(at: Vector3) -> void:
	# тепле світло всередині кімнати другого поверху: рама й скалки шибок лишаються перед ним
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.7, 1.75)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.62, 0.72)
	g.fill_to = Vector2(0.62, -0.25)
	g.width = 64
	g.height = 64
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.86, 0.58, 1.0))
	gr.set_color(1, Color(0.26, 0.13, 0.07, 1.0))
	gr.add_point(0.35, Color(0.80, 0.50, 0.25, 1.0))
	g.gradient = gr
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = g
	m.albedo_color = Color(0.95, 0.95, 0.95)
	m.disable_fog = true
	qm.material = m
	q.mesh = qm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	q.global_position = at
	var tw := q.create_tween().set_loops()
	tw.tween_property(m, "albedo_color", Color(0.78, 0.78, 0.78), 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "albedo_color", Color(1.0, 1.0, 1.0), 1.7).set_trans(Tween.TRANS_SINE)

func _snowfall() -> void:
	# густіший сніг перед камерою: дешеві частинки на процесорі
	_flakes = CPUParticles3D.new()
	_flakes.amount = 420
	_flakes.lifetime = 7.0
	_flakes.preprocess = 7.0
	_flakes.local_coords = false
	_flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flakes.emission_box_extents = Vector3(11, 0.4, 11)
	_flakes.direction = Vector3(0.25, -1, 0.1)
	_flakes.spread = 14.0
	_flakes.gravity = Vector3.ZERO
	_flakes.initial_velocity_min = 0.75
	_flakes.initial_velocity_max = 1.15
	_flakes.scale_amount_min = 0.6
	_flakes.scale_amount_max = 1.3
	var qm := QuadMesh.new()
	qm.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.96, 0.97, 1.0, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = m
	_flakes.mesh = qm
	_flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flakes)

func _pump_cam(k: float) -> Vector3:
	return Vector3(65.6, 1.15, -68.8).lerp(Vector3(66.6, 2.3, -67.6), k)

func _pump_look(k: float) -> Vector3:
	return Vector3(57.0, 1.3, -73.6).lerp(Vector3(54.0, 1.2, -73.0), k)

func _outside() -> void:
	var w: World = Game.world
	var e = Game.env
	_env_touched = true
	e.inside(false)
	e.snow_cover = 0.9
	e.set_mood("after", 0.0)
	e.snow = 1.0
	_letter.visible = false
	_key.visible = false
	_rim.visible = false
	var dpos := w.marker("pump", "door", Vector3(62, 0.12, -75))
	if _powered:
		_bulb.hide()
		_porch = _lamp(dpos + Vector3(-0.88, 2.02, 0.34), true)
	# двері навстіж, із них тепле світло на сніг
	var m5 = Game.main.moments[5]
	var door = m5.get("door")
	if door is Node3D and is_instance_valid(door):
		m5.set("_door_a", 1.75)
		door.rotation.y = door.get_meta("r0", 0.0) + 1.75
	light(dpos + Vector3(0, 1.25, -0.8), Color(1.0, 0.66, 0.36), 2.4, 5.0)
	light(dpos + Vector3(0, 0.5, 1.3), Color(1.0, 0.7, 0.42), 0.9, 4.0)
	# Орися на порозі
	o2 = Spawn.human("orysia")
	add_child(o2)
	o2.global_position = dpos + Vector3(0.1, -0.1, 0.1)
	if is_instance_valid(_guest):
		o2.global_position = dpos + Vector3(-0.34, 0, 0.36)
		# Поза lean розрахована на поруччя. Тут спирається плечем на правий одвірок.
		_guest.global_position = dpos + Vector3(0.38, 0, 0.4)
		_guest.global_basis = Basis(Vector3.RIGHT, -0.09) * Basis(Vector3.BACK, -0.085) * Basis(Vector3.UP, PI * 0.87)
		_guest.pose("idle_b", 0.0)
		# У випрямленої ноги штанина виступає за бинт спереду.
		var dressing := _guest.find_child("Dressing", true, false) as Node3D
		if dressing:
			for wrap in dressing.get_children():
				if wrap is MeshInstance3D: wrap.scale = Vector3(1.08, 1.0, 1.14)
	o2.rotation.y = PI * 0.8
	o2.pose("idle", 0.0)
	if _scarf:
		_scarf.reparent(o2, false)
		_scarf.rotation.y = PI
		_scarf.position = Vector3(0.03, 1.36, -0.165)
		_scarf.scale = Vector3(0.86, 0.56, 1.0)
		_fold(o2, Vector3(0, 1.415, -0.03))
	# листоноша: у звичайному фіналі йде стежкою геть, у другому стоїть і слухає
	_man = Spawn.human("postman")
	add_child(_man)
	var a := Vector3(61.2, 0.0, -73.3)
	var b := Vector3(38.0, 0.0, -70.6)
	_dir = (b - a).normalized()
	var lull: bool = Game.solved_lullaby
	var start := a + _dir * (2.2 if lull else 1.0)
	_man.global_position = Vector3(start.x, w.ground(start.x, start.z), start.z)
	_man.rotation.y = atan2(-_dir.x, -_dir.z)
	_man.pose("idle", 0.0)
	o2.look(_man.global_position + Vector3(0, 1.5, 0), 0.8)
	if is_instance_valid(_guest): _guest.look(_man.global_position + Vector3.UP * 1.5, 0.85)
	# сліди на білому: від порога й далі за ним
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.115, 0.29)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.07, 0.07, 0.075, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.material = mat
	mm.mesh = pm
	var pts := []
	var from := dpos + Vector3(0, 0, 0.5)
	var n0 := int(from.distance_to(start) / STEP)
	for i in n0: pts.append([from.lerp(start, float(i) / n0), (start - from).normalized()])
	for i in 90: pts.append([start + _dir * STEP * (i + 0.5), _dir])
	mm.instance_count = pts.size()
	for i in pts.size():
		var d: Vector3 = pts[i][1]
		d.y = 0.0
		d = d.normalized()
		var side := d.cross(Vector3.UP)
		var p: Vector3 = pts[i][0] + side * (0.1 if i % 2 == 0 else -0.1)
		p.y = w.ground(p.x, p.z) + 0.03
		mm.set_instance_transform(i, Transform3D(Basis(side, Vector3.UP, -d), p))
	_prints = MultiMeshInstance3D.new()
	_prints.multimesh = mm
	_prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_prints)
	_walked = n0 * STEP
	mm.visible_instance_count = n0
	_walk = 0.0
	_snowfall()
	if is_instance_valid(_guest):
		subject = _guest
		companion = o2
		shot([[0.0, dpos + Vector3(-1.15, 1.1, 3.55), dpos + Vector3(0, 1.0, 0), 37.0],
			[6.0, dpos + Vector3(-1.46, 1.18, 4.05), dpos + Vector3(0, 1.04, 0), 35.0]])
	else: _wide()

func _wide() -> void:
	subject = _man
	companion = o2
	shot([[0.0, _pump_cam(0.0), _pump_look(0.0), 46.0], [34.0, _pump_cam(1.0), _pump_look(1.0), 42.0]])

func _trail_shot() -> void:
	_snow_trail = Node3D.new()
	add_child(_snow_trail)
	var p: Vector3 = Game.world.marker("pump", "door", Vector3(62, 0.12, -75)) + Vector3(0.38, -0.12, 2.05)
	_snow_trail.global_position = p
	_bandage()
	_tracks(p)
	subject = _snow_trail
	companion = null
	shot([[0.0, p + Vector3(-0.52, 0.43, -0.85), p + Vector3(0, 0, 0.16), 40.0],
		[5.6, p + Vector3(-0.78, 0.52, -0.95), p + Vector3(0.46, 0, 1.47), 38.0]])

func _strip(t: float) -> Vector3:
	# Три розпущені витки, що зберегли форму ноги, далі хвіст, який відтягло вітром.
	var a := minf(t, 0.62) / 0.62 * TAU * 2.8
	var r := 0.085 + 0.045 * t
	var at := Vector3(-0.17 + 0.10 * t + r * cos(a), 0.0, r * 1.15 * sin(a))
	if t > 0.62:
		var k := (t - 0.62) / 0.38
		at += Vector3(0.62 * k, 0, 0.12 * sin(k * 6.5) - 0.05 * k)
	return at

func _bandage() -> void:
	const N := 150
	var cloth := ImmediateMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bandage_strip.gdshader")
	cloth.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	var way := 0.0
	for i in N + 1:
		var t := float(i) / N
		var at := _strip(t)
		var along := (_strip(minf(t + 0.004, 1.004)) - at).normalized()
		way += at.distance_to(_strip(maxf(t - 1.0 / N, 0.0)))
		# Витки стоять ребром і завалюються, хвіст лежить плазом і де-не-де бере зморшку.
		var up := lerpf(1.15, 0.10, smoothstep(0.30, 0.72, t)) + 0.22 * sin(t * 31.0)
		var side := along.cross(Vector3.UP)
		var across := (side * cos(up) + Vector3.UP * sin(up)).normalized()
		var low := 0.004 + 0.007 * absf(sin(t * 23.0)) * smoothstep(0.6, 0.8, t)
		var n := across.cross(along).normalized()
		for e in [0.0, 1.0]:
			cloth.surface_set_normal(n if n.y >= 0.0 else -n)
			cloth.surface_set_uv(Vector2(way, e))
			cloth.surface_add_vertex(at + Vector3.UP * (low + maxf(0.0, -across.y) * 0.062) + across * 0.062 * e)
	cloth.surface_end()
	var band := MeshInstance3D.new()
	band.mesh = cloth
	_snow_trail.add_child(band)

func _tracks(p: Vector3) -> void:
	# На один короткий крок здорової ноги — довга борозна другої.
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# М'яка тінь під складками на рівнях якості без тіней ліхтаря.
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	for i in 81:
		var at := _strip(i / 80.0)
		var side := (_strip(i / 80.0 + 0.004) - at).normalized().cross(Vector3.UP)
		for e in [-0.03, 0.075]:
			mesh.surface_set_color(Color(0.13, 0.13, 0.16, 0.20))
			mesh.surface_add_vertex(at + side * e + Vector3.UP * 0.003)
	mesh.surface_end()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for i in 12:
		for drag in [false, true]:
			var z := -0.36 + i * 0.52 + (0.18 if drag else 0.0) + 0.04 * sin(i * 2.1)
			var x := 0.34 * z + (0.3 if drag else 0.05) + 0.06 * sin(i)
			var at := Vector3(x, Game.world.ground(p.x + x, p.z + z) + 0.006, z)
			var ink := Color(0.16, 0.19, 0.24, (0.78 if drag else 0.92) * (1.0 - pow(i / 12.0, 3)))
			for j in 16:
				mesh.surface_set_color(ink)
				mesh.surface_add_vertex(at)
				mesh.surface_set_color(Color(ink, 0.0))
				for k in [j, j + 1]:
					var a: float = k * TAU / 16.0
					var edge := Vector3(0.093 * cos(a), 0, (0.36 if drag else 0.19) * sin(a))
					mesh.surface_add_vertex(at + edge.rotated(Vector3.UP, 0.33 + 0.09 * cos(i)))
	mesh.surface_end()
	var prints := MeshInstance3D.new()
	prints.mesh = mesh
	prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow_trail.add_child(prints)
