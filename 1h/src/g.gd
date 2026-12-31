extends Node
# Спільні посилання й дрібні помічники
signal noise(pos: Vector3, loud: float)
var game; var player; var world; var weather; var fx; var sfx; var hud
var story; var squad; var beasts; var trap; var interior; var flora
var t := 0.0
var moment := 0
var nav_map := RID()
var _mats := {}
var _scenes := {}
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_n1.seed = 7; _n1.frequency = 0.045
	_n2.seed = 11; _n2.frequency = 0.012

func _process(d):
	if not get_tree().paused: t += d

func h(x: float, z: float) -> float:
	# рівно в ігровій зоні, пагорби за її межами
	var out: float = maxf(maxf(absf(x)-66.0, absf(z)-96.0), 0.0)
	var m := smoothstep(0.0, 40.0, out)
	var a := _n1.get_noise_2d(x, z)*0.10
	if absf(x) < 5.0: a *= smoothstep(3.0, 5.0, absf(x))
	return a + m*(2.5 + _n2.get_noise_2d(x, z)*7.0)

func make_noise(pos: Vector3, loud: float):
	noise.emit(pos, loud)

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
		var p := NavigationServer3D.map_get_path(nav_map, from, to, true)
		if p.size() > 1: return p
	return PackedVector3Array([from, to])

func mat(n: String, uv := 1.0, tint := Color.WHITE, wet := 0.0) -> StandardMaterial3D:
	var k := "%s|%.3f|%s|%.2f" % [n, uv, tint.to_html(), wet]
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	var d := "res://assets/textures/%s/" % n
	if ResourceLoader.exists(d+"color.jpg"):
		m.albedo_texture = load(d+"color.jpg")
		m.normal_enabled = true
		m.normal_texture = load(d+"normal.jpg")
		var arm = load(d+"arm.jpg")
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if n in ["corrugated_iron", "green_metal_rust"]:
			m.metallic = 1.0
			m.metallic_texture = arm
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.albedo_color = tint
	m.roughness = 1.0 - wet*0.65
	m.metallic_specular = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if uv < 0.0:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE*absf(uv)
	else:
		m.uv1_scale = Vector3.ONE*uv
	_mats[k] = m
	return m

func model(p: String) -> Node3D:
	if not _scenes.has(p): _scenes[p] = load(p)
	return _scenes[p].instantiate()
