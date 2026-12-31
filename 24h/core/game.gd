extends Node
# Стан гри: хто гравець, який момент, мета, шум. Сам перебіг веде main.gd.
signal noise(pos: Vector3, loudness: float, who: Node)
signal objective_changed(text: String)
signal moment_changed(n: int)
signal power_changed(on: bool)

const MOMENT_NAMES := ["Початок: вогнище", "Горище", "Шептун", "Металісти", "Тапер", "Горобина"]

var main: Node = null
var player: Node3D = null
var world: Node3D = null
var env: Node3D = null
var hud: Node = null
var moment := 0
var objective_text := ""
var playing := false        # гравець керує (не меню, не сценка)
var stamped := false
var guest_owed := false
var guest := ""
var heard: Array[String] = []
var _echo_ids := {}
var power := false:
	set(on):
		if power == on: return
		power = on
		power_changed.emit(on)
var night := false
var solved_lullaby := false # загадка
var stats := {"shots": 0, "hits": 0, "lids": 0, "kills": 0}
var mail := {"have": [], "given": []}
var scarf := ""              # Остапів шарф: "" нема, "have" на шиї, "given" забрав Тапер
var gift := ""

func _ready() -> void:
	night = Cfg.args.has("night")
	Voice.subtitle.connect(_remember)

func _remember(who: String, words: String, _secs: float, _dist: float) -> void:
	if words.is_empty() or who == "За дверима" or (moment == 5 and main and main.moments[5].inside): return
	if _echo_ids.is_empty():
		for id in Voice.lines:
			for prefix in ["intro_04", "m5_", "road_w_1", "road_w_2", "camp_player_", "phone_", "m3_idle_", "m0_", "m1_", "camp_", "m2_", "m4_"]:
				if id.begins_with(prefix):
					_echo_ids[Voice.lines[id].text] = id
					break
	var id: String = _echo_ids.get(words, "")
	if id.is_empty() or id in heard or Voice.lines[id].who != who: return
	if heard.size() >= 18:
		var i := 0
		while heard[i].begins_with("road_w_") or heard[i] == "intro_04": i += 1
		heard.remove_at(i)
	heard.append(id)

func sight_mul() -> float:
	if not night: return 1.0
	return 1.35 if player and player.torch_on else 0.5

func jump(n: int) -> void:
	if main: main.jump(n)

func objective(text: String) -> void:
	if text == objective_text: return
	objective_text = text
	objective_changed.emit(text)

func make_noise(pos: Vector3, loudness: float, who: Node = null) -> void:
	noise.emit(pos, loudness, who)

const HIT := {"brick": "concrete", "asphalt": "concrete", "concrete": "concrete", "metal": "metal", "wood": "wood", "glass": "glass"}
func hit_sound(s: String) -> String:
	return HIT.get(s, "dirt")

func surface_of(c: Object, pos: Vector3) -> String:
	if c == null or not (c is Node): return "concrete"
	if c.has_meta("surface"):
		var s: String = str(c.get_meta("surface"))
		if s != "terrain": return s
		if world and world.get("terrain") and world.terrain.has_method("surface_at"): return world.terrain.surface_at(pos.x, pos.z)
		return "mud"
	# колайдери з Blender: назва вузла містить ключ матеріалу
	var n := (str(c.name) + " " + str(c.get_parent().name if c.get_parent() else "")).to_lower()
	if n.contains("terrain"):
		if world and world.get("terrain") and world.terrain.has_method("surface_at"): return world.terrain.surface_at(pos.x, pos.z)
		return "mud"
	for k in ["metal", "iron", "rust", "wood", "plank", "brick", "asphalt", "glass", "tile", "leaves", "mud", "water"]:
		if n.contains(k): return {"iron": "metal", "rust": "metal", "plank": "wood", "tile": "concrete"}.get(k, k)
	return "concrete"
