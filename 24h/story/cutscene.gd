class_name Cutscene extends Node3D
# Сценка на рушії гри: камера за ключами, репліки, субтитри. Пропуск — пробіл, Enter або E.
# Гравця (і його руки від першої особи) на час сценки ховає й сама повертає; усе своє світло й вузли
# сценка тримає дітьми, тож зникають разом із нею.
signal finished
var cam: Camera3D
var subject: Node3D
var companion: Node3D
var _plants: Foliage
var _done := false
var _keys := []           # [{t, pos, look, fov}]
var _t := 0.0
var _playing := false
var _elapsed := 0.0
var _skip_key := 0
var _held := 0.0
var _hint := 0.0
var _follow: Node3D       # ключі плану відлічуються від цього вузла (камера їде разом із ним)
var _hidden := false
var hand := 0.006         # дрижання ручної камери
static var _hiders := 0   # скільки живих сценок ховають гравця

func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _ready() -> void:
	cam = Camera3D.new()
	cam.far = 260.0
	cam.near = 0.05
	add_child(cam)
	cam.current = true
	_plants = Game.world.foliage as Foliage
	_hidden = true
	_hiders += 1
	_show_player(false)
	_setup()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _hidden:
		_hidden = false
		_hiders = maxi(_hiders - 1, 0)
		if _hiders == 0:
			if is_instance_valid(_plants): _plants.restore_shot()
			_show_player(true)
		_cleanup()

func _show_player(on: bool) -> void:
	var p: Node3D = Game.player
	if p == null or not is_instance_valid(p): return
	p.visible = on
	var vm = p.get("vm")
	if vm is Node3D and is_instance_valid(vm): vm.visible = on

func _setup() -> void: pass
func _run() -> void: pass
func _cleanup() -> void: pass

func play() -> void:
	_playing = true
	if Game.hud:
		Game.hud.visible = true
		Game.hud.letterbox(true)
	await _run()
	_end()

func skip() -> void:
	Voice.stop_all()
	_end()

func skip_input(key: int, down: bool) -> void:
	if not _playing or _done: return
	if down:
		_hint = 3.0
		if _elapsed >= 1.5 and _skip_key == 0: _skip_key = key
	elif key == _skip_key:
		_skip_key = 0
		_held = 0.0

func _end() -> void:
	if _done: return
	_done = true
	if Game.hud: Game.hud.skip_hint(-1.0)
	finished.emit()

func alive() -> bool:
	return not _done and is_inside_tree()

func wait(s: float) -> void:
	await get_tree().create_timer(maxf(s, 0.01), false).timeout

func shot(keys: Array, follow: Node3D = null) -> void:
	# keys: [[час, звідки, куди дивиться, fov], ...]; із follow — зсуви від вузла
	_keys = keys
	_follow = follow
	_t = 0.0
	if cam and not cam.current: cam.current = true
	_apply(0.0)

func light(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	# Дешеве світло без тіні; дитина сценки, зникає з нею.
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.light_specular = 0.4
	add_child(l)
	l.global_position = pos
	return l

func _process(d: float) -> void:
	_t += d
	_apply(_t)
	if not _playing or _done: return
	_elapsed += d
	if _hint <= 0.0: return
	if _skip_key != 0:
		_held += d
		if _held >= 0.8:
			skip()
			return
	else: _hint -= d
	if Game.hud: Game.hud.skip_hint(_held / 0.8 if _hint > 0.0 else -1.0, _skip_key)

func _apply(t: float) -> void:
	if _keys.is_empty() or cam == null: return
	var a: Array = _keys[0]
	var b: Array = _keys[_keys.size() - 1]
	for i in _keys.size() - 1:
		if t >= _keys[i][0] and t <= _keys[i + 1][0]:
			a = _keys[i]
			b = _keys[i + 1]
			break
		if t > _keys[i + 1][0]: a = _keys[i + 1]
	var k := 0.0
	if b[0] > a[0]: k = clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	if _keys.size() == 2: k = lerpf(k, k * k * (3.0 - 2.0 * k), 0.6)
	var p: Vector3 = a[1].lerp(b[1], k)
	var l: Vector3 = a[2].lerp(b[2], k)
	if _follow and is_instance_valid(_follow):
		p += _follow.global_position
		l += _follow.global_position
	var tt := Time.get_ticks_msec() * 0.001
	l += Vector3(sin(tt * 0.7) + sin(tt * 1.9) * 0.4, sin(tt * 0.9 + 1.0) + sin(tt * 2.3) * 0.4, 0) * hand * p.distance_to(l) * 0.5
	cam.global_position = p
	if p.distance_to(l) > 0.01: cam.look_at(l, Vector3.UP)
	cam.fov = lerpf(a[3], b[3], k)
	if is_instance_valid(_plants) and not is_queued_for_deletion():
		if cam.current:
			var focus := subject.global_position if is_instance_valid(subject) else l
			_plants.clear_shot(p, focus, companion.global_position if is_instance_valid(companion) else focus)
		else:
			# Лист у руках знімає камера самого гравця.
			var active := get_viewport().get_camera_3d()
			if active:
				var at := active.global_position
				_plants.clear_shot(at, at, at)

func voice(id: String, node: Node3D = null) -> float:
	# Запускає репліку й одразу вертає її тривалість (щоб різати план посеред фрази).
	if not alive() or not Voice.has(id): return 0.0
	return Voice.say(id, node)

func say(id: String, node: Node3D = null) -> void:
	if not alive() or not Voice.has(id): return
	await wait(Voice.say(id, node))

func ids(prefix: String) -> Array:
	var out := []
	for l in Voice.lines:
		if l.begins_with(prefix): out.append(l)
	out.sort()
	return out

func prop_letter() -> Node3D:
	# Лист із моделі рук: 16×11 см, лежить у площині XY, лицем до +Z, початок — середина нижнього краю.
	var holder := Node3D.new()
	if not ResourceLoader.exists("res://player/vm/props.glb"): return holder
	var p: Node = load("res://player/vm/props.glb").instantiate()
	var m := p.find_child("letter", true, false) as MeshInstance3D
	if m:
		var n := MeshInstance3D.new()
		n.mesh = m.mesh
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(n)
		VmMats.dress(holder, false)
	p.free()
	return holder
