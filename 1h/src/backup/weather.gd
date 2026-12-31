extends Node3D
# Небо, світло, туман, мряка й буря «Зворот»
signal storm_hit
signal storm_over

const HIT_T := 50.0
const SIREN_POS := Vector3(0, 8, -20)
const FLASH_COL := Color(0.80, 0.95, 0.42)

var env: Environment
var sun: DirectionalLight3D
var storm_on := false
var storm_t := 0.0
var sheltering := false        # удар минув, гравець пересиджує
var shelter_t := 0.0
var after := false             # буря позаду, прояснення
var wind := Vector2(0.9, 0.35) # м/с, напрям для мряки й туману
var indoor_auto := true

var _dome: ShaderMaterial; var _sky: ShaderMaterial; var _rain: ShaderMaterial; var _jet: ShaderMaterial
var _leaf: ShaderMaterial; var _mist: ShaderMaterial; var _post: ShaderMaterial
var _rain_n: MultiMeshInstance3D; var _jet_n: MultiMeshInstance3D; var _leaf_n: MultiMeshInstance3D; var _mist_n: MultiMeshInstance3D
var _cur := {}
var _from := {}
var _trans := 1.0
var _trans_len := 10.0
var _in := 0.0
var _in_force := -1.0
var _fall := 0.0
var _fallv := -7.0
var _slide := Vector2.ZERO
var _mslide := Vector2.ZERO
var _drift := Vector2.ZERO
var _phase := 0.0
var _rise := 0.0
var _flash := 0.0
var _flash_q := []
var _next_flash := 99.0
var _fdir := Vector3.UP
var _white := 0.0
var _white_hold := 0.0
var _sky_wait := 0.0
var _timer_last := -99
var _dusk := 0.0
var _loops := {}
var _rev := []
var _rev_pl: AudioStreamPlayer
var _t := 0.0
var _hit_done := false
var _frz := 0.0
var _spd := 1.0
var _mt := 0.0; var _vt := 0.0
var _flare: MeshInstance3D; var _flare_m: StandardMaterial3D; var _flare_i := -1
var _shut_for := 0.0
var _lift := -1.0              # Зворот підхопив гравця
const FLARE := Vector3(44.5, 3.0, 58.0)

# Кольори задані в sRGB; hor водночас колір туману
const CALM := {
	"dark": Color(0.395, 0.430, 0.455), "light": Color(0.590, 0.618, 0.630), "hor": Color(0.480, 0.520, 0.530),
	"amb": Color(0.640, 0.700, 0.740), "amb_e": 0.85, "sun_c": Color(0.80, 0.87, 0.95), "sun_e": 0.95, "disc": 0.10,
	"fb": 3.0, "fe": 112.0, "fc": 0.95, "hd": 0.10, "conv": 0.0, "cspd": 0.0045, "pspd": 0.03, "band": 0.0,
	"rain": 0.34, "rain_a": 0.22, "rlen": 0.20, "rwid": 0.0032, "fall": -7.0, "leaf": 0.0, "jet": 0.0, "mist": 0.34,
	"sat": 0.92, "con": 1.12, "bri": 1.0, "exp": 1.0, "wind": 0.25, "vig": 0.42}
const S1 := {
	"dark": Color(0.215, 0.235, 0.140), "light": Color(0.740, 0.730, 0.390), "hor": Color(0.500, 0.515, 0.315),
	"amb": Color(0.700, 0.740, 0.470), "amb_e": 0.85, "sun_c": Color(0.95, 0.90, 0.55), "sun_e": 0.85, "disc": 0.10,
	"fb": 3.0, "fe": 105.0, "fc": 0.95, "hd": 0.08, "conv": 0.65, "cspd": 0.012, "pspd": 0.13, "band": 0.0,
	"rain": 0.45, "rain_a": 0.50, "rlen": 0.09, "rwid": 0.0075, "fall": 1.3, "leaf": 0.20, "jet": 0.40, "mist": 0.26,
	"sat": 0.86, "con": 1.12, "bri": 1.0, "exp": 1.0, "wind": 0.45, "vig": 0.46}
const S2 := {
	"dark": Color(0.110, 0.145, 0.105), "light": Color(0.510, 0.580, 0.310), "hor": Color(0.310, 0.365, 0.230),
	"amb": Color(0.590, 0.690, 0.480), "amb_e": 1.10, "sun_c": Color(0.86, 0.88, 0.52), "sun_e": 0.70, "disc": 0.05,
	"fb": 2.0, "fe": 98.0, "fc": 0.9, "hd": 0.05, "conv": 1.0, "cspd": 0.022, "pspd": 0.30, "band": 0.12,
	"rain": 0.85, "rain_a": 0.58, "rlen": 0.38, "rwid": 0.0080, "fall": 8.5, "leaf": 0.75, "jet": 0.80, "mist": 0.20,
	"sat": 0.84, "con": 1.12, "bri": 1.0, "exp": 1.0, "wind": 0.8, "vig": 0.52}
const S3 := {
	"dark": Color(0.050, 0.048, 0.055), "light": Color(0.300, 0.225, 0.170), "hor": Color(0.235, 0.172, 0.138),
	"amb": Color(0.590, 0.520, 0.480), "amb_e": 0.90, "sun_c": Color(1.0, 0.58, 0.34), "sun_e": 1.05, "disc": 0.0,
	"fb": 2.0, "fe": 104.0, "fc": 0.9, "hd": 0.04, "conv": 1.0, "cspd": 0.03, "pspd": 0.55, "band": 0.8,
	"rain": 0.85, "rain_a": 0.62, "rlen": 0.60, "rwid": 0.0078, "fall": 13.0, "leaf": 1.0, "jet": 1.0, "mist": 0.12,
	"sat": 0.88, "con": 1.12, "bri": 1.0, "exp": 1.0, "wind": 1.0, "vig": 0.60}
const CLEAR := {
	"dark": Color(0.400, 0.420, 0.470), "light": Color(0.880, 0.780, 0.660), "hor": Color(0.700, 0.620, 0.530),
	"amb": Color(0.640, 0.680, 0.760), "amb_e": 0.62, "sun_c": Color(1.0, 0.72, 0.44), "sun_e": 1.9, "disc": 1.0,
	"fb": 3.0, "fe": 125.0, "fc": 1.0, "hd": 0.14, "conv": 0.0, "cspd": 0.003, "pspd": 0.02, "band": 0.0,
	"rain": 0.10, "rain_a": 0.24, "rlen": 0.12, "rwid": 0.0034, "fall": -5.0, "leaf": 0.0, "jet": 0.0, "mist": 0.50,
	"sat": 0.98, "con": 1.10, "bri": 1.0, "exp": 1.0, "wind": 0.15, "vig": 0.36}

func _lin(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)

func _sm(p: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(p); return m

func build():
	var fn := FastNoiseLite.new()
	fn.seed = 5; fn.frequency = 0.012; fn.fractal_octaves = 4; fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var im := fn.get_seamless_image(256, 256)
	im.generate_mipmaps()
	var nt := ImageTexture.create_from_image(im)

	env = Environment.new()
	_sky = _sm("res://src/w_sky.gdshader")
	var sk := Sky.new(); sk.sky_material = _sky; sk.radiance_size = Sky.RADIANCE_SIZE_64; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_COLOR
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	env.fog_height = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_color_correction = _lut()
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	# одна мапа на 32 м: удвічі менше викликів, під розсіяним світлом різниці не видно
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_blur = 2.2
	sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.6
	sun.shadow_opacity = 0.85
	sun.light_specular = 0.6
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)

	_dome = _sm("res://src/w_dome.gdshader"); _dome.render_priority = 120
	_dome.set_shader_parameter("noise", nt)
	var sp := SphereMesh.new(); sp.radius = 1.0; sp.height = 2.0; sp.radial_segments = 32; sp.rings = 16
	var dm := MeshInstance3D.new(); dm.mesh = sp; dm.material_override = _dome
	dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; dm.extra_cull_margin = 16000.0
	add_child(dm)

	_rain = _sm("res://src/w_rain.gdshader"); _rain_n = _mm(_rain, 3200)
	_jet = _sm("res://src/w_jet.gdshader"); _jet_n = _mm(_jet, 1400)
	_leaf = _sm("res://src/w_leaf.gdshader"); _leaf_n = _mm(_leaf, 420)
	_mist = _sm("res://src/w_mist.gdshader"); _mist.set_shader_parameter("noise", nt); _mist_n = _mm(_mist, 9)

	var cl := CanvasLayer.new(); cl.layer = -5; add_child(cl)
	_post = _sm("res://src/w_post.gdshader")
	var cr := ColorRect.new(); cr.set_anchors_preset(Control.PRESET_FULL_RECT); cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.material = _post; cl.add_child(cr)

	_mk_flare()
	_audio()
	_cur = CALM.duplicate()
	_apply(0.0)

func _mk_flare():
	# червона сигнальна ракета над сховищем: видно крізь туман і крони
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.07, 0.16, 0.42, 1.0])
	g.colors = PackedColorArray([Color(1, 0.95, 0.85, 1), Color(1, 0.72, 0.5, 1), Color(1, 0.13, 0.05, 0.72), Color(0.95, 0.07, 0.03, 0.24), Color(1, 0.05, 0.02, 0)])
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 128; t.height = 128; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	_flare_m = StandardMaterial3D.new(); _flare_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _flare_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flare_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _flare_m.billboard_keep_scale = true
	_flare_m.disable_fog = true; _flare_m.no_depth_test = true; _flare_m.albedo_texture = t; _flare_m.render_priority = 121
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = _flare_m
	_flare = MeshInstance3D.new(); _flare.mesh = q; _flare.visible = false; _flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_flare)

func _flare_tick():
	var s := storm_t - 1.4
	if not storm_on or _hit_done or s < 0.0 or _in > 0.6: _flare.visible = false; return
	var i := int(s/17.0); var a := s - i*17.0
	if i != _flare_i: _flare_i = i; _sfx("shot_far", FLARE + Vector3(0, 6, 0), 4.0, 1.5)
	var up := 1.0 - pow(1.0 - clampf(a/2.0, 0.0, 1.0), 2.2)
	var p := FLARE + Vector3(sin(a*0.5 + i)*1.6*up, 33.0*up - maxf(0.0, a - 2.0)*0.9, cos(a*0.4)*1.2*up)
	_flare.visible = true; _flare.position = p
	var ds := _cam_pos().distance_to(p)
	var fk := 0.82 + 0.18*sin(_t*23.0)*sin(_t*9.7)
	_flare.scale = Vector3.ONE*clampf(ds*0.13, 3.5, 17.0)*lerpf(0.55, 1.0, up)*fk
	_flare_m.albedo_color.a = 1.0 - smoothstep(14.5, 17.0, a)

func _mm(m: Material, n: int) -> MultiMeshInstance3D:
	var am := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.5,-.5,0), Vector3(.5,-.5,0), Vector3(.5,.5,0), Vector3(-.5,.5,0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0,1), Vector2(1,1), Vector2(1,0), Vector2(0,0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = am; mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 200, 1000))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _lut() -> ImageTexture3D:
	# холодні тіні, приглушена зелень, трохи теплі світла
	var n := 17; var imgs: Array[Image] = []
	for b in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		for g in n:
			for r in n:
				var c := Vector3(r, g, b)/(n-1.0)
				var l := c.dot(Vector3(0.30, 0.59, 0.11))
				var gr := clampf(c.y - maxf(c.x, c.z), 0.0, 1.0)
				c = c.lerp(Vector3(l*1.03, l*1.0, l*0.93), clampf(gr*2.2, 0.0, 0.45))
				var sh := (1.0-l)*(1.0-l)*l*4.0
				c += Vector3(-0.012, 0.002, 0.016)*sh
				c += Vector3(0.012, 0.004, -0.014)*l*l
				im.set_pixel(r, g, Color(clampf(c.x,0,1), clampf(c.y,0,1), clampf(c.z,0,1)))
		imgs.append(im)
	var t := ImageTexture3D.new(); t.create(Image.FORMAT_RGB8, n, n, n, false, imgs)
	return t

# ---------- звук ----------
func _stream(n: String, loop := false) -> AudioStream:
	var p := "res://snd/%s.wav" % n
	if not ResourceLoader.exists(p): return null
	var s = load(p)
	if loop and s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length()*s.mix_rate)
	return s

func _bus() -> StringName:
	for b in ["World", "SFX", "Sfx"]:
		if AudioServer.get_bus_index(b) >= 0: return b
	return &"Master"

func _audio():
	for n in ["rain_up", "storm_low", "shelter_shake"]:
		var p := AudioStreamPlayer.new(); p.stream = _stream(n, true); p.volume_db = -80.0; p.bus = _bus(); add_child(p); _loops[n] = p
	var s := AudioStreamPlayer3D.new(); s.stream = _stream("siren", true); s.position = SIREN_POS
	s.unit_size = 45.0; s.max_db = 0.0; s.attenuation_filter_cutoff_hz = 3500.0; s.volume_db = -80.0; s.bus = _bus(); add_child(s); _loops["siren"] = s
	_rev_pl = AudioStreamPlayer.new(); _rev_pl.bus = _bus(); add_child(_rev_pl)
	for i in [1, 2, 3]:
		var r := _reverse("thunder%d" % i)
		if r: _rev.append(r)

func _reverse(n: String) -> AudioStreamWAV:
	var c := "res://src/%s_rev.res" % n
	if ResourceLoader.exists(c): return load(c)
	var p := "res://snd/%s.wav" % n
	if not FileAccess.file_exists(p): return null
	var s: AudioStreamWAV = AudioStreamWAV.load_from_file(p, {"compress/mode": 0})
	if s == null or s.format != AudioStreamWAV.FORMAT_16_BITS or s.stereo: return null
	var d := s.data; var k := d.size()/2; var o := PackedByteArray(); o.resize(k*2)
	for i in k: o.encode_s16(i*2, d.decode_s16((k-1-i)*2))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = s.mix_rate; w.data = o
	ResourceSaver.save(w, c)
	return w

func _vol(n: String, v: float):
	var p = _loops.get(n)
	if p == null or p.stream == null: return
	if v < 0.004:
		if p.playing: p.stop()
		return
	p.volume_db = linear_to_db(v)
	if not p.playing: p.play()

func _sfx(n: String, pos = null, db := 0.0, pitch := 1.0):
	if G.sfx and G.sfx.has_method("play"): G.sfx.play(n, pos, db, pitch)

# ---------- керування ----------
func enter(m: int, jumped: bool):
	var was_after := after
	_reset_storm()
	_dusk = [0.0, 0.0, 0.15, 0.25, 0.45, 0.5, 0.0][clampi(m, 0, 6)]
	after = m == 6
	_trans = 1.0
	if m == 6 and not jumped and not was_after:
		_from = _cur.duplicate(); _trans = 0.0; _trans_len = 6.0
	if m == 5: storm(true)
	_sky_wait = 0.0
	_in = _indoor_target()
	_tick(0.0)

func _reset_storm():
	storm_on = false; storm_t = 0.0; sheltering = false; shelter_t = 0.0; after = false; _hit_done = false
	_flash = 0.0; _flash_q.clear(); _white = 0.0; _white_hold = 0.0; _next_flash = 99.0; _phase = 0.0; _rise = 0.0
	_fallv = CALM.fall; _frz = 0.0; _flare_i = -1; _lift = -1.0; _shut_for = 0.0
	for n in _loops: _vol(n, 0.0)
	if _rev_pl: _rev_pl.stop()
	_set_timer(-1)

func storm(on: bool):
	_reset_storm()
	if on:
		storm_on = true; _next_flash = 2.4
		var e := OS.get_environment("STORM_T")
		if e != "": storm_t = float(e)
	else: _dusk = 0.5

func indoor(amount: float):
	# ручне керування; від'ємне значення повертає автоматику
	_in_force = amount

func _cam_pos() -> Vector3:
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else Vector3.ZERO

func _indoor_target() -> float:
	if _in_force >= 0.0: return clampf(_in_force, 0.0, 1.0)
	var p := _cam_pos()
	if p.y > 4.0: return 0.0
	var a := _depth(p, -50.0, -26.0, -60.0, -42.0)
	var b := _depth(p, 45.0, 54.0, 54.0, 62.0)
	return clampf(maxf(a, b)/2.2, 0.0, 1.0)

func _depth(p: Vector3, x0: float, x1: float, z0: float, z1: float) -> float:
	return minf(minf(p.x-x0, x1-p.x), minf(p.z-z0, z1-p.z))

func _in_shelter() -> bool:
	if G.player == null: return false
	var p: Vector3 = G.player.global_position
	if G.interior and G.interior.has_method("is_inside"):
		if not G.interior.is_inside(p): return false
		if "door_closed" in G.interior and not G.interior.door_closed and G.interior.has_method("close_door"): G.interior.close_door()
		return true
	return p.x > 46.0 and p.x < 54.0 and p.z > 54.0 and p.z < 62.0

func _set_timer(s: int):
	if s == _timer_last: return
	_timer_last = s
	if G.hud and G.hud.has_method("set_timer"): G.hud.set_timer(s)

# ---------- кадр ----------
func _process(d):
	_tick(d)

func _lerpd(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	if k <= 0.0: return a.duplicate()
	if k >= 1.0: return b.duplicate()
	var o := {}
	for key in a: o[key] = lerp(a[key], b[key], k)
	return o

func freeze(on: bool):
	# час погоди завмирає: краплі, туман і хмари висять нерухомо
	_frz = 1.0 if on else 0.0

func _tick(d: float):
	if _dome == null: return
	_spd = move_toward(_spd, 1.0 - _frz, d*1.6)
	_t += d
	if storm_on: _storm_step(d)
	var tgt: Dictionary
	if storm_on:
		if _hit_done: tgt = S3.duplicate()
		elif storm_t < 8.0:
			tgt = _lerpd(CALM, S1, smoothstep(0.0, 8.0, storm_t))
			tgt.fall = lerpf(lerpf(-7.0, -0.15, smoothstep(0.3, 3.2, storm_t)), 1.3, smoothstep(4.6, 8.0, storm_t))
			tgt.rlen = lerpf(lerpf(0.20, 0.012, smoothstep(0.3, 3.2, storm_t)), 0.07, smoothstep(5.0, 8.0, storm_t))
			tgt.rwid = lerpf(0.0032, 0.0062, smoothstep(0.5, 3.0, storm_t))
		elif storm_t < 38.0: tgt = _lerpd(S1, S2, smoothstep(8.0, 30.0, storm_t))
		else: tgt = _lerpd(S2, S3, smoothstep(38.0, 46.0, storm_t))
	elif after: tgt = CLEAR.duplicate()
	else:
		tgt = CALM.duplicate()
	if not storm_on and not after or storm_on and storm_t < 8.0:
		var k := _dusk*(1.0 if not storm_on else 1.0 - storm_t/8.0)
		tgt.dark = tgt.dark.lerp(Color(0.285, 0.320, 0.352), k); tgt.light = tgt.light.lerp(Color(0.46, 0.50, 0.535), k)
		tgt.hor = tgt.hor.lerp(Color(0.38, 0.42, 0.44), k); tgt.sun_e = lerpf(tgt.sun_e, tgt.sun_e*0.65, k)
	if _trans < 1.0:
		_trans = minf(1.0, _trans + d/_trans_len)
		_cur = _lerpd(_from, tgt, smoothstep(0.0, 1.0, _trans))
	else: _cur = tgt
	_apply(d)

func _storm_step(d: float):
	storm_t += d
	var s := storm_t
	if not _hit_done:
		# сховався й зачинив двері — буря не змушує чекати
		var shut: bool = G.interior != null and G.player != null and G.interior.get("door_closed") == true and G.interior.has_method("is_inside") and G.interior.is_inside(G.player.global_position)
		_shut_for = _shut_for + d if shut else 0.0
		if _shut_for > 2.0 and s < 45.5: storm_t = minf(45.5, s + d*7.0)
		_set_timer(-1 if shut else int(ceilf(HIT_T - s)))
		_vol("siren", 0.42*smoothstep(0.0, 1.5, s)*(1.0 - 0.75*smoothstep(36.0, 48.0, s))*lerpf(1.0, 0.35, _in))
		_vol("rain_up", 0.5*smoothstep(4.5, 26.0, s)*lerpf(1.0, 0.25, _in))
		_vol("storm_low", 0.5*smoothstep(6.0, 44.0, s))
		if G.game and s > 10.0: G.game.shake(0.16*smoothstep(10.0, 38.0, s) + 0.95*smoothstep(38.0, 50.0, s))
		if G.flora and G.flora.has_method("set_wind"): G.flora.set_wind(_cur.get("wind", 0.25))
		_next_flash -= d
		if _next_flash <= 0.0 and s < 49.0:
			_next_flash = randf_range(3.2, 5.6)*lerpf(1.0, 0.5, s/HIT_T)
			_do_flash()
		if s >= HIT_T: _hit()
	elif sheltering:
		shelter_t += d
		var k := 1.0 - smoothstep(11.0, 16.0, shelter_t)
		_vol("shelter_shake", 0.75*k); _vol("storm_low", 0.6*k); _vol("rain_up", 0.15*k); _vol("siren", 0.0)
		var q := k*(0.55 + 0.45*sin(shelter_t*1.9)*sin(shelter_t*0.73 + 1.0))
		if G.game: G.game.shake(q*0.8)
		_next_flash -= d
		if _next_flash <= 0.0 and k > 0.3: _next_flash = randf_range(2.5, 4.5); _do_flash()
		if shelter_t >= 16.0: _over()
	else:
		_vol("siren", 0.0); _vol("rain_up", 0.55); _vol("storm_low", 0.7)
		_taken(d)

func _taken(d: float):
	# не встиг: злива підхоплює й тягне в око бурі, тоді спалах
	var p = G.player
	if p == null: return
	if _lift < 0.0:
		# вчорашок повернув на 5 секунд — буря теж відступає
		if p.get("dead") == false and p.get("rewinding") == false and float(p.get("hp")) > 0.0:
			_hit_done = false; storm_t = HIT_T - 5.0; _next_flash = 0.6
			if G.hud and G.hud.has_method("hint"): G.hud.hint("Ще п'ять секунд!", 2.0)
		return
	if _lift > 2.3: return
	_lift += d
	if G.game: G.game.shake(1.1)
	p.velocity = Vector3(sin(_t*2.0)*1.6, minf(1.5 + _lift*_lift*7.0, 26.0), cos(_t*2.0)*1.6)
	p.set("pitch", lerpf(float(p.get("pitch")), 0.95 if _lift < 1.0 else -1.15, 1.0 - exp(-2.6*d)))
	p.rotation.y += d*(0.5 + _lift*1.3)
	if _lift > 2.3:
		_lift = -1.0; _white = 1.0; _white_hold = 0.35; _sfx("thunder1", null, 2.0, 0.8)
		p.set("frozen", false); p.velocity = Vector3.ZERO
		if p.has_method("hurt"): p.hurt(999.0, p.global_position + Vector3(0, 6, 0), "storm")

func _do_flash():
	_fdir = Vector3(randf_range(-1, 1), randf_range(0.25, 0.9), randf_range(-1, 1)).normalized()
	_flash = 1.0
	if G.game and not sheltering: G.game.shake(0.35 + 0.5*smoothstep(8.0, 40.0, storm_t))
	_flash_q.append([_t + randf_range(0.10, 0.2), 0.75])
	if randf() < 0.5: _flash_q.append([_t + randf_range(0.28, 0.45), 1.0])
	if _rev.is_empty(): _flash_q.append([_t + 1.2, -2.0])
	else: _flash_q.append([_t + randf_range(0.7, 1.4), -1.0])

func _hit():
	_hit_done = true
	_set_timer(-1)
	_sfx("storm_hit", null, 2.0)
	if G.game: G.game.shake(4.0)
	storm_hit.emit()
	if _in_shelter():
		sheltering = true; shelter_t = 0.0; _next_flash = 1.5; _white = 0.35
		if G.interior and G.interior.has_method("quake"): G.interior.quake(1.0)
	else:
		_white = 0.55; _white_hold = 0.0; _flash = 1.0
		if G.player and G.player.has_method("hurt") and G.player.get("dead") != true:
			_lift = 0.0; G.player.set("frozen", true); _sfx("hurt1", null, -2.0)

func _over():
	storm_on = false; sheltering = false; after = true
	_from = _cur.duplicate(); _trans = 0.0; _trans_len = 9.0; _flash = 0.0; _flash_q.clear()
	for n in _loops: _vol(n, 0.0)
	if G.flora and G.flora.has_method("set_wind"): G.flora.set_wind(CLEAR.wind)
	storm_over.emit()
	if G.story and G.story.has_method("on_storm_over"): G.story.on_storm_over()

func _apply(d: float):
	var c := _cur
	# спалахи
	_flash = maxf(0.0, _flash - d*(5.5*_flash + 0.6))
	for i in range(_flash_q.size()-1, -1, -1):
		var f = _flash_q[i]
		if _t >= f[0]:
			if f[1] == -1.0:
				_rev_pl.stream = _rev.pick_random(); _rev_pl.pitch_scale = randf_range(0.85, 1.05)
				_rev_pl.volume_db = lerpf(-6.0, 1.0, clampf(storm_t/45.0, 0, 1)) - 6.0*_in; _rev_pl.play()
			elif f[1] == -2.0: _sfx("thunder%d" % randi_range(1, 3), null, -3.0, 0.75)
			else: _flash = maxf(_flash, f[1])
			_flash_q.remove_at(i)
	if _white_hold > 0.0: _white_hold -= d
	else: _white = maxf(0.0, _white - d*0.45)
	# блимання денного світла на початку бурі
	var fl := 1.0
	if storm_on and not _hit_done:
		var amp := 0.32*smoothstep(1.0, 6.0, storm_t)
		fl = 1.0 - amp*maxf(0.0, sin(_t*13.0)*sin(_t*3.1 + 1.7*sin(_t*0.9)))
	# приміщення
	var tgt := _indoor_target()
	_in = tgt if d <= 0.0 else move_toward(_in, tgt, d*1.4)
	# рух
	wind = Vector2(0.9, 0.35)*(1.0 + 3.0*float(c.wind))
	var rd := d
	d *= _spd; _mt += d
	_fallv = float(c.fall)
	_fall = fposmod(_fall + _fallv*d, 110000.0)
	_slide += wind*d*(0.55 if absf(_fallv) < 2.0 else 1.0)
	_mslide += wind*d*0.22
	_drift += Vector2(1.0, 0.45)*float(c.cspd)*d
	_phase = fposmod(_phase + float(c.pspd)*d, 1.0); _vt = fposmod(_vt + (0.4 + float(c.pspd)*2.2)*d, TAU)
	_rise += d*(0.4 + 5.0*float(c.leaf))
	d = rd
	# світло
	var hor: Color = c.hor
	var warm := after
	var sdir := Vector3(-0.90, 0.20, -0.30).normalized() if warm else Vector3(-0.62, 0.55, -0.48).normalized()
	if storm_on and storm_t > 38.0: sdir = sdir.lerp(Vector3(-0.85, 0.28, 0.35).normalized(), smoothstep(38.0, 46.0, storm_t)).normalized()
	sun.look_at_from_position(sdir*10.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = (c.sun_c as Color).lerp(FLASH_COL, clampf(_flash*1.4, 0.0, 1.0))
	sun.light_energy = float(c.sun_e)*fl + _flash*1.6
	env.fog_light_color = hor.lerp(FLASH_COL, _flash*0.28)
	env.fog_light_energy = lerpf(1.0, fl, 0.5)
	env.fog_depth_begin = lerpf(float(c.fb), 20.0, _in)
	env.fog_depth_end = lerpf(float(c.fe), float(c.fe) + 20.0, _in)
	env.fog_depth_curve = c.fc
	env.fog_height_density = float(c.hd)*(1.0 - _in)
	env.fog_sun_scatter = 0.25 if warm else 0.0
	env.ambient_light_color = (c.amb as Color).lerp(FLASH_COL, clampf(_flash, 0.0, 0.8))
	env.ambient_light_energy = (float(c.amb_e)*fl + _flash*0.55)*lerpf(1.0, 0.24 if storm_on else 0.10, _in)
	if G.flora and G.flora.has_method("set_ambient"): G.flora.set_ambient(_lin(env.ambient_light_color)*env.ambient_light_energy)
	env.background_energy_multiplier = lerpf(1.0, 0.10, _in)
	env.background_color = hor
	env.adjustment_saturation = c.sat; env.adjustment_contrast = c.con; env.adjustment_brightness = c.bri
	env.tonemap_exposure = c.exp
	# небо
	var lh := _lin(env.fog_light_color)*env.fog_light_energy
	_dome.set_shader_parameter("c_dark", _lin(c.dark)*fl); _dome.set_shader_parameter("c_light", _lin(c.light)*fl)
	_dome.set_shader_parameter("c_hor", lh)
	_dome.set_shader_parameter("sun_dir", sdir); _dome.set_shader_parameter("sun_col", _lin(c.sun_c)*float(c.disc)*1.2)
	_dome.set_shader_parameter("cover", 0.55 if warm else 1.0)
	_dome.set_shader_parameter("drift", _drift); _dome.set_shader_parameter("conv", c.conv); _dome.set_shader_parameter("phase", _phase)
	var vd := Vector2(0.54, 0.84)      # вирва висить над сховищем
	_dome.set_shader_parameter("vc", vd*1.55); _dome.set_shader_parameter("vt", _vt)
	_dome.set_shader_parameter("eye_col", Vector3(0.34, 0.38, 0.07).lerp(Vector3(0.62, 0.17, 0.05), float(c.band)))
	_flare_tick()
	_dome.set_shader_parameter("band", c.band); _dome.set_shader_parameter("band_col", Vector3(0.50, 0.150, 0.055))
	_dome.set_shader_parameter("flash", _flash); _dome.set_shader_parameter("flash_dir", _fdir); _dome.set_shader_parameter("flash_col", _lin(FLASH_COL)*1.3)
	_sky_wait -= d
	if _sky_wait <= 0.0:
		_sky_wait = 0.8 if storm_on or _trans < 1.0 else 30.0
		_sky.set_shader_parameter("c_top", _lin((c.dark as Color).lerp(c.light, 0.55))); _sky.set_shader_parameter("c_hor", _lin(hor))
		_sky.set_shader_parameter("c_gnd", _lin(hor)*0.22); _sky.set_shader_parameter("sun_col", _lin(c.sun_c)*float(c.disc)); _sky.set_shader_parameter("sdir", sdir)
	# мряка / злива вгору
	_rain_n.multimesh.visible_instance_count = int(3200.0*float(c.rain))
	_rain.set_shader_parameter("fall", _fall); _rain.set_shader_parameter("slide", _slide)
	_rain.set_shader_parameter("vel", Vector3(wind.x*0.8, _fallv if absf(_fallv) > 0.4 else 0.4, wind.y*0.8))
	_rain.set_shader_parameter("len", maxf(0.012, float(c.rlen)*_spd)); _rain.set_shader_parameter("wid", c.rwid)
	_rain.set_shader_parameter("col", (_lin(hor)*1.35 + Vector3.ONE*(0.24 if storm_on else 0.10))*(1.0 + _flash*2.0))
	_rain.set_shader_parameter("alpha", float(c.rain_a))
	_jet_n.visible = float(c.jet) > 0.02
	_jet.set_shader_parameter("t", _mt); _jet.set_shader_parameter("amount", c.jet); _jet.set_shader_parameter("alpha", 0.72*smoothstep(0.02, 0.2, float(c.jet)))
	_jet.set_shader_parameter("col", (_lin(hor)*1.5 + Vector3.ONE*0.26)*(1.0 + _flash*2.0)); _jet.set_shader_parameter("wind", wind)
	_leaf_n.visible = float(c.leaf) > 0.01
	_leaf.set_shader_parameter("t", _mt); _leaf.set_shader_parameter("rise", _rise); _leaf.set_shader_parameter("slide", _slide*1.4); _leaf.set_shader_parameter("amount", c.leaf)
	_mist_n.visible = _in < 0.95
	_mist.set_shader_parameter("slide", _mslide); _mist.set_shader_parameter("t", _mt); _mist.set_shader_parameter("alpha", float(c.mist)*(1.0 - _in))
	_mist.set_shader_parameter("col", _lin(hor)*1.12)
	_post.set_shader_parameter("seed", fposmod(_t*61.7, 97.0)); _post.set_shader_parameter("vig", c.vig)
	_post.set_shader_parameter("flash", Color(0.97, 1.0, 0.86, clampf(_white, 0.0, 1.0)))
