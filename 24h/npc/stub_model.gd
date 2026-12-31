extends Node3D
# Запасна модель на випадок, якщо справжня не завантажилась: капсула з тими самими методами.
func setup(kind: String) -> void:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.28
	c.height = 1.75 if kind != "taper" else 0.9
	m.mesh = c
	m.position.y = c.height * 0.5
	add_child(m)
func pose(_n: String, _b := 0.25) -> void: pass
func move(_v: Vector3, _c := false, _a := false) -> void: pass
func act(_n: String) -> float: return 0.8
func play(_n: String, _s := 1.0, _b := 0.2) -> void: pass
func aim(_t: Vector3, _w: float) -> void: pass
func look(_t: Vector3, _w: float) -> void: pass
func muzzle() -> Transform3D: return global_transform.translated_local(Vector3(0.15, 1.4, -0.7))
func head_pos() -> Vector3: return global_position + Vector3(0, 1.65, 0)
func chest_pos() -> Vector3: return global_position + Vector3(0, 1.25, 0)
func give_weapon(_k: String) -> void: pass
func drop_weapon() -> void: pass
func say_mouth(_l: float) -> void: pass
