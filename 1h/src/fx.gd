extends Node3D
# Ефекти: усе створене наперед, у бою лише перезапуск із пулів
var _p := {}      # назва -> масив CPUParticles3D
var _pi := {}
var _holes := {}  # тип -> {mm, i, n}
var _tr := []     # трасери
var _tri := 0
var _fl := []     # спалахи
var _fli := 0
var _cas := []    # гільзи
var _casi := 0
var _warm := false
var _tex := {}

const DUSTC := {"concrete": Color(0.62,0.61,0.58), "brick": Color(0.55,0.36,0.28), "wood": Color(0.5,0.42,0.32), "mud": Color(0.2,0.16,0.12),
	"grass": Color(0.23,0.21,0.14), "tile": Color(0.75,0.76,0.74), "metal": Color(0.4,0.38,0.36), "water": Color(0.55,0.6,0.62), "glass": Color(0.8,0.85,0.86)}

func build():
	_mk_textures()
	var puff := _pmat("puff", false)
	var soft := QuadMesh.new(); soft.size = Vector2(1,1); soft.material = puff
	_pool("dust", 10, func(): return _part(soft, 9, 1.1, 1.0, 2.6, 0.25, 26.0, Vector3(0,-0.4,0), 0.10, 0.26, [Color(1,1,1,0.0), Color(1,1,1,0.55), Color(1,1,1,0)], true))
	_pool("smoke", 8, func(): return _part(soft, 7, 1.5, 0.6, 2.2, 0.5, 9.0, Vector3(0,0.35,0), 0.12, 0.3, [Color(1,1,1,0.0), Color(1,1,1,0.11), Color(1,1,1,0)], true))
	_pool("mist", 5, func(): return _part(soft, 8, 0.5, 0.6, 2.4, 0.4, 35.0, Vector3(0,-2,0), 0.08, 0.2, [Color(1,1,1,0.8), Color(1,1,1,0.5), Color(1,1,1,0)], true))
	var chip := BoxMesh.new(); chip.size = Vector3(1,0.5,0.7)
	var cm := StandardMaterial3D.new(); cm.vertex_color_use_as_albedo = true; cm.roughness = 0.95; chip.material = cm
	_pool("chips", 10, func(): return _part(chip, 12, 0.9, 1.6, 5.0, 0.2, 48.0, Vector3(0,-9.8,0), 0.008, 0.028, [Color.WHITE, Color.WHITE, Color.WHITE], false))
	var spl := BoxMesh.new(); spl.size = Vector3(0.22,1.6,0.16); spl.material = cm
	_pool("splint", 5, func(): return _part(spl, 12, 0.9, 1.5, 4.5, 0.2, 48.0, Vector3(0,-9.8,0), 0.015, 0.05, [Color.WHITE, Color.WHITE, Color.WHITE], false))
	var drop := SphereMesh.new(); drop.radius = 0.5; drop.height = 1.6; drop.radial_segments = 6; drop.rings = 3
	var dm := StandardMaterial3D.new(); dm.vertex_color_use_as_albedo = true; dm.roughness = 0.12; dm.metallic_specular = 0.7; drop.material = dm
	_pool("drops", 8, func(): return _part(drop, 18, 0.8, 1.8, 5.2, 0.2, 32.0, Vector3(0,-9.8,0), 0.008, 0.03, [Color.WHITE, Color.WHITE, Color.WHITE], false, true))
	var sq := QuadMesh.new(); sq.size = Vector2(0.012,0.22)
	var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.vertex_color_use_as_albedo = true; sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_color = Color(3.0,1.9,0.8); sm.disable_fog = true; sq.material = sm
	_pool("sparks", 7, func(): return _part(sq, 16, 0.38, 3.0, 11.0, 0.15, 50.0, Vector3(0,-9.8,0), 0.4, 1.0, [Color(1,1,0.9,1), Color(1,0.7,0.3,1), Color(1,0.3,0.05,0)], false, true))
	# скалки «завмерті»
	var sh := PrismMesh.new(); sh.size = Vector3(1,1.5,0.12)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.78,0.9,0.95,0.62); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05; gm.metallic_specular = 1.0; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; gm.emission_enabled = true; gm.emission = Color(0.35,0.48,0.55); gm.emission_energy_multiplier = 0.35
	sh.material = gm
	_pool("shards", 6, func(): return _part(sh, 60, 1.7, 0.4, 3.6, 0.1, 180.0, Vector3(0,-7.5,0), 0.012, 0.06, [Color.WHITE, Color.WHITE, Color.WHITE], false))
	for k in ["concrete","metal","wood","mud","glass","blood"]: _mk_holes(k)
	_mk_tracers(); _mk_flashes(); _mk_casings()

func enter(_m, _j):
	for h in _holes.values(): h.mm.visible_instance_count = 0; h.i = 0; h.n = 0
	for c in _cas: c.n.visible = false; c.on = false
	if not _warm: _warm = true; _prewarm()

func _prewarm():
	# один тихий запуск під землею перед камерою, щоб шейдери зібралися до бою
	await get_tree().process_frame
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var f := -c.global_basis.z
	var p := c.global_position + f*7.0; p.y = G.h(p.x,p.z) - 2.5
	for k in _p: _emit(k, p, Vector3.UP)
	for k in _holes: _hole(k, p, Vector3.UP, 0.1)
	tracer(p, p+f*2.0); muzzle(p, f); casing(p, Vector3.ZERO, "shell"); casing(p, Vector3.ZERO, "rifle"); casing(p, Vector3.ZERO, "pistol")
	await get_tree().create_timer(0.4).timeout
	for h in _holes.values(): h.mm.visible_instance_count = 0; h.i = 0; h.n = 0

# ---------- текстури ----------
func _mk_textures():
	var n := FastNoiseLite.new(); n.seed = 3; n.frequency = 0.045; n.fractal_octaves = 3
	var S := 96
	var im := {}
	for k in ["puff","hole_concrete","hole_metal","hole_wood","hole_mud","hole_glass","hole_blood","flash"]: im[k] = Image.create(S,S,true,Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var u := (x+0.5)/S*2.0-1.0; var v := (y+0.5)/S*2.0-1.0
			var r := sqrt(u*u+v*v); var a := atan2(v,u)
			var q := n.get_noise_2d(x,y)
			var q2 := n.get_noise_2d(x*3.1+90,y*3.1)
			im["puff"].set_pixel(x,y,Color(1,1,1,clampf((1.0-r)*1.5+q*0.9-0.15,0,1)*clampf((1.0-r)*2.4,0,1)*0.9))
			var ang := n.get_noise_2d(cos(a)*38.0+200.0, sin(a)*38.0)
			var rr := r + ang*0.32 + q2*0.12
			# бетон: темна дірка, світлий скол, пилюка
			var c := Color(0.05,0.05,0.05,1)
			if rr > 0.16: c = Color(0.62,0.6,0.56,0.95).darkened(clampf(-q2*0.9,0,0.5))
			if rr > 0.42: c = Color(0.35,0.34,0.32, clampf((0.72-rr)*2.0,0,0.5))
			im["hole_concrete"].set_pixel(x,y,c)
			c = Color(0.01,0.01,0.01,1)
			if r > 0.2: c = Color(0.62,0.6,0.57,1)
			if r > 0.29+ang*0.06: c = Color(0.16,0.13,0.11, clampf((0.6-r)*2.2,0,0.8))
			im["hole_metal"].set_pixel(x,y,c)
			var wr := sqrt(u*u*3.4+v*v*0.75) + ang*0.25
			c = Color(0.03,0.02,0.015,1)
			if wr > 0.2: c = Color(0.72,0.55,0.36,0.95).darkened(absf(sin(u*40.0+q*5.0))*0.35)
			if wr > 0.42: c = Color(0.3,0.22,0.15, clampf((0.62-wr)*2.0,0,0.6))
			im["hole_wood"].set_pixel(x,y,c)
			im["hole_mud"].set_pixel(x,y,Color(0.05,0.04,0.03, clampf((0.62-rr)*2.4,0,0.85)))
			var cr := absf(fmod(a*7.0/PI+q*0.8+20.0,1.0)-0.5)
			c = Color(0.85,0.92,0.95, clampf((0.95-r),0,1)*(0.9 if cr > 0.44 else 0.12))
			if r < 0.09: c = Color(0.02,0.02,0.02,1)
			im["hole_glass"].set_pixel(x,y,c)
			im["hole_blood"].set_pixel(x,y,Color(0.16,0.012,0.01, clampf((0.55-r-ang*0.75-q2*0.3)*5.0,0,0.93)))
			var ray := pow(absf(cos(a*3.0+0.4)),7.0)*0.55 + pow(absf(sin(a*5.0)),16.0)*0.25
			var fl := clampf(1.0-r*2.5,0,1)*1.6 + ray*clampf(1.0-r*1.1,0,1) + clampf(0.6-r+q*0.6,0,1)*0.5
			fl *= clampf((1.0-r)*3.0,0,1)
			im["flash"].set_pixel(x,y,Color(1.0,clampf(0.55+fl*0.5,0,1),clampf(0.18+fl*0.55,0,1),clampf(fl,0,1)))
	for k in im: im[k].generate_mipmaps(); _tex[k] = ImageTexture.create_from_image(im[k])

func tex(k: String): return _tex.get(k)

func _pmat(t: String, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = _tex[t]
	m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.roughness = 1.0; m.metallic_specular = 0.0; m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _part(mesh: Mesh, amount: int, life: float, v0: float, v1: float, rad: float, spread: float, grav: Vector3, s0: float, s1: float, cols: Array, grow: bool, align := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh; p.amount = amount; p.lifetime = life; p.one_shot = true; p.explosiveness = 0.96; p.emitting = false
	p.local_coords = false; p.direction = Vector3(0,1,0); p.spread = spread; p.gravity = grav
	p.initial_velocity_min = v0; p.initial_velocity_max = v1
	p.scale_amount_min = s0; p.scale_amount_max = s1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.03 if rad < 0.45 else 0.06
	p.angle_min = -180; p.angle_max = 180; p.randomness = 0.3; p.lifetime_randomness = 0.35
	if grow:
		var cu := Curve.new(); cu.max_value = 6.0; cu.add_point(Vector2(0,1.0)); cu.add_point(Vector2(0.25,2.6)); cu.add_point(Vector2(1,4.6)); p.scale_amount_curve = cu
		p.damping_min = 2.2; p.damping_max = 3.6
	else:
		var cu2 := Curve.new(); cu2.add_point(Vector2(0,1)); cu2.add_point(Vector2(0.75,1)); cu2.add_point(Vector2(1,0)); p.scale_amount_curve = cu2
		if not align:
			p.particle_flag_rotate_y = false; p.angular_velocity_min = -400; p.angular_velocity_max = 400
	if align: p.particle_flag_align_y = true; p.angle_min = 0; p.angle_max = 0
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0,0.12 if grow else 0.5,1]); g.colors = PackedColorArray(cols); p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4,-4,-4), Vector3(8,8,8))
	return p

func _pool(k: String, n: int, f: Callable):
	_p[k] = []; _pi[k] = 0
	for i in n:
		var p = f.call(); add_child(p); _p[k].append(p)
		if k in ["smoke","dust","mist"]: p.layers = 2    # ліхтар гравця не засліплює дим

func _emit(k: String, pos: Vector3, dir: Vector3, col := Color.WHITE, sc := 1.0) -> CPUParticles3D:
	var a: Array = _p[k]; var p: CPUParticles3D = a[_pi[k]]; _pi[k] = (_pi[k]+1) % a.size()
	p.global_transform = Transform3D(_basis_y(dir), pos)
	if k in ["smoke","dust","mist"] and G.player and G.moment == 4: col = Color(col.r*1.9, col.g*1.85, col.b*1.75, col.a*0.7)
	p.color = col
	p.restart(); p.emitting = true
	return p

func _basis_y(n: Vector3) -> Basis:
	n = n.normalized() if n.length() > 0.01 else Vector3.UP
	var x := n.cross(Vector3.FORWARD if absf(n.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, n, x.cross(n))

# ---------- діри ----------
func _mk_holes(k: String):
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := PlaneMesh.new(); q.size = Vector2.ONE
	var m := StandardMaterial3D.new(); m.albedo_texture = _tex["hole_"+k]; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.95 if k != "blood" else 0.25; m.render_priority = 1
	q.material = m; mm.mesh = q; mm.instance_count = 48; mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-90,-10,-110), Vector3(180,40,220))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	_holes[k] = {"mm": mm, "i": 0, "n": 0}

func _hole(k: String, pos: Vector3, nor: Vector3, size: float):
	var h = _holes.get(k, _holes["concrete"])
	var b := _basis_y(nor).rotated(nor.normalized(), randf()*TAU if k != "wood" else 0.0)
	h.mm.set_instance_transform(h.i, Transform3D(b.scaled_local(Vector3(size,1,size)), pos + nor*(0.006+h.i*0.0002)))
	h.i = (h.i+1) % 48; h.n = mini(h.n+1, 48); h.mm.visible_instance_count = h.n

# ---------- трасери, спалахи, гільзи ----------
func _mk_tracers():
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(1.0,0.74,0.42,0.6)
	var b := BoxMesh.new(); b.size = Vector3(0.014,0.014,1.0); b.material = m
	for i in 20:
		var n := MeshInstance3D.new(); n.mesh = b; n.visible = false; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		_tr.append({"n": n, "a": Vector3.ZERO, "d": Vector3.FORWARD, "l": 0.0, "t": -1.0})

func _mk_flashes():
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = _tex["flash"]; m.albedo_color = Color(2.2,1.9,1.5)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true
	var q := QuadMesh.new(); q.size = Vector2(0.55,0.55); q.material = m
	for i in 6:
		var n := MeshInstance3D.new(); n.mesh = q; n.visible = false; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		_fl.append({"n": n, "t": -1.0})
	for i in 2:
		var l := OmniLight3D.new(); l.light_color = Color(1,0.72,0.42); l.omni_range = 11.0; l.light_energy = 0.0; l.visible = false; add_child(l)
		_fl[i]["l"] = l

var _li := 0
func muzzle(pos: Vector3, dir: Vector3, size := 1.0):
	var f = _fl[_fli]; _fli = (_fli+1) % _fl.size()
	f.n.global_position = pos + dir*0.08; f.n.scale = Vector3.ONE*size*randf_range(0.8,1.25); f.n.visible = true; f.t = 0.045
	light(pos + dir*0.3, 3.2*size)
	_emit("smoke", pos + dir*0.15, dir, Color(0.62,0.62,0.6))

func light(pos: Vector3, e: float):
	var l: OmniLight3D = _fl[_li].l; _li = 1-_li
	l.global_position = pos; l.light_energy = e; l.visible = true

func smoke(pos: Vector3, dir: Vector3, c := Color(0.66,0.66,0.64)): _emit("smoke", pos, dir, c)

func tracer(a: Vector3, b: Vector3):
	var L := a.distance_to(b)
	if L < 3.0: return
	var t = _tr[_tri]; _tri = (_tri+1) % _tr.size()
	t.a = a; t.d = (b-a)/L; t.l = L; t.t = 0.0
	_tr_set(t); t.n.visible = true

func _tr_set(t):
	var s: float = minf(t.t, t.l); var e: float = minf(t.t + 5.0, t.l)
	if e - s < 0.05: t.n.visible = false; t.t = -1.0; return
	var mid: Vector3 = t.a + t.d*(s+e)*0.5
	var up := Vector3.UP if absf(t.d.y) < 0.95 else Vector3.RIGHT
	t.n.global_transform = Transform3D(Basis.looking_at(t.d, up).scaled_local(Vector3(1,1,e-s)), mid)

func _mk_casings():
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.5,0.06,0.04); red.roughness = 0.45
	var br := StandardMaterial3D.new(); br.albedo_color = Color(0.78,0.58,0.26); br.metallic = 0.9; br.roughness = 0.32
	for i in 18:
		var root := Node3D.new(); add_child(root); root.visible = false
		var k: String = ["shell","rifle","pistol"][i % 3]
		var r: float = {"shell":0.0103,"rifle":0.006,"pistol":0.005}[k]; var L: float = {"shell":0.062,"rifle":0.052,"pistol":0.022}[k]
		_cyl(root, r, L, red if k == "shell" else br, 0.0)
		if k == "shell": _cyl(root, r*1.07, 0.014, br, -L*0.5+0.006)
		_cas.append({"n": root, "k": k, "v": Vector3.ZERO, "w": Vector3.ZERO, "on": false, "t": 0.0, "fy": 0.0, "b": 0})

func _cyl(p: Node3D, r: float, h: float, m: Material, z: float):
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 10; c.rings = 1; c.material = m
	var n := MeshInstance3D.new(); n.mesh = c; n.rotation.x = PI/2; n.position.z = -z; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(n)

func casing(pos: Vector3, vel: Vector3, kind := "rifle", rot := Basis()):
	for j in _cas.size():
		_casi = (_casi+1) % _cas.size()
		if _cas[_casi].k == kind: break
	var c = _cas[_casi]
	c.n.global_transform = Transform3D(rot, pos); c.v = vel; c.w = Vector3(randf_range(-9,9),randf_range(-12,12),randf_range(-9,9)); c.on = true; c.t = 0.0; c.b = 0
	c.n.visible = true
	var q := PhysicsRayQueryParameters3D.create(pos, pos + vel*0.45 + Vector3.DOWN*3.0, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	c.fy = h.position.y if h else G.h(pos.x,pos.z)

func _process(d):
	for t in _tr:
		if t.t >= 0.0: t.t += d*230.0; _tr_set(t)
	for i in _fl.size():
		var f = _fl[i]
		if f.t > 0.0:
			f.t -= d
			if f.t <= 0.0: f.n.visible = false
		if f.has("l") and f.l.visible:
			f.l.light_energy = move_toward(f.l.light_energy, 0.0, d*48.0)
			if f.l.light_energy <= 0.02: f.l.visible = false
	for c in _cas:
		if not c.on: continue
		c.t += d
		c.v.y -= 9.8*d
		c.n.global_position += c.v*d
		var w: Vector3 = c.w
		if w.length() > 0.1: c.n.global_basis = Basis(w.normalized(), w.length()*d)*c.n.global_basis
		if c.n.global_position.y < c.fy + 0.011 and c.v.y < 0.0:
			c.n.global_position.y = c.fy + 0.011
			if c.b == 0 and G.sfx: G.sfx.play("casing", c.n.global_position, -8.0, 0.75 if c.k == "shell" else randf_range(0.95,1.1))
			c.b += 1
			if c.b > 3: c.on = false; continue
			c.v = Vector3(c.v.x*0.5, -c.v.y*0.32, c.v.z*0.5); c.w *= 0.5

# ---------- відкрите API ----------
func impact(pos: Vector3, nor: Vector3, surf := "concrete"):
	if nor.length() < 0.1: nor = Vector3.UP
	var dir := (nor + Vector3.UP*0.25).normalized()
	var c: Color = DUSTC.get(surf, DUSTC["concrete"])
	var s := "imp_concrete"
	match surf:
		"metal":
			_emit("sparks", pos + nor*0.02, nor); _emit("dust", pos, dir, c*Color(1,1,1,0.5)); _hole("metal", pos, nor, 0.055); s = "imp_metal"
			light(pos + nor*0.15, 0.7)
		"wood":
			_emit("splint", pos + nor*0.02, nor, Color(0.62,0.47,0.3)); _emit("dust", pos, dir, c); _hole("wood", pos, nor, 0.13); s = "imp_wood"
		"mud", "grass", "dirt":
			_emit("drops", pos + nor*0.02, dir, Color(0.13,0.1,0.07)); _emit("chips", pos, dir, Color(0.16,0.12,0.08)); _emit("dust", pos, dir, c)
			_hole("mud", pos, nor, 0.2); s = "imp_mud"
		"water":
			_emit("drops", pos + nor*0.02, Vector3.UP, Color(0.6,0.66,0.68)); _emit("mist", pos, Vector3.UP, Color(0.7,0.75,0.78,0.6)); s = "imp_mud"
		"glass":
			_emit("chips", pos, nor, Color(0.75,0.85,0.88)); _hole("glass", pos, nor, 0.3); s = "glass1"
		"flesh":
			blood(pos, -nor); return
		_:
			_emit("dust", pos, dir, c); _emit("chips", pos + nor*0.02, nor, c.darkened(0.25)); _hole("concrete", pos, nor, randf_range(0.11,0.17))
			if randf() < 0.35: _emit("sparks", pos, nor)
	if G.sfx:
		G.sfx.play(s, pos, 0.0, randf_range(0.9,1.1))
		if surf in ["metal","concrete","brick"] and randf() < 0.3: G.sfx.play("ric1" if randf() < 0.5 else "ric2", pos, -6.0, randf_range(0.9,1.15))

func hole(pos: Vector3, nor: Vector3, surf := "concrete"):
	var k: String = {"metal":"metal","wood":"wood","mud":"mud","grass":"mud","glass":"glass"}.get(surf, "concrete")
	if surf != "water": _hole(k, pos, nor, {"metal":0.04,"wood":0.08,"mud":0.13,"glass":0.2}.get(k, 0.09))

func blood(pos: Vector3, dir: Vector3):
	_emit("mist", pos, dir, Color(0.26,0.02,0.015)); _emit("drops", pos, (dir + Vector3.UP*0.4).normalized(), Color(0.2,0.01,0.01))
	var q := PhysicsRayQueryParameters3D.create(pos, pos + (dir + Vector3.DOWN*0.7).normalized()*3.0, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h: _hole("blood", h.position, h.normal, randf_range(0.35,0.7))
	if G.sfx: G.sfx.play("imp_flesh", pos, 0.0, randf_range(0.9,1.1))

func shatter(pos: Vector3, size := 0.5, n := 40):
	for i in (1 if size < 0.35 else 2):
		var a: Array = _p["shards"]; var p: CPUParticles3D = a[_pi["shards"]]
		p.emission_sphere_radius = maxf(size*0.5, 0.03)
		p.amount = clampi(n, 12, 60) if p.amount != clampi(n, 12, 60) else p.amount
		var k := clampf(size*1.6, 0.45, 1.6)
		p.scale_amount_min = 0.012*k; p.scale_amount_max = 0.07*k
		_emit("shards", pos + Vector3.UP*size*0.35*i, Vector3.UP)
	_emit("dust", pos, Vector3.UP, Color(0.8,0.86,0.88,0.7))
	if G.sfx: G.sfx.play("trap_shatter", pos, 0.0, 1.0 if size > 0.35 else 1.35)

func dust(pos: Vector3, c := Color(0.5,0.48,0.44)):
	_emit("dust", pos, Vector3.UP, c)

func splash(pos: Vector3):
	_emit("drops", pos, Vector3.UP, Color(0.35,0.36,0.34))
