class_name Env extends Node3D
# Небо, світло, туман, дощ, сніг, буря, екранний прохід. Додай один вузол Env у світ і клич set_mood().
# Усе, що нижче позначено «ціль», гра може міняти будь-коли: значення доганяють плавно.

const TOWN_FOG_RADIUS := 60.0
const TOWN_FOG_REDUCTION := 0.33
const SWAMP_CARD_FROM := 18.0
const SWAMP_CARD_TO := 28.0

const MOODS := {
	"night_day": {"zen": Color(0.062, 0.105, 0.20), "hor": Color(0.27, 0.36, 0.51), "fogc": Color(0.15, 0.20, 0.29), "sunc": Color(0.62, 0.72, 0.95), "sun": 0.52, "az": 296.0, "alt": 12.0,
		"glow": 0.54, "amb": 0.29, "fog": 0.014, "cards": 0.042, "rain": 0.24, "snow": 0.0, "wind": 0.4, "wet": 0.72, "cover": 0.55, "dark": 0.78, "expo": 1.02, "sat": 0.96, "con": 1.04, "energy": 0.24, "vol": 0.011},
	"night_dawn": {"zen": Color(0.08, 0.13, 0.23), "hor": Color(0.33, 0.38, 0.53), "fogc": Color(0.18, 0.22, 0.31), "sunc": Color(0.62, 0.72, 0.95), "sun": 0.55, "az": 294.0, "alt": 11.0,
		"glow": 0.68, "amb": 0.21, "fog": 0.014, "cards": 0.06, "rain": 0.0, "snow": 0.0, "wind": 0.15, "wet": 0.8, "cover": 0.46, "dark": 0.72, "expo": 1.04, "sat": 0.96, "con": 1.05, "energy": 0.28, "vol": 0.013},
	"night_swamp": {"zen": Color(0.047, 0.096, 0.16), "hor": Color(0.23, 0.34, 0.42), "fogc": Color(0.13, 0.20, 0.25), "sunc": Color(0.62, 0.72, 0.95), "sun": 0.4, "az": 298.0, "alt": 12.0,
		"glow": 0.37, "amb": 0.27, "fog": 0.022, "cards": 0.071, "rain": 0.1, "snow": 0.0, "wind": 0.2, "wet": 0.9, "cover": 0.63, "dark": 0.76, "expo": 1.02, "sat": 0.96, "con": 1.03, "energy": 0.23, "vol": 0.021},
	"night_school": {"zen": Color(0.054, 0.081, 0.17), "hor": Color(0.24, 0.30, 0.46), "fogc": Color(0.14, 0.18, 0.27), "sunc": Color(0.62, 0.72, 0.95), "sun": 0.45, "az": 301.0, "alt": 11.0,
		"glow": 0.42, "amb": 0.25, "fog": 0.016, "cards": 0.045, "rain": 0.4, "snow": 0.0, "wind": 0.5, "wet": 0.85, "cover": 0.71, "dark": 0.78, "expo": 1.0, "sat": 0.96, "con": 1.03, "energy": 0.22, "vol": 0.011},
	"night_storm": {"zen": Color(0.085, 0.041, 0.09), "hor": Color(0.32, 0.13, 0.19), "fogc": Color(0.18, 0.12, 0.19), "sunc": Color(0.62, 0.72, 0.95), "sun": 0.75, "az": 301.0, "alt": 10.0,
		"glow": 0.25, "amb": 0.95, "fog": 0.011, "cards": 0.04, "rain": 0.6, "snow": 0.0, "wind": 0.9, "wet": 0.95, "cover": 0.82, "dark": 0.82, "expo": 1.24, "sat": 0.96, "con": 1.05, "energy": 0.30, "vol": 0.008},
	# sun: [колір, сила, азимут° (звідки світить, 0 = північ, 90 = схід), висота°]; amb — сила світла неба; fog — густота на метр; fogh — туман при землі
	"day": {"zen": Color(0.235, 0.30, 0.385), "hor": Color(0.60, 0.565, 0.505), "fogc": Color(0.41, 0.42, 0.415), "sunc": Color(1.0, 0.78, 0.54), "sun": 2.7, "az": 316.0, "alt": 19.0,
		"glow": 0.68, "amb": 1.0, "fog": 0.0105, "cards": 0.13, "rain": 0.24, "snow": 0.0, "wind": 0.4, "wet": 0.72, "cover": 0.5, "dark": 0.62, "expo": 1.04, "sat": 1.1, "con": 1.19, "energy": 1.0, "vol": 0.0085},
	"swamp": {"zen": Color(0.21, 0.285, 0.29), "hor": Color(0.50, 0.53, 0.41), "fogc": Color(0.325, 0.375, 0.295), "sunc": Color(1.0, 0.90, 0.60), "sun": 1.7, "az": 304.0, "alt": 20.0,
		"glow": 0.3, "amb": 0.95, "fog": 0.018, "cards": 0.26, "rain": 0.10, "snow": 0.0, "wind": 0.2, "wet": 0.9, "cover": 0.55, "dark": 0.5, "expo": 1.02, "sat": 1.06, "con": 1.17, "energy": 0.95, "vol": 0.018},
	"school": {"zen": Color(0.20, 0.235, 0.28), "hor": Color(0.42, 0.43, 0.43), "fogc": Color(0.30, 0.325, 0.345), "sunc": Color(1.0, 0.86, 0.68), "sun": 2.0, "az": 206.0, "alt": 25.0,
		"glow": 0.45, "amb": 0.85, "fog": 0.013, "cards": 0.16, "rain": 0.4, "snow": 0.0, "wind": 0.5, "wet": 0.85, "cover": 0.7, "dark": 0.6, "expo": 1.0, "sat": 1.02, "con": 1.16, "energy": 0.85, "vol": 0.009},
	"storm": {"zen": Color(0.17, 0.18, 0.225), "hor": Color(0.42, 0.355, 0.335), "fogc": Color(0.33, 0.315, 0.325), "sunc": Color(1.0, 0.66, 0.44), "sun": 1.9, "az": 228.0, "alt": 17.0,
		"glow": 0.4, "amb": 2.5, "fog": 0.0085, "cards": 0.13, "rain": 0.6, "snow": 0.0, "wind": 0.9, "wet": 0.95, "cover": 0.8, "dark": 0.65, "expo": 1.32, "sat": 1.08, "con": 1.12, "energy": 0.9, "vol": 0.006},
	"shelter": {"zen": Color(0.12, 0.12, 0.14), "hor": Color(0.24, 0.20, 0.19), "fogc": Color(0.13, 0.115, 0.115), "sunc": Color(1.0, 0.72, 0.55), "sun": 0.15, "az": 228.0, "alt": 17.0,
		"glow": 0.1, "amb": 1.1, "fog": 0.004, "cards": 0.0, "rain": 0.6, "snow": 0.0, "wind": 0.8, "wet": 0.9, "cover": 0.8, "dark": 0.65, "expo": 1.08, "sat": 1.02, "con": 1.1, "energy": 0.6, "vol": 0.006},
	"after": {"zen": Color(0.36, 0.445, 0.56), "hor": Color(0.74, 0.70, 0.66), "fogc": Color(0.54, 0.575, 0.62), "sunc": Color(1.0, 0.85, 0.68), "sun": 1.9, "az": 140.0, "alt": 20.0,
		"glow": 0.8, "amb": 0.95, "fog": 0.0105, "cards": 0.14, "rain": 0.0, "snow": 0.55, "wind": 0.08, "wet": 0.5, "cover": 0.35, "dark": 0.35, "expo": 0.98, "sat": 0.98, "con": 1.15, "energy": 1.0, "vol": 0.008},
	"dawn": {"zen": Color(0.20, 0.265, 0.36), "hor": Color(0.60, 0.47, 0.39), "fogc": Color(0.36, 0.345, 0.35), "sunc": Color(1.0, 0.70, 0.44), "sun": 2.2, "az": 62.0, "alt": 9.0,
		"glow": 1.3, "amb": 0.66, "fog": 0.0115, "cards": 0.34, "rain": 0.0, "snow": 0.0, "wind": 0.15, "wet": 0.8, "cover": 0.35, "dark": 0.45, "expo": 1.02, "sat": 1.08, "con": 1.16, "energy": 0.95, "vol": 0.011},
}

# --- цілі, які міняє гра ---
var storm := 0.0
var storm_edge := 0.0
var rain := 0.32
var snow := 0.0          # сила снігопаду; покрив росте сам, або став snow_cover
var wind := 0.4
var wet := 0.72
var snow_cover := -1.0   # <0 — росте сам від снігопаду; інакше ціль 0..1
var time_mul := 1.0      # швидкість дощу й хмар (для сповільнення Невпаді, якщо не через Engine.time_scale)
var ground_y := 0.0
var auto_lightning := true
var flash_mul := 1.0     # 0 — без спалахів

signal lightning_struck(pos: Vector3, near: bool)

# --- стан ---
var mood := "day"
var base_mood := "day"
var sun: DirectionalLight3D
var bolt_light: DirectionalLight3D
var fill: DirectionalLight3D	# розсіяне світло кімнат: без нього поза плямою ліхтаря суцільна чорнота
var _fill := 0.0
var _clear_volume: FogVolume
var _clear_mat: FogMaterial
var we: WorldEnvironment
var e: Environment
var _tone: Gradient
var sky_mat: ShaderMaterial
var _cur := {}
var _from := {}
var _to := {}
var _t := 1.0
var _dur := 0.0
var _storm := 0.0
var _rain := 0.32
var _snow := 0.0
var _cover := 0.0
var _wind := 0.4
var _wet := 0.72
var _clock := 0.0        # хмари
var _rclock := 0.0       # дощ
var _rise := 0.0
var _flash := 0.0
var _flash_az := 0.0
var _flash_q: Array[float] = []
var _next_bolt := 5.0
var _in := 0.0
var _in_flag := false
var _sky_dirty := 0.0
var _sky_key := -1.0
var _box_ver := -1

var _rain_mi: MultiMeshInstance3D
var _splash_mi: MultiMeshInstance3D
var _hold_mi: MultiMeshInstance3D
var _card_mi: MultiMeshInstance3D
var _rain_m: ShaderMaterial
var _splash_m: ShaderMaterial
var _hold_m: ShaderMaterial
var _card_m: ShaderMaterial
var _bolt_mi: MeshInstance3D
var _bolt_m: StandardMaterial3D
var _layer: CanvasLayer
var _rect: ColorRect
var _scr: ShaderMaterial
var _hold_target := 0.0
var _hold := 0.0
var _hold_fall := 0.0
var _hold_c := Vector3.ZERO

var _frost_t := 0.0
var _hurt_t := 0.0
var _rad_t := 0.0
var _frost := 0.0
var _hurt := 0.0
var _rad := 0.0
var _dark := 0.0
var _chill := 0.0

static var _clock_added := false

func _enter_tree() -> void:
	# глобальний параметр шейдерів, якого може не бути в project.godot
	if not _clock_added and not ProjectSettings.has_setting("shader_globals/env_clock"):
		RenderingServer.global_shader_parameter_add("env_clock", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	_clock_added = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	_build()
	_cur = _mood_values("day")
	_apply_cfg()
	Cfg.changed.connect(_apply_cfg)
	set_mood(mood)

# ================= виклики гри =================
func _mood_values(m: String) -> Dictionary:
	var values: Dictionary = MOODS[m].duplicate()
	values["moon"] = 1.0 if m.begins_with("night_") else 0.0
	m = m.trim_prefix("night_")
	values["town"] = 1.0 if m in ["day", "dawn"] else 0.0
	values["reeds"] = 1.0 if m == "swamp" else 0.0
	return values

func set_mood(m: String, secs := 0.0) -> void:
	if not MOODS.has(m):
		push_warning("Env: нема настрою " + m)
		return
	base_mood = m.trim_prefix("night_")
	mood = "night_" + m if Game.night and MOODS.has("night_" + m) else m
	_to = _mood_values(mood)
	m = base_mood
	if m != "storm": storm_edge = 0.0
	rain = _to["rain"]; snow = _to["snow"]; wind = _to["wind"]; wet = _to["wet"]
	if m != "storm" and m != "shelter": storm = 0.0
	if _cur.is_empty() or e == null: return
	_from = _cur.duplicate()
	_dur = secs
	_t = 0.0 if secs > 0.0 else 1.0
	if secs <= 0.0:
		_cur = _to.duplicate()
		_storm = storm; _rain = rain; _snow = snow; _wind = wind; _wet = wet
		_cover = maxf(snow_cover, 0.0) if snow_cover >= 0.0 else (0.55 if snow > 0.0 else 0.0)
		_push(0.0, true)

func lightning(near := false) -> void:
	var az := randf() * TAU
	var cam := get_viewport().get_camera_3d()
	if cam:	# здебільшого там, куди дивиться гравець
		var f := -cam.global_basis.z
		az = atan2(f.z, f.x) + randf_range(-0.75, 0.75)
	_flash_az = az
	_flash_q.assign([0.0, 0.06, 0.13, 0.17, 0.30] if near else [0.0, 0.09, 0.22])
	_flash = 1.0
	var dist := randf_range(45.0, 75.0) if near else randf_range(95.0, 150.0)
	var c := cam.global_position if cam else Vector3.ZERO
	var at := Vector3(c.x + cos(az) * dist, 0.0, c.z + sin(az) * dist)
	_show_bolt(at, near)
	bolt_light.rotation = Vector3(deg_to_rad(-randf_range(28.0, 50.0)), -az - PI * 0.5 + PI, 0)
	bolt_light.look_at_from_position(Vector3.ZERO, Vector3(-cos(az), -0.75, -sin(az)))
	_near_flash = near
	lightning_struck.emit(at, near)

var _near_flash := false

func inside(on: bool) -> void:
	_in_flag = on

func is_inside() -> bool:
	return _in > 0.5

func freeze_drops(center: Vector3, radius: float) -> void:
	# Клич щокадру чи один раз; радіус 0 — краплі зриваються й падають.
	if radius > 0.05:
		_hold_c = center if _hold < 0.05 else _hold_c.lerp(center, 0.12)
		_hold_fall = 0.0
	_hold_target = maxf(radius, 0.0)

func frost(amount: float) -> void: _frost_t = clampf(amount, 0.0, 1.0)
func chill(amount: float) -> void: _chill = clampf(amount, 0.0, 1.0)	# Невпадь стиснуто: світ холоне й блякне
func hurt(amount: float) -> void: _hurt_t = clampf(amount, 0.0, 1.0)
func radiation(amount: float) -> void: _rad_t = clampf(amount, 0.0, 1.0)
func fade(amount: float, col := Color.BLACK) -> void:	# затемнення екрана (монтаж між моментами)
	_dark = clampf(amount, 0.0, 1.0)
	_scr.set_shader_parameter("dark_col", Vector3(col.r, col.g, col.b))

# ================= побудова =================
func _build() -> void:
	we = WorldEnvironment.new()
	e = Environment.new()
	e.background_mode = Environment.BG_SKY
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("t_pano", load("res://assets/sky/overcast_soil_puresky.hdr"))
	sky_mat.set_shader_parameter("t_cloud", load("res://assets/textures/fx/noise_cloud.png"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_sky_affect = 0.0
	e.fog_aerial_perspective = 0.35
	var gr := Gradient.new()	# легке тонування: холодні тіні, тепле світло
	gr.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	gr.colors = PackedColorArray([Color(0.0, 0.004, 0.008), Color(0.236, 0.25, 0.257), Color(0.502, 0.5, 0.492), Color(0.768, 0.75, 0.728), Color(1.0, 0.985, 0.95)])
	_tone = gr
	e.adjustment_color_correction = GradientTexture1D.new()
	_apply_brightness()
	Cfg.brightness_changed.connect(_apply_brightness)
	we.environment = e
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_angular_distance = 1.2
	sun.light_specular = 0.05	# інакше на мокрому стоїть біла пляма
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.6
	add_child(sun)
	bolt_light = DirectionalLight3D.new()
	bolt_light.light_color = Color(0.86, 0.88, 1.0)
	bolt_light.light_specular = 0.2	# інакше мокра земля спалахує білим, ніби сніг
	bolt_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	bolt_light.shadow_enabled = false
	bolt_light.visible = false
	add_child(bolt_light)
	fill = DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.74, 0.96)
	fill.light_specular = 0.12
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.shadow_enabled = false
	fill.light_volumetric_fog_energy = 0.0
	fill.rotation_degrees = Vector3(-38, 118, 0)
	fill.visible = false
	add_child(fill)
	# зерна
	_rain_m = _mat("rain"); _splash_m = _mat("rain_splash"); _hold_m = _mat("rain_hold"); _card_m = _mat("rain_fogcard")
	_card_m.set_shader_parameter("t_card", load("res://assets/textures/fx/fog_card.png"))
	_rain_mi = _grains(_rain_m, 1500, 1, 3)
	_splash_mi = _grains(_splash_m, 220, 2, 2)
	_hold_mi = _grains(_hold_m, 1800, 3, 4)
	_card_mi = _grains(_card_m, 14, 4, 1)
	_hold_mi.visible = false
	# блискавка
	_bolt_mi = MeshInstance3D.new()
	_bolt_m = StandardMaterial3D.new()
	_bolt_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bolt_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt_m.disable_fog = true
	_bolt_m.vertex_color_use_as_albedo = true
	_bolt_mi.material_override = _bolt_m
	_bolt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt_mi.visible = false
	add_child(_bolt_mi)
	# екран
	_layer = CanvasLayer.new()
	_layer.layer = -1
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scr = _mat("screen")
	_scr.set_shader_parameter("t_frost", load("res://assets/textures/fx/frost.png"))
	_rect.material = _scr
	_layer.add_child(_rect)

func _apply_brightness() -> void:
	# Гама перед тонуванням. Перераховуємо наявну таблицю лише при зміні повзунка.
	var tex := e.adjustment_color_correction as GradientTexture1D
	if Cfg.brightness == 1.0:
		tex.gradient = _tone
		return
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in tex.width:
		var x := float(i) / (tex.width - 1)
		offsets.append(x)
		colors.append(_tone.sample(pow(x, 1.0 / Cfg.brightness)))
	var curve := Gradient.new()
	curve.offsets = offsets
	curve.colors = colors
	tex.gradient = curve

func brightness_sample(level: float) -> Color:
	return (e.adjustment_color_correction as GradientTexture1D).gradient.sample(level)

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m

func _grains(m: Material, count: int, sd: int, prio: int) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = count
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in count: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r.randf(), r.randf(), r.randf())))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 200, 1000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	(m as ShaderMaterial).render_priority = prio
	add_child(mi)
	return mi

func _apply_cfg() -> void:
	var q: int = Cfg.quality
	var fw: bool = Cfg.is_forward()
	# тіні сонця
	var sh: int = Cfg.shadows
	sun.shadow_enabled = sh > 0
	sun.directional_shadow_fade_start = 0.75
	match sh:
		0, 1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 32.0
		2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_split_1 = 0.27
			sun.directional_shadow_max_distance = 50.0
		_:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_split_1 = 0.07
			sun.directional_shadow_split_2 = 0.18
			sun.directional_shadow_split_3 = 0.42
			sun.directional_shadow_max_distance = 120.0 if sh == 3 else 170.0
	RenderingServer.directional_shadow_atlas_set_size(1536 if sh <= 1 else (2048 if sh == 2 else 4096), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if q == 0 else (RenderingServer.SHADOW_QUALITY_SOFT_LOW if q == 1 else (RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q == 2 else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)))
	if Cfg.args.has("cold"):
		# лише для перевірки: незвична пара фільтрів робить усі шейдери новими для драйвера, як на щойно купленому комп'ютері
		RenderingServer.light_projectors_set_filter(int(Cfg.args["cold"]) % 6)
		RenderingServer.decals_set_filter(int(Cfg.args["cold"]) / 6)
	# частки
	_rain_mi.multimesh.visible_instance_count = [700, 1000, 1500, 1500][q]
	_splash_mi.multimesh.visible_instance_count = [70, 120, 220, 220][q]
	_hold_mi.multimesh.visible_instance_count = [900, 1300, 1800, 1800][q]
	_card_mi.multimesh.visible_instance_count = [0, 9, 10, 12][q]
	_card_mi.visible = Cfg.fog >= 1
	# Картка впритул закриває пів екрана й з'їдає кадри, тож на ноуті пасма лишаються віддалік.
	_card_m.set_shader_parameter("near_from", 5.0 if fw else 15.0)
	_card_m.set_shader_parameter("near_to", 15.0 if fw else 27.0)
	# глов
	e.glow_enabled = q >= 1
	e.glow_normalized = false
	e.glow_intensity = 0.5 if fw else 0.42
	e.glow_strength = 1.0
	e.glow_bloom = 0.02
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.glow_hdr_threshold = 0.95
	e.glow_hdr_scale = 1.6
	for i in 7: e.set_glow_level(i, [0.0, 0.0, 0.7, 0.8, 0.6, 0.0, 0.0][i] if not fw else [0.0, 0.4, 0.7, 0.8, 0.6, 0.35, 0.0][i])
	# лише Forward+
	e.volumetric_fog_enabled = fw and Cfg.fog >= 2
	e.sdfgi_enabled = fw and q >= 2
	e.ssao_enabled = fw and q >= 2
	e.ssil_enabled = fw and q >= 3
	e.ssr_enabled = fw and q >= 2
	if fw:
		if _clear_volume == null:
			_clear_mat = FogMaterial.new()
			_clear_mat.edge_fade = 0.1
			_clear_volume = FogVolume.new()
			_clear_volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			_clear_volume.size = Vector3.ONE * (2.0 * TOWN_FOG_RADIUS)
			_clear_volume.material = _clear_mat
			_clear_volume.visible = false
			add_child(_clear_volume)
		e.volumetric_fog_length = 80.0
		e.volumetric_fog_sky_affect = 0.4	# інакше туман з'їдає хмари
		e.volumetric_fog_detail_spread = 2.0
		e.volumetric_fog_gi_inject = 0.6
		e.volumetric_fog_anisotropy = 0.62
		e.volumetric_fog_ambient_inject = 0.12
		e.volumetric_fog_temporal_reprojection_enabled = true
		RenderingServer.environment_set_volumetric_fog_volume_size(96 if Cfg.fog == 2 else 128, 80 if Cfg.fog == 2 else 96)
		RenderingServer.environment_set_volumetric_fog_filter_active(true)
		e.sdfgi_use_occlusion = true
		e.sdfgi_read_sky_light = true
		e.sdfgi_cascades = 4 if q == 2 else 5
		e.sdfgi_min_cell_size = 0.25
		e.sdfgi_bounce_feedback = 0.45
		e.sdfgi_energy = 1.0
		e.ssao_radius = 0.9
		e.ssao_intensity = 2.2
		e.ssao_power = 1.6
		e.ssao_light_affect = 0.15
		e.ssil_intensity = 0.9
		e.ssil_radius = 4.0
		e.ssr_max_steps = 80 if q == 2 else 128
		e.ssr_fade_in = 0.1
		e.ssr_fade_out = 1.2
		e.ssr_depth_tolerance = 0.6
		e.sky.radiance_size = Sky.RADIANCE_SIZE_256
		# тонкі ручки рушія: Ультра бере повну роздільність там, де Висока — половинну
		var top := q >= 3
		RenderingServer.gi_set_use_half_resolution(not top)
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_32)
		RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_15_FRAMES)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, not top, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
		RenderingServer.environment_glow_set_use_bicubic_upscale(true)
		if RenderingServer.has_method("environment_set_ssr_half_size"): RenderingServer.call("environment_set_ssr_half_size", not top)
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if top else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		get_viewport().positional_shadow_atlas_size = 4096
	_scr.set_shader_parameter("grain", [0.0, 0.0, 0.013, 0.014][q])
	_push(0.0, true)

# ================= щокадру =================
func _process(dt: float) -> void:
	if e == null: return
	var ts := Engine.time_scale
	var rdt := dt / maxf(ts, 0.05)	# справжній час для екранних ефектів
	if _t < 1.0:
		_t = minf(_t + dt / maxf(_dur, 0.001), 1.0)
		var k := smoothstep(0.0, 1.0, _t)
		for key in _to:
			var a = _from[key]
			var b = _to[key]
			if a is Color: _cur[key] = (a as Color).lerp(b, k)
			elif key == "az": _cur[key] = rad_to_deg(lerp_angle(deg_to_rad(a), deg_to_rad(b), k))
			else: _cur[key] = lerpf(a, b, k)
	_storm = move_toward(_storm, clampf(storm, 0.0, 1.0), dt * 0.6)
	_rain = move_toward(_rain, clampf(rain, 0.0, 1.0), dt * 0.35)
	_snow = move_toward(_snow, clampf(snow, 0.0, 1.0), dt * 0.3)
	_wind = move_toward(_wind, clampf(maxf(wind, _storm), 0.0, 1.5), dt * 0.4)
	_wet = move_toward(_wet, clampf(wet, 0.0, 1.0), dt * 0.1)
	if snow_cover >= 0.0: _cover = move_toward(_cover, snow_cover, dt * 0.25)
	else: _cover = move_toward(_cover, 0.75 if _snow > 0.05 else 0.0, dt * (0.006 if _snow > 0.05 else 0.1))
	_clock += dt * time_mul * (1.0 + _storm * 2.5)
	_rclock = fposmod(_rclock + dt * time_mul, 3600.0)
	_rise += dt * time_mul * (0.35 + _storm * 0.85)
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else Vector3.ZERO
	var want_in := 1.0 if _in_flag or (cam and Mats.is_indoor(cp)) else 0.0
	_in = move_toward(_in, want_in, dt * 1.6)
	# спалахи
	if _storm > 0.35 and auto_lightning and not get_tree().paused:
		_next_bolt -= dt
		if _next_bolt <= 0.0:
			_next_bolt = lerpf(7.0, 1.7, _storm) * randf_range(0.6, 1.5)
			lightning(_storm > 0.75 and randf() < 0.4)
	if not _flash_q.is_empty():
		for i in _flash_q.size(): _flash_q[i] -= dt
		if _flash_q[0] <= 0.0:
			_flash_q.pop_front()
			_flash = randf_range(0.6, 1.0)
	_flash = _flash * exp(-dt * 11.0) if _flash > 0.004 else 0.0
	# завмерлі краплі
	if _hold_target > 0.05: _hold = lerpf(_hold, _hold_target, 1.0 - exp(-dt * 5.0))
	elif _hold > 0.0:
		_hold_fall += dt * (1.5 + _hold_fall * 5.0)
		if _hold_fall > 2.4:
			_hold = 0.0
			_hold_fall = 0.0
	_frost = lerpf(_frost, _frost_t, 1.0 - exp(-rdt * 4.0))
	_hurt = lerpf(_hurt, _hurt_t, 1.0 - exp(-rdt * 9.0))
	_rad = lerpf(_rad, _rad_t, 1.0 - exp(-rdt * 5.0))
	_push(dt, false)

func _push(dt: float, force: bool) -> void:
	if e == null or _cur.is_empty(): return
	var s := _storm
	var fw: bool = Cfg.is_forward()
	# лише школа: обриси дверей, парт і Тапера мають читатися поза ліхтарем
	_fill = move_toward(_fill, _in if base_mood == "school" else 0.0, dt * 1.6)
	RenderingServer.global_shader_parameter_set("wetness", _wet)
	RenderingServer.global_shader_parameter_set("wind_strength", _wind)
	RenderingServer.global_shader_parameter_set("storm_amount", s)
	RenderingServer.global_shader_parameter_set("snow_amount", _cover)
	RenderingServer.global_shader_parameter_set("env_clock", Vector4(_clock, _rise, _flash * flash_mul, _flash_az))
	var moon: float = _cur["moon"]
	var red := Color(1.0, 0.47, 0.23).lerp(Color(0.84, 0.42, 0.51), moon)
	sun.shadow_opacity = lerpf(1.0, 0.48, moon)
	# сонце
	var az := deg_to_rad(_cur["az"])
	var alt := deg_to_rad(_cur["alt"])
	var sd := Vector3(sin(az) * cos(alt), sin(alt), -cos(az) * cos(alt))
	sun.look_at_from_position(Vector3.ZERO, -sd)
	sun.light_color = (_cur["sunc"] as Color).lerp(red, smoothstep(0.2, 0.8, s) * 0.8)
	sun.light_energy = float(_cur["sun"]) * lerpf(1.0, 0.86, s) * (0.92 + 0.08 * sin(_clock * 0.31) * (1.0 - s))
	# спалах блискавки світить на землю
	bolt_light.visible = _flash > 0.02
	if bolt_light.visible: bolt_light.light_energy = _flash * flash_mul * (1.5 if _near_flash else 0.8)
	if _bolt_mi.visible:
		_bolt_m.albedo_color = Color(1.0, 0.9, 0.9, clampf(_flash * 1.7, 0.0, 1.0))
		if _flash < 0.03 and _flash_q.is_empty(): _bolt_mi.visible = false
	# небо: перераховуємо відбиття лише коли справді змінилось
	var fogc: Color = _cur["fogc"]
	var storm_fog := Color(0.350, 0.190, 0.118).lerp(Color(0.225, 0.087, 0.135), moon)
	var fc := fogc.lerp(storm_fog, smoothstep(0.15, 0.95, s) * 0.84)
	_sky_dirty -= dt
	# Кожна зміна змушує перерахувати відбиття — це дорого, тому в бурю лише зрідка: вид неба й так рухає шейдер.
	var key := s * 3.0 + _t + float(_cur["energy"])
	if force or (_sky_dirty <= 0.0 and absf(key - _sky_key) > (0.02 if _t < 1.0 else 0.3)):
		_sky_dirty = 0.7 if _t < 1.0 else 3.0
		_sky_key = key
		sky_mat.set_shader_parameter("zenith", _v(_cur["zen"]))
		sky_mat.set_shader_parameter("horizon", _v(_cur["hor"]))
		sky_mat.set_shader_parameter("fog_col", _v(fogc))
		sky_mat.set_shader_parameter("sun_col", _v(_cur["sunc"]))
		sky_mat.set_shader_parameter("sun_dir", sd)
		sky_mat.set_shader_parameter("sun_glow", _cur["glow"])
		sky_mat.set_shader_parameter("cloud_cover", _cur["cover"])
		sky_mat.set_shader_parameter("cloud_dark", _cur["dark"])
		sky_mat.set_shader_parameter("energy", _cur["energy"])
		sky_mat.set_shader_parameter("moon", moon)
		sky_mat.set_shader_parameter("storm_low", Vector3(1.10, 0.305, 0.085).lerp(Vector3(0.68, 0.062, 0.115), moon))
		sky_mat.set_shader_parameter("storm_high", Vector3(0.066, 0.040, 0.047).lerp(Vector3(0.056, 0.018, 0.052), moon))
	# туман і світло неба; у приміщенні туман майже зникає
	var fog_in := lerpf(1.0, 0.16, _in)
	e.fog_light_color = fc
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.045 * (1.0 - s)
	e.fog_density = float(_cur["fog"]) * fog_in * (0.5 if e.volumetric_fog_enabled else 1.0) * lerpf(1.0, 1.3, s)
	e.ambient_light_energy = float(_cur["amb"]) * lerpf(1.0, 1.7, s) * lerpf(1.0, 0.9 if e.sdfgi_enabled else 0.55, _in)
	# у бурю тіні лишаються холодними: частину червоного світла неба заступає синювата
	e.ambient_light_color = Color(0.37, 0.38, 0.42)
	e.ambient_light_sky_contribution = lerpf(1.0, 0.28, smoothstep(0.2, 0.9, s))
	e.tonemap_exposure = float(_cur["expo"]) * lerpf(1.0, 1.16, s) * (1.06 if e.volumetric_fog_enabled else 1.0)
	e.adjustment_enabled = true
	e.adjustment_saturation = lerpf(float(_cur["sat"]), 0.9, s) * (1.0 - 0.58 * _chill)
	e.adjustment_contrast = float(_cur["con"]) + 0.07 * _chill
	if e.volumetric_fog_enabled:
		e.volumetric_fog_density = float(_cur["vol"]) * (0.85 if Cfg.fog >= 3 else 0.75) * fog_in
		e.volumetric_fog_albedo = Color(0.88, 0.87, 0.85).lerp(Color(1.0, 0.62, 0.5), s)
		e.volumetric_fog_emission = fc
		e.volumetric_fog_emission_energy = 0.05
		sun.light_volumetric_fog_energy = lerpf(0.4, 0.8, clampf(float(_cur["alt"]) / 27.0, 0.0, 1.0)) * lerpf(1.0, 0.5, s)
	if _clear_volume:
		var cam := get_viewport().get_camera_3d()
		var high := e.volumetric_fog_enabled and Cfg.quality >= 2
		_clear_volume.visible = high and cam != null and _cur["town"] > 0.0
		if _clear_volume.visible:
			# Віднімаємо лише частку густини довкола камери. За сферою туман повний.
			_clear_volume.global_position = cam.global_position
			_clear_mat.density = -e.volumetric_fog_density * TOWN_FOG_REDUCTION * float(_cur["town"])
		var reeds := float(_cur["reeds"]) if high else 0.0
		_card_m.set_shader_parameter("near_from", lerpf(5.0, SWAMP_CARD_FROM, reeds))
		_card_m.set_shader_parameter("near_to", lerpf(15.0, SWAMP_CARD_TO, reeds))
	if fw:
		e.sdfgi_energy = lerpf(1.0, 2.4, _in) + 0.6 * _fill	# око звикає до темряви кімнат
		e.ssao_intensity = 2.2 - 0.7 * _fill	# у темряві западини інакше зливаються в чорне
	fill.visible = _fill > 0.02
	if fill.visible: fill.light_energy = _fill * (0.12 if fw else 0.03)
	# приміщення для дощу
	if _box_ver != Mats.indoor_version:
		_box_ver = Mats.indoor_version
		for m in [_rain_m, _splash_m, _card_m]: Mats.set_boxes(m)
	# дощ чи сніг
	var snowing := _snow > 0.02 and _snow >= _rain
	var amt := _snow if snowing else _rain
	_rain_mi.visible = amt > 0.02
	if _rain_mi.visible:
		_rain_m.set_shader_parameter("snow", 1.0 if snowing else 0.0)
		_rain_m.set_shader_parameter("amount", amt)
		_rain_m.set_shader_parameter("clock", _rclock)
		_rain_m.set_shader_parameter("near_r", 5.5 if _in_flag else 0.0)
		if snowing:
			_rain_m.set_shader_parameter("vel", Vector3(0.35 + _wind, -0.95, 0.2))
			_rain_m.set_shader_parameter("color", Vector3(0.80, 0.84, 0.88))
		else:
			_rain_m.set_shader_parameter("vel", Vector3(0.5 + _wind * 2.6, -8.5 - _wind, 0.3 + _wind * 1.2))
			_rain_m.set_shader_parameter("color", _v(fogc.lerp(Color(0.85, 0.88, 0.92), 0.55).lerp(Color(1.0, 0.55, 0.42), s * 0.7)))
			_rain_m.set_shader_parameter("alpha", 0.30 + 0.12 * _wind)
	_splash_mi.visible = not snowing and _rain > 0.05
	if _splash_mi.visible:
		_splash_m.set_shader_parameter("clock", _rclock)
		_splash_m.set_shader_parameter("amount", clampf(_rain * 1.2, 0.0, 1.0))
		_splash_m.set_shader_parameter("near_r", 5.5 if _in_flag else 0.0)
		_splash_m.set_shader_parameter("ground_y", ground_y)
		_splash_m.set_shader_parameter("color", _v(fc.lerp(Color(0.8, 0.84, 0.88), 0.5)))
	# завмерлі краплі
	_hold_mi.visible = _hold > 0.05
	for m in [_rain_m, _splash_m]:
		m.set_shader_parameter("hold_pos", _hold_c)
		m.set_shader_parameter("hold_r", _hold if _hold_fall <= 0.0 else 0.0)
	if _hold_mi.visible:
		_hold_m.set_shader_parameter("center", _hold_c)
		_hold_m.set_shader_parameter("radius", _hold)
		_hold_m.set_shader_parameter("box", maxf(_hold * 2.05, 1.0))
		_hold_m.set_shader_parameter("fall", _hold_fall)
		_hold_m.set_shader_parameter("sky_c", _v((_cur["hor"] as Color).lerp(Color(0.95, 0.4, 0.2), s * 0.8)))
	# пасма туману
	if _card_mi.visible:
		_card_m.set_shader_parameter("color", _v(fc.lerp(_cur["hor"], 0.25 * (1.0 - s))))
		_card_m.set_shader_parameter("alpha", float(_cur["cards"]) * (1.0 - 0.4 * s))
		_card_m.set_shader_parameter("base_y", ground_y)
	# екран
	var vig: float = [0.0, 0.30, 0.34, 0.36][Cfg.quality]
	vig += 0.42 * storm_edge
	_rect.visible = vig > 0.0 or _frost > 0.004 or _chill > 0.004 or _hurt > 0.004 or _rad > 0.004 or _dark > 0.0 or (_near_flash and _flash > 0.02)
	if _rect.visible:
		var sz := get_viewport().get_visible_rect().size
		_scr.set_shader_parameter("aspect", sz.x / maxf(sz.y, 1.0))
		_scr.set_shader_parameter("vignette", vig + 0.25 * _hurt)
		_scr.set_shader_parameter("frost", _frost)
		_scr.set_shader_parameter("chill", _chill)
		_scr.set_shader_parameter("hurt", _hurt)
		_scr.set_shader_parameter("radiation", _rad)
		_scr.set_shader_parameter("dark", _dark)
		_scr.set_shader_parameter("flash", _flash * flash_mul if _near_flash and _in < 0.5 else 0.0)
		_scr.set_shader_parameter("tick", float(Engine.get_frames_drawn() % 997))

static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _show_bolt(at: Vector3, near: bool) -> void:
	# Блискавка росте із землі вгору, з відгалуженнями. Стрічки повернуто до камери.
	var cam := get_viewport().get_camera_3d()
	var to := (cam.global_position - at if cam else Vector3.BACK)
	to.y = 0.0
	var side := to.normalized().cross(Vector3.UP)
	if side.is_zero_approx(): side = Vector3.RIGHT
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_branch(st, at + Vector3(0, -1, 0), Vector3.UP, 110.0 if near else 140.0, 0.34 if near else 0.5, side, 0)
	_bolt_mi.mesh = st.commit()
	_bolt_mi.visible = true

func _branch(st: SurfaceTool, p: Vector3, dir: Vector3, length: float, w: float, side: Vector3, lv: int) -> void:
	var steps := int(maxf(length / 4.5, 3.0))
	var a := p
	var cam := get_viewport().get_camera_3d()
	var across := cam.global_basis.x if cam else side
	var forward := -cam.global_basis.z if cam else Vector3.FORWARD
	var eye := cam.global_position if cam else p + Vector3.BACK * 100.0
	var scale_x := cam.get_camera_projection().x.x if cam else 1.0
	# Усі гілки лежать в одній вертикальній площині. Не розширюємо її біля ока.
	var distance := absf((eye - p).dot(side.cross(Vector3.UP)))
	var glow := smoothstep(9.0, 38.0, distance)
	for i in steps:
		var f := float(i) / steps
		var b := a + (dir + side * randf_range(-0.75, 0.75) + Vector3(0, randf_range(-0.1, 0.35), 0)).normalized() * length / steps
		for g in 2:	# яскраве осердя й широке сяйво
			if g == 1 and (lv > 0 or glow <= 0.0): continue
			var ww := minf(w * (1.0 if g == 0 else 7.0), lerpf(0.045, 3.5, glow)) * (1.0 - f * 0.75)
			# Краї на однаковій глибині. Повна ширина у частках кадру = ww * scale_x / depth.
			var wa := across * minf(ww, 0.014 * maxf(0.0, forward.dot(a - eye)) / scale_x)
			var wb := across * minf(ww, 0.014 * maxf(0.0, forward.dot(b - eye)) / scale_x)
			var c := Color(1, 0.93, 0.92, 1.0 - f * 0.5) if g == 0 else Color(1.0, 0.35, 0.22, 0.10 * (1.0 - f) * glow)
			for v in [a - wa, a + wa, b + wb, a - wa, b + wb, b - wb]:
				st.set_color(c)
				st.add_vertex(v)
		if lv < 2 and randf() < (0.22 if lv == 0 else 0.12) and i > 1:
			_branch(st, b, (dir * 0.8 + side * (1.0 if randf() < 0.5 else -1.0) * randf_range(0.5, 1.1)).normalized(), length * randf_range(0.15, 0.35), w * 0.45, side, lv + 1)
		a = b
