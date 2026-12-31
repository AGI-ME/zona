extends Node3D

const Parts := preload("res://moments/hide_spot.gd")
# Верх меблів і напрямок до вільного місця перед ними.
const SPOTS := [
	[Vector3(-1.72, 1.19, 6.05), Vector3.RIGHT], # гардероб
	[Vector3(-1.55, 0.6025, 0.62), Vector3.BACK], # лава
	[Vector3(-12.66, 1.1, 1.6), Vector3.RIGHT], # підвіконня
	[Vector3(9.6, 0.8925, 0.72), Vector3.BACK], # парта
	[Vector3(5.4, 0.8925, 6.84), Vector3.FORWARD], # учительський стіл
]
var slot: int
var lever: Node3D
var use: Interactable
var winding := false
var wound := false
var fallen := false
var beats := 0
var elapsed := 0.0
var dwell := 0.0
var _fall := 0.0
var _body: Node3D
var _click: AudioStreamPlayer3D

func setup(origin: Vector3, index: int) -> void:
	slot = index
	global_position = origin + SPOTS[slot][0]
	var face: Vector3 = SPOTS[slot][1]
	rotation.y = atan2(face.x, face.z)
	_body = Node3D.new()
	add_child(_body)
	var wood := Parts.mat(Color(0.61, 0.34, 0.18), true)
	var brass := Parts.mat(Color(0.95, 0.71, 0.32))
	brass.metallic = 0.68
	brass.roughness = 0.3
	Parts.box(_body, Vector3(0.124, 0.018, 0.12), Vector3(0, 0.009, 0), wood)
	var shell := CylinderMesh.new()
	shell.radial_segments = 4
	shell.rings = 0
	shell.bottom_radius = 0.08
	shell.top_radius = 0.017
	shell.height = 0.202
	var case_mesh := MeshInstance3D.new()
	case_mesh.mesh = shell
	case_mesh.material_override = wood
	case_mesh.position.y = 0.119
	case_mesh.rotation.y = PI / 4
	_body.add_child(case_mesh)
	Parts.box(_body, Vector3(0.12, 0.004, 0.12), Vector3(0, 0.019, 0), brass)
	lever = Node3D.new()
	_body.add_child(lever)
	lever.position = Vector3(0, 0.048, 0.056)
	lever.rotation.x = -0.21
	Parts.box(lever, Vector3(0.005, 0.166, 0.005), Vector3(0, 0.082, 0), brass)
	Parts.box(lever, Vector3(0.025, 0.023, 0.012), Vector3(0, 0.104, 0), brass)
	use = Interactable.make(self, global_position + Vector3.UP * 0.12, "завести метроном (тримай)", _wind, false, 2.1, 0.92)
	use.margin = 0.05

func _wind() -> void:
	if wound or winding or get_parent().state != "active": return
	winding = true
	elapsed = 0.0

func stop() -> void:
	use.enabled = false
	winding = false
	elapsed = 14.0
	if _click: _click.stop()

func tick(d: float, b: Taper) -> void:
	if fallen:
		if _fall >= 1.0: return
		_fall = minf(1.0, _fall + d / 0.28)
		_body.rotation.z = 1.79 * _fall * _fall
		_body.position.y = 0.062 * sin(_body.rotation.z) + maxf(0.0, -0.018 * cos(_body.rotation.z))
		return
	if winding:
		var p: Player = Game.player
		var held: bool = Input.is_physical_key_pressed(KEY_E) or p.get_meta("auto_use", false)
		if not held or p.nook or not p.control or p.eye_pos().distance_to(use.global_position) > use.reach or p._walled(use):
			winding = false
			return
		if elapsed == 0.0 or int(elapsed * 6) != int((elapsed + d) * 6):
			Sfx.at("device_tick", global_position, -14, 1.7, 3)
			get_parent()._sound(global_position, 3.0, "тріск пружини")
		elapsed += d
		if elapsed >= 0.7 - 0.00001:
			use.enabled = false
			winding = false
			wound = true
			elapsed -= 0.7 + 2.5
		return
	if not wound or elapsed >= 14.0: return
	elapsed += d
	if elapsed < 0.0: return
	lever.rotation.z = 0.53 * cos(elapsed * TAU) * smoothstep(0.0, 0.4, 14.0 - elapsed)
	if beats >= 28 or elapsed < beats * 0.5: return
	var own := Sfx.has("metro_tick")
	if not _click: _click = Sfx.attach("metro_tick" if own else "hit_wood", self, 1.0, false, 36.0)
	if own: _click.stream = Sfx.stream("metro_tick" if beats % 2 == 0 else "metro_tock")
	else: _click.pitch_scale = 1.18 if beats % 2 == 0 else 1.48
	_click.play()
	beats += 1
	b.tick_source = self
	Game.make_noise(global_position, 24.0, null)
	b.tick_source = null

func approach() -> Vector3:
	var point := global_position + global_basis.z * 0.72
	point.y = 0.15
	return point

func inspect(b: Taper, d: float) -> void:
	var to := global_position - b.global_position
	b.rotation.y = lerp_angle(b.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-d * 8.0))
	b.model.look(global_position + b.global_basis.x * 0.42 * sin(b._t * 4.0), 1.0)
	if b._t < dwell: return
	b._once("attack", 1.5, 0.6)
	b._set_state("swat")
	Sfx.at("taper_attack", b.head(), -2, 1.1, 30)

func swat(b: Taper) -> void:
	if b._t < 0.26: return
	fallen = true
	lever.rotation.z = 0.0
	if _click: _click.stop()
	Sfx.at("hit_wood", global_position, -2, 0.75, 22)
	b._set_state("hush")
	b._deaf = 2.5
	b.metro = null
