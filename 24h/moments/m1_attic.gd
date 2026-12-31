extends Moment
# Момент 1. Горище: площа, де місцями падають угору. Дорогу перевіряють кришками, ворога можна заманити.
# На флангах більші Горища. Найменший проміжок між колами — 1,55 м.
const FIELDS := [
	[0, 57, 3.1], [-14.5, 43.5, 3], [-19.2, 36.3, 3], [-8.6, 52.7, 3.5],
	[-6.9, 41, 2.9], [9.2, 43.4, 3.1], [-2.6, 29.2, 3.5], [9.4, 59, 3.5],
	[18.1, 45.1, 3.3], [-16, 61, 2.8], [-11.6, 30.6, 3],
	[13.8, 29.1, 3.4], [13, 51.2, 3.1], [3.2, 36.1, 3.5],
	[24, 55.5, 4.1], [34, 60, 4.7], [29, 45, 5.5],
	[37, 36, 4.8], [24, 30, 4.8],
	[-24.6, 55.8, 4], [-34.5, 60, 4.7], [-29, 45, 5.5],
	[-37, 36, 4.8], [-24, 29, 4.1],
]
# Для кожного з 13 внутрішніх Горищ радіус і меші незмінні.
const CENTERS := [
	[], # перша площа — як у FIELDS
	# Дуга східним краєм стели.
	[Vector2(-16, 48), Vector2(-14, 37), Vector2(-8.5, 55), Vector2(-6, 44), Vector2(9, 46),
		Vector2(-1.5, 29), Vector2(8.5, 57), Vector2(17, 40), Vector2(-13, 62), Vector2(-10, 27),
		Vector2(12, 32), Vector2(16, 51), Vector2(2.1, 37)],
	# За стелою кришка підсвічує горловину завширшки 1,6 м.
	[Vector2(-15, 43), Vector2(-15, 35), Vector2(-7, 52), Vector2(-3.4, 38), Vector2(8, 47),
		Vector2(-3, 28), Vector2(11, 59), Vector2(16, 44), Vector2(-13, 60), Vector2(-11.3, 27),
		Vector2(11, 31), Vector2(15.6, 52), Vector2(4.6, 38)],
	# Три щілини сходом або довгий західний обхід біля Заброди.
	[Vector2(-16, 43), Vector2(-14, 35), Vector2(-8.5, 57), Vector2(-6, 43), Vector2(9.2, 38),
		Vector2(-1, 29), Vector2(8.3, 57), Vector2(17.5, 42), Vector2(-15, 52), Vector2(-11, 27),
		Vector2(8, 29), Vector2(13, 49), Vector2(1, 38)],
]
static var _next := 1
static var _first_menu := true
var layout := 1
var _from_camp := false
var _dry_maps := {}
const LidMark := preload("res://player/lid_mark.gd")
var attics: Array = []      # будуються раз і лишаються: стрибок лише вмикає їх наново
var beasts: Array = []
const Phone := preload("res://moments/phone.gd")
var phone: Phone
var _said := {}
var _first := true
var _lure := 0        # 1 — підказано заманити, 2 — уже не треба
const CROSS := "Перейди площу. Спершу кришка — G, тоді ти"
const EMPTY := "Кришки скінчились. Шукай відблиск на землі"
const LURE := "Заброда йде на дзвін. Замани його в горище — G"
var _glint: MeshInstance3D
var _empty := false
var _spares: Array[Lid] = []
var _retry_at := 0.0
var _entry_throws := 0
var _past_field := false

func spawn_xf() -> Transform3D: return at(Vector3(0.6, 0, 67.5), Vector3(0, 0, 57))
func loadout() -> Dictionary: return {"rifle": 15, "shotgun": 12, "device": 1, "lids": 12, "bandages": 2, "iodine": 1, "hold": "lid"}
func region_has(p: Vector3) -> bool: return p.z < 78.0 and p.z > 20 and absf(p.x) < 38
func goal() -> Vector3: return Vector3(0, 0, 21)
func death_text(c: String) -> String: return {"attic": "Горище забрало листоношу. Спершу — кришка", "claw": "Заброда дістав листоношу"}.get(c, "Лист не донесено")

func _reset() -> void:
	if not attics.is_empty(): Game.world.terrain.mat.set_shader_parameter("attic_dry", null)
	for a in attics: a.sleep()
	beasts.clear()
	_said.clear()
	_first = true
	_empty = false
	_spares.clear()
	_retry_at = 0.0
	_glint = null
	_lure = 0
	_hush_k = 0.0
	_quiet(0.0)

# Коло Горища глухне вітер: тиша — теж прикмета.
var _hush_k := 0.0
func _quiet(k: float) -> void:
	var b := AudioServer.get_bus_index("Ambience")
	if b >= 0: (AudioServer.get_bus_effect(b, 0) as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, 500.0, sqrt(k))

func new_run(from_camp: bool) -> void:
	_from_camp = from_camp
	if from_camp: return # F6 рахується тільки після виходу з табору
	if _first_menu:
		_first_menu = false
		_next = 1
	_take_layout()

func _take_layout() -> void:
	_from_camp = false
	layout = _next
	_next = _next % CENTERS.size() + 1

# Маска землі для terrain.gdshader, 4 пікселі на метр. Малюємо раз на розкладку.
func _dry_mask() -> Image:
	var img := Image.create(384, 224, false, Image.FORMAT_R8)
	for a: Attic in attics:
		var c := (Vector2(a.position.x, a.position.z) + Vector2(48, -16)) * 4.0
		var r := a.radius * 4.0 + 0.75
		for y in range(floori(c.y - r), ceili(c.y + r)):
			var dx := sqrt(maxf(0.0, r * r - (y + 0.5 - c.y) ** 2))
			var x := floori(c.x - dx)
			if dx > 0: img.fill_rect(Rect2i(x, y, ceili(c.x + dx) - x, 1), Color.WHITE)
	return img

func _prepare() -> void:
	if _from_camp and Game.main.moments[0].state == "done": _take_layout()
	var forced := int(Cfg.args.get("fields", 0))
	if forced >= 1 and forced <= CENTERS.size(): layout = forced
	# Після зміни якості гра запускає себе наново: та сама площа, що й була. Діє один раз.
	var kept := int(Cfg.args.get("layout", 0))
	Cfg.args.erase("layout")
	if kept >= 1 and kept <= CENTERS.size():
		layout = kept
		_next = kept % CENTERS.size() + 1
		_first_menu = false
	for i in range(attics.size(), FIELDS.size()):
		var f: Array = FIELDS[i]
		var a := Attic.new()
		a.radius = f[2]
		a.position = Vector3(f[0], 0, f[1])
		a.add_to_group("keep")
		add_child(a)
		a.took.connect(_on_took.bind(a))
		attics.append(a)
	for i in attics.size():
		var a: Attic = attics[i]
		if i > 0 and i <= 13:
			var center := Vector2(FIELDS[i][0], FIELDS[i][1])
			if layout > 1: center = CENTERS[layout - 1][i - 1]
			a.position = Vector3(center.x, 0, center.y)
			a.probe_only = layout == 3 and i in [4, 13]
		a.wake()
	if not _dry_maps.has(layout): _dry_maps[layout] = ImageTexture.create_from_image(_dry_mask())
	Game.world.terrain.mat.set_shader_parameter("attic_dry", _dry_maps[layout])
	add_child(LidMark.new())
	# Будку видно вже з площі. Мовчить, доки площу не перейдено.
	phone = Phone.new()
	phone.position = Vector3(Phone.X, Game.world.ground(Phone.X, Phone.Z), Phone.Z)
	add_child(phone)
	_spawn(Vector3(4.0, 0, 26.0), 0)
	_spawn(Vector3(-7.0, 0, 35.0), 1)

func _spawn(p: Vector3, i: int) -> void:
	var z := Zabroda.new()
	z.position = p
	z.sight = 13.0
	z.name = "Zabroda%d" % i
	add_child(z)
	z.rotation.y = PI
	beasts.append(z)

func _begin(jumped: bool) -> void:
	Game.objective(CROSS)
	_entry_throws = Game.stats["lids"]
	_past_field = Game.player.global_position.z <= 60.1
	cue("m1_radio_01", true, 0.0, _south_of.bind(45.0))
	if not _past_field: cue("m1_01", false, 0.0, _south_of.bind(70.0))
	if jumped:
		# Для запису: перше Горище просто перед листоношею, Заброда чекає на дзвін.
		var z: Zabroda = beasts[0]
		z.global_position = Vector3(3.2, 0, 47.5 if Game.night else 50.5)
		if Game.night: z.rotation.y = 0.0     # ліхтар видає здалеку: хай спершу стоїть спиною
		z.state = "idle"
		z.target = z.global_position
		z.home = z.global_position

func _south_of(z: float) -> bool:
	return state == "active" and Game.player.global_position.z > z

func _entrance(p: Player) -> void:
	if _past_field: return
	var thrown: bool = Game.stats["lids"] != _entry_throws
	if thrown: _line.erase("m1_01")
	if p.global_position.z <= 60.1 or p.lifted:
		_past_field = true
		for id in ["m1_01", "m1_04", "m1_02"]: _line.erase(id)
		return
	if p.global_position.z < 65.5: cue("m1_04", false, 0.0, _south_of.bind(60.1))
	if thrown:
		_line.erase("m1_02")
		cue("m1_radio_02", true, 0.0, _south_of.bind(45.0))
	elif p.global_position.z < 70.0:
		cue("m1_02", false, 0.0, _south_of.bind(60.1))

func _on_took(n: Node3D, a: Node) -> void:
	if state != "active": return
	if n == Game.player:
		var my := run_id
		await wait(4.5)
		if alive(my) and not n.dead: cue("m1_thrown", false, 0.0, _south_of.bind(23.0))
	elif n is Lid and a.victims[-1]["kind"] == "rim":
		var my := run_id
		await wait(3.2)
		if alive(my): cue("m1_edge", false, 0.0, _south_of.bind(23.0))
	elif n is Lid:
		if _first:
			_first = false
			var my := run_id
			await wait(1.6)
			if alive(my): cue("m1_06", false, 0.0, _south_of.bind(23.0))
	elif n is Zabroda:
		var my := run_id
		await wait(3.4)
		if alive(my): cue(Voice.pick("m1_lured"), false, 0.0, _south_of.bind(23.0))

func _make_glint() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 0.95, 0.72), Color(1, 0.82, 0.52, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glint = MeshInstance3D.new()
	_glint.mesh = QuadMesh.new()
	_glint.material_override = mat
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.visibility_range_end = 20.0
	add_child(_glint)

func _clear_path(me: Vector3, pos: Vector3) -> bool:
	if not region_has(pos) or pos.y > 1.2 or me.distance_squared_to(pos) >= 14.0 * 14.0: return false
	var a := Vector2(me.x, me.z)
	var b := Vector2(pos.x, pos.z)
	for field in attics:
		var center := Vector2(field.global_position.x, field.global_position.z)
		if center.distance_to(Geometry2D.get_closest_point_to_segment(center, a, b)) <= field.radius + 0.5:
			return false
	var up := Vector3.UP * 0.7
	var ray := PhysicsRayQueryParameters3D.create(me + up, pos + up, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _lay_spares(me: Vector3, center: Vector3, side: Vector3) -> bool:
	var spots: Array[Vector3] = []
	for i in 4:
		var pos := center + side * (i - 1.5) * 0.18
		if not _clear_path(me, pos): return false
		var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP, pos + Vector3.DOWN * 2.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.8 or absf(hit.position.y - me.y) > 0.5: return false
		spots.append(hit.position + Vector3.UP * 0.045)
	for old in _spares:
		if is_instance_valid(old): old.queue_free()
	_spares.clear()
	for spot in spots:
		var spare := Lid.new()
		spare.freeze = true
		spare.landed = true
		spare.position = spot
		add_child(spare)
		_spares.append(spare)
	return true

func _supply(p: Player) -> void:
	var me := p.global_position
	var entry := Vector3(2.17, 0, 66.5)
	if me.distance_to(entry) < 6.0 and _lay_spares(me, entry, Vector3.RIGHT): return
	# Спершу за спиною, далі обабіч, якщо позаду поле чи стіна.
	for i in 16:
		var turn := ceilf(i * 0.5) * TAU / 16.0 * (1 if i % 2 else -1)
		var back := Vector3.BACK.rotated(Vector3.UP, p.yaw + turn)
		for r in [4.0, 3.1, 4.9]:
			if _lay_spares(me, me + back * r, back.cross(Vector3.UP)): return

func _recover(p: Player) -> void:
	if p.lids > 0:
		if _empty:
			_empty = false
			if _glint: _glint.hide()
			Game.objective(LURE if _lure == 1 else CROSS)
		return
	_empty = true
	Game.objective(EMPTY)
	if p.current == "lid" and p._throw_t <= 0.0:
		p.equip("shotgun" if p.have["shotgun"] else "rifle", true)
	var nearest: Lid
	var best := INF
	var flying := p._throw_t > 0.0
	for l in get_tree().get_nodes_in_group("lids"):
		if not l.can_pick_up():
			if not l.held and l.age < 2.0: flying = true
			continue
		var dist := p.global_position.distance_squared_to(l.global_position)
		if dist < best and _clear_path(p.global_position, l.global_position):
			nearest = l
			best = dist
	if not nearest:
		if _glint: _glint.hide()
		if not flying and not p.dead and not p.lifted and time >= _retry_at:
			_retry_at = time + 0.2
			_supply(p)
		return
	if not _glint: _make_glint()
	_glint.show()
	_glint.global_position = nearest.global_position + Vector3.UP * 0.12
	_glint.scale = Vector3.ONE * (0.15 + 0.18 * pow(0.5 + 0.5 * sin(time * 5.0), 4))

func _tick(d: float) -> void:
	if state != "active": return
	var p = Game.player
	var near := 9.0
	for a in attics: near = minf(near, a.gap(p.global_position))
	var k := clampf(1.0 - near / 3.0, 0.0, 1.0)
	if absf(k - _hush_k) > 0.005:
		_hush_k = move_toward(_hush_k, k, d * 1.5)
		_quiet(_hush_k)
	_entrance(p)
	if p.global_position.z < 46.0:
		cue("m1_radio_hum", true, 0.0, _south_of.bind(23.0))
		cue("m1_radio_04", true, 0.0, _south_of.bind(23.0))
	for z in beasts:
		if is_instance_valid(z) and z.state in ["seek", "chase"] and time > 6.0:
			cue("m1_radio_03", true, 0.0, _south_of.bind(23.0))
			if _lure == 0:
				_lure = 1
				if p.lids > 0: Game.objective(LURE)
	if _lure == 1 and not beasts.any(func(z): return is_instance_valid(z) and z.state in ["seek", "chase"]):
		_lure = 2
		if p.lids > 0: Game.objective(CROSS)
	_recover(p)
	if p.lids == 3: cue("m1_07", false, 0.0, _south_of.bind(23.0))
	if p.global_position.z < 23.0 and not p.lifted and not p.dead:
		if _glint: _glint.hide()
		Game.objective("Зійди на болото, ліворуч від розвилки")
		cue("m2_radio_01", true, 0.0, func(): return Game.moment == 1 and Game.player.global_position.z < 23.0)
		_quiet(0.0)
		finish()
