extends Node
# Налаштування: рівні якості, гучність, керування. Зберігаються поруч із грою (settings.cfg),
# а якщо тека лише для читання — у профілі користувача.
signal changed
signal brightness_changed

const BRIGHT_MIN := 0.7
const BRIGHT_MAX := 1.6
const BRIGHT_STEP := 0.05

const TIERS := ["Низька", "Середня", "Висока", "Ультра"]
# Усі значення рівнів. shadows: 0 нема, 1 близькі, 2 середні, 3 далекі + ліхтарі, 4 усе. fog: 0 простий, 1 з картками, 2 об'ємний, 3 об'ємний густий
const PRESET := [
	{"scale": 0.7, "shadows": 1, "fog": 0, "foliage": 0.45, "fps": 0},
	{"scale": 0.85, "shadows": 2, "fog": 1, "foliage": 0.7, "fps": 0},
	{"scale": 1.0, "shadows": 3, "fog": 2, "foliage": 1.0, "fps": 0},
	{"scale": 1.0, "shadows": 4, "fog": 3, "foliage": 1.6, "fps": 0},
]

var quality := 1
var scale := 0.85
var shadows := 2
var fog := 1
var foliage := 0.7
var fps := 0            # межа кадрів, 0 — без межі
var show_fps := false
var keep_fps := true     # на Низькій і Середній сама зменшує масштаб рендера, коли кадрів мало
var vsync := true
var vol_master := 0.9
var vol_sfx := 1.0
var vol_voice := 1.0
var vol_music := 0.7
var fov := 64.0
var brightness := 1.0:
	set(value):
		var level := clampf(snappedf(value, BRIGHT_STEP), BRIGHT_MIN, BRIGHT_MAX) if is_finite(value) else 1.0
		if brightness == level: return
		brightness = level
		brightness_changed.emit()
var night_calibrated := false
var sens := 1.0
var subtitles := true
var invert_y := false
var finished := false

var gpu := ""
var first_run := false
var args := {}          # користувацькі аргументи після «--»
var _path := ""

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var i := s.find("=")
		if i >= 0: args[s.substr(0, i)] = s.substr(i + 1)
		else: args[s] = "1"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	gpu = RenderingServer.get_video_adapter_name()
	_path = "res://settings.cfg"
	load_file()
	if args.has("brightness") and str(args["brightness"]).is_valid_float():
		brightness = float(args["brightness"])
	if args.has("finished"): finished = true
	if args.has("quality"):
		set_quality(int(args["quality"]), false)
	if _wrong_renderer() and not args.has("relaunched") and not args.has("norelaunch") and DisplayServer.get_name() != "headless":
		relaunch(int(args.get("road", args.get("jump", "-1"))))
		return
	apply()

func is_forward() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

func _wrong_renderer() -> bool:
	return (quality >= 2) != is_forward()

func detect() -> int:
	# Сама обирає рівень за назвою відеокарти.
	var g := gpu.to_upper()
	var type := RenderingServer.get_video_adapter_type()
	if g.contains("RTX") or g.contains("RX 7") or g.contains("RX 9"):
		for weak in ["2050", "3050", "2060", "4050", "3060", "4060", "2070"]:
			if g.contains(weak): return 2
		return 3
	# Хмарні карти NVIDIA не пишуть RTX у назві.
	if g.contains("NVIDIA"):
		for top in ["L40", "A40", "A10", "A5000", "A6000", "A4500", "V100", "A100"]:
			if g.contains(top): return 3
		for mid in ["L4", "T4", "A16", "A2", "P40", "GRID", "QUADRO", "TESLA"]:
			if g.contains(mid): return 2
	if g.contains("RX 6") or g.contains("ARC A7") or g.contains("ARC B") or g.contains("GTX 1080") or g.contains("GTX 1070"): return 2
	if type == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: return 1
	return 1 if g.contains("RADEON") or g.contains("IRIS") or g.contains("ARC") else 0

func set_quality(q: int, custom := false) -> void:
	quality = clampi(q, 0, 3)
	if custom: return
	var p: Dictionary = PRESET[quality]
	scale = p["scale"]; shadows = p["shadows"]; fog = p["fog"]; foliage = p["foliage"]

func apply() -> void:
	var vp := get_viewport()
	_k = 1.0
	_ms.clear()
	_win = 0.0
	_bad = 0
	_calm = 0.0
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), not is_forward())
	vp.use_taa = false	# спершу вимкнути: FSR2 і TAA разом рушій не любить
	if not is_forward(): scale = minf(scale, 1.0)
	vp.scaling_3d_scale = scale
	# MSAA 2x на Vega коштувало вдвічі більше за FXAA, і під час проби драйвер D3D12 скинувся, тож краї згладжуємо проходом по екрану.
	vp.msaa_3d = Viewport.MSAA_DISABLED
	if is_forward():
		# На масштабі до 1.0 FSR2 працює і як згладжування в часі. Понад 1.0 (для потужних карт) він не вміє: тоді зайві пікселі й TAA.
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale > 1.0 else Viewport.SCALING_3D_MODE_FSR2
		vp.use_taa = scale > 1.0
		vp.fsr_sharpness = 0.9	# 0 — найгостріше: тоді листя сиплеться зерном
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Engine.max_fps = fps
	if not args.has("novsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_bus("Master", vol_master)
	_bus("SFX", vol_sfx)
	_bus("Voice", vol_voice)
	_bus("Music", vol_music)
	changed.emit()

# ---------- тримати кадри ----------
# Відеокарта ноута ділить живлення й пам'ять з усім іншим, тож та сама сцена коштує то 15 мс, то 30.
# Міряємо саме час відеокарти й міняємо масштаб рендера сходинками, щоб лишатися під 20 мс.
const STEP := 0.9
const K_MIN := 0.62
var _k := 1.0
var _ms: Array[float] = []
var _win := 0.0
var _bad := 0
var _calm := 0.0
var _raise_wait := 6.0
var _raised := 99.0

func _process(d: float) -> void:
	if not keep_fps or is_forward() or args.has("fixscale") or get_tree().paused: return
	_win += d / maxf(Engine.time_scale, 0.05)
	var g := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if g > 0.1: _ms.append(g)
	if _win < 0.7 or _ms.size() < 8: return
	var secs := _win
	_ms.sort()
	var m := _ms[_ms.size() / 2]
	_ms.clear()
	_win = 0.0
	_raised += secs
	var lim := 1000.0 / 49.0 if fps == 0 or fps > 49 else 1000.0 / fps * 0.92
	if m > lim:
		_bad += 1
		_calm = 0.0
		if (_bad >= 2 or m > lim * 1.35) and _k > _k_floor() + 0.01:
			if _raised < 8.0: _raise_wait = minf(_raise_wait * 2.0, 60.0)	# щойно підняли й дарма: далі пробуємо рідше
			_scale_to(_k * STEP * (STEP if m > lim * 1.35 else 1.0))
	else:
		_bad = 0
		# вище піднімаємось, лише коли й на більшому масштабі лишиться запас
		if _k < 0.999 and m / (STEP * STEP) < lim * 0.88: _calm += secs
		else: _calm = 0.0
		if _calm > _raise_wait:
			_raised = 0.0
			_scale_to(_k / STEP)

func _scale_to(k: float) -> void:
	_k = clampf(k, _k_floor(), 1.0)
	_bad = 0
	_calm = 0.0
	get_viewport().scaling_3d_scale = scale * _k

func _k_floor() -> float:
	return clampf(0.45 / maxf(scale, 0.05), K_MIN, 1.0)

func _bus(n: String, v: float) -> void:
	var i := AudioServer.get_bus_index(n)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)

const KEYS := ["quality", "scale", "shadows", "fog", "foliage", "fps", "show_fps", "keep_fps", "vsync", "vol_master", "vol_sfx", "vol_voice", "vol_music", "sens", "fov", "brightness", "subtitles", "invert_y", "finished", "night_calibrated"]

func load_file() -> void:
	var cf := ConfigFile.new()
	var ok := cf.load(_path) == OK
	if not ok and _path == "res://settings.cfg": ok = cf.load("user://settings.cfg") == OK
	if ok:
		if not cf.has_section_key("s", "brightness"): brightness = 1.0
		if not cf.has_section_key("s", "night_calibrated"): night_calibrated = false
		for k in KEYS: set(k, cf.get_value("s", k, get(k)))
		fov = clampf(fov, 55.0, 85.0)
	# Перший запуск або тека приїхала на інший комп'ютер: обираємо якість наново.
	if not ok or str(cf.get_value("s", "gpu", "")) != gpu:
		if DisplayServer.get_name() == "headless": return
		first_run = true
		set_quality(detect())
		save()

func save() -> void:
	if args.has("nosave"): return
	var cf := ConfigFile.new()
	for k in KEYS: cf.set_value("s", k, get(k))
	cf.set_value("s", "gpu", gpu)
	if cf.save(_path) != OK and _path == "res://settings.cfg": cf.save("user://settings.cfg")

func needs_restart(q: int) -> bool:
	return (q >= 2) != is_forward()

func relaunch(moment: int) -> void:
	# Рендер на ходу не міняється: гра запускає саму себе з потрібним і повертається в той самий момент.
	save()
	OS.create_process(OS.get_executable_path(), relaunch_args(moment))
	get_tree().quit()

func scarf_arg() -> String:
	var s := str(args.get("scarf", ""))
	return s if s in ["have", "given"] else ""

func gift_arg() -> String:
	var id := str(args.get("gift", ""))
	return id if id in ["boots", "flask", "coat"] else ""

func relaunch_args(moment: int) -> PackedStringArray:
	var a := PackedStringArray(["--path", ProjectSettings.globalize_path("res://").trim_suffix("/"),
		"--rendering-method", "forward_plus" if quality >= 2 else "mobile", "--rendering-driver", "d3d12", "--", "--relaunched"])
	for k in args:
		if k in ["relaunched", "jump", "road", "road-pos", "quality", "night", "layout", "stamped", "power", "gift", "scarf", "guest", "heard"]: continue
		a.append("--%s=%s" % [k, args[k]])
	if (Game.night or args.has("night") and not is_node_ready()) and moment >= 0: a.append("--night")
	if moment == 1 and Game.main: a.append("--layout=%d" % Game.main.moments[1].layout)
	if moment >= 0 and (Game.stamped or not Game.main and args.has("stamped")): a.append("--stamped")
	if moment >= 0 and (Game.power or not Game.main and args.has("power")): a.append("--power")
	var gift := Game.gift if Game.main else gift_arg()
	if gift != "" and (moment >= 0 or not Game.main): a.append("--gift=" + gift)
	var scarf := Game.scarf if Game.main else scarf_arg()
	if scarf != "" and moment >= 0: a.append("--scarf=" + scarf)
	if moment >= 0 and (Game.get("guest_owed") or not Game.main and args.has("guest")): a.append("--guest")
	if moment >= 0 and Game.main and not Game.heard.is_empty(): a.append("--heard=" + ",".join(Game.heard))
	if args.has("nosave"): a.append("--quality=%d" % quality)
	if moment in [0, 1, 2, 3] and (Game.main.moments[moment].state == "done" if Game.main else args.has("road")):
		a.append("--road=%d" % moment)
		if Game.main:
			var p := Game.player.global_position
			a.append("--road-pos=%f,%f,%f" % [p.x, p.y, p.z])
		elif args.has("road-pos"): a.append("--road-pos=" + args["road-pos"])
	elif moment >= 0: a.append("--jump=%d" % moment)
	return a
