class_name Spawn
# Фабрика моделей людей та істот із запасним варіантом.
static func human(look: String) -> Node3D:
	return _make("res://npc/human_model.gd", look)

static func beast(kind: String) -> Node3D:
	return _make("res://npc/beast_model.gd", kind)

static func smooth(body: Node3D, model: Node3D = null) -> void:
	# Фізика йде 60 разів на секунду, кадрів буває 240: між кроками рушій веде тіло плавно.
	# Кістки оживають щокадру самі, їх не чіпаємо.
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	if model:
		for c in model.get_children(): c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Місце часто дають уже після add_child: без цього фігура пролетіла б туди через карту.
	body.reset_physics_interpolation.call_deferred()

static func _make(path: String, kind: String) -> Node3D:
	var n: Node3D = null
	if ResourceLoader.exists(path):
		var s: GDScript = load(path)
		if s and s.can_instantiate(): n = s.new()
	if n == null: n = load("res://npc/stub_model.gd").new()
	n.setup(kind)
	return n
