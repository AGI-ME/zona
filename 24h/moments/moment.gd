class_name Moment extends Node3D
# Основа для п'яти моментів і початку. main.gd викликає prepare → begin → finish; стрибок: reset → prepare → begin(true).
var index := 0
var state := "off"      # off, ready, active, done
var time := 0.0
var run_id := 0         # росте з кожним скиданням: старі await мають перевіряти його

func spawn_xf() -> Transform3D: return at(Vector3.ZERO, Vector3(0, 0, -1))
func loadout() -> Dictionary: return {}
func region_has(_p: Vector3) -> bool: return false
func _prepare() -> void: pass
func _begin(_jumped: bool) -> void: pass
func _reset() -> void: pass
func _tick(_d: float) -> void: pass
func goal() -> Vector3: return Vector3.INF       # куди вказує компас
func death_text(_cause: String) -> String: return "Лист не донесено"

static func at(pos: Vector3, look: Vector3) -> Transform3D:
	var d := look - pos
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), pos)

func prepare() -> void:
	if state != "off": return
	state = "ready"
	_prepare()

func begin(jumped: bool) -> void:
	if state == "active": return
	if state == "off": prepare()
	state = "active"
	time = 0.0
	Game.moment = index
	Game.moment_changed.emit(index)
	_begin(jumped)

func finish() -> void:
	if state != "active": return
	state = "done"
	Game.main.advance(index)

func reset() -> void:
	run_id += 1
	state = "off"
	time = 0.0
	_cued.clear()
	_line.clear()
	_reset()
	for c in get_children():
		if c.is_in_group("keep"): continue
		remove_child(c)
		c.queue_free()

func _physics_process(d: float) -> void:
	if state == "off": return
	if state == "active": time += d
	_tick(d)

func alive(id: int) -> bool:
	return id == run_id and state != "off"

func wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

var _cued := {}
var _line := []             # черга реплік моменту: одна за одною, без накладань
var patience := 9.0         # скільки секунд репліка чекає черги, потім уже недоречна
func cue(id: String, by_radio := false, db := 0.0, fits := Callable()) -> bool:
	# Репліка, що звучить один раз за спробу. Якщо хтось уже говорить — чекає черги до patience секунд.
	if _cued.has(id) or not Voice.has(id): return false
	_cued[id] = true
	_cue(id, by_radio, db, fits)
	return true

func hush() -> void:
	# Подія змінила розмову: репліки, що досі чекали черги, уже недоречні.
	_line.clear()

func _cue(id: String, by_radio: bool, db: float, fits: Callable) -> void:
	var my := run_id
	var who: String = Voice.lines[id]["who"]
	_line.append(id)
	var free := 0.0
	var waited := 0.0
	while true:
		var busy: bool = _line[0] != id or Voice.is_speaking("Сорока") or Voice.is_speaking("Орися")
		if not busy and (waited == 0.0 or free >= 0.25): break
		free = 0.0 if busy else free + 0.12
		if waited > patience:
			_line.erase(id)
			return
		await wait(0.12)
		if my != run_id or not _line.has(id): return
		waited += 0.12
	_line.erase(id)
	if Game.player and Game.player.dead: return
	if not fits.is_null() and (not fits.is_valid() or not fits.call()): return
	if by_radio: radio(id)
	else: Voice.say(id, null, db)
	if who == "": return

func radio(id: String) -> void:
	# Рація на плечі листоноші
	if not Voice.has(id): return
	Sfx.ui("radio_on", -12.0)
	Voice.say(id)
	var my := run_id
	await get_tree().create_timer(Voice.length(id) + 0.1, false, false, true).timeout
	if my == run_id: Sfx.ui("radio_off", -14.0)
