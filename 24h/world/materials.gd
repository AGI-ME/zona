class_name Mats
# Матеріали гри. Mats.apply(вузол) підмінює прості матеріали з Blender на справжні за назвою (ключ — початок назви).
# Mats.get_mat("brick_4") — той самий матеріал для свого меша (UV у метрах, COLOR: R=AO, G=бруд, B=волога/мох).
# Приміщення: Mats.add_indoor(AABB) — туди не затікає дощ, нема калюж і снігу, світло неба приглушене.

const TEX := "res://assets/textures/"
const HQ := "res://assets/hq/"
# ключ: [тека текстур, розмір плитки в метрах, {параметри шейдера}, "прапорці"]; прапорці: P — фарба, D — змішування від повторів (HQ), X — паралакс (HQ)
const DEF := {
	"asphalt_02": ["asphalt_02", 3.0, {"tint": Color(0.62, 0.62, 0.62), "puddles": 0.72, "macro": 0.45, "depth_m": 0.03}, "DX"],
	"bark_brown_02": ["bark_brown_02", 1.2, {"saturation": 0.55, "tint": Color(0.62, 0.62, 0.6), "moss_all": 0.12}, ""],
	"brick_4": ["brick_4", 1.0, {"flatten": 0.6, "saturation": 0.5, "tint": Color(0.56, 0.555, 0.55), "grime": 0.2, "macro": 0.8, "depth_m": 0.018}, "X"],
	"brown_mud_leaves_01": ["brown_mud_leaves_01", 2.0, {"saturation": 0.5, "tint": Color(0.5, 0.49, 0.47), "puddles": 0.75, "depth_m": 0.03}, "DX"],
	"concrete_floor_worn_001": ["concrete_floor_worn_001", 3.0, {"flatten": 0.6, "tint": Color(0.85, 0.84, 0.8), "puddles": 0.35, "grime": 0.12}, "D"],
	"concrete_wall_008": ["concrete_wall_008", 2.7, {"flatten": 0.7, "saturation": 0.6, "tint": Color(0.66, 0.67, 0.67), "grime": 0.14, "macro": 0.5}, ""],
	"corrugated_iron": ["corrugated_iron", 1.12, {"flatten": 0.6, "tint": Color(0.5, 0.5, 0.49), "metal_mul": 0.7, "porous": 0.2, "grime": 0.3, "rough_add": 0.12}, ""],
	"cracked_concrete_wall": ["cracked_concrete_wall", 2.6, {"flatten": 0.65, "saturation": 0.6, "tint": Color(0.55, 0.55, 0.54), "grime": 0.1, "macro": 0.5, "depth_m": 0.012}, "DX"],
	"dirty_concrete": ["dirty_concrete", 3.0, {"flatten": 0.6, "saturation": 0.3, "tint": Color(0.58, 0.605, 0.635), "puddles": 0.45, "macro": 0.5}, "D"],
	"floor_tiles_06": ["floor_tiles_06", 1.2, {"saturation": 0.7, "tint": Color(0.68, 0.66, 0.62), "puddles": 0.2, "dust": 0.35, "grime": 0.2, "depth_m": 0.006}, "X"],
	"forest_ground_04": ["forest_ground_04", 2.6, {"saturation": 0.65, "tint": Color(0.5, 0.49, 0.47), "puddles": 0.6, "depth_m": 0.04}, "DX"],
	"peat": ["forest_ground_04", 2.2, {"saturation": 0.95, "tint": Color(0.34, 0.265, 0.2), "moss_all": 0.16, "puddles": 0.2, "depth_m": 0.04}, "DX"],
	"forest_leaves_02": ["forest_leaves_02", 2.4, {"saturation": 0.6, "tint": Color(0.52, 0.47, 0.42), "puddles": 0.3, "depth_m": 0.04}, "DX"],
	"green_metal_rust": ["green_metal_rust", 1.2, {"flatten": 0.5, "saturation": 0.75, "tint": Color(0.95, 0.95, 0.92), "metal_mul": 0.3, "porous": 0.15, "grime": 0.2}, ""],
	"painted_plaster_wall": ["painted_plaster_wall", 2.0, {"flatten": 0.7, "tint": Color(0.62, 0.61, 0.57), "grime": 0.12, "macro": 0.45}, ""],
	"wallpaper_living": ["wallpaper_living", 1.0, {"tint": Color(0.74, 0.73, 0.7), "grime": 0.16, "macro": 0.4, "normal_depth": 0.35}, ""],
	"wallpaper_bed": ["wallpaper_bed", 1.0, {"tint": Color(0.72, 0.72, 0.7), "grime": 0.06, "macro": 0.25, "normal_depth": 0.3}, ""],
	# спеціальні ключі
	"wood_planks": ["old_planks_02", 2.0, {"saturation": 0.75, "tint": Color(0.8, 0.8, 0.78), "grime": 0.1}, ""],
	"wood_old": ["wood_planks_grey", 1.5, {"saturation": 0.9, "tint": Color(1.1, 1.05, 0.98), "moss_all": 0.12}, ""],
	"rust_metal": ["rust_coarse_01", 1.6, {"saturation": 0.72, "tint": Color(0.62, 0.6, 0.58), "metal_mul": 0.35, "porous": 0.35, "rough_add": 0.08, "macro": 0.6}, "D"],
	"roof_felt": ["bitumen", 5.0, {"tint": Color(0.7, 0.72, 0.72), "puddles": 0.5, "moss_all": 0.25, "macro": 0.6}, ""],
	"paint_blue": ["painted_plaster_wall", 2.0, {"tint": Color(0.5, 0.49, 0.45), "paint_color": Color(0.105, 0.19, 0.225), "paint_wear": 0.24, "paint_rough": 0.36, "grime": 0.12}, "P"],
	"piano_black": ["wood_planks_grey", 1.5, {"tint": Color(0.5, 0.42, 0.36), "normal_depth": 0.3, "paint_color": Color(0.006, 0.006, 0.007), "paint_wear": 0.08, "paint_rough": 0.16, "dust": 0.75, "macro": 0.1, "porous": 0.1}, "P"],
	"piano_keys": ["painted_plaster_wall", 1.0, {"tint": Color(0.95, 0.88, 0.7), "normal_depth": 0.1, "rough_mul": 0.5, "dust": 0.3, "grime": 0.25, "macro": 0.3, "porous": 0.1}, ""],
	# додаткові ключі (можна вживати в Blender так само)
	"paint_green": ["painted_plaster_wall", 2.0, {"tint": Color(0.5, 0.49, 0.45), "paint_color": Color(0.105, 0.165, 0.115), "paint_wear": 0.26, "paint_rough": 0.38, "grime": 0.12}, "P"],
	"paint_white": ["old_planks_02", 1.4, {"tint": Color(0.55, 0.54, 0.52), "paint_color": Color(0.42, 0.41, 0.37), "paint_wear": 0.36, "paint_rough": 0.45, "grime": 0.2}, "P"],
	"wood_painted": ["old_planks_02", 1.4, {"tint": Color(0.6, 0.58, 0.55), "paint_color": Color(0.36, 0.36, 0.33), "paint_wear": 0.42, "paint_rough": 0.46, "grime": 0.22}, "P"],
	"wood_blue": ["old_planks_02", 1.4, {"tint": Color(0.6, 0.58, 0.55), "paint_color": Color(0.085, 0.19, 0.26), "paint_wear": 0.42, "paint_rough": 0.46, "grime": 0.18}, "P"],
	"wood_green": ["old_planks_02", 1.4, {"tint": Color(0.6, 0.58, 0.55), "paint_color": Color(0.075, 0.15, 0.09), "paint_wear": 0.42, "paint_rough": 0.46, "grime": 0.18}, "P"],
	"floor_boards": ["old_planks_02", 1.8, {"tint": Color(0.55, 0.52, 0.48), "paint_color": Color(0.20, 0.065, 0.03), "paint_wear": 0.44, "paint_rough": 0.34, "dust": 0.45, "grime": 0.2}, "P"],
	"parquet": ["herringbone_parquet", 2.6, {"saturation": 0.62, "tint": Color(0.5, 0.47, 0.43), "dust": 0.4, "grime": 0.25, "rough_add": 0.12}, ""],
	"metal_blue": ["rust_coarse_01", 1.6, {"saturation": 0.75, "tint": Color(0.55, 0.5, 0.47), "metal_mul": 0.2, "paint_color": Color(0.045, 0.092, 0.145), "paint_wear": 0.36, "paint_rough": 0.4, "porous": 0.2}, "P"],
	"metal_green": ["rust_coarse_01", 1.6, {"saturation": 0.75, "tint": Color(0.55, 0.5, 0.47), "metal_mul": 0.2, "paint_color": Color(0.045, 0.085, 0.045), "paint_wear": 0.36, "paint_rough": 0.42, "porous": 0.2}, "P"],
	"metal_red": ["rust_coarse_01", 1.6, {"saturation": 0.75, "tint": Color(0.55, 0.5, 0.47), "metal_mul": 0.2, "paint_color": Color(0.17, 0.034, 0.024), "paint_wear": 0.42, "paint_rough": 0.42, "porous": 0.2}, "P"],
	"metal_white": ["rusty_metal_04", 2.0, {"saturation": 0.8, "tint": Color(0.72, 0.72, 0.7), "metal_mul": 0.2, "porous": 0.3}, ""],
	"plaster_broken": ["damaged_plaster", 1.85, {"flatten": 0.4, "saturation": 0.7, "tint": Color(0.62, 0.61, 0.6), "grime": 0.1, "macro": 0.45, "depth_m": 0.03}, "X"],
	"plaster_yellow": ["rough_plaster_broken", 1.8, {"flatten": 0.45, "saturation": 0.75, "tint": Color(0.72, 0.7, 0.68), "grime": 0.15, "macro": 0.5, "depth_m": 0.02}, "X"],
	# ROOMS: розпис, ноти, тканини (UV 0..1 на всю текстуру в atlas і mural)
	"town_mural": ["town_mural", 1.0, {"macro": 0.2, "grime": 0.05}, ""],
	"rooms_atlas": ["rooms_atlas", 1.0, {"macro": 0.0, "grime": 0.0, "porous": 0.2}, ""],
	"rooms_mural": ["rooms_mural", 1.0, {"macro": 0.15, "grime": 0.0}, ""],
	"rooms_cloth": ["rooms_cloth", 1.0, {"dust": 0.2}, ""],
	"rooms_tarp": ["rooms_tarp", 1.0, {"grime": 0.1}, ""],
	"rooms_curtain": ["rooms_curtain", 1.0, {"dust": 0.3}, ""],
}
const SPECIAL := ["glass_dirty", "glass_broken", "black_void"]

static var _cache := {}
static var _shaders := {}
static var _tex := {}
static var _hq := -1
static var _names: PackedStringArray = []
# Приміщення (світові координати): школа, погріб насосної, зупинка на старті.
static var indoor: Array[AABB] = [
	AABB(Vector3(-50.75, -0.6, -69.75), Vector3(25.5, 7.4, 15.5)),
	AABB(Vector3(54.0, -6.0, -86.0), Vector3(16.0, 5.7, 16.0)),
	AABB(Vector3(58.7, 0.0, -80.7), Vector3(6.6, 3.2, 5.4)),	# машинний зал насосної
]
static var indoor_version := 0

static func add_indoor(box: AABB) -> void:
	indoor.append(box)
	_push_indoor()

static func set_indoor(boxes: Array[AABB]) -> void:
	indoor = boxes
	_push_indoor()

static func is_indoor(p: Vector3) -> bool:
	for b in indoor:
		if b.has_point(p): return true
	return false

static func _push_indoor() -> void:
	indoor_version += 1
	for k in _cache:
		var m = _cache[k]
		if m is ShaderMaterial: set_boxes(m)

static func set_boxes(m: ShaderMaterial) -> void:
	var a: Array[Vector4] = []
	var b: Array[Vector4] = []
	for i in 8:
		if i < indoor.size():
			var p := indoor[i].position
			var e := indoor[i].end
			a.append(Vector4(p.x, p.y, p.z, 0)); b.append(Vector4(e.x, e.y, e.z, 0))
		else:
			a.append(Vector4.ZERO); b.append(Vector4.ZERO)
	m.set_shader_parameter("dry_min", a)
	m.set_shader_parameter("dry_max", b)
	m.set_shader_parameter("dry_n", mini(indoor.size(), 8))

# «concrete_wall_008_left.003» → «concrete_wall_008»; "" — не наш матеріал.
static func key_of(name: String) -> String:
	if _names.is_empty():
		var a: Array = DEF.keys() + SPECIAL
		a.sort_custom(func(x: String, y: String) -> bool: return x.length() > y.length())
		_names = PackedStringArray(a)
	var n := name.to_lower()
	for k in _names:
		if n.begins_with(k): return k
	return ""

static var _wool: ShaderMaterial

static func apply(root: Node) -> void:
	if root == null: return
	if str(root.name).begins_with("scarf"):
		if _wool == null:
			_wool = ShaderMaterial.new()
			_wool.shader = load("res://shaders/scarf.gdshader")
		for n in root.find_children("*", "MeshInstance3D", true, false) + [root]:
			if n is MeshInstance3D: n.material_override = _wool
		return
	if root is MeshInstance3D: _apply_one(root)
	for n in root.find_children("*", "MeshInstance3D", true, false): _apply_one(n)

static func _apply_one(mi: MeshInstance3D) -> void:
	if mi.mesh == null: return
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i)
		if m == null: continue
		var nm := m.resource_name
		if nm == "": nm = mi.mesh.surface_get_name(i) if mi.mesh is ArrayMesh else ""
		var k := key_of(nm)
		if k == "" or m == _cache.get(k): continue
		var two: bool = m is BaseMaterial3D and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
		mi.set_surface_override_material(i, _build(k, two))
		if k.begins_with("glass"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mi.mesh.get_surface_count() == 1 else mi.cast_shadow

static func get_mat(key: String) -> Material:
	return _build(key, false)

static func _is_hq() -> bool:
	if _hq < 0:
		var c: Node = Engine.get_main_loop().root.get_node_or_null("Cfg") if Engine.get_main_loop() is SceneTree else null
		_hq = 1 if c and c.is_forward() else 0
	return _hq == 1

static func tex(dir: String, file: String) -> Texture2D:
	var id := dir + "/" + file
	if _tex.has(id): return _tex[id]
	var p := HQ + id
	if not (_is_hq() and ResourceLoader.exists(p)): p = TEX + id
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_tex[id] = t
	return t

static func noise_tex() -> Texture2D:
	return tex("fx", "noise_surf.png")

static func _shader(flags: String) -> Shader:
	if _shaders.has(flags): return _shaders[flags]
	var s := Shader.new()
	var c := "shader_type spatial;\nrender_mode blend_mix, depth_draw_opaque, %s, diffuse_burley, specular_schlick_ggx;\n" % ("cull_disabled" if flags.contains("2") else "cull_back")
	if flags.contains("P"): c += "#define PAINT\n"
	if flags.contains("Q"): c += "#define HQ\n"
	if flags.contains("X"): c += "#define PARALLAX\n"
	s.code = c + "#include \"res://shaders/surface.gdshaderinc\"\n"
	_shaders[flags] = s
	return s

static func _build(key: String, two_sided: bool) -> Material:
	var k := key_of(key)
	var id := k + ("|2" if two_sided else "")
	if _cache.has(id): return _cache[id]
	var out: Material
	if k == "":
		push_warning("Mats: нема матеріалу «%s»" % key)
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.3, 0.3, 0.29)
		_cache[key] = g
		return g
	if k == "black_void":
		var b := StandardMaterial3D.new()
		b.albedo_color = Color(0.006, 0.007, 0.008)
		b.roughness = 1.0
		b.metallic_specular = 0.0
		out = b
	elif k.begins_with("glass"):
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/surface_glass.gdshader")
		gm.set_shader_parameter("t_noise", noise_tex())
		gm.set_shader_parameter("t_shards", tex("fx", "glass_shards.png"))
		gm.set_shader_parameter("broken", 0.45 if k == "glass_broken" else 0.0)
		out = gm
	else:
		var d: Array = DEF[k]
		var fl: String = d[3]
		var hq := _is_hq()
		var flags := ("P" if fl.contains("P") else "") + ("Q" if hq else "") + ("2" if two_sided else "")
		var disp: Texture2D = null
		if hq and fl.contains("X"):
			disp = tex(d[0], "disp.jpg")
			if disp: flags += "X"
		var m := ShaderMaterial.new()
		m.shader = _shader(flags)
		m.set_shader_parameter("t_color", tex(d[0], "color.jpg"))
		m.set_shader_parameter("t_normal", tex(d[0], "normal.jpg"))
		if d[2].has("flatten") and tex(d[0], "color.jpg"): m.set_shader_parameter("low_lod", log(float(tex(d[0], "color.jpg").get_width())) / log(2.0) - 3.0)
		m.set_shader_parameter("t_arm", tex(d[0], "arm.jpg"))
		m.set_shader_parameter("t_noise", noise_tex())
		if disp: m.set_shader_parameter("t_disp", disp)
		m.set_shader_parameter("inv_size", 1.0 / float(d[1]))
		if hq and fl.contains("D"): m.set_shader_parameter("detile", 1.0)
		if hq: m.set_shader_parameter("dry_fill", 0.036)
		if hq: m.set_shader_parameter("dry_dark", 0.85)	# темряву кімнат тут рахує SDFGI
		var pr: Dictionary = d[2]
		for p in pr:
			var v = pr[p]
			if v is Color: v = Vector3(v.r, v.g, v.b)
			m.set_shader_parameter(p, v)
		set_boxes(m)
		out = m
	out.resource_name = k
	_cache[id] = out
	return out
