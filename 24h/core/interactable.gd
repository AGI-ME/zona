class_name Interactable extends Node3D
# Те, на що можна натиснути E.
signal used(who: Node)
var prompt := "взяти"
var reach := 2.3
var cone := 0.86
var margin := 0.45      # на скільки річ може бути вглибині свого ж колайдера
var enabled := true
var once := true

static func make(parent: Node, pos: Vector3, text: String, cb: Callable, once_ := true, reach_ := 2.3, cone_ := 0.86) -> Interactable:
	var i := Interactable.new()
	i.prompt = text
	i.once = once_
	i.reach = reach_
	i.cone = cone_
	parent.add_child(i)
	i.global_position = pos
	i.used.connect(func(_w): cb.call())
	return i

func _ready() -> void:
	add_to_group("interact")

func use(who: Node) -> void:
	if once: enabled = false
	used.emit(who)
