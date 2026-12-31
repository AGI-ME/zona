class_name VmMats
# Матеріали рук і предметів. fp=true — для виду від першої особи (свій кут огляду, не лізе в стіни).
const T := "res://player/vm/tex/"
const FOV := 56.0
const ZCLIP := 0.35
static var fov := FOV          # поточний кут огляду рук: у прицілі вужчий
# Палітра однотонних матеріалів: колір, метал, шорсткість, світіння. Порядок — як у hands_props.py.
const PAL := [
	[Color(0.030, 0.028, 0.026), 0.0, 0.42, 0.0],  # 0 dark — бакеліт
	[Color(0.42, 0.42, 0.41), 0.9, 0.45, 0.0],     # 1 steel
	[Color(0.60, 0.44, 0.19), 0.9, 0.38, 0.0],     # 2 brass
	[Color(0.62, 0.33, 0.19), 0.9, 0.35, 0.0],     # 3 copper
	[Color(0.45, 0.04, 0.03), 0.0, 0.55, 0.0],     # 4 red — дріт
	[Color(0.028, 0.028, 0.028), 0.0, 0.8, 0.0],   # 5 rubber
	[Color(0.04, 0.09, 0.26), 0.0, 0.5, 0.0],      # 6 tape — синя ізолента
	[Color(0.80, 0.78, 0.70), 0.0, 0.6, 0.0],      # 7 white
	[Color(0.50, 0.03, 0.02), 0.0, 0.5, 0.35],     # 8 needle
	[Color(0.60, 0.55, 0.42), 0.8, 0.45, 0.0],     # 9 lid_in
	[Color(0.75, 0.02, 0.02), 0.0, 0.85, 0.30],    # 10 thread — червона нитка, помітна
	[Color(0.70, 0.71, 0.73), 0.9, 0.3, 0.0],      # 11 foil
	[Color(0.82, 0.74, 0.46), 0.0, 0.7, 0.0],      # 12 pill
	[Color(0.45, 0.035, 0.025), 0.0, 0.35, 0.0],   # 13 shell
]
static var _c := {}
static var _all: Array[BaseMaterial3D] = []
static var _pt: Array = []

static func _tex(n: String) -> Texture2D:
	var p := T + n
	return load(p) if ResourceLoader.exists(p) else null

static func fp(m: BaseMaterial3D) -> BaseMaterial3D:
	m.use_z_clip_scale = true
	m.z_clip_scale = ZCLIP
	m.use_fov_override = true
	m.fov_override = fov
	if not _all.has(m): _all.append(m)
	return m

static func set_fov(f: float) -> void:
	# Один кут на всі матеріали рук і зброї (їх зо два десятки, міняється лише під час прицілювання).
	if absf(f - fov) < 0.01: return
	fov = f
	for m: BaseMaterial3D in _all: m.fov_override = f

static func _palette() -> Array:
	if _pt.is_empty():
		var a := Image.create(16, 1, false, Image.FORMAT_RGB8)
		var o := Image.create(16, 1, false, Image.FORMAT_RGB8)
		var e := Image.create(16, 1, false, Image.FORMAT_RGB8)
		for i in 16:
			var p: Array = PAL[mini(i, PAL.size() - 1)]
			var c: Color = p[0]
			a.set_pixel(i, 0, c.linear_to_srgb())
			o.set_pixel(i, 0, Color(1, p[2], p[1]))
			e.set_pixel(i, 0, Color(c.r * p[3], c.g * p[3], c.b * p[3]).linear_to_srgb())
		_pt = [ImageTexture.create_from_image(a), ImageTexture.create_from_image(o), ImageTexture.create_from_image(e)]
	return _pt

static func mat(n: String, first := true) -> Material:
	var key := n + ("|1" if first else "|0")
	if _c.has(key): return _c[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.6
	match n:
		"vm_skin":
			m.albedo_texture = _tex("skin2.png")     # брудна, без помаранчу; складки й нігті темніші
			m.normal_enabled = true; m.normal_texture = _tex("skin_n.png"); m.normal_scale = 1.15
			m.roughness_texture = _tex("skin_r.png"); m.roughness = 0.92
			m.metallic_specular = 0.38
		"vm_glove":
			m.albedo_texture = _tex("knit.png")
			m.normal_enabled = true; m.normal_texture = _tex("knit_n.png"); m.normal_scale = 1.0
			m.uv1_scale = Vector3(1.6, 1.6, 1.0)     # дрібніша в'язка
			m.albedo_color = Color(0.92, 0.90, 0.86)
			m.roughness = 0.95; m.metallic_specular = 0.25
			m.vertex_color_use_as_albedo = true
		"vm_sleeve":
			m.albedo_texture = _tex("wool2.png")
			m.normal_enabled = true; m.normal_texture = _tex("wool_n.png"); m.normal_scale = 1.5
			m.albedo_color = Color(1.0, 0.98, 0.94)
			m.roughness = 0.92; m.metallic_specular = 0.3
			m.vertex_color_use_as_albedo = true
		"vm_paint":
			m.albedo_texture = _tex("paint.png")
			m.normal_enabled = true; m.normal_texture = _tex("paint_n.png")
			m.roughness_texture = _tex("paint_orm.png"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = 1.0
			m.metallic_texture = _tex("paint_orm.png"); m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 0.8
		"vm_dial":
			m.albedo_texture = _tex("dial.png")
			m.roughness = 0.7
			m.emission_enabled = true; m.emission = Color(0.9, 0.75, 0.45); m.emission_texture = _tex("dial.png")
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; m.emission_energy_multiplier = 0.06
		"vm_glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.75, 0.8, 0.78, 0.10); m.roughness = 0.08; m.metallic_specular = 0.8
		"vm_bulb":
			m.albedo_color = Color(0.35, 0.02, 0.01); m.roughness = 0.15
			m.emission_enabled = true; m.emission = Color(1.0, 0.16, 0.05); m.emission_energy_multiplier = 0.2
		"vm_lid":
			m.albedo_texture = _tex("lid.png"); m.vertex_color_use_as_albedo = true
			m.roughness_texture = _tex("lid_orm.png"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = 1.0
			m.metallic_texture = _tex("lid_orm.png"); m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 0.75
		"vm_letter":
			m.albedo_texture = _tex("letter.png"); m.roughness = 0.9; m.metallic_specular = 0.2; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"vm_gauze":
			m.albedo_texture = _tex("gauze.png"); m.normal_enabled = true; m.normal_texture = _tex("gauze_n.png"); m.roughness = 1.0
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"vm_pal":
			var p := _palette()
			m.albedo_texture = p[0]
			m.roughness_texture = p[1]; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = 1.0
			m.metallic_texture = p[1]; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 1.0
			m.emission_enabled = true; m.emission_texture = p[2]; m.emission = Color.BLACK
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if first: fp(m)
	_c[key] = m
	return m

static func dress(root: Node, first := true) -> void:
	# Підставляє матеріали за назвами, прибирає тіні для рук.
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var om: Material = mi.mesh.surface_get_material(s)
			if om and om.resource_name.begins_with("vm_"): mi.set_surface_override_material(s, mat(om.resource_name, first))
		if first: mark(mi)

static func mark(mi: MeshInstance3D) -> void:
	mi.layers = 1 << 10
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	mi.extra_cull_margin = 2.0

static func _worn(m: BaseMaterial3D) -> BaseMaterial3D:
	# Зблизька заводські кольори надто чисті: ложе темніше, метал потертий (перемальовано з тих самих текстур).
	match m.resource_name:
		"bolt_action_rifle_7_62": m.albedo_texture = _tex("rifle_d.png")
		"07_-_Default":
			m.albedo_texture = _tex("shotgun_d.png")
			m.roughness_texture = _tex("shotgun_orm.png")
			m.metallic_texture = _tex("shotgun_orm.png")
	return m

static func dress_import(root: Node) -> void:
	# Готова модель зброї: ті самі матеріали, але з власним кутом огляду.
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mark(mi)
		for s in mi.mesh.get_surface_count():
			var om: Material = mi.mesh.surface_get_material(s)
			if om is BaseMaterial3D:
				var k := "imp" + str(om.get_instance_id())
				if not _c.has(k): _c[k] = fp(_worn(om.duplicate()))
				mi.set_surface_override_material(s, _c[k])
