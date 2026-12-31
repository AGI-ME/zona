extends StaticBody3D
# Рашпіль: підстрелений металіст край дороги. Бинт, повз або куля — вирішує листоноша.
const NEAR := 10.2
var state := "sit"       # sit, dead
var last_zone := "body"
var helped := false
var model: Node3D
var _near := false
var _cursed := false
var _act: Interactable

func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.1
	cs.shape = cap
	cs.position.y = 0.55
	add_child(cs)
	model = Spawn.human("shplint")
	add_child(model)
	model.pose("sit_ground", 0.0)
	Fx.decal(to_global(Vector3(0.25, 0, -0.22)), Vector3.UP, 5, 0.43, 0.7, Color(0.58, 0.38, 0.32))
	_act = Interactable.make(self, global_position + Vector3.UP * 0.7, "віддати бинт", _help, false, 2.6, 0.8)

func already_helped() -> void:
	helped = true
	_act.enabled = false
	dress_leg(model)

func call_out() -> void:
	Sfx.at("hurt", global_position + Vector3.UP, 4.0, 0.8, 62.0)
	_later(0.7, "road_w_1")

func _later(secs: float, id: String, own := true) -> void:
	# Твін зникає разом із пораненим, тож після стрибка нічого не озветься.
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(func():
		if Game.player.dead or (own and state == "dead"): return
		Voice.say(id, self if own else null, 5.0 if own else 0.0, 62.0))     # крик чути ще від автобази

static func dress_leg(person: Node3D) -> void:
	var thigh := BoneAttachment3D.new()
	thigh.name = "Dressing"
	thigh.bone_name = "RightUpLeg"
	person.skel.add_child(thigh)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bandage.gdshader")
	# Три витки трохи навскіс, кожен іншої ширини.
	for i in 3:
		var wrap := MeshInstance3D.new()
		var cloth := CylinderMesh.new()
		cloth.radial_segments = 20
		cloth.top_radius = 0.110 + 0.003 * (i % 2)
		cloth.bottom_radius = cloth.top_radius + 0.007
		cloth.height = 0.062
		cloth.cap_top = false
		cloth.cap_bottom = false
		cloth.material = mat
		wrap.mesh = cloth
		wrap.position.y = 0.218 + 0.045 * i
		wrap.rotation = Vector3(0.10 - 0.09 * i, 0, 0.07 * (i - 1))
		thigh.add_child(wrap)

func _help() -> void:
	var p = Game.player
	if state == "dead" or helped or p.dead: return
	if p.bandages < 1:
		Sfx.ui("cloth", -6.0)
		return
	helped = true
	Game.guest_owed = true
	_act.enabled = false
	p.bandages -= 1
	dress_leg(model)
	Sfx.ui("bandage", -4.0)
	Voice.say("road_w_3", self, 3.0)
	model.act("chest")
	var tw := create_tween()
	tw.tween_interval(Voice.length("road_w_3") + 0.4)
	tw.tween_callback(func():
		if state == "dead" or p.dead: return
		Voice.say("road_w_4", self, 3.0)
		p.res["rifle"] += 4
		Sfx.ui("pickup", -4.0))

func _process(_d: float) -> void:
	if state == "dead" or Game.player == null: return
	var p = Game.player
	_act.prompt = "віддати бинт" if p.bandages > 0 else "бинта немає"
	var far: float = global_position.distance_to(p.global_position)
	if far < 25.0: model.look(p.eye_pos(), 0.8)
	model.say_mouth(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02) if Voice.is_speaking("Рашпіль") else 0.0)
	if helped or p.dead: return
	if not _near and far < NEAR:
		_near = true
		Voice.say("road_w_2", self, 3.0)
	elif _near and not _cursed and far > NEAR + 2.5:
		_cursed = true
		model.act("insult")
		Voice.say("road_w_5", self, 5.0)

func take_hit(dmg: float, _pos: Vector3, _dir: Vector3, _who: Node) -> bool:
	if state == "dead" or dmg < 2.0: return false
	state = "dead"
	Game.guest_owed = false
	_act.enabled = false
	collision_layer = 0
	Voice.stop_who("Рашпіль")
	model.say_mouth(0.0)
	model.act("die_back")
	if not helped: _later(1.4, "road_w_6", false)
	return true
