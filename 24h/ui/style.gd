class_name UiStyle extends RefCounted
# Спільний вигляд HUD, меню й титрів: шрифти, кольори, папір.
const INK := Color(0.125, 0.105, 0.09)
const INK_SOFT := Color(0.125, 0.105, 0.09, 0.80)
const PAPER := Color(0.925, 0.885, 0.79)
const PALE := Color(0.93, 0.91, 0.86)
const RED := Color(0.66, 0.17, 0.12)
const BLUE := Color(0.16, 0.23, 0.42)
const WARN := Color(0.93, 0.42, 0.26)

static var _cache := {}

static func res(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

# Шрифти — ті, що стоять у кожній Windows: із грою їх не розповсюджуємо. [назви за порядком, вага, ширина %, стиск]
const FONTS := {
	"type": [["Courier New", "Consolas"], 700, 100, 0.84], "type_thin": [["Courier New", "Consolas"], 700, 100, 0.80],
	"sans": [["Bahnschrift", "Segoe UI", "Arial"], 400, 86, 1.0], "sans_medium": [["Bahnschrift", "Segoe UI", "Arial"], 480, 86, 1.0], "sans_bold": [["Bahnschrift", "Segoe UI Semibold", "Arial"], 600, 86, 1.0],
	"title": [["Cambria", "Georgia", "Times New Roman"], 400, 100, 0.80], "hand": [["Segoe Script", "Segoe Print", "Georgia"], 700, 100, 0.62],
}

static func _font(n: String, px := 0) -> Font:
	var key := "font#%s#%d" % [n, px]
	if not _cache.has(key):
		var d: Array = FONTS[n]
		var s := SystemFont.new()
		s.font_names = PackedStringArray(d[0])
		s.font_weight = d[1]
		s.font_stretch = d[2]
		s.generate_mipmaps = true
		var v := FontVariation.new()
		v.base_font = s
		v.variation_transform = Transform2D(Vector2(d[3], 0), Vector2(0, 1), Vector2.ZERO)
		v.spacing_glyph = px
		_cache[key] = v
	return _cache[key]

static func typed(bold := true) -> Font: return _font("type" if bold else "type_thin")
static func sans(weight := 0) -> Font: return _font(["sans", "sans_medium", "sans_bold"][clampi(weight, 0, 2)])
static func title(spacing := 0) -> Font: return _font("title", spacing)
static func typed_spaced(px: int) -> Font: return _font("type", px)
static func hand() -> Font: return _font("hand")
static func tex(n: String) -> Texture2D: return res("res://ui/img/%s.png" % n) as Texture2D

static func label(text: String, font: Font, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func shadowed(l: Label, a := 0.7, px := 2) -> Label:
	# М'яка тінь для тексту просто поверх гри.
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, a * 0.55))
	l.add_theme_constant_override("outline_size", px * 3)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, a))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", px)
	return l

static func box(name: String, margin: Vector4, fallback: Color) -> StyleBox:
	# Розтяжна картинка (стрічка, аркуш); без картинки — рівний колір.
	var key := "box#%s" % name
	if _cache.has(key): return _cache[key]
	var t := tex(name)
	var sb: StyleBox
	if t:
		var s := StyleBoxTexture.new()
		s.texture = t
		s.texture_margin_left = margin.x
		s.texture_margin_top = margin.y
		s.texture_margin_right = margin.z
		s.texture_margin_bottom = margin.w
		sb = s
	else:
		var f := StyleBoxFlat.new()
		f.bg_color = fallback
		sb = f
	_cache[key] = sb
	return sb

static func tape() -> StyleBox:
	if not _cache.has("tape_box"):
		var b: StyleBox = load("res://ui/tape_box.gd").new()
		b.tex = tex("tape")
		_cache["tape_box"] = b
	return _cache["tape_box"]

static func shader_mat(file: String) -> ShaderMaterial:
	var s: Shader = res("res://ui/" + file) as Shader
	if s == null: return null
	var m := ShaderMaterial.new()
	m.shader = s
	return m

static func ink() -> ShaderMaterial:
	# Нерівний відбиток літер: спільний матеріал для всього друкованого.
	if not _cache.has("ink"): _cache["ink"] = shader_mat("ink.gdshader")
	return _cache["ink"]

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

static func tint(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)
