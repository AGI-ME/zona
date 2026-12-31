extends Node3D
# Ліс пізньої осені: дерева з трьома рівнями деталізації, трава, очерет, папороть, листя, хмиз
const DIR := "res://assets/flora/"
const CH := 16.0        # чанк дерев
const GCH := 16.0       # чанк трави
const LOD0 := 21.0
const LOD1 := 50.0
const FAR := 175.0
const KINDS := {"pine": ["pine0", "pine1", "pine2"], "birch": ["birch0", "birch1", "birch2"], "alder": ["alder0", "alder1"], "oak": ["oak0", "oak1"]}
const RADII := {"pine": 0.24, "birch": 0.16, "alder": 0.17, "oak": 0.32}

const CARD_SH := """
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting, shadows_disabled, ambient_light_disabled;
uniform vec3 amb = vec3(0.3);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind = 0.35;
uniform float gust = 1.0;
uniform float thr = 0.42;
varying vec3 tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	float s = COLOR.a;
	float ph = o.x*0.13+o.z*0.17;
	float g = 0.55+0.45*sin(TIME*0.7+ph)+0.3*sin(TIME*1.9+ph*2.3);
	vec3 off = vec3(0.8, 0.0, 0.45)*g*s*wind*0.55;
	off += vec3(sin(TIME*3.1+w.x*1.7+w.y), sin(TIME*2.3+w.z*1.3)*0.5, cos(TIME*2.7+w.z*1.9+w.y))*s*wind*0.11*gust;
	VERTEX += (off*mat3(MODEL_MATRIX))/dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	tint = COLOR.rgb*INSTANCE_CUSTOM.rgb;
}
void fragment() {
	vec4 c = texture(tex, UV);
	vec2 dx = dFdx(UV*2048.0); vec2 dy = dFdy(UV*2048.0);
	float mip = max(0.0, 0.5*log2(max(dot(dx, dx), dot(dy, dy))));
	float hs = fract(sin(dot(floor(UV*2048.0/exp2(floor(mip+0.5))), vec2(12.9898, 78.233)))*43758.5453);
	ALPHA = clamp(c.a*(1.0+mip*0.10), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = mix(thr, 0.12+0.55*hs, clamp(mip*0.45-0.3, 0.0, 0.85))+0.10*step(UV.y, 0.25);
	ALBEDO = c.rgb*tint;
	EMISSION = ALBEDO*amb;
	ROUGHNESS = 1.0;
}
"""
const GRASS_SH := """
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting, shadows_disabled, ambient_light_disabled;
// Дешева трава: світло у вершинах, розсіяне світло — уніформою amb, далі рідшає, біля очей стискається
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 amb = vec3(0.3);
uniform float wind = 0.35;
uniform float fade_a = 9999.0;
uniform float fade_b = 10000.0;
uniform float near = 1.3;
uniform float thr = 0.42;
varying vec3 tint;
varying float cut;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	float h = fract(sin(dot(o.xz, vec2(12.9898, 78.233)))*4375.85);
	float hf = 0.42+0.58*sqrt(h);
	float k = (1.0-smoothstep(fade_a*hf, fade_b*hf, d))*smoothstep(near*0.35, near, d);
	float s = COLOR.a;
	float ph = o.x*0.13+o.z*0.17;
	float g = 0.55+0.45*sin(TIME*0.7+ph)+0.3*sin(TIME*1.9+ph*2.3);
	vec3 off = vec3(0.8, 0.0, 0.45)*g*s*wind*0.55;
	off += vec3(sin(TIME*3.1+o.x*3.7), 0.0, cos(TIME*2.7+o.z*3.9))*s*wind*0.10;
	VERTEX *= k;
	VERTEX += (off*mat3(MODEL_MATRIX))/dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz)*k;
	if (k < 0.02) VERTEX = vec3(0.0);
	tint = COLOR.rgb*INSTANCE_CUSTOM.rgb;
	cut = mix(thr, 0.24, smoothstep(5.0, 26.0, d));
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cut+0.10*step(UV.y, 0.25);
	ALBEDO = c.rgb*tint;
	EMISSION = c.rgb*tint*amb;
	ROUGHNESS = 1.0;
}
"""
const BARK_SH := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wind = 0.35;
uniform float rough = 0.78;
uniform float boost = 1.0;
varying vec3 tint;
varying float up;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x*0.13+o.z*0.17;
	float g = 0.55+0.45*sin(TIME*0.7+ph)+0.3*sin(TIME*1.9+ph*2.3);
	VERTEX += ((vec3(0.8, 0.0, 0.45)*g*COLOR.a*wind*0.55)*mat3(MODEL_MATRIX))/dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	tint = COLOR.rgb*INSTANCE_CUSTOM.rgb;
	up = clamp(1.0-VERTEX.y*0.6, 0.0, 1.0)*step(COLOR.a, 0.05);
}
void fragment() {
	vec3 c = texture(tex, UV).rgb*tint*boost;
	c = mix(c, c*vec3(0.62, 0.72, 0.42), up*0.7);
	ALBEDO = c;
	NORMAL_MAP = texture(nor, UV).xyz;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
"""
const FAR_SH := """
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled, vertex_lighting, ambient_light_disabled;
uniform vec3 amb = vec3(0.3);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec3 tint;
varying flat float bare;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 d = CAMERA_POSITION_WORLD-o; d.y = 0.0; d = normalize(d+vec3(0.0001, 0.0, 0.0));
	vec3 r = vec3(d.z, 0.0, -d.x);
	float sx = length(MODEL_MATRIX[0].xyz); float sy = length(MODEL_MATRIX[1].xyz);
	vec3 w = o+r*VERTEX.x*sx+vec3(0.0, VERTEX.y*sy, 0.0);
	VERTEX = (inverse(MODEL_MATRIX)*vec4(w, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX))*(d*0.6+vec3(0.0, 0.7, 0.0)));
	float n = INSTANCE_CUSTOM.r;
	float fl = INSTANCE_CUSTOM.g;
	UV = vec2((mod(n, 8.0)+mix(UV.x, 1.0-UV.x, fl))/8.0, (floor(n/8.0)+UV.y)/2.0);
	tint = vec3(INSTANCE_CUSTOM.b);
	bare = step(2.5, n);
}
void fragment() {
	vec4 c = texture(tex, UV);
	vec2 dx = dFdx(UV*vec2(4096.0, 2048.0)); vec2 dy = dFdy(UV*vec2(4096.0, 2048.0));
	float mip = max(0.0, 0.5*log2(max(dot(dx, dx), dot(dy, dy))));
	float hs = fract(sin(dot(floor(UV*vec2(4096.0, 2048.0)/exp2(floor(mip+0.5))), vec2(12.9898, 78.233)))*43758.5453);
	ALPHA = clamp(c.a*(1.0+mip*0.12), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = mix(0.36, 0.12+0.6*hs, 0.6)+bare*0.09;
	ALBEDO = c.rgb*tint;
	EMISSION = ALBEDO*amb;
	ROUGHNESS = 1.0;
}
"""
var meshes := {}
var meta := {}
var m_card: ShaderMaterial
var m_grass: ShaderMaterial
var m_leafg: ShaderMaterial
var m_reed: ShaderMaterial
var m_shrub: ShaderMaterial
var m_bark: ShaderMaterial
var m_birch: ShaderMaterial
var m_far: ShaderMaterial
var m_rock: ShaderMaterial
var grass_nodes := []
var tree_nodes := []
var _bench := -1.0
var trees := []       # [pos, kind, variant, scale, yaw, far_only]
var fall: CPUParticles3D
var wind_a := 0.35
var wind_t := 0.35
var rng := RandomNumberGenerator.new()
var n_a := FastNoiseLite.new()
var n_b := FastNoiseLite.new()
var _space: PhysicsDirectSpaceState3D
var _ray := PhysicsRayQueryParameters3D.new()

func build():
	rng.seed = 4242
	n_a.seed = 21; n_a.frequency = 0.03
	n_b.seed = 33; n_b.frequency = 0.09
	_mats()
	if not _load_meshes(): return
	await get_tree().physics_frame
	await get_tree().physics_frame
	_space = get_world_3d().direct_space_state
	_ray.collision_mask = 1
	var cached := _cache_read()
	if not cached: _place_trees()
	_build_trees()
	await get_tree().process_frame
	_ground_cover()
	if not cached: _cache_write()
	_falling()
	set_wind(0.35)

# Розставлення залежить лише від коду світу й лісу — памʼятаємо його між запусками
const CACHE := "res://src/flora_cache.bin"
var _acc := {}
func _cache_key() -> String:
	var k := ""
	for f in ["g", "flora", "world", "world_house", "world_kit", "interior", "weather"]: k += FileAccess.get_md5("res://src/%s.gd" % f).left(8)
	return k

func _cache_read() -> bool:
	if not FileAccess.file_exists(CACHE): return false
	var f := FileAccess.open(CACHE, FileAccess.READ)
	if f == null or f.get_length() < 100: return false
	var v = f.get_var()
	if not (v is Dictionary) or v.get("key", "") != _cache_key(): return false
	trees = v.trees; _acc = v.acc
	return true

func _cache_write():
	var tmp := "%s.%d" % [CACHE, OS.get_process_id()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return
	f.store_var({"key": _cache_key(), "trees": trees, "acc": _acc}); f.close()
	if DirAccess.rename_absolute(tmp, CACHE) != OK: DirAccess.remove_absolute(tmp)

func enter(m: int, _jumped: bool):
	if G.game and G.game.args.has("florabench"): _bench = 0.0
	wind_t = 1.0 if m == 5 else 0.35
	if m != 5: wind_a = wind_t; _apply_wind()
	if fall: fall.emitting = m != 4

func freeze(on: bool):
	# диво з рейками: гілля й трава завмирають
	wind_t = 0.0 if on else 0.35
	wind_a = wind_t; _apply_wind()
	if fall: fall.speed_scale = 0.0 if on else 1.0

func set_wind(a: float):
	wind_t = clampf(a, 0.0, 1.6)

var _amb := Vector3.ZERO
func set_ambient(v: Vector3):
	# розсіяне світло для дешевих шейдерів листя (кличе weather.gd)
	if v.distance_squared_to(_amb) < 0.000004: return
	_amb = v
	for m in [m_card, m_grass, m_leafg, m_reed, m_shrub, m_far]:
		if m: m.set_shader_parameter("amb", v)

func _apply_wind():
	for m in [m_card, m_grass, m_reed, m_shrub, m_bark, m_birch]:
		if m: m.set_shader_parameter("wind", wind_a)
	if fall:
		fall.gravity = Vector3(0.5+wind_a*3.0, -0.55, 0.3+wind_a*1.6)

func _process(d):
	if _bench >= 0.0:
		_bench += d; var ph := int(_bench/3.0)
		for n in tree_nodes: n.visible = ph in [0, 2]
		for n in grass_nodes: n.visible = ph in [0, 3]
	if absf(wind_a-wind_t) > 0.002:
		wind_a = move_toward(wind_a, wind_t, d*0.3); _apply_wind()
	if fall:
		var c := get_viewport().get_camera_3d()
		if c: fall.global_position = c.global_position+Vector3(0, 5.0, 0)-c.global_basis.z*5.0

# ---------- матеріали й меші ----------
func _sm(code: String, tex: String) -> ShaderMaterial:
	var s := Shader.new(); s.code = code
	var m := ShaderMaterial.new(); m.shader = s
	if ResourceLoader.exists(tex): m.set_shader_parameter("tex", load(tex))
	return m

func _mats():
	m_card = _sm(CARD_SH, DIR+"cards.png")
	m_grass = _sm(GRASS_SH, DIR+"cards.png")
	m_grass.set_shader_parameter("fade_a", 19.0); m_grass.set_shader_parameter("fade_b", 27.0)
	m_leafg = _sm(GRASS_SH, DIR+"cards.png")
	m_leafg.set_shader_parameter("wind", 0.0); m_leafg.set_shader_parameter("near", 0.2)
	m_leafg.set_shader_parameter("fade_a", 18.0); m_leafg.set_shader_parameter("fade_b", 24.0)
	m_reed = _sm(GRASS_SH, DIR+"cards.png")
	m_reed.set_shader_parameter("fade_a", 40.0); m_reed.set_shader_parameter("fade_b", 50.0); m_reed.set_shader_parameter("near", 1.7)
	m_shrub = _sm(GRASS_SH, DIR+"cards.png")
	m_shrub.set_shader_parameter("fade_a", 70.0); m_shrub.set_shader_parameter("fade_b", 90.0); m_shrub.set_shader_parameter("near", 1.6)
	m_bark = _sm(BARK_SH, "res://assets/textures/bark_brown_02/color.jpg")
	m_bark.set_shader_parameter("nor", load("res://assets/textures/bark_brown_02/normal.jpg"))
	m_bark.set_shader_parameter("boost", 1.3)
	m_birch = _sm(BARK_SH, DIR+"birch.png")
	if ResourceLoader.exists(DIR+"birch_n.png"): m_birch.set_shader_parameter("nor", load(DIR+"birch_n.png"))
	var rd := "res://assets/models/rock_moss_set_01/textures/rock_moss_set_01_"
	m_rock = _sm(BARK_SH, rd+"diff_1k.jpg")
	m_rock.set_shader_parameter("nor", load(rd+"nor_gl_1k.jpg")); m_rock.set_shader_parameter("wind", 0.0); m_rock.set_shader_parameter("rough", 0.62)
	m_far = _sm(FAR_SH, DIR+"far.png")

func _load_meshes() -> bool:
	var rp := DIR+"flora_meshes.res"
	var bp := DIR+"flora.bin"
	if FileAccess.file_exists(bp):
		_read_bin(bp)
		if FileAccess.file_exists(DIR+"rocks.bin"): _read_bin(DIR+"rocks.bin")
	elif ResourceLoader.exists(rp): meshes = load(rp).get_meta("meshes")
	else: push_warning("flora: нема мешів"); return false
	var j = JSON.parse_string(FileAccess.get_file_as_string(DIR+"meta.json"))
	for e in j: meta[e[0]] = {"i": int(e[1]), "h": e[2], "w": e[3]}
	return true

func _read_bin(p: String):
	var f := FileAccess.open(p, FileAccess.READ)
	while true:
		var ln := f.get_32()
		if ln == 0: break
		var nm := f.get_buffer(ln).get_string_from_ascii()
		var ns := f.get_32()
		var am := ArrayMesh.new()
		for s in ns:
			var nv := f.get_32(); var ni := f.get_32()
			var P := f.get_buffer(nv*12).to_vector3_array()
			var N := f.get_buffer(nv*12).to_vector3_array()
			var U := f.get_buffer(nv*8).to_vector2_array()
			var C := f.get_buffer(nv*16).to_color_array()
			var I := f.get_buffer(ni*4).to_int32_array()
			var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I
			var bark := (ns == 2 and s == 0) or nm.begins_with("log") or nm.begins_with("stump") or nm.begins_with("rock")
			if bark:
				var T := PackedFloat32Array(); T.resize(nv*4)
				for i in nv:
					var t := N[i].cross(Vector3.UP)
					t = t.normalized() if t.length_squared() > 0.01 else Vector3.RIGHT
					T[i*4] = t.x; T[i*4+1] = t.y; T[i*4+2] = t.z; T[i*4+3] = 1.0
				a[Mesh.ARRAY_TANGENT] = T
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var m: Material = m_card
			if nm.begins_with("rock"): m = m_rock
			elif bark: m = m_birch if nm.begins_with("birch") else m_bark
			elif nm.begins_with("leaves"): m = m_leafg
			elif nm.left(4) in ["gras", "weed", "fern"]: m = m_grass
			elif nm.left(4) == "reed": m = m_reed
			elif nm.left(4) in ["shru", "brus"]: m = m_shrub
			am.surface_set_material(s, m)
		if nm.left(4) in ["gras", "reed", "weed", "fern", "leav"]: am.set_meta("g", true)
		meshes[nm] = am

# ---------- розміщення ----------
func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var t := clampf((p-a).dot(b-a)/(b-a).length_squared(), 0.0, 1.0)
	return p.distance_to(a+(b-a)*t)

func _in(x: float, z: float, x0: float, x1: float, z0: float, z1: float) -> bool:
	return x > x0 and x < x1 and z > z0 and z < z1

func _no_tree(x: float, z: float) -> bool:
	if absf(x) < 5.2 and z > -97.0 and z < 97.0: return true
	if absf(x) < 4.4: return true
	if _in(x, z, -23, 63, -29.5, -20.5): return true
	if Vector2(x+14, z-26).length() < 8.0: return true
	if Vector2(x+9, z-16).length() < 3.5: return true
	if _in(x, z, -53, -21, -63, -39): return true
	if _in(x, z, 39, 58, 50, 66): return true
	if _in(x, z, 3.5, 12, 74, 87): return true
	if _in(x, z, 20, 39, -72, -48): return true      # будинок 30,-60
	if _in(x, z, -58, -32, -92, -72): return true    # будинок -45,-82
	if _in(x, z, 37, 60, 25, 42): return true        # будинок 48,34
	if _seg_d(Vector2(x, z), Vector2(-20, -44), Vector2(44, 58)) < 3.6: return true
	if _in(x, z, 8, 20, -5, 5): return true
	return false

func _density(x: float, z: float) -> float:
	# скільки дерев на клітинку 3.4x3.4
	var ax := absf(x); var az := absf(z)
	var n := n_a.get_noise_2d(x, z)
	var out := maxf(ax-61.0, az-91.0)
	if out > 0.0: return clampf(0.62+n*0.55, 0.25, 0.9)*(1.0 if out < 45.0 else 0.75)
	if _in(x, z, 16, 61, -23, 21): return 0.0
	if x < -8.0 and _in(x, z, -62, -8, 43, 76): return clampf(0.50+n*0.6, 0.12, 0.8)
	if x > 9.0 and _in(x, z, 9, 62, 40, 50): return 0.42
	if x > 9.0 and _in(x, z, 9, 62, 64, 92): return clampf(0.48+n*0.6, 0.1, 0.75)
	if x < -8.0 and _in(x, z, -62, -8, 76, 92): return 0.4
	if _in(x, z, -62, -59, 0, 44): return 0.45
	if _in(x, z, -61, -26, 2, 42): return 0.012         # лука
	if _in(x, z, -61, -24, -6, 3): return 0.22          # край луки
	if _in(x, z, -26, -18, 0, 44): return 0.07
	if x < -50.0 and z < -36.0: return 0.55              # за амбулаторією
	if _in(x, z, -62, -16, -72, -60): return 0.4
	if _in(x, z, -60, -22, -39, -8): return 0.12
	if ax > 7.0 and z < -64.0: return 0.22
	if ax > 7.0: return 0.06
	return 0.02

func _kind(x: float, z: float) -> String:
	var a := n_a.get_noise_2d(x*0.8+200.0, z*0.8)
	var r := rng.randf()
	if _in(x, z, -62, -24, -6, 44): return "alder" if r < 0.6 else "birch"
	if a > 0.12: return "pine" if r < 0.82 else "birch"
	if a > -0.10: return "pine" if r < 0.42 else ("birch" if r < 0.8 else "alder")
	return "birch" if r < 0.40 else ("alder" if r < 0.72 else ("oak" if r < 0.86 else "pine"))

func _hit(x: float, z: float) -> Dictionary:
	_ray.from = Vector3(x, 14, z); _ray.to = Vector3(x, -3, z)
	return _space.intersect_ray(_ray)

func _blocked(x: float, z: float, r: float) -> bool:
	if absf(x) > 66.0 or absf(z) > 97.0: return false
	for o in ([Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)] if r > 0.0 else [Vector2.ZERO]):
		var h := _hit(x+o.x, z+o.y)
		if h.is_empty(): continue
		if h.position.y > G.h(x+o.x, z+o.y)+0.22: return true
		var s = h.collider.get_meta("surf", "") if h.collider else ""
		if s in ["concrete", "tile", "metal", "wood", "brick"]: return true
	return false

func _add_tree(x: float, z: float, k: String, s := 0.0):
	var v: Array = KINDS[k]
	var vi := absi(floori(x/CH)*7+floori(z/CH)*13+k.length()) % v.size()   # один варіант виду на чанк — менше викликів
	trees.append([Vector3(x, G.h(x, z)-0.05, z), k, v[vi], s if s > 0.0 else rng.randf_range(0.78, 1.18), rng.randf()*TAU])

func _place_trees():
	var st := 3.4
	var x := -122.0
	while x < 122.0:
		var z := -152.0
		while z < 152.0:
			var d := _density(x, z)
			if d > 0.0 and rng.randf() < d:
				var px := x+rng.randf_range(-1.5, 1.5); var pz := z+rng.randf_range(-1.5, 1.5)
				if not _no_tree(px, pz) and not _blocked(px, pz, 1.1): _add_tree(px, pz, _kind(px, pz))
			z += st
		x += st
	for e in [[27.0, 15.5, "birch"], [54.5, -15.5, "oak"], [38.0, 17.0, "alder"], [21.5, -16.5, "birch"], [-55.0, 38.0, "oak"], [-31.0, 6.0, "birch"], [9.5, 60.5, "birch"], [-7.6, 56.0, "pine"], [-7.2, 37.0, "birch"], [9.0, 33.0, "oak"], [-23.0, 33.0, "oak"]]:
		if not _blocked(e[0], e[1], 0.8): _add_tree(e[0], e[1], e[2])

func _mm(mesh: Mesh, xf: Array, cust: Array, c: Vector3, r0: float, r1: float, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		var t: Transform3D = xf[i]; t.origin -= c
		mm.set_instance_transform(i, t); mm.set_instance_custom_data(i, cust[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm; n.position = c
	if r1 < 80.0 and (mesh.has_meta("g")): grass_nodes.append(n)
	else: tree_nodes.append(n)
	n.visibility_range_begin = r0; n.visibility_range_end = r1
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _build_trees():
	var chunks := {}
	for t in trees:
		var k := Vector2i(floori(t[0].x/CH), floori(t[0].z/CH))
		if not chunks.has(k): chunks[k] = []
		chunks[k].append(t)
	var shapes := {}
	for k in RADII:
		var s := CylinderShape3D.new(); s.radius = RADII[k]; s.height = 5.0; shapes[k] = s
	var quad := QuadMesh.new(); quad.size = Vector2(1, 1); quad.center_offset = Vector3(0, 0.5, 0); quad.material = m_far
	quad.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 1.2, 1.2))
	for k in chunks:
		var c := Vector3((k.x+0.5)*CH, 0, (k.y+0.5)*CH)
		var by := {}; var fx := []; var fc := []
		var near: bool = absf(c.x) < 90.0 and absf(c.z) < 122.0
		var body: StaticBody3D
		for t in chunks[k]:
			var p: Vector3 = t[0]; var s: float = t[3]
			var tilt := Basis(Vector3(cos(t[4]*3.0), 0, sin(t[4]*3.0)), 0.035*sin(t[4]*7.0))
			var xf := Transform3D(tilt*Basis(Vector3.UP, t[4]).scaled(Vector3.ONE*s), p)
			var b := 0.82+0.3*fposmod(t[4]*5.3, 1.0)
			if near:
				if not by.has(t[2]): by[t[2]] = [[], []]
				by[t[2]][0].append(xf); by[t[2]][1].append(Color(b, b, b*0.98, 1))
			var me = meta[t[2]]
			fx.append(Transform3D(Basis.IDENTITY.scaled(Vector3(me.w*s, me.h*s, me.w*s)), p-Vector3(0, 0.1, 0)))
			fc.append(Color(me.i, 1.0 if fposmod(t[4]*3.1, 1.0) > 0.5 else 0.0, b, 1))
			if absf(p.x) < 67.0 and absf(p.z) < 97.0:
				if body == null:
					body = StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0; body.set_meta("surf", "wood"); add_child(body)
				var cs := CollisionShape3D.new(); cs.shape = shapes[t[1]]; cs.position = p+Vector3(0, 2.4, 0); body.add_child(cs)
		for v in by:
			_mm(meshes[v+"_0"], by[v][0], by[v][1], c, 0.0, LOD0, false)
			_mm(meshes[v+"_1"], by[v][0], by[v][1], c, 0.0, 17.0, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_mm(meshes[v+"_1"], by[v][0], by[v][1], c, LOD0, LOD1, false)
		_mm(quad, fx, fc, c, LOD1 if near else 0.0, FAR, false)

# довкола схованок трава прим'ята: знахідку видно за кілька метрів
const FINDS := [Vector2(-52, 12), Vector2(-46, 33), Vector2(-56, 26), Vector2(-38, 8)]
func _thin_find(nm: String, a: Array):
	if a[0].is_empty(): return
	var big := nm.begins_with("reed") or nm.begins_with("weed") or nm.begins_with("shrub") or nm.begins_with("fern")
	if not big and not nm.begins_with("grass"): return
	for p in FINDS:
		if absf(a[0][0].origin.x-p.x) > GCH+4.0 or absf(a[0][0].origin.z-p.y) > GCH+4.0: continue
		for i in range(a[0].size()-1, -1, -1):
			if Vector2(a[0][i].origin.x, a[0][i].origin.z).distance_to(p) < (2.9 if big else 1.5): a[0].remove_at(i); a[1].remove_at(i)

func _ground_cover():
	# [меш, крок сітки, видимість, функція щільності 0..1, масштаб]
	var layers := [
		["grass0", 0.8, 29.0], ["grass1", 1.25, 29.0], ["grass2", 0.95, 29.0], ["reed0", 1.5, 52.0], ["weed0", 2.1, 34.0],
		["leaves0", 1.7, 24.0], ["fern0", 2.6, 32.0], ["fern1", 2.9, 32.0], ["shrub0", 4.2, 46.0], ["shrub1", 5.1, 46.0],
		["log0", 12.0, 55.0], ["stump0", 9.0, 42.0], ["brush0", 8.0, 30.0],
		["rock0", 23.0, 50.0], ["rock1", 27.0, 50.0], ["rock2", 19.0, 50.0], ["rock3", 25.0, 50.0], ["rock4", 21.0, 50.0]]
	var acc := _acc
	for l in ([] if not acc.is_empty() else layers):
		var nm: String = l[0]; var st: float = l[1]
		var x := -78.0
		while x < 78.0:
			var z := -108.0
			while z < 108.0:
				var px := x+rng.randf()*st; var pz := z+rng.randf()*st
				z += st
				var d := _cover(nm, px, pz)
				if d <= 0.0 or rng.randf() > d: continue
				if _bad_ground(px, pz) or _blocked(px, pz, 0.0): continue
				var k := [nm, floori(px/GCH), floori(pz/GCH)]
				if not acc.has(k): acc[k] = [[], []]
				var s := rng.randf_range(0.7, 1.25)
				if nm.begins_with("rock"): s = rng.randf_range(0.18, 0.55)
				if nm == "log0": s = rng.randf_range(0.7, 1.2)
				var b := Basis(Vector3.UP, rng.randf()*TAU).scaled(Vector3(s, s*rng.randf_range(0.8, 1.2), s))
				acc[k][0].append(Transform3D(b, Vector3(px, G.h(px, pz), pz)))
				var v := rng.randf_range(0.68, 1.05); var w := rng.randf_range(-0.05, 0.05)
				acc[k][1].append(Color(v+w, v, v-w, 1))
			x += st
	var vis := {}
	for l in layers: vis[l[0]] = l[2]
	var shape := CapsuleShape3D.new(); shape.radius = 0.2; shape.height = 6.2
	var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0; body.set_meta("surf", "wood"); add_child(body)
	var stone := StaticBody3D.new(); stone.collision_layer = 1; stone.collision_mask = 0; stone.set_meta("surf", "concrete"); add_child(stone)
	for k in acc:
		var c := Vector3((k[1]+0.5)*GCH, 0, (k[2]+0.5)*GCH)
		_thin_find(k[0], acc[k])
		_mm(meshes[k[0]], acc[k][0], acc[k][1], c, 0.0, vis[k[0]]+6.0, false)
		if k[0].begins_with("rock"):
			for t in acc[k][0]:
				var ss: float = t.basis.get_scale().x
				if ss < 0.3 or absf(t.origin.x) > 66.0: continue
				var cs := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = ss*0.95; cs.shape = sp
				cs.position = t.origin+Vector3(0, ss*0.15, 0); stone.add_child(cs)
		if k[0] == "log0":
			for t in acc[k][0]:
				var cs := CollisionShape3D.new(); cs.shape = shape
				cs.transform = Transform3D(t.basis.orthonormalized()*Basis(Vector3.BACK, PI*0.5), t.origin+Vector3(0, 0.16, 0)); body.add_child(cs)

func _bad_ground(x: float, z: float) -> bool:
	if absf(x) < 3.05 and absf(z) < 97.0: return true
	if _in(x, z, -20, 60, -27.6, -22.4): return true
	if _in(x, z, -50.5, -25.5, -60.5, -41.5): return true
	if _in(x, z, 43, 55, 53, 63): return true
	if Vector2(x+14, z-26).length() < 2.6: return true
	return false

func _cover(nm: String, x: float, z: float) -> float:
	var ax := absf(x); var az := absf(z)
	var n := n_a.get_noise_2d(x*1.7, z*1.7); var f := n_b.get_noise_2d(x, z)
	var woods := clampf((_density(x, z)-0.15)*3.0, 0.0, 1.0)
	var meadow := 1.0 if _in(x, z, -61, -25, 3, 41) else 0.0
	var ruins := 1.0 if _in(x, z, 18, 60, -22, 20) else 0.0
	var camp := clampf((Vector2(x+14, z-26).length()-3.5)/4.0, 0.0, 1.0)
	var road := clampf((ax-3.0)/2.0, 0.15, 1.0)
	var run := clampf(_seg_d(Vector2(x, z), Vector2(-20, -44), Vector2(44, 58))/3.0-0.3, 0.0, 1.0)
	match nm:
		"grass0": return clampf(0.55+f*1.1+meadow*0.35-woods*0.35-ruins*0.3, 0.0, 1.0)*camp*road
		"grass1": return clampf(0.35+n*1.2+meadow*0.45-woods*0.3-ruins*0.25, 0.0, 1.0)*camp*road
		"grass2": return clampf(0.4-f*1.1+woods*0.1, 0.0, 1.0)*camp
		"reed0": return meadow*clampf((n-0.02)*4.0, 0.0, 0.9) if Vector2(x+24, z-22).length() > 6.0 else 0.0
		"weed0": return clampf(0.12+n*0.7+ruins*0.1, 0.0, 0.6)*(1.0-woods*0.6)*camp*road
		"leaves0": return clampf(0.18+woods*0.75+f*0.3-meadow*0.3, 0.0, 1.0)
		"fern0", "fern1": return woods*clampf(0.28+f*1.4, 0.0, 0.8)*camp
		"shrub0", "shrub1":
			if _no_tree(x, z) or run < 0.9: return 0.0
			return clampf(0.10+woods*0.25+n*0.5, 0.0, 0.5)*(0.3 if meadow > 0.0 else 1.0)*(0.3 if ruins > 0.0 else 1.0)*clampf((ax-4.0)/3.0, 0.0, 1.0)
		"log0", "stump0", "brush0":
			if _no_tree(x, z) or run < 0.95 or ax < 6.0 or camp < 1.0: return 0.0
			return woods*(0.38 if nm == "log0" else 0.45)
	if nm.begins_with("rock"):
		if _no_tree(x, z) or run < 0.95 or ax < 6.5 or camp < 1.0: return 0.0
		return 0.55
	return 0.0

func _falling():
	fall = CPUParticles3D.new()
	fall.amount = 26; fall.lifetime = 9.0; fall.preprocess = 9.0
	fall.local_coords = false
	fall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(13, 3, 13)
	fall.direction = Vector3(0, -1, 0); fall.spread = 60; fall.initial_velocity_min = 0.1; fall.initial_velocity_max = 0.6
	fall.damping_min = 0.35; fall.damping_max = 0.7
	fall.angle_min = 0; fall.angle_max = 360; fall.angular_velocity_min = -120; fall.angular_velocity_max = 120
	fall.particle_flag_rotate_y = true
	fall.scale_amount_min = 0.6; fall.scale_amount_max = 1.2
	var q := QuadMesh.new(); q.size = Vector2(0.085, 0.085)
	var a := AtlasTexture.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	m.albedo_texture = load(DIR+"cards.png") if ResourceLoader.exists(DIR+"cards.png") else null
	m.uv1_scale = Vector3(0.125, 0.125, 1); m.uv1_offset = Vector3(0.5, 0.75, 0)
	m.albedo_color = Color(0.95, 0.85, 0.7); m.roughness = 0.9
	q.material = m; fall.mesh = q
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)
