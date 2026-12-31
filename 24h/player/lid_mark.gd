extends MeshInstance3D
# Тінь майбутнього кидка: ледь помітна пляма там, куди впаде кришка. Є, лише поки кришка в руці.
static var _m: StandardMaterial3D

func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 0.62)
	q.orientation = PlaneMesh.FACE_Y
	mesh = q
	if _m == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.42, 0.6, 0.74, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_m = StandardMaterial3D.new()
		_m.albedo_texture = t
		_m.albedo_color = Color(0.72, 0.68, 0.58, 0.55)
		_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false

func _process(_d: float) -> void:
	var p = Game.player
	visible = p != null and p.current == "lid" and p.lids > 0 and p.control and not p.dead and not p.lifted
	if not visible: return
	var at := Lid.aim(p)
	global_position = at + Vector3(0, 0.03, 0)
	scale = Vector3.ONE * clampf(p.global_position.distance_to(at) / 7.0, 0.7, 1.7)
