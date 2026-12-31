extends Node3D

# У pump.glb вершини стулки вже повернуті на 32° навколо завіси.
const TURN := Basis(Vector3.UP, deg_to_rad(32.0))
var _leaf: MeshInstance3D
var _mat := ShaderMaterial.new()
var _slits: MeshInstance3D
var _kind := ""
var _age := 0.0
var _hit := 0.0
var _last := Transform3D.IDENTITY

func setup(leaf: MeshInstance3D, hold: Vector3) -> void:
	_leaf = leaf
	if not is_instance_valid(leaf):
		hide()
		set_process(false)
		return
	if not _slits:
		_mat.shader = preload("res://shaders/cellar_light.gdshader")
		_slits = _sheet(Vector2(1.02, 1.96))
		var floor_light := _sheet(Vector2(3.5, 3.25))
		floor_light.rotation.x = -PI / 2.0
		floor_light.position = Vector3(1.75, 0.005, 1.625)
		var wall := _sheet(Vector2(3.5, 2.2))
		wall.position = Vector3(1.75, 1.1, 3.25)
		_dust()
	# Підлога й стіна нерухомі, навіть коли момент смикає стулку.
	global_position = hold + Vector3(-0.65, -1.135, -0.49)
	set_process(true)
	_follow()
	close()

func _sheet(size: Vector2) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n

func _dust() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 104
	var rng := RandomNumberGenerator.new()
	rng.seed = 257
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.1, 1.0), rng.randf(), rng.randf(), rng.randf()))
	var dust := MultiMeshInstance3D.new()
	dust.multimesh = mm
	dust.custom_aabb = AABB(Vector3.ZERO, Vector3(3.5, 2.2, 3.25))
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	dust.material_override = _mat
	add_child(dust)

func knock(kind: String) -> void:
	if not is_instance_valid(_leaf) or not visible: return
	if kind != _kind: _age = 0.0
	_kind = kind
	_hit = 1.0
	Fx.puff(_slits.global_position + _slits.global_basis.z * 0.09, Color(0.65, 0.28, 0.15, 0.27), 0.65)

func clear() -> void:
	_kind = ""
	_age = 0.0
	_hit = 0.0
	_mat.set_shader_parameter("hit", 0.0)
	_mat.set_shader_parameter("visitor", Vector3.ZERO)

func open(burst: bool) -> void:
	if burst and visible and is_instance_valid(_slits):
		Fx.puff(_slits.global_position + _slits.global_basis.z * 0.5, Color(0.56, 0.35, 0.24), 2.1)
	hide()
	clear()

func close() -> void:
	clear()
	visible = is_instance_valid(_leaf)

func _follow() -> void:
	_last = _leaf.global_transform
	var b := _last.basis * TURN
	# Зачинена стулка дивиться в кімнату зворотним боком.
	if b.z.x < 0.0: b = b * Basis(Vector3.UP, PI)
	var center := _last * _leaf.get_aabb().get_center() + b.z * 0.022
	_slits.global_transform = Transform3D(b, center)
	_mat.set_shader_parameter("origin", center - Vector3.UP * 0.98)
	_mat.set_shader_parameter("across", b.x)

func _process(d: float) -> void:
	if not is_instance_valid(_leaf):
		hide()
		set_process(false)
		return
	if not visible: return
	if _leaf.global_transform != _last: _follow()
	if _kind == "": return
	_age += d
	_hit *= exp(-6.0 * d)
	var alive := smoothstep(0.65, 1.65, _age) if _kind == "alive" else 0.0
	_mat.set_shader_parameter("visitor", Vector3(smoothstep(0.0, 0.24, _age), alive, alive * sin(_age * 3.1)))
	_mat.set_shader_parameter("hit", _hit)
