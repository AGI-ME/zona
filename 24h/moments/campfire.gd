extends Node3D
# Вогнище: язики полум'я, жар, іскри, дим, тепле мерехтливе світло, тріск.
var _l: OmniLight3D
var _t := 0.0
var size := 1.0
var _flare := 0.0        # спалах, коли підкинули гілку
var _burst: GPUParticles3D

func _on_cfg() -> void:
	_l.shadow_enabled = Cfg.shadows >= 3 and Cfg.is_forward()

func stoke() -> void:
	# підкинули дров: сніп іскор і яскравіше світло на кілька секунд
	_flare = 1.0
	if _burst: _burst.restart()
	Sfx.at("hit_wood", global_position, -12.0, 0.8, 18.0)

func _ready() -> void:
	_l = OmniLight3D.new()
	_l.light_color = Color(1.0, 0.55, 0.22)
	_l.omni_range = 9.0 * size
	_l.omni_attenuation = 1.3
	_l.light_energy = 3.0
	_l.position.y = 0.55
	_l.shadow_enabled = Cfg.shadows >= 3 and Cfg.is_forward()
	_l.light_volumetric_fog_energy = 1.5
	# Дрова й казанок стоять упритул до світла й закрили б його зовсім, тож тінь від вогню кидають лише люди (шар 6).
	_l.shadow_caster_mask = 1 << 5
	add_child(_l)
	Cfg.changed.connect(_on_cfg)
	Sfx.attach("amb_fire", self, 2.0, true, 26.0)
	for i in 3:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.75, 1.05) * size
		q.center_offset = Vector3(0, 0.45 * size, 0)
		m.mesh = q
		m.rotation.y = i * PI / 3.0
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/flame.gdshader")
		sm.set_shader_parameter("seed", i * 3.7)
		m.material_override = sm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	_parts(18, 1.6, Vector2(0.0065, 0.0085), Color(2.3, 0.66, 0.13), 1.6, 0.18, false)
	_burst = _parts(26, 1.3, Vector2(0.007, 0.010), Color(2.7, 0.85, 0.18), 2.6, 0.16, false)
	_burst.one_shot = true; _burst.explosiveness = 0.85; _burst.emitting = false
	_parts(10, 4.5, Vector2(0.9, 0.9), Color(0.35, 0.35, 0.36, 0.10), 0.8, 0.12, true)

func _parts(n: int, life: float, sz: Vector2, c: Color, v: float, r: float, smoke: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 7, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r * size
	pm.direction = Vector3(0.12, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = v * 0.5
	pm.initial_velocity_max = v
	pm.gravity = Vector3(0.15, 0.25, 0.05)
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0 if smoke else 1.0))
	g.add_point(0.25, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	if smoke:
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.35))
		cv.add_point(Vector2(1, 1.0))
		var ct := CurveTexture.new()
		ct.curve = cv
		pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = sz * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.albedo_texture = _soft()
	q.material = m
	p.draw_pass_1 = q
	p.position.y = 0.2 if not smoke else 0.8
	add_child(p)
	return p

static var _soft_tex: GradientTexture2D
static func _soft() -> GradientTexture2D:
	if _soft_tex: return _soft_tex
	_soft_tex = GradientTexture2D.new()
	_soft_tex.fill = GradientTexture2D.FILL_RADIAL
	_soft_tex.fill_from = Vector2(0.5, 0.5)
	_soft_tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_soft_tex.gradient = g
	return _soft_tex

func _process(d: float) -> void:
	_t += d
	var f := 0.82 + 0.1 * sin(_t * 11.0) + 0.07 * sin(_t * 23.7 + 1.0) + 0.06 * sin(_t * 5.3 + 2.0)
	_flare = move_toward(_flare, 0.0, d * 0.35)
	_l.light_energy = (4.0 + 3.0 * _flare * _flare) * f * size
	_l.position = Vector3(sin(_t * 7.0) * 0.04, 0.55 + sin(_t * 9.0) * 0.03, cos(_t * 6.0) * 0.04)
