extends Node3D
# На кінцях колод, повстяки на землі за стосом кришок.
const MODEL := "res://world/geo/gifts.glb"
const OWNER := {"boots": "Бублик", "flask": "Протяг", "coat": "Мовчун"}
const OFFSET := {"boots": Vector3(0.19, 0, 1.28), "flask": Vector3(-0.60, -0.015, -0.37), "coat": Vector3(-0.29, -0.01, 0.63)}
const HEIGHT := {"boots": 0.18, "flask": 0.16, "coat": 0.08}
const PROMPT := {
	"boots": "узяти повстяки: тихіший крок, але розмокають у воді",
	"flask": "узяти термос: Невпадь менше студить, швидше бинтуєшся",
	"coat": "узяти куфайку: краще захищає, шарудить і втомлює",
}
var actions := {}

func offer(seats: Dictionary, take: Callable) -> void:
	var models: Node3D
	if ResourceLoader.exists(MODEL):
		models = load(MODEL).instantiate()
		Mats.apply(models)
	for id in OWNER:
		var pos: Vector3 = seats[OWNER[id]].seat + OFFSET[id]
		if id == "boots": pos.y = Game.world.ground(pos.x, pos.z)
		var center: Vector3 = Vector3.UP * HEIGHT[id]
		var action := Interactable.make(self, pos + center, PROMPT[id], take.bind(id), true, 2.7, 0.96)
		actions[id] = action
		var model: Node3D = models.find_child(id, true, false) if models else null
		if model:
			model.owner = null
			model.reparent(action, false)
		else:
			model = _simple(id)
			action.add_child(model)
		model.position = -center
		action.rotation.y = -0.45 if id != "flask" else -0.56
	if models: models.free()

func close() -> void:
	for a in actions.values(): a.enabled = false
	hide()

func _simple(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"boots":
			for x in [-0.08, 0.08]:
				_part(root, Vector3(x, 0.19, -0.06), Vector3(0.13, 0.38, 0.13), Color("837e70"), true)
				_part(root, Vector3(x, 0.055, 0.01), Vector3(0.14, 0.11, 0.30), Color("393735"))
		"flask":
			_part(root, Vector3(0, 0.13, 0), Vector3(0.13, 0.26, 0.13), Color("568779"), true)
			_part(root, Vector3(0, 0.29, 0), Vector3(0.11, 0.06, 0.11), Color("bdb6a1"), true)
		"coat":
			_part(root, Vector3(0, 0.08, 0), Vector3(0.45, 0.16, 0.35), Color("787448"))
			_part(root, Vector3(0, 0.08, 0), Vector3(0.02, 0.17, 0.36), Color("b4946b"))
	return root

func _part(root: Node3D, pos: Vector3, size: Vector3, color: Color, round_ := false) -> void:
	var part := MeshInstance3D.new()
	if round_:
		var tube := CylinderMesh.new()
		tube.top_radius = size.x * 0.5
		tube.bottom_radius = tube.top_radius
		tube.height = size.y
		part.mesh = tube
	else:
		var box := BoxMesh.new()
		box.size = size
		part.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	part.material_override = mat
	part.position = pos
	root.add_child(part)
