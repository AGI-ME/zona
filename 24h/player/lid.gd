class_name Lid extends RigidBody3D
# Бляшана кришка з червоною ниткою. Дзвенить, приманює, показує, де Горище.
var age := 0.0
var landed := false
var crushed := false
var held := false          # у владі Горища
var dud := false           # щойно випала з Горища: воно її вдруге не бере
const REACH := 17.0        # найдалі, куди докидає рука
var _snd_cd := 0.0
var _vis: Node3D
var _rib: MeshInstance3D   # червона нитка, що тягнеться за кришкою в польоті
var _hist: Array = []
var _last_probe := Vector3.INF

func _init() -> void:
	mass = 0.08
	collision_layer = 8
	collision_mask = 1 | 4
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = true
	linear_damp = 0.15
	angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.7
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.055
	cy.height = 0.02
	cs.shape = cy
	add_child(cs)

func _ready() -> void:
	add_to_group("lids")
	add_to_group("liftable")
	if ResourceLoader.exists("res://player/vm/lid.tscn"):
		_vis = load("res://player/vm/lid.tscn").instantiate()
	else:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05; c.bottom_radius = 0.05; c.height = 0.012
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.9, 0.85, 0.6)
		mat.metallic = 1.0
		mat.roughness = 0.25
		m.mesh = c
		m.material_override = mat
		_vis = m
	add_child(_vis)
	# Кришка трохи більша за справжню, щоб її було видно здалеку.
	_vis.scale = Vector3.ONE * 1.6
	body_entered.connect(_on_hit)
	_rib = MeshInstance3D.new()
	_rib.mesh = ImmediateMesh.new()
	_rib.material_override = _thread_mat()
	_rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rib.top_level = true
	_rib.custom_aabb = AABB(Vector3(-200, -30, -200), Vector3(400, 60, 400))
	add_child(_rib)
	_rib.global_transform = Transform3D.IDENTITY
	Spawn.smooth(self)
	_rib.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

static var _tm: StandardMaterial3D
static func _thread_mat() -> StandardMaterial3D:
	if _tm == null:
		_tm = StandardMaterial3D.new()
		_tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tm.vertex_color_use_as_albedo = true
		_tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _tm

func _process(_d: float) -> void:
	# Стрічка з останніх 0,28 с польоту, повернута до ока й не тонша за два пікселі.
	var now := Time.get_ticks_msec() / 1000.0
	var p := get_global_transform_interpolated().origin
	_hist.push_front([p, now])
	while _hist.size() > 2 and now - _hist[-1][1] > 0.28 / Engine.time_scale: _hist.pop_back()
	var im: ImmediateMesh = _rib.mesh
	im.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or _hist.size() < 3 or p.distance_to(_hist[-1][0]) < 0.12: return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _hist.size()
	for i in n:
		var a: Vector3 = _hist[i][0]
		var t: Vector3 = _hist[maxi(i - 1, 0)][0] - _hist[mini(i + 1, n - 1)][0]
		var eye := cam.global_position - a
		var side := t.cross(eye)
		side = side.normalized() if side.length_squared() > 1e-8 else Vector3.RIGHT
		var k := 1.0 - float(i) / (n - 1)
		var w := maxf(0.004, eye.length() * 0.0016) * (0.35 + 0.65 * k)
		im.surface_set_color(Color(0.62, 0.035, 0.025, 0.25 + 0.75 * k))
		im.surface_add_vertex(a + side * w)
		im.surface_set_color(Color(0.62, 0.035, 0.025, 0.25 + 0.75 * k))
		im.surface_add_vertex(a - side * w)
	im.surface_end()

func launch(v: Vector3, b: Basis) -> void:
	# Летить туди, куди дивиться листоноша: дуга однакова щоразу, руки не «мажуть».
	var p = Game.player
	linear_velocity = arc(global_position, aim(p)) if p else v
	linear_damp = 0.0
	global_basis = b
	angular_velocity = b.y * 22.0 + b.x * 0.8
	reset_physics_interpolation()

static func aim(p: Node3D) -> Vector3:
	# Точка на землі або стіні під поглядом, не далі за кидок.
	var from: Vector3 = p.cam.global_position
	var d: Vector3 = p.aim_dir()
	var sp := p.get_world_3d().direct_space_state
	var flat := Vector2(d.x, d.z).length()
	var far := minf(REACH / maxf(flat, 0.2), 30.0)
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * far, 1 | 4, [p.get_rid()]))
	if not h.is_empty() and (h["normal"].y > 0.6 or h["collider"].has_method("take_hit")): return h["position"]
	var to: Vector3 = h["position"] - d * 0.25 if not h.is_empty() else from + d * far
	if not h.is_empty(): return to
	var g := sp.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3(0, 0.5, 0), to - Vector3(0, 30, 0), 1))
	return g["position"] if not g.is_empty() else to

static func arc(from: Vector3, to: Vector3) -> Vector3:
	var o := to - from
	var flat := Vector2(o.x, o.z).length()
	var t := 0.3 + flat * 0.05
	return Vector3(o.x / t, o.y / t + 4.9 * t, o.z / t)

func _on_hit(body: Node) -> void:
	if _snd_cd > 0.0 or held: return
	var sp := linear_velocity.length()
	if sp < 0.6 and landed: return
	_snd_cd = 0.12
	# Розплющена кришка вже не дзвенить: дзвін означає лише одне — тут можна йти.
	if crushed: Sfx.at("lid_crush", global_position, clampf(-22.0 + sp, -24.0, -13.0), 0.62, 30.0)
	else: Sfx.at("lid_land", global_position, clampf(-10.0 + sp * 1.4, -14.0, 2.0), 1.0, 50.0)
	if not landed:
		landed = true
		# Лягає майже там, де впала: ще раз підскочить і стихне.
		linear_velocity = Vector3(linear_velocity.x * 0.22, minf(linear_velocity.y, 1.6), linear_velocity.z * 0.22)
		linear_damp = 1.2
		Fx.puff(global_position, Color(0.4, 0.37, 0.32, 0.35), 0.35)
		if not dud: Game.make_noise(global_position, 24.0 if not crushed else 6.0, self)
	if body and body.has_method("take_hit"): body.take_hit(1.0, global_position, linear_velocity.normalized(), self)

func can_pick_up() -> bool:
	return landed and not held and not is_queued_for_deletion() and linear_velocity.length() < 2.5

func _physics_process(d: float) -> void:
	age += d
	_snd_cd -= d
	if held: return
	# Порив іде за кришкою до першого зіткнення, навіть коли вона мине край.
	if not landed and not dud and global_position.distance_squared_to(_last_probe) >= 0.16:
		_last_probe = global_position
		for a in get_tree().get_nodes_in_group("attics"):
			if a.visible: a.probe(global_position)
	if landed: linear_damp = 1.2
	if can_pick_up():
		var p = Game.player
		if p and not p.dead and p.global_position.distance_to(global_position) <= 1.2:
			p.lids += 1
			Sfx.ui("pickup", -14.0, 1.2)
			queue_free()
	if global_position.y < -20.0: queue_free()

func crush() -> void:
	# Розплющило об невидиму стелю.
	if crushed: return
	crushed = true
	_vis.scale = Vector3(1.9, 0.35, 1.7)
	Sfx.at("lid_crush", global_position, 2.0, 1.0, 60.0)
	Fx.impact(global_position, Vector3.DOWN, "metal")
