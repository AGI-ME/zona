extends Node3D
# Невпадь: крапля завбільшки з кулак. У світі сама погойдується й ледь світить; у руці нею керує ViewModel.
@export var radius := 0.036
var first_person := false
var _m: ShaderMaterial
var _l: OmniLight3D
var _mi: MeshInstance3D
var _t := randf() * 10.0
var _k := 0.0

func _ready() -> void:
	_m = ShaderMaterial.new()
	_m.shader = load("res://shaders/vm_drop.gdshader")
	_mi = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 40
	s.rings = 22
	_mi.mesh = s
	_mi.material_override = _m
	_m.set_shader_parameter("radius", radius)
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	_l = OmniLight3D.new()
	_l.light_color = Color(0.62, 0.88, 0.95)
	_l.omni_range = 0.7 if first_person else 2.2
	_l.light_energy = 0.03 if first_person else 0.45
	_l.shadow_enabled = false
	add_child(_l)
	if first_person:
		VmMats.mark(_mi)
		_m.set_shader_parameter("fov", VmMats.FOV)
		_m.set_shader_parameter("zclip", VmMats.ZCLIP)

func _process(d: float) -> void:
	_t += d * lerpf(1.0, 0.12, _k)     # стиснута тримає й свій власний дощ
	_m.set_shader_parameter("clk", _t)
	if first_person: return
	_mi.position.y = sin(_t * 0.9) * 0.012

func set_fov(f: float) -> void:
	_m.set_shader_parameter("fov", f)

func set_squeeze(k: float, grow := 1.0) -> void:
	_k = k
	_m.set_shader_parameter("squeeze", k)
	_m.set_shader_parameter("grow", grow)
	_l.light_energy = (0.03 + 0.10 * k) * grow
