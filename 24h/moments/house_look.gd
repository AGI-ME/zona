extends Node3D

const CENTER := Vector3(3.78, 4.72, 1.55)
var _light: OmniLight3D
var _air: MultiMeshInstance3D
var _halo: MeshInstance3D
var _glass: Array[ShaderMaterial] = []
var _original := {}
var _time := 0.0
var _burn := 1.0
var _on := true
var _smoke := 5.0
var _down := false
var _elapsed := 10.0
var _warning := 0.0

func setup(house: Node3D) -> void:
	clear()
	var geo: Node3D = Game.world.geo.get("house", house)
	global_position = geo.global_position
	_pane(geo, "win_lit_s", Vector3(3.8, 4.94, 4.51), false)
	_pane(geo, "win_lit_e", Vector3(6.01, 4.94, 1.6), true)
	_halo = _quad(Vector3(4.8, 5, 3.25), Vector2(8, 8))
	_halo.material_override = _material(preload("res://shaders/house_halo.gdshader"))
	_light = OmniLight3D.new()
	_light.position = Vector3(3.78, 5.34, 1.55)
	_light.light_color = Color(1.0, .68, .34)
	_light.omni_range = 4.2
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 21.0
	_light.distance_fade_length = 8.0
	add_child(_light)
	_make_air()
	_time = 0.0
	_down = false
	_elapsed = 10.0
	_warning = 0.0
	lit(true, true)
	set_process(true)
	_process(0.0)

func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _quad(at: Vector3, size: Vector2) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = at
	add_child(m)
	return m

func _pane(geo: Node3D, id: String, at: Vector3, east: bool) -> void:
	var m := geo.find_child(id, true, false) as MeshInstance3D
	var size := Vector2(1.6, 1.45)
	if m and m.mesh:
		_original[m] = m.material_override
		var box := m.global_transform * m.get_aabb()
		at = to_local(box.get_center())
		size = Vector2(box.size.z if east else box.size.x, box.size.y)
	else:
		m = _quad(at, size)
		if east: m.rotation.y = PI / 2
	var mat := _material(preload("res://shaders/house_glass.gdshader"))
	mat.set_shader_parameter("center", to_global(at))
	mat.set_shader_parameter("size_m", size)
	mat.set_shader_parameter("east", east)
	m.material_override = mat
	_glass.append(mat)

func _make_air() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 256
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	_air = MultiMeshInstance3D.new()
	_air.multimesh = mm
	_air.position = CENTER
	_air.custom_aabb = AABB(Vector3(-2.6, -1.6, -2.8), Vector3(4.8, 3.2, 5.6))
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_air.material_override = _material(preload("res://shaders/house_air.gdshader"))
	add_child(_air)

func lit(on: bool, instant := false) -> void:
	if not _light: return
	if instant or on: _smoke = 5.0
	elif _on: _smoke = 0.0
	_on = on
	if instant: _burn = float(on)
	_update_light()

func fall() -> void:
	_down = true
	_elapsed = 0.0
	_warning = 0.0

func exhale(left: float) -> void:
	_warning = clampf(1.0 - left / 3.0, 0.0, 1.0)

func rise() -> void:
	_down = false
	_elapsed = 0.0
	_warning = 0.0

func _update_light() -> void:
	var fire := _burn * (1.0 + .044 * sin(_time * 3.4) + .023 * sin(_time * 13.7))
	_light.light_energy = fire * 2.6
	_light.visible = _burn > 0
	_halo.visible = _light.visible
	_halo.material_override.set_shader_parameter("fire", fire)
	for mat in _glass: mat.set_shader_parameter("fire", fire)

func _process(delta: float) -> void:
	_time += delta
	_elapsed += delta
	_smoke += delta
	if _on or _burn > 0.0:
		_burn = move_toward(_burn, float(_on), delta / .15)
		_update_light()
	var cam := get_viewport().get_camera_3d()
	_air.visible = cam != null and cam.global_position.distance_squared_to(_air.global_position) <= 900.0
	if _air.visible:
		var mat := _air.material_override as ShaderMaterial
		mat.set_shader_parameter("phase", Vector4(_time, _elapsed, _warning, _smoke))
		mat.set_shader_parameter("down", _down)

func warm(c: Camera3D) -> void:
	c.global_position = to_global(Vector3(7, 4.3, 8))
	c.look_at(to_global(CENTER))
	_process(0.0)

func clear() -> void:
	set_process(false)
	for m in _original:
		if is_instance_valid(m): m.material_override = _original[m]
	_original.clear()
	_glass.clear()
	for child in get_children(): child.free()
	_light = null

func _exit_tree() -> void:
	for m in _original:
		if is_instance_valid(m): m.material_override = _original[m]
