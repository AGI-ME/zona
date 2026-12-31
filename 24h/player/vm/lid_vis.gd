extends Node3D
# Кришка для світу: бляха 9 см і червона нитка-хвіст 35 см, що лежить позаду. Лише вигляд, без фізики.
func _ready() -> void:
	var p: Node = load("res://player/vm/props.glb").instantiate()
	for n in ["lid", "lid_thread_world"]:
		var s: MeshInstance3D = p.find_child(n, true, false)
		var m := MeshInstance3D.new()
		m.name = n
		m.mesh = s.mesh
		m.position.y = -0.006
		add_child(m)
	p.free()
	VmMats.dress(self, false)
