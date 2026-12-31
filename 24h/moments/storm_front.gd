extends Node3D

var direction: Vector3
var side: Vector3
var gap := 0.0
const HOLD := 6.0        # стільки фронт стоїть, доки листоноша слухає рацію
const REACH := 15.2      # на цій секунді накриває місце старту
const BACK := 30.0       # стільки метрів до нього на початку
const EDGE := 15.0       # звідси вже летять уламки
var skew := 0.5
var _total: float
var _path := 85.0
var _walls: Node3D
var _debris := 0.6
var _moved := false
var _next_strike := 0.0
var _door: Vector3
var _sound: AudioStreamPlayer
var _pulse := 0.0
var _flash := 7.6
var _dust: ShaderMaterial
var _strike := 0
var _warning := 0.0
var _ground: Vector3
var _gust := 0
var _wind := 0.0
var _tired := false
var _leaves: Node3D
var _mark: MeshInstance3D
var _charge: ShaderMaterial
var _glow: OmniLight3D
var _sparks: MultiMeshInstance3D
var _hint := 0.0
var _streaks: MultiMeshInstance3D
var _litter: MultiMeshInstance3D
var _birch: MultiMeshInstance3D
var _twigs: MultiMeshInstance3D
var _rumble := 0.0
# Вісь стежки з nature_ground.py, від виходу зі школи до ґанку.
const TRAIL := [Vector3(-38, 0, -51.5), Vector3(-20, 0, -52), Vector3(-8, 0, -58),
	Vector3(10, 0, -62), Vector3(24, 0, -69), Vector3(35, 0, -72), Vector3(50, 0, -74), Vector3(62, 0, -74)]
var _trail := Curve3D.new()

func setup(start: Vector3, door: Vector3, duration: float) -> void:
	_door = door
	direction = (door - start).slide(Vector3.UP).normalized()
	side = direction.cross(Vector3.UP)
	_total = duration
	_path = (door - start).dot(direction)
	_sound = Sfx.loop2d("storm_loop", -20.0, 0.0, "SFX")
	_dust = ShaderMaterial.new()
	_dust.shader = Shader.new()
	_dust.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float age;
varying float roll;
void vertex(){
	float base = 1.0-smoothstep(0.0,7.0,VERTEX.y+19.0);
	roll = base * (0.55+0.25*sin(VERTEX.x*0.83+age*1.8)+0.2*cos(VERTEX.x*1.4-age*2.2));
	VERTEX.z += roll*3.1;
}
void fragment(){
	vec2 uv = UV * vec2(4.0, 1.0);
	float big = texture(cloud, UV * vec2(1.3, 0.34) + vec2(age * 0.011, age * 0.032)).r;
	float a = texture(cloud, uv + vec2(age * 0.023, age * 0.081)).r;
	float b = texture(cloud, uv * 2.8 + vec2(-age * 0.09, age * 0.16) + a * 0.26).r;
	float density = big * 0.42 + a * 0.33 + b * 0.25;
	float low = smoothstep(0.35, 0.95, UV.y);
	// Горобиновий пил: унизу бурий і темний, угорі тліє й розчиняється в хмарах.
	vec3 dust = mix(vec3(0.040, 0.016, 0.014), vec3(0.36, 0.098, 0.044), smoothstep(0.24, 0.74, density));
	ALBEDO = mix(dust, dust * vec3(0.50, 0.55, 0.62), low);
	ALBEDO *= 1.0 - 0.72*roll;
	// Краї стіни рвані: рівного зрізу збоку не видно навіть під кутом.
	float edge = min(UV.x, 1.0 - UV.x) + (big - 0.5) * 0.16;
	float side = smoothstep(0.03, 0.27, edge);
	ALPHA = smoothstep(0.30,0.86,UV.y + density * 0.49) * min(1.0,0.50 + 0.50 * density + 0.38*roll) * side * smoothstep(0.0, 3.0, age);
}"""
	_dust.set_shader_parameter("cloud", preload("res://assets/textures/fx/noise_cloud.png"))
	_walls = Node3D.new()
	add_child(_walls)
	for i in 3:
		var wall := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(280, 52)
		quad.subdivide_width = 180
		quad.subdivide_depth = 15
		wall.mesh = quad
		wall.material_override = _dust
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_walls.add_child(wall)
		wall.position = Vector3(17 * i, 19 + 3 * i, -3 * i)
	global_basis = Basis(-side, Vector3.UP, direction)
	_make_warning()
	_leaves = Node3D.new()
	add_child(_leaves)
	_leaves.top_level = true
	_leaves.hide()
	var scrap := _scrap_mesh()
	_litter = _batch(scrap, 24)
	for pt in TRAIL: _trail.add_point(pt)
	_birch = _batch(_wind_mesh(false), 168)
	_birch.global_transform = Transform3D.IDENTITY
	_twigs = _batch(_wind_mesh(true), 10)
	var ribbon := QuadMesh.new()
	ribbon.size = Vector2(3.8, 0.75)
	var haze := StandardMaterial3D.new()
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.albedo_texture = preload("res://assets/textures/fx/fog_card.png")
	haze.albedo_color = Color(0.62, 0.32, 0.16, 0.26)
	ribbon.material = haze
	_streaks = _batch(ribbon, 9)
	for i in 18:
		var leaf := MeshInstance3D.new()
		leaf.mesh = scrap
		_leaves.add_child(leaf)
		leaf.position = Vector3(sin(i * 8.7) * 3, 1.25 + cos(i * 2.3), sin(i * 13.5) * 2)

func _wind_mesh(branch: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if branch:
		mat.albedo_color = Color("573925")
		# Розщеплена гілка з двома сучками.
		for pair in [[Vector3(-0.46, 0, 0), Vector3(0.48, 0.08, 0)],
				[Vector3(-0.12, 0.03, 0), Vector3(0.23, 0.27, 0.12)],
				[Vector3(0.16, 0.05, 0), Vector3(0.4, -0.09, -0.08)]]:
			var a: Vector3 = pair[0]
			var b: Vector3 = pair[1]
			for w in [Vector3.UP * 0.023, Vector3.BACK * 0.023]:
				for v in [a-w, a+w, b-w*0.22, b-w*0.22, a+w, b+w*0.22]: st.add_vertex(v)
	else:
		# Світле спіднє листя берези блимає на повороті.
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.emission_enabled = true
		mat.emission = Color("3d2a0c")
		var row := [Vector2(-0.075, 0.003), Vector2(-0.045, 0.034), Vector2(-0.012, 0.046), Vector2(0.03, 0.03), Vector2(0.075, 0.0)]
		for s in [-1.0, 1.0]:
			for i in 4:
				for c in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]:
					var r: Vector2 = row[c[0]]
					# Уздовж жилки темніше, край ще жовтий.
					st.set_color(Color("dba544") if c[1] else Color("8a5a20"))
					st.add_vertex(Vector3(r.x, absf(r.x) * 0.25 + 0.4 * r.y * c[1], r.y * s * c[1]))
	st.generate_normals()
	st.set_material(mat)
	return st.commit()

func _guide(pos: Vector3, age: float) -> void:
	var mm := _birch.multimesh
	var length := _trail.get_baked_length()
	var flat := pos.slide(Vector3.UP)
	var along := _trail.get_closest_offset(flat)
	var drift := flat.distance_to(_trail.sample_baked(along))
	# Коли стежка за стовбурами, найближчий вихор теж зносить до неї.
	var join := _trail.sample_baked(minf(along + 7.0, length))
	mm.visible_instance_count = mm.instance_count if drift > 2.5 else 144
	_birch.visible = pos.distance_to(_door) > 2.5 and not Game.main.in_pump(pos)
	if not _birch.visible: return
	for i in mm.visible_instance_count:
		var phase := i * 2.4 + age * (4.0 + i % 4)
		var pt: Vector3
		if i < 144:
			var offset := fposmod(i * 0.73 + 0.52 * sin(i * 0.73) + age * 7.4, length)
			pt = _trail.sample_baked(offset)
		else:
			var u := fposmod(i * 0.618 + age * 0.81, 1.0)
			pt = flat.lerp(join, u)
		pt += side * (0.8 * sin(phase * 0.44) + 0.45 * cos(i * 3.1))
		pt.y = Game.world.ground(pt.x, pt.z) + 0.24 + 1.22 * pow(0.5 + 0.5 * sin(phase), 2.0)
		var rot := Basis(Vector3.UP, phase * 0.6) * Basis(Vector3.RIGHT, phase)
		mm.set_instance_transform(i, Transform3D(rot, pt))

func _scrap_mesh() -> ArrayMesh:
	# Шматок кори: вигнута смужка з рваними краями, а не рівна дощечка.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for i in 7:
		var k := i / 6.0
		var w := 0.038 * sin(PI * lerpf(0.12, 0.9, k)) * (0.72 + 0.5 * absf(sin(i * 5.3)))
		var bend := 0.035 * sin(k * PI)
		var tw := Basis(Vector3.RIGHT, k * 0.9 - 0.4)
		rows.append([Vector3(k * 0.2 - 0.1, bend, 0) + tw * Vector3(0, 0.008, -w), Vector3(k * 0.2 - 0.1, bend + 0.013, 0), Vector3(k * 0.2 - 0.1, bend, 0) + tw * Vector3(0, 0.004, w * 0.8)])
	for i in 6:
		for j in 2:
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				st.set_uv(Vector2(c[0] / 6.0 * 0.3, c[1] * 0.07))
				st.add_vertex(rows[c[0]][c[1]])
	st.generate_normals()
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://assets/textures/bark_brown_02/color.jpg")
	bark.albedo_color = Color(0.5, 0.43, 0.38)
	bark.roughness = 1.0
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(bark)
	return st.commit()

func _batch(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var group := MultiMeshInstance3D.new()
	group.multimesh = MultiMesh.new()
	group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	group.multimesh.mesh = mesh
	group.multimesh.instance_count = count
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	group.top_level = true
	group.hide()
	return group

func _flyby(group: MultiMeshInstance3D, pos: Vector3, age: float, strength: float) -> void:
	group.visible = strength > 0.0
	if not group.visible: return
	group.global_transform = Transform3D(global_basis, pos)
	var mm := group.multimesh
	mm.visible_instance_count = ceili(mm.instance_count * strength)
	for i in mm.visible_instance_count:
		var t := age * (10.0 + i % 5) + i * 7.31
		var x := (1.1 + 2.6 * absf(sin(2.1*i)) + 0.45*cos(t*0.6)) * (1 if i%2 else -1)
		var at := Vector3(x, 1.3 + 0.94*sin(t*0.39+i), fposmod(t, 16.0)-5.0)
		var rot := Basis(Vector3.UP, 1.35 + 0.18*sin(t))
		if group != _streaks: rot = Basis(Vector3(sin(i * 3.7), cos(i * 1.9), sin(i * 5.1)).normalized(), t * (0.7 + 0.13 * (i % 6)) + i * 2.4).scaled(Vector3.ONE * (0.45 + 0.75 * fposmod(i * 0.618, 1.0)))
		mm.set_instance_transform(i, Transform3D(rot, at))

func _make_warning() -> void:
	_mark = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.6, 4.6)
	_mark.mesh = plane
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charge = ShaderMaterial.new()
	_charge.shader = Shader.new()
	_charge.shader.code = """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float charge;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(cloud, UV*2.4 + vec2(charge*0.36,0.0)).r;
	float fine = texture(cloud, UV*8.0 - charge*0.45).r;
	float r = length(p) + (n-0.5)*0.19 + (fine-0.5)*0.065;
	float edge = 1.0-smoothstep(0.48,0.94,r);
	float arc = abs(fract(r*3.1-charge*4.2)-0.5);
	float sparks = (1.0-smoothstep(0.01,0.09,arc))*smoothstep(0.39,0.66,fine);
	ALBEDO = vec3(0.31,0.65,1.0)*(0.65+charge*1.35);
	ALPHA = edge*(0.13+0.32*n+sparks);
}"""
	_charge.set_shader_parameter("cloud", preload("res://assets/textures/fx/noise_cloud.png"))
	_mark.material_override = _charge
	add_child(_mark)
	_mark.top_level = true
	_mark.hide()
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.48, 0.76, 1.0)
	_glow.omni_range = 7.0
	_glow.omni_attenuation = 1.1
	_glow.position.y = 1.15
	_mark.add_child(_glow)
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.4, 2.2, 3.0)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for i in 7:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var a := ray * (0.4 + 0.14 * i)
		var w := ray.cross(Vector3.UP) * 0.009
		for j in 5:
			var b := a + Vector3.UP * (0.075 + 0.013 * i) + ray * sin(i + j * 2.5) * 0.13
			for v in [a-w, a+w, b-w, b-w, a+w, b+w]: mesh.surface_add_vertex(v)
			a = b
	mesh.surface_end()
	var arcs := MeshInstance3D.new()
	arcs.mesh = mesh
	arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(arcs)
	var spark := QuadMesh.new()
	spark.size = Vector2(1, 0.17)
	spark.subdivide_depth = 5
	var thread := ShaderMaterial.new()
	thread.shader = preload("res://shaders/storm_spark.gdshader")
	spark.material = thread
	_sparks = _batch(spark, 72)
	_sparks.reparent(_mark, false)
	_sparks.top_level = false
	_sparks.show()

func _column(t: float) -> void:
	var mm := _sparks.multimesh
	for i in mm.instance_count:
		var u := fposmod(i * 0.618 + t * (1.2 + 0.16 * (i % 5)), 1.0)
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + u * 0.35)
		var pos := ray * (0.25 + 1.05 * absf(sin(i * 3.7))) * (1.0 - 0.52 * u)
		pos.y = 0.06 + 2.55 * u
		var tilt := Basis(ray.cross(Vector3.UP), 0.23 * sin(i + u * 12.0))
		mm.set_instance_transform(i, Transform3D(tilt.scaled(Vector3(1, 0.4 + sin(u * PI), 1)), pos))

func _place(t: float) -> float:
	# Метри від старту вздовж дороги: стоїть, підповзає, а тоді мчить швидше за крок.
	if t < REACH: return -BACK * (1.0 - clampf((t - HOLD) / (REACH - HOLD), 0.0, 1.0))
	return _path * (t - REACH) / (_total - REACH)

func advance(p: Player, left: float, age: float, d: float) -> void:
	var t := _total - left
	global_position = _door - direction * (_path - _place(t))
	# Спершу правий край стіни вигнутий наперед, щоб її було видно краєм ока.
	_walls.rotation.y = lerpf(skew, 0.1, smoothstep(HOLD, 14.0, t))
	if t >= HOLD and not _moved:
		_moved = true
		Sfx.at("thunder_far", p.global_position - direction * 24.0 + Vector3.UP * 5.0, 5.0, 0.6, 300.0)
		p.shake(0.35)
	gap = (p.global_position - global_position).dot(direction)
	_road(p, age, d)
	var near := 1.0 - smoothstep(0.0, 64.0, gap)
	var close := 1.0 - smoothstep(0.0, 15.0, gap)
	var sheltered: bool = Game.main.in_pump(p.global_position) or Game.main.in_cellar(p.global_position)
	var home: bool = sheltered or p.global_position.distance_to(_door) < 3.0 and Game.main.moments[5]._turn > 0.0
	var surge := 0.0 if sheltered else 1.0 - smoothstep(0.0, 8.0, left)
	_guide(p.global_position, age)
	_flyby(_twigs, p.global_position, age, surge)
	if surge > 0.0:
		_rumble -= d
		if _rumble <= 0.0:
			_rumble = lerpf(1.3, 0.35, surge)
			p.shake(0.09 + surge * 0.32)
			Sfx.at("far_branch", p.global_position + side * sin(age * 4.0) * 3.0 + Vector3.UP * 2.0, -9.0 + 10.0 * surge, 0.94 - 0.35 * surge)
	if sheltered: close = 0.0
	Game.env.storm_edge = close
	_flyby(_streaks, p.global_position, age, close)
	_flyby(_litter, p.global_position, age, close)
	_dust.set_shader_parameter("age", age)
	if _sound:
		_sound.volume_db = -14.0 if sheltered else lerpf(-25.0, 2.0, maxf(near, surge)) + 2.0 * close
		_sound.pitch_scale = lerpf(1.12, 0.68, near) - 0.19 * surge
	_flash -= d
	if _flash <= 0.0:
		_flash = randf_range(2.8, 4.8)
		Game.env.lightning(false)
		Game.env._show_bolt(p.global_position - direction * (gap - 1.0) + side * randf_range(-16, 16), false)
	Game.env.fade(0.0 if sheltered else 0.57 * (1.0 - smoothstep(-2.0, 2.0, gap)), Color("210b05"))
	if gap > 0.0:
		_pulse = 0.0
		if not home: _scraps(p, d)
		return
	p.add_radiation(8.0 * d)
	_pulse -= d
	if _pulse <= 0.0:
		_pulse += 0.25
		p.velocity += (direction * 2.5 + side * randf_range(-1.7, 1.7)) * (0.25 if home else 1.0)
		# Хто вже крутить ключ або вскочив усередину, той добіг: там буря рве, але не вбиває.
		var hit := minf(1.5, p.health - 8.0) if home else 6.0
		if hit > 0.0: p.damage(hit, global_position, "storm")
		p.shake(0.65)

func _scraps(p: Player, d: float) -> void:
	# Крайка бурі б'є уламками: боляче, але це ще попередження.
	if gap > EDGE or Game.main.in_pump(p.global_position):
		_debris = 0.6
		return
	_debris -= d
	if _debris > 0.0: return
	_debris = 1.1
	p.damage(4.0, p.global_position - direction * 4.0, "storm")
	p.shake(0.35)
	Sfx.at("whiz", p.global_position - direction * 2.0 + Vector3.UP * 1.6, 2.0, 0.7)
	Fx.puff(p.global_position + Vector3.UP * 1.2 + direction, Color(0.5, 0.3, 0.18), 0.8)
	if _hint <= 0.0 and _warning <= 0.0: _tell("Буря за спиною! Біжи до погреба!", 2.4)

func _tell(text: String, secs: float) -> void:
	if Game.hud._obj_text.begins_with("Під сосною"): return     # два накази водночас збивають з пантелику
	_hint = secs
	Game.hud._obj_label.text = Game.hud._two_lines(text)
	Game.hud._obj_label.visible_ratio = 1.0
	Game.hud._obj.reset_size()
	Game.hud._obj_t = maxf(Game.hud._obj_t, 5.0)

func _road(p: Player, age: float, d: float) -> void:
	var pos := p.global_position
	if _hint > 0.0:
		_hint -= d
		if _hint <= 0.0:
			Game.hud._obj_label.text = Game.hud._two_lines(Game.hud._obj_text)
			Game.hud._obj_label.visible_ratio = 1.0
			Game.hud._obj.reset_size()
	if p.stamina < 0.025: _tired = true
	if _tired:
		if p.velocity.length() > 1.9: p.stamina = maxf(0.0, p.stamina - d * 0.14)
		if p.stamina >= 0.115: _tired = false
	if _warning > 0.0:
		var before := _warning
		_warning -= d
		_column(1.0 - _warning)
		_charge.set_shader_parameter("charge", 1.0 - _warning)
		_glow.light_energy = 4.0 + 7.0 * (1.0 - _warning)
		_mark.get_child(1).scale.y = 0.72 + 0.28 * sin(_warning * 67.0)
		if int(before * 9) != int(_warning * 9):
			Sfx.at("geiger_tick", _ground, 3.0, 1.55 - _warning * 0.5)
			_mark.rotation.y += 1.7
		if p.vm: p.vm.set_device(sin(_warning * 48.0), 1.0)
		if _warning <= 0.0:
			_mark.hide()
			if p.vm: p.vm.set_device(0, 0)
			Game.env.lightning(true)
			Game.env._show_bolt(_ground, true)
			Fx._light(_ground + Vector3.UP * 0.55, Color(0.65, 0.83, 1.0), 6.0, 18.0, 0.24)
			Fx.impact(_ground, Vector3.UP, "mud")
			p.shake(0.48)
			if _strike > 1 and pos.distance_to(_ground) < 1.35:
				p.stamina *= 0.4
				p.damage(10.0, _ground, "lightning")
	elif _strike < 3 and age >= maxf(6.6, _next_strike) and pos.x >= [-16.0, 35.0, 47.0][_strike] and not p.crouching:
		_next_strike = age + 3.0
		_warning = 1.0
		_ground = pos + p.velocity.slide(Vector3.UP).limit_length(5.3) * 0.35 + side * (2.3 if _strike == 0 else 0.0)     # хто не спинився, той уже вибіг
		_ground.y = Game.world.ground(_ground.x, _ground.z) + 0.08
		_mark.global_position = _ground
		_column(0.0)
		_charge.set_shader_parameter("charge", 0.0)
		_glow.light_energy = 4.0
		_mark.show()
		_strike += 1
		Sfx.at("device_tick", _ground, 5.0, 1.45)
		_tell("Зараз ударить сюди — біжи далі!", 1.0)
	if _wind > 0.0:
		_wind -= d
		var crosswind := side * (1 if _gust == 1 else -1)
		_leaves.global_position += crosswind * 11.0 * d
		_leaves.rotate_z(d * 2.0)
		if _wind < 0.52:
			p.velocity += (crosswind * 29.0 - p.velocity.slide(Vector3.UP) * 4.0) * d * (0.2 if p.crouching else 1.0)
		if _wind <= 0.0: _leaves.hide()
	elif _gust < 2 and pos.x >= [-5.0, 21.0][_gust]:
		_wind = 1.25
		_gust += 1
		_leaves.global_position = pos + direction * 5 + side * (-8 if _gust == 1 else 8)
		_leaves.show()
		Sfx.at("whiz", _leaves.global_position, 5.0, 0.5)
		Sfx.at("far_branch", _leaves.global_position, 4.0, 0.68)

