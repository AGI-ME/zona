class_name Lamps extends Node3D

# X, поворот кронштейна від сходу в градусах, Z. Обидва шляхи бігу
# (навпростець і по стежці) мають лишатися вільними, як і погляд на двері.
const SITES := [
	Vector3(12,90,9.5), Vector3(27,90,9.5), Vector3(42,90,9.5),
	Vector3(-6.7,28,-1), Vector3(-13,34,-9), Vector3(-22,36,-22),
	Vector3(-30,36,-35), Vector3(-11,0,-20), Vector3(-32,90,-49.5),
	# Ліс: не ближче 3,4 м до обох ліній бігу, інакше стовп заводить утікача в дерево.
	Vector3(-10,105,-51.0), Vector3(2,102,-54.3), Vector3(17,105,-58.2),
	Vector3(30,105,-61.8), Vector3(43,97,-65.3), Vector3(56,90,-68.8),
	Vector3(4.6,180,30), Vector3(-4.6,0,58), Vector3(4.6,180,80),
]
const BROKEN := [2, 4, 6, 8, 15, 17]
const FOREST := [9, 10, 11, 12, 13, 14]
# Два фасади square.glb. Скло на глибині 12 см, рами на 9 см.
const WINDOWS := [Vector3(-26.61,8.075,47.7), Vector3(26.61,10.875,33.3),
	Vector3(-26.61,13.675,33.3), Vector3(26.61,5.275,56.7)]

var powered := false
var _bases := PackedVector3Array()
var _bulbs := PackedVector3Array()
var _effects: Array[MultiMesh] = []
var _windows: MultiMesh
var _room_lit := [false, false, false, false]
var _glow: Array[MultiMeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _owners := [-1, -1]
var _level := PackedFloat32Array()
var _start := PackedFloat32Array()
var _age := 0.0
var _blown := {}
var _next := 0

func _ready() -> void:
	_build()
	for i in 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.81, 0.49)
		l.omni_range = 10.0
		l.omni_attenuation = 1.25
		l.shadow_enabled = false
		l.light_specular = 0.45
		add_child(l)
		_lights.append(l)
	_level.resize(SITES.size())
	_start.resize(SITES.size())
	if Game.has_signal("power_changed"): Game.connect("power_changed", set_power)
	restore()

func _batch(mesh: Mesh, kind: int, count: int) -> MultiMesh:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/lamp_glow.gdshader")
	mat.set_shader_parameter("kind", kind)
	if kind == 2:
		# Вершини плями лежать на метровій сітці рельєфу.
		var heights := Image.create_from_data(Terrain.N, Terrain.N, false, Image.FORMAT_RF, Terrain._h.to_byte_array())
		mat.set_shader_parameter("ground", ImageTexture.create_from_image(heights))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_glow.append(mi)
	add_child(mi)
	return mm

func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float, top: float) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 8
	tube.rings = 0
	tube.height = a.distance_to(b)
	tube.bottom_radius = r
	tube.top_radius = top
	st.append_from(tube, 0, Transform3D(Basis(Quaternion(Vector3.UP, a.direction_to(b))), (a+b)*0.5))

func _build() -> void:
	var glass := SphereMesh.new()
	glass.radial_segments = 10
	glass.rings = 4
	glass.radius = 0.19
	glass.height = 0.22
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE * 3.7
	var pool := PlaneMesh.new()
	pool.size = Vector2(10,10)
	pool.subdivide_width = 9
	pool.subdivide_depth = 9
	Terrain._load()
	for mesh in [glass, halo, pool]: _effects.append(_batch(mesh, _effects.size(), SITES.size()))
	var pole := SurfaceTool.new()
	var rust := SurfaceTool.new()
	pole.begin(Mesh.PRIMITIVE_TRIANGLES)
	rust.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SITES.size():
		var s: Vector3 = SITES[i]
		var p := Vector3(s.x, Game.world.ground(s.x,s.z), s.z)
		var basis := Basis(Vector3.UP, deg_to_rad(s.y))
		var arm := basis.x
		var joint := p + Vector3.UP * 6.25
		var bend := joint + arm * 0.43 + Vector3.UP * 0.54
		var tip := bend + arm * 1.35 + Vector3.UP * (-0.65 if i in BROKEN else 0.16)
		var bulb := tip - Vector3.UP * 0.17
		_bases.append(p)
		_bulbs.append(bulb)
		_tube(pole, p - Vector3.UP * 0.16, p + Vector3.UP * 6.5, 0.14, 0.083)
		_tube(rust, joint, bend, 0.046, 0.044)
		_tube(rust, bend, tip, 0.044, 0.035)
		_tube(rust, joint - Vector3.UP * 0.47, bend + (tip-bend)*0.35, 0.023, 0.023)
		for h in [5.78,6.25]:
			var at := p + Vector3.UP * float(h)
			_tube(rust, at - Vector3.UP*0.05, at + Vector3.UP*0.05, 0.11, 0.11)
		var hood := CylinderMesh.new()
		hood.radial_segments = 10
		hood.rings = 0
		hood.height = 0.18
		hood.bottom_radius = 0.26
		hood.top_radius = 0.12
		rust.append_from(hood, 0, Transform3D(basis.scaled_local(Vector3(1.52,1,0.84)), tip - Vector3.UP*0.06))
		var body := StaticBody3D.new()
		body.set_meta("surface", "concrete")
		body.position = p
		var shape := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.123
		cy.height = 6.5
		shape.shape = cy
		shape.position.y = 3.25
		body.add_child(shape)
		add_child(body)
		_effects[0].set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(1.48,1,0.9)), bulb))
		_effects[1].set_instance_transform(i, Transform3D(Basis.IDENTITY, bulb))
		var spot := bulb + arm * 0.55
		spot.y = 0
		_effects[2].set_instance_transform(i, Transform3D(Basis.IDENTITY, spot.round()))
	for st: SurfaceTool in [pole,rust]:
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/textures/%s/color.jpg" % ("dirty_concrete" if st == pole else "green_metal_rust"))
		mat.albedo_color = Color("736e65") if st == pole else Color("90512f")
		mat.uv1_scale = Vector3(1,4,1) if st == pole else Vector3.ONE
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var pane := QuadMesh.new()
	pane.size = Vector2(1.33, 1.34)
	_windows = _batch(pane, 3, WINDOWS.size())
	for i in WINDOWS.size():
		_windows.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI/2), WINDOWS[i]))

func restore() -> void:
	var state = Game.get("power")
	set_power(state == true if state != null else Cfg.args.has("power"), Vector3.INF, 0.0)

func set_power(on: bool, from := Vector3.INF, secs := 3.5) -> void:
	powered = on
	_next = 0
	_blown.clear()
	_age = 0.0
	set_process(on)
	for mi in _glow: mi.visible = on
	for i in 2:
		_lights[i].light_energy = 0.0
		_lights[i].hide()
		_owners[i] = -1
	if not from.is_finite(): from = Vector3(28,0,-12)
	var far := 0.01
	for i in SITES.size():
		if i not in BROKEN: far = maxf(far, from.distance_to(_bases[i]))
	for i in SITES.size():
		_start[i] = from.distance_to(_bases[i]) / far * secs if secs > 0 else -0.8
		_brightness(i, 1.0 if on and secs <= 0 and i not in BROKEN else 0.0)
	_rooms()
	if on: _process(0.0)

func _rooms() -> void:
	for i in WINDOWS.size():
		var lit := powered and _age >= _start[16] + i * 0.18 and (i != 0 or _age < 60.0)
		_room_lit[i] = lit
		_windows.set_instance_custom_data(i, Color(1.0 if lit else 0.0,0,0))

func _brightness(i: int, v: float) -> void:
	_level[i] = v
	for mm in _effects: mm.set_instance_custom_data(i, Color(v,0,0))

func pass_front(pos: Vector3, direction: Vector3) -> void:
	while _next < FOREST.size():
		var p := _bases[FOREST[_next]]
		if (p-pos).dot(direction) > 0.0: break
		blow(p, 1.0)
		_next += 1

func blow(at: Vector3, r: float) -> void:
	if not powered: return
	for i in SITES.size():
		if i in BROKEN or _blown.has(i) or (_bases[i]-at).slide(Vector3.UP).length() > r: continue
		_blown[i] = true
		if _level[i] == 0: continue
		_brightness(i,0.0)
		var pos := _bulbs[i]
		Sfx.at("lamp_pop" if Sfx.has("lamp_pop") else "glass", pos, 2.0, 1.0, 65.0)
		if Fx._add:
			for k in 9:
				var v := Vector3(2.1,-0.3-k*0.24,0).rotated(Vector3.UP, k*2.4)
				Fx._g(pos,v,0.026,0.003,9.8,0.7,0.45+k*0.035,-999,Color(4,2.1,0.45),4,0.03)
		for j in 2:
			if _owners[j] == i: _lights[j].light_energy = 0.0

func _process(delta: float) -> void:
	_age += delta
	if _age - delta <= _start[16] + 0.55 or (_age >= 60 and _age-delta < 60): _rooms()
	var eye := Game.player.global_position if Game.player else Vector3.ZERO
	var a := -1
	var b := -1
	var near := INF
	var second := INF
	for i in SITES.size():
		if i in BROKEN or _blown.has(i): continue
		var t := _age - _start[i]
		if t < 0: continue
		if t-delta <= 0 and _level[i] == 0:
			Sfx.at("lamp_on" if Sfx.has("lamp_on") else "device_tick", _bulbs[i], -3.0, 1.25, 48.0)
		var v := 1.0
		if t < 0.8:
			v = (0.22 + 0.78*t/0.8) * (0.1 if sin(t*39+i) < -0.28 else 1.0)
		elif i == 1 or i == 11:
			if sin(t*2.7+i) + sin(t*4.9) > 1.65: v = 0.55 + 0.4*sin(t*57)
		if absf(_level[i]-v) > 0.001: _brightness(i,v)
		var d := eye.distance_squared_to(_bulbs[i])
		if d < near:
			second = near
			b = a
			near = d
			a = i
		elif d < second:
			second = d
			b = i
	# Зберігаємо відповідність, коли ближній і дальній міняються місцями.
	if _owners[1] == a or _owners[0] == b and b >= 0:
		var swap := a
		a = b
		b = swap
	_follow(0,a,delta)
	_follow(1,b,delta)

func _follow(j: int, i: int, delta: float) -> void:
	var l := _lights[j]
	if _owners[j] != i:
		l.light_energy = move_toward(l.light_energy,0.0,delta*24)
		if l.light_energy > 0: return
		_owners[j] = i
		l.visible = i >= 0
		if i >= 0: l.position = _bulbs[i] - Vector3.UP*0.32
	if i >= 0: l.light_energy = move_toward(l.light_energy,3.6*_level[i],delta*18)
