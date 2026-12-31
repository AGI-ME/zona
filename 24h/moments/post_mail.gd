extends Node3D
# Один годинник на весь стовп. На видиху фіксуємо фазу навіть посеред сплеску.
var _papers: MultiMeshInstance3D
var _mat: ShaderMaterial
var _loop: AudioStreamPlayer3D
var _fall: AudioStreamPlayer3D
var _time := 0.0
var _pulse := 0.0
var _drop := -1.0

func _ready() -> void:
	set_process(false)

func _build() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/post_mail.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.subdivide_width = 1
	quad.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 140 if Cfg.quality == 0 else 260
	var rng := RandomNumberGenerator.new()
	rng.seed = 421
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	# З півдня запас для трави перед фасадом і хитання під час падіння.
	mm.custom_aabb = AABB(Vector3(-5, -0.4, -4.6), Vector3(10, 14, 11.6))
	_papers = MultiMeshInstance3D.new()
	_papers.multimesh = mm
	_papers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_papers)
	_loop = Sfx.attach("post_paper", self, -7.0, true, 30.0)
	_loop.position.y = 3.2
	_fall = Sfx.attach("post_paper_fall", self, -3.0, false, 30.0)
	_fall.position.y = 2.1

func start() -> void:
	if not _papers: _build()
	_time = 0.0
	_pulse = 0.0
	_drop = -1.0
	_mat.set_shader_parameter("fall", -1.0)
	_papers.show()
	_fall.stop()
	if _loop.stream and not _loop.playing: _loop.play()
	_process(0.0)
	set_process(true)

func serve() -> void:
	if is_processing() and _papers and _drop < 0.0:
		_pulse = 2.0

func release() -> void:
	if not _papers or not is_processing() or _drop >= 0.0: return
	_drop = 0.0
	# Товщина плити у моделі може відрізнятися від тестової.
	if Game.world and Game.world.geo.has("post"):
		var top := global_position + Vector3(-2.8, 5.0, 0.0)
		var ray := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 1.55, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit: _mat.set_shader_parameter("roof", hit.position.y - global_position.y)
	_loop.stop()
	if _fall.stream: _fall.play()

func clear() -> void:
	set_process(false)
	if not _papers: return
	_papers.hide()
	_loop.stop()
	_fall.stop()

func _process(delta: float) -> void:
	if _drop >= 0.0:
		_drop = minf(7.0, _drop + delta)
		_mat.set_shader_parameter("fall", _drop)
		if _drop >= 7.0: set_process(false)
		return
	_pulse = maxf(0.0, _pulse - delta)
	var surge := smoothstep(0.0, 0.18, 2.0 - _pulse) * smoothstep(0.0, 1.82, _pulse)
	_time += delta * (1.0 + 2.3 * surge)
	_mat.set_shader_parameter("flight", Vector2(_time, surge))
	_loop.pitch_scale = 1.0 + 0.32 * surge
	_loop.volume_db = -7.0 + 5.0 * surge
