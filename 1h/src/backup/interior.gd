extends Node3D
# Амбулаторія (М4) і сховище (М5): геометрія кодом, злита за матеріалами
signal key_taken
signal shelter_shut
signal shelter_opened

const H := 3.2
const FL := 0.08
const CX0 := -50.0; const CX1 := -26.0; const CZ0 := -60.0; const CZ1 := -42.0
const DOOR_T := 2.3

class Use extends StaticBody3D:
	var fn: Callable
	func use(_a = null): if fn.is_valid(): fn.call()

var beast_points: Array[Vector3] = [
	Vector3(-29, 0.1, -50), Vector3(-36, 0.1, -50), Vector3(-43, 0.1, -50), Vector3(-48.6, 0.1, -50),
	Vector3(-29, 0.1, -55.3), Vector3(-35, 0.1, -55), Vector3(-39.6, 0.1, -53), Vector3(-44, 0.1, -54.5),
	Vector3(-36.5, 0.1, -45.6), Vector3(-44.5, 0.1, -46)]
var vents: Array[Vector3] = [Vector3(-36.6, 2.9, -55.4), Vector3(-41, 0.5, -54), Vector3(-41, 0.5, -44.4), Vector3(-32, 0.5, -44.4)]
var hide_points: Array[Vector3] = [Vector3(-31, 0.1, -59), Vector3(-40, 0.1, -59), Vector3(-33, 0.1, -43), Vector3(-49, 0.1, -43)]
var door_shelter: Node3D
var door_closed := true
var has_key := false
var clinic: Node3D
var shelter: Node3D
var key_node: Node3D
var radio_node: Node3D

var _b := {}            # злиті сітки: ключ -> масиви
var _m := {}            # матеріали
var _root: Node3D
var _bodies := {}
var _nz := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _holes: Array = [Vector3(-36.6, 0, -55.4), Vector3(-39.6, 0, -50.2)]
var _hole_r := [1.15, 0.75]
var _door_piv: Node3D
var _door_col: CollisionShape3D
var _door_ang := 0.0
var _door_to := 0.0
var _door_from := 0.0
var _door_k := 1.0
var _wheel: Node3D
var _lamp_piv: Node3D
var _lamp_light: OmniLight3D
var _lamp_mat: StandardMaterial3D
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _dust: GPUParticles3D
var _dust_ring: GPUParticles3D
var _flick: Light3D
var _flick_mat: StandardMaterial3D
var _flick_t := 0.0
var _flick_on := true
var _drip_t := 1.0
var _creak_t := 6.0
var _quake_t := 3.0
var _shut_t := -1.0
var _after_key := -1.0
var _buzz
var _hints := {}
var _indoor := 0.0
var _clinic_lights := []
var _shelter_lights := []

func build():
	_rng.seed = 4242
	_nz.seed = 5; _nz.frequency = 0.35
	_mats()
	clinic = Node3D.new(); clinic.name = "Clinic"; add_child(clinic)
	shelter = Node3D.new(); shelter.name = "Shelter"; add_child(shelter)
	_root = clinic
	_clinic_shell()
	_clinic_props()
	_flush(70.0)
	_clinic_live()
	await get_tree().process_frame
	_root = shelter
	_shelter_shell()
	_shelter_props()
	_flush(0.0)
	_shelter_live()
	_set_door(true, true)   # під час запікання навмеша двері відчинені; enter() виставить як слід

# ---------- матеріали ----------
func _mat_from(n: String, tint: Color, wet := 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = G.mat(n, 1.0, tint, wet).duplicate()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = false
	m.metallic = 0.0; m.metallic_texture = null
	return m

func _mats():
	_m["ext"] = [_mat_from("painted_plaster_wall", Color(0.72, 0.68, 0.56)), 0.4]
	_m["brick"] = [_mat_from("brick_4", Color(0.58, 0.55, 0.53)), 0.9]
	_m["plinth"] = [_mat_from("dirty_concrete", Color(0.78, 0.78, 0.74)), 0.5]
	_m["lo"] = [_mat_from("painted_plaster_wall", Color(0.47, 0.66, 0.60), 0.5), 0.45]
	_m["hi"] = [_mat_from("cracked_concrete_wall", Color(0.80, 0.82, 0.76)), 0.32]
	_m["peel"] = [_mat_from("cracked_concrete_wall", Color(0.62, 0.60, 0.54)), 0.55]
	var wt := StandardMaterial3D.new(); wt.albedo_texture = _tiles(); wt.vertex_color_use_as_albedo = true; wt.roughness = 0.28; wt.metallic_specular = 0.6
	_m["wtile"] = [wt, 1.6667]
	_m["floor"] = [_mat_from("floor_tiles_06", Color(0.80, 0.80, 0.76), 0.35), 0.83]
	_m["puddle"] = [_mat_from("floor_tiles_06", Color(0.33, 0.35, 0.34)), 0.83]
	var pm: StandardMaterial3D = _m["puddle"][0]
	pm.roughness_texture = null; pm.roughness = 0.04; pm.normal_enabled = false; pm.metallic_specular = 0.9; pm.ao_enabled = false
	_m["ceil"] = [_mat_from("cracked_concrete_wall", Color(0.70, 0.72, 0.68)), 0.28]
	_m["conc"] = [_mat_from("dirty_concrete", Color(0.92, 0.92, 0.88)), 0.45]
	_m["concw"] = [_mat_from("concrete_wall_008", Color(0.86, 0.88, 0.86)), 0.33]
	_m["cfloor"] = [_mat_from("concrete_floor_worn_001", Color(1.0, 0.96, 0.88), 0.25), 0.45]
	_m["rust"] = [_mat_from("corrugated_iron", Color(0.56, 0.44, 0.36)), 0.8]
	_m["gmetal"] = [_mat_from("green_metal_rust", Color(0.95, 0.90, 0.84)), 0.8]
	_m["turf"] = [_mat_from("forest_leaves_02", Color(0.62, 0.66, 0.46)), 0.5]
	var grunge := _grunge(Vector2(6, 6), 0.78)
	var f := StandardMaterial3D.new()
	f.albedo_texture = grunge; f.vertex_color_use_as_albedo = true; f.vertex_color_is_srgb = true
	f.roughness = 0.62; f.metallic_specular = 0.4
	_m["flat"] = [f, 0.7]
	var w := StandardMaterial3D.new()
	w.albedo_texture = _grunge(Vector2(26, 2), 0.62); w.vertex_color_use_as_albedo = true; w.vertex_color_is_srgb = true
	w.roughness = 0.9; w.metallic_specular = 0.25
	_m["wood"] = [w, 0.8]
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.55, 0.66, 0.62, 0.22); g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.08; g.metallic_specular = 0.9; g.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m["glass"] = [g, 1.0]
	var cl := StandardMaterial3D.new()
	cl.albedo_texture = grunge; cl.vertex_color_use_as_albedo = true; cl.vertex_color_is_srgb = true; cl.roughness = 1.0; cl.metallic_specular = 0.1
	cl.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m["cloth"] = [cl, 0.9]

func _tiles() -> ImageTexture:
	var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var tx := x % 32; var ty := y % 32
			var v := 0.62+0.10*sin((x/32)*3.7+(y/32)*5.1)
			var c := Color(v*0.93, v, v*0.95)
			if tx < 1 or ty < 1: c = Color(0.16, 0.15, 0.12)
			elif tx < 2 or ty < 2: c = c*0.8
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _grunge(fr: Vector2, lo: float) -> ImageTexture:
	var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new(); n.seed = 3; n.frequency = 0.04; n.fractal_octaves = 5
	for y in 128:
		for x in 128:
			# безшовно: змішування країв
			var a := n.get_noise_2d(x*fr.x*0.4, y*fr.y*0.4)
			var b := n.get_noise_2d((x-128)*fr.x*0.4, y*fr.y*0.4)
			var v := clampf(0.5+lerpf(a, b, x/128.0)*0.9, 0.0, 1.0)
			v = lerpf(lo, 1.0, v)
			im.set_pixel(x, y, Color(v, v*0.985, v*0.955))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

# ---------- пакувальник ----------
func _buf(k: String) -> Dictionary:
	if not _b.has(k):
		_b[k] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	return _b[k]

func _uvw(p: Vector3, n: Vector3, s: float) -> Vector2:
	var a := n.abs()
	if a.y > 0.65: return Vector2(p.x, p.z)*s
	if a.x > a.z: return Vector2(-p.z*signf(n.x), -p.y)*s
	return Vector2(p.x*signf(n.z), -p.y)*s

func _quad(k: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ca := Color.WHITE, cc = null, uv = null):
	# a,b низ; c,d верх (a-b-c-d по колу)
	var q := _buf(k)
	var s: float = _m[k][1]
	var i0: int = q.v.size()
	var top: Color = ca if cc == null else cc
	q.v.append_array([a, b, c, d]); q.n.append_array([n, n, n, n])
	if uv == null: q.u.append_array([_uvw(a, n, s), _uvw(b, n, s), _uvw(c, n, s), _uvw(d, n, s)])
	else: q.u.append_array(uv)
	q.c.append_array([ca, ca, top, top])
	if (b-a).cross(c-a).dot(n) > 0.0: q.i.append_array([i0, i0+2, i0+1, i0, i0+3, i0+2])
	else: q.i.append_array([i0, i0+1, i0+2, i0, i0+2, i0+3])

func _quad4(k: String, p: Array, n: Vector3, cs: Array):
	var q := _buf(k)
	var s: float = _m[k][1]
	var i0: int = q.v.size()
	for j in 4:
		q.v.append(p[j]); q.n.append(n); q.u.append(_uvw(p[j], n, s)); q.c.append(cs[j])
	if (p[1]-p[0]).cross(p[2]-p[0]).dot(n) > 0.0: q.i.append_array([i0, i0+2, i0+1, i0, i0+3, i0+2])
	else: q.i.append_array([i0, i0+1, i0+2, i0, i0+2, i0+3])

func _bx(k: String, xf: Transform3D, size: Vector3, col := Color.WHITE, skip_bottom := false):
	var h := size*0.5
	var s: float = _m[k][1]
	if k == "wood":
		var gr := col.get_luminance()
		col = col.lerp(Color(gr, gr, gr), 0.42)*1.12; col.a = 1.0
	var o := Vector2(xf.origin.x+xf.origin.y, xf.origin.z-xf.origin.y)*0.7
	for f in [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.RIGHT, Vector3.BACK],
			[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
		var n: Vector3 = f[0]
		if skip_bottom and n.y < -0.5: continue
		var u: Vector3 = f[1]; var v: Vector3 = f[2]
		var c := n*h
		var uu := u*h; var vv := v*h
		var lu: float = absf(uu.dot(u)); var lv: float = absf(vv.dot(v))
		var long_u: bool = lu >= lv
		var uvs := []
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var t := Vector2(e.x*lu, -e.y*lv)
			if k == "wood" and not long_u: t = Vector2(t.y, t.x)
			if k == "wood": t = Vector2(t.y*2.0, t.x) if true else t
			uvs.append(t*s+o)
		var shade := 1.0 if n.y > -0.5 else 0.6
		_quad(k, xf*(c-uu-vv), xf*(c+uu-vv), xf*(c+uu+vv), xf*(c-uu+vv), (xf.basis*n).normalized(), Color(col.r*shade, col.g*shade, col.b*shade), null, uvs)

func _cyl(k: String, a: Vector3, b: Vector3, r: float, col := Color.WHITE, seg := 6, caps := false, r2 := -1.0):
	if r2 < 0.0: r2 = r
	var d := (b-a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	var q := _buf(k); var s: float = _m[k][1]
	var i0: int = q.v.size(); var L := a.distance_to(b)
	for j in seg+1:
		var t := TAU*j/seg
		var n := x*cos(t)+y*sin(t)
		q.v.append(a+n*r); q.v.append(b+n*r2); q.n.append(n); q.n.append(n)
		var uu := float(j)/seg*TAU*r*2.0
		q.u.append(Vector2(uu, 0)*s); q.u.append(Vector2(uu, L)*s); q.c.append(col); q.c.append(col)
	for j in seg:
		var i := i0+j*2
		var nn: Vector3 = q.n[i]+q.n[i+2]
		if (q.v[i+2]-q.v[i]).cross(q.v[i+1]-q.v[i]).dot(nn) > 0.0: q.i.append_array([i, i+1, i+2, i+2, i+1, i+3])
		else: q.i.append_array([i, i+2, i+1, i+2, i+3, i+1])
	if caps:
		for e in [[a, -d, r], [b, d, r2]]:
			var c0: int = q.v.size()
			q.v.append(e[0]); q.n.append(e[1]); q.u.append(Vector2.ZERO); q.c.append(col)
			for j in seg+1:
				var t := TAU*j/seg
				var o := (x*cos(t)+y*sin(t))*float(e[2])
				q.v.append(e[0]+o); q.n.append(e[1]); q.u.append(Vector2(cos(t), sin(t))*float(e[2])*s*2.0); q.c.append(col)
			for j in seg:
				var i := c0+1+j
				if (q.v[i]-q.v[c0]).cross(q.v[i+1]-q.v[c0]).dot(e[1]) > 0.0: q.i.append_array([c0, i+1, i])
				else: q.i.append_array([c0, i, i+1])

func _blob(k: String, c: Vector3, n: Vector3, rx: float, ry: float, col := Color.WHITE, seg := 13, jag := 0.35):
	var u := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.8 else Vector3.RIGHT
	var v := n.cross(u)
	var q := _buf(k); var s: float = _m[k][1]; var i0: int = q.v.size()
	q.v.append(c); q.n.append(n); q.u.append(_uvw(c, n, s)); q.c.append(col)
	for j in seg:
		var t := TAU*j/seg
		var rr := 1.0-_rng.randf()*jag
		var p := c+u*cos(t)*rx*rr+v*sin(t)*ry*rr
		q.v.append(p); q.n.append(n); q.u.append(_uvw(p, n, s)); q.c.append(col)
	for j in seg:
		var a := i0+1+j; var b := i0+1+(j+1) % seg
		if (q.v[a]-c).cross(q.v[b]-c).dot(n) > 0.0: q.i.append_array([i0, b, a])
		else: q.i.append_array([i0, a, b])

func _flush(vis: float):
	for k in _b:
		var q: Dictionary = _b[k]
		if q.v.size() == 0: continue
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = q.v; arr[Mesh.ARRAY_NORMAL] = q.n; arr[Mesh.ARRAY_TEX_UV] = q.u; arr[Mesh.ARRAY_COLOR] = q.c; arr[Mesh.ARRAY_INDEX] = q.i
		var st := SurfaceTool.new(); st.create_from_arrays(arr); st.generate_tangents()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.name = "m_"+k
		mi.material_override = _m[k][0]
		if k in ["glass", "puddle", "cloth", "floor"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis > 0.0 and k in ["cloth", "glass", "puddle", "lo", "wtile"]: mi.visibility_range_end = vis
		_root.add_child(mi)
	_b.clear(); _bodies.clear()

func _col(xf: Transform3D, size: Vector3, surf: String):
	if not _bodies.has(surf):
		var sb := StaticBody3D.new(); sb.collision_layer = 1; sb.collision_mask = 0; sb.set_meta("surf", surf); sb.name = "col_"+surf
		_root.add_child(sb); _bodies[surf] = sb
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs; cs.transform = xf
	_bodies[surf].add_child(cs)

func _xf(p: Vector3, yaw := 0.0, tilt := 0.0, roll := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt), deg_to_rad(yaw), deg_to_rad(roll))), p)

# ---------- стіни ----------
func _dirt(p: Vector3, amt := 1.0) -> Color:
	var n := _nz.get_noise_3d(p.x*2.0, p.y*1.2, p.z*2.0)*0.5+0.5
	var g := lerpf(1.0, 0.55+0.45*n, amt)
	g *= lerpf(0.55, 1.0, smoothstep(0.0, 0.7, p.y))
	g *= lerpf(0.75, 1.0, smoothstep(H, H-0.6, p.y))
	return Color(g, g*lerpf(0.97, 1.0, n), g*lerpf(0.9, 1.0, n))

func _bands(style: String) -> Array:
	match style:
		"ext": return [[0.0, 0.6, "plinth"], [0.6, 1.6, "ext"], [1.6, 2.7, "ext"], [2.7, 3.6, "ext"]]
		"brick": return [[0.0, 0.6, "plinth"], [0.6, 1.6, "brick"], [1.6, 2.7, "brick"], [2.7, 3.6, "brick"]]
		"tile": return [[0.0, 0.9, "wtile"], [0.9, 1.8, "wtile"], [1.8, 2.6, "hi"], [2.6, 3.2, "hi"]]
		"conc": return [[0.0, 0.8, "concw"], [0.8, 1.8, "concw"], [1.8, 3.4, "concw"]]
	return [[0.0, 0.5, "lo"], [0.5, 1.55, "lo"], [1.55, 2.4, "hi"], [2.4, 3.2, "hi"]]

func _pt(ax: String, c: float, t: float, y: float) -> Vector3:
	return Vector3(t, y, c) if ax == "x" else Vector3(c, y, t)

func _face(ax: String, c: float, n: Vector3, a: float, b: float, y0: float, y1: float, style: String):
	for bd in _bands(style):
		var lo: float = maxf(bd[0], y0); var hi: float = minf(bd[1], y1)
		if hi-lo < 0.01: continue
		var cnt := int(ceilf((b-a)/1.1))
		for i in cnt:
			var t0 := lerpf(a, b, float(i)/cnt); var t1 := lerpf(a, b, float(i+1)/cnt)
			var p := [_pt(ax, c, t0, lo), _pt(ax, c, t1, lo), _pt(ax, c, t1, hi), _pt(ax, c, t0, hi)]
			_quad4(bd[2], p, n, [_dirt(p[0]), _dirt(p[1]), _dirt(p[2]), _dirt(p[3])])

func _seg(ax: String, c: float, th: float, a: float, b: float, y0: float, y1: float, sn: String, sp: String, surf: String):
	if b-a < 0.01 or y1-y0 < 0.01: return
	var n := Vector3(0, 0, 1) if ax == "x" else Vector3(1, 0, 0)
	_face(ax, c-th*0.5, -n, a, b, y0, y1, sn)
	_face(ax, c+th*0.5, n, a, b, y0, y1, sp)
	var sz := Vector3(b-a, y1-y0, th) if ax == "x" else Vector3(th, y1-y0, b-a)
	_col(Transform3D(Basis(), _pt(ax, c, (a+b)*0.5, (y0+y1)*0.5)), sz, surf)

func _wall(ax: String, c: float, th: float, a: float, b: float, ops: Array, sn: String, sp: String, surf := "concrete", top := H, reveal := "peel"):
	var cur := a
	ops.sort_custom(func(p, q): return p[0] < q[0])
	var u := Vector3(1, 0, 0) if ax == "x" else Vector3(0, 0, 1)
	for o in ops:
		_seg(ax, c, th, cur, o[0], 0.0, top, sn, sp, surf)
		_seg(ax, c, th, o[0], o[1], 0.0, o[2], sn, sp, surf)
		_seg(ax, c, th, o[0], o[1], o[3], top, sn, sp, surf)
		var m := c-th*0.5; var q := c+th*0.5
		var dk := Color(0.7, 0.7, 0.68)
		_quad(reveal, _pt(ax, m, o[0], o[2]), _pt(ax, q, o[0], o[2]), _pt(ax, q, o[0], o[3]), _pt(ax, m, o[0], o[3]), u, dk)
		_quad(reveal, _pt(ax, m, o[1], o[2]), _pt(ax, q, o[1], o[2]), _pt(ax, q, o[1], o[3]), _pt(ax, m, o[1], o[3]), -u, dk)
		_quad(reveal, _pt(ax, m, o[0], o[3]), _pt(ax, m, o[1], o[3]), _pt(ax, q, o[1], o[3]), _pt(ax, q, o[0], o[3]), Vector3.DOWN, dk*0.8)
		if o[2] > 0.0: _quad(reveal, _pt(ax, m, o[0], o[2]), _pt(ax, m, o[1], o[2]), _pt(ax, q, o[1], o[2]), _pt(ax, q, o[0], o[2]), Vector3.UP, dk)
		cur = o[1]
	_seg(ax, c, th, cur, b, 0.0, top, sn, sp, surf)

func _in_hole(p: Vector3) -> bool:
	for i in _holes.size():
		var d := Vector2(p.x-_holes[i].x, p.z-_holes[i].z)
		var r: float = _hole_r[i]*(1.0+0.35*_nz.get_noise_2d(d.angle()*3.0, i*9.0+1.0)*2.0)
		if d.length() < r: return true
	return false

func _slab(k: String, y: float, n: Vector3, x0: float, x1: float, z0: float, z1: float, cell: float, holes := false, y2 := 0.0, sh := 1.0):
	var nx := int(ceilf((x1-x0)/cell)); var nz := int(ceilf((z1-z0)/cell))
	var cx := (x1-x0)/nx; var cz := (z1-z0)/nz
	for i in nx:
		for j in nz:
			var a := Vector3(x0+i*cx, y, z0+j*cz)
			var mid := a+Vector3(cx*0.5, 0, cz*0.5)
			if holes and _in_hole(mid): continue
			var p := [a, a+Vector3(cx, 0, 0), a+Vector3(cx, 0, cz), a+Vector3(0, 0, cz)]
			var cs := []
			for e in p:
				var g := (0.62+0.38*(_nz.get_noise_2d(e.x*1.6, e.z*1.6)*0.5+0.5)*1.3)*sh
				if holes:
					for hh in _holes: g *= lerpf(0.5, 1.0, smoothstep(0.8, 2.6, Vector2(e.x-hh.x, e.z-hh.z).length()))
				cs.append(Color(g, g*0.99, g*0.95))
			_quad4(k, p, n, cs)
			if holes and y2 > y:
				for dd in [[Vector3(cx, 0, 0), 1, 2], [Vector3(-cx, 0, 0), 0, 3], [Vector3(0, 0, cz), 2, 3], [Vector3(0, 0, -cz), 0, 1]]:
					if _in_hole(mid+dd[0]):
						var up := Vector3(0, y2-y, 0)
						_quad("conc", p[dd[1]], p[dd[2]], p[dd[2]]+up, p[dd[1]]+up, dd[0].normalized(), Color(0.5, 0.48, 0.45))

# ---------- амбулаторія ----------
func _clinic_shell():
	var W := func(t: float, w := 1.7) -> Array: return [t-w*0.5, t+w*0.5, 0.95, 2.45]
	var th := 0.4
	# зовнішні
	var north := [W.call(-29.0), W.call(-34.6), W.call(-38.4), W.call(-43.5), W.call(-47.6)]
	var south := [W.call(-29.0), W.call(-34.6), W.call(-38.4), W.call(-43.5), W.call(-47.6)]
	var west := [W.call(-56.4), W.call(-50.0, 1.4), W.call(-45.2)]
	var east := [W.call(-56.5), [-50.8, -49.2, 0.0, 2.25], W.call(-44.5), [-52.4, -51.6, 0.95, 2.45], [-48.4, -47.6, 0.95, 2.45]]
	_wall("x", CZ0+0.2, th, CX0, CX1, north, "brick", "int", "brick", 3.45)
	_wall("x", CZ1-0.2, th, CX0, CX1, south, "int", "ext", "brick", 3.45)
	_wall("z", CX0+0.2, th, CZ0+0.4, CZ1-0.4, west, "brick", "int", "brick", 3.45)
	_wall("z", CX1-0.2, th, CZ0+0.4, CZ1-0.4, east, "int", "ext", "brick", 3.45)
	for z in [CZ0, CZ1]:   # торці східної стіни
		var nn := -1.0 if z == CZ0 else 1.0
		_face("x", z, Vector3(0, 0, nn), CX1-0.4, CX1, 0, 3.45, "ext")
	for zz in [[CZ0, CZ0+0.4], [CZ1-0.4, CZ1]]:
		_face("z", CX1, Vector3.RIGHT, zz[0], zz[1], 0, 3.45, "ext"); _face("z", CX0, Vector3.LEFT, zz[0], zz[1], 0, 3.45, "brick")
	# внутрішні
	var D := func(t: float, w := 1.6) -> Array: return [t-w*0.5, t+w*0.5, 0.0, 2.15]
	var t2 := 0.18
	_wall("x", -53.0, t2, -32, -26.4, [D.call(-29.0)], "int", "int")
	_wall("x", -47.0, t2, -32, -26.4, [D.call(-29.0)], "int", "int")
	_wall("z", -32.0, t2, -59.6, -42.4, [D.call(-57.0), [-51.1, -48.9, 0.0, 2.7], [-45.4, -43.6, 0.0, 2.15]], "int", "int")
	_wall("x", -51.2, t2, -49.6, -32.0, [D.call(-34.6), D.call(-47.2)], "int", "int")
	_wall("x", -48.8, t2, -49.6, -32.0, [D.call(-37.6), D.call(-45.2)], "int", "int")
	_wall("z", -41.0, t2, -59.6, -51.2, [[-54.9, -53.1, 0.0, 2.15]], "int", "tile")
	_wall("z", -41.0, t2, -48.8, -42.4, [[-45.4, -43.6, 0.0, 2.15]], "tile", "int")
	# рвані краї проломів
	for br in [Vector3(-32, 0, -44.5), Vector3(-41, 0, -54), Vector3(-41, 0, -44.5)]:
		for i in 16:
			var side := -1.0 if i % 2 == 0 else 1.0
			var yy := _rng.randf_range(0.05, 2.1)
			var p := Vector3(br.x+_rng.randf_range(-0.03, 0.03), yy, br.z+side*(0.9+_rng.randf_range(-0.03, 0.1)))
			if i > 11: p = Vector3(br.x, 2.13+_rng.randf_range(-0.05, 0.05), br.z+_rng.randf_range(-0.8, 0.8))
			_bx("brick", _xf(p, _rng.randf_range(-12, 12), _rng.randf_range(-15, 15)), Vector3(0.19, 0.11, _rng.randf_range(0.14, 0.3)), Color(1.3, 1.25, 1.2))
		for i in 12:
			_bx("brick", _xf(br+Vector3(_rng.randf_range(-0.9, 0.9), FL+0.05, _rng.randf_range(-1.0, 1.0)), _rng.randf()*360, _rng.randf_range(-20, 20)), Vector3(0.24, 0.1, 0.12), Color(1.1, 1.05, 1.0))
	# підлога, стеля, дах
	_slab("floor", FL, Vector3.UP, CX0+0.1, CX1-0.1, CZ0+0.1, CZ1-0.1, 1.0, false, 0.0, 0.8)
	_col(Transform3D(Basis(), Vector3(-38, FL-0.2, -51)), Vector3(23.9, 0.4, 17.9), "tile")
	_slab("ceil", H, Vector3.DOWN, CX0+0.3, CX1-0.3, CZ0+0.3, CZ1-0.3, 0.4, true, 3.5, 0.95)
	_slab("plinth", 3.5, Vector3.UP, CX0-0.5, CX1+0.5, CZ0-0.5, CZ1+0.5, 0.4, true, 0.0, 0.75)
	_col(Transform3D(Basis(), Vector3(-38, 3.35, -51)), Vector3(25, 0.3, 19), "concrete")
	for e in [[Vector3(-38, 3.36, CZ0-0.25), Vector3(25, 0.28, 0.5)], [Vector3(-38, 3.36, CZ1+0.25), Vector3(25, 0.28, 0.5)], [Vector3(CX0-0.25, 3.36, -51), Vector3(0.5, 0.28, 18)], [Vector3(CX1+0.25, 3.36, -51), Vector3(0.5, 0.28, 18)]]:
		_bx("plinth", Transform3D(Basis(), e[0]), e[1], Color(0.7, 0.68, 0.64))
	for e in [[Vector3(-38, 3.62, CZ0-0.42), Vector3(25, 0.26, 0.14)], [Vector3(-38, 3.62, CZ1+0.42), Vector3(25, 0.26, 0.14)], [Vector3(CX0-0.42, 3.62, -51), Vector3(0.14, 0.26, 18.8)], [Vector3(CX1+0.42, 3.62, -51), Vector3(0.14, 0.26, 18.8)]]:
		_bx("rust", Transform3D(Basis(), e[0]), e[1], Color(0.8, 0.7, 0.6))
	for v in [Vector3(-33, 4.0, -47), Vector3(-44, 4.1, -56), Vector3(-30, 3.9, -57)]:
		_bx("brick", Transform3D(Basis(), v), Vector3(0.7, 1.2, 0.7), Color(0.6, 0.58, 0.55)); _bx("rust", Transform3D(Basis(), v+Vector3(0, 0.75, 0)), Vector3(0.95, 0.05, 0.95))
	# арматура й уламки під дірами
	for i in _holes.size():
		var c: Vector3 = _holes[i]; var r: float = _hole_r[i]
		for j in 9:
			var an := TAU*j/9.0+_rng.randf()*0.4
			var o := Vector3(cos(an), 0, sin(an))
			var a := c+o*(r+0.25)+Vector3(0, 3.33, 0)
			_cyl("rust", a, a-o*_rng.randf_range(0.4, 0.9)-Vector3(0, _rng.randf_range(0.05, 0.6), 0), 0.012, Color(0.7, 0.45, 0.3), 4)
		for j in 26:
			var an := _rng.randf()*TAU; var d := sqrt(_rng.randf())*r*1.25
			var s := _rng.randf_range(0.08, 0.38)
			_bx("conc", _xf(c+Vector3(cos(an)*d, FL+s*0.18, sin(an)*d), _rng.randf()*360, _rng.randf_range(-25, 25), _rng.randf_range(-20, 20)), Vector3(s, s*0.4, s*0.8), Color(0.72, 0.7, 0.66))
		_blob("puddle", c+Vector3(0.3, FL+0.005, 0.2), Vector3.UP, r*1.6, r*1.3)
	# вікна
	for t in north: _window("x", CZ0+0.2, (t[0]+t[1])*0.5, t[1]-t[0], -1.0)
	for t in south: _window("x", CZ1-0.2, (t[0]+t[1])*0.5, t[1]-t[0], 1.0)
	for t in west: _window("z", CX0+0.2, (t[0]+t[1])*0.5, t[1]-t[0], -1.0)
	for t in east:
		if t[2] > 0.0: _window("z", CX1-0.2, (t[0]+t[1])*0.5, t[1]-t[0], 1.0)
	# відпалий тиньк
	for i in 26:
		var z := _rng.randf_range(CZ0+0.7, CZ1-0.7)
		if absf(z+50) < 1.9 or absf(z+56.5) < 1.6 or absf(z+44.5) < 1.6: continue
		_blob("brick", Vector3(CX1+0.006+i*0.0002, _rng.randf_range(0.3, 3.2), z), Vector3.RIGHT, _rng.randf_range(0.15, 0.75), _rng.randf_range(0.1, 0.5), Color(0.72, 0.68, 0.66), 14, 0.55)
		var x := _rng.randf_range(CX0+0.7, CX1-0.7); var bad := false
		for wx in [-29.0, -34.6, -38.4, -43.5, -47.6]: bad = bad or absf(x-wx) < 1.5
		if not bad: _blob("brick", Vector3(x, _rng.randf_range(0.3, 3.2), CZ1+0.006+i*0.0002), Vector3.BACK, _rng.randf_range(0.2, 1.0), _rng.randf_range(0.1, 0.6), Color(0.72, 0.68, 0.66), 14, 0.55)
	# облуплена фарба всередині: коридор і кімнати
	for i in 95:
		var pick := _rng.randi() % 8
		var y := _rng.randf_range(0.2, 1.5); var rx := _rng.randf_range(0.08, 0.5); var ry := _rng.randf_range(0.06, 0.4); var e := 0.005+i*0.00006
		if pick >= 4 and pick <= 6: y = minf(y, 0.55); ry = minf(ry, 0.3)
		var u := _rng.randf_range(-49, -33)
		if pick < 2 and (absf(u+34.6) < 1.2 or absf(u+47.2) < 1.2): continue
		if pick in [2, 3] and (absf(u+37.6) < 1.2 or absf(u+45.2) < 1.2): continue
		var zz := _rng.randf_range(-59, -43)
		if pick == 4 and absf(zz+50) < 1.4: continue
		if pick == 7 and (absf(zz+57) < 1.2 or absf(zz+50) < 1.7 or absf(zz+44.4) < 1.4): continue
		match pick:
			0, 1: _blob("peel", Vector3(u, y, -51.11+e), Vector3.BACK, rx, ry, Color(0.9, 0.9, 0.85), 11, 0.6)
			2, 3: _blob("peel", Vector3(u, y, -48.89-e), Vector3.FORWARD, rx, ry, Color(0.9, 0.9, 0.85), 11, 0.6)
			4: _blob("peel", Vector3(-26.4-e, y, zz), Vector3.LEFT, rx, ry, Color(0.9, 0.9, 0.85), 11, 0.6)
			5: _blob("peel", Vector3(_rng.randf_range(-49, -27), y, -59.6+e), Vector3.BACK, rx, ry, Color(0.9, 0.9, 0.85), 11, 0.6)
			6: _blob("peel", Vector3(-49.6+e, y, _rng.randf_range(-59, -43)), Vector3.RIGHT, rx, ry, Color(0.9, 0.9, 0.85), 11, 0.6)
			7: _blob("peel", Vector3(-32.09-e, y, zz), Vector3.LEFT, rx, ry, Color(0.9, 0.9, 0.85), 11, 0.6)
	# лиштви дверей
	for d in [["x", -53.0, -29.0], ["x", -47.0, -29.0], ["z", -32.0, -57.0], ["x", -51.2, -34.6], ["x", -51.2, -47.2], ["x", -48.8, -37.6], ["x", -48.8, -45.2]]:
		var ww := 1.6
		var cc := Color(0.62, 0.60, 0.52)
		for s in [-1.0, 1.0]:
			var p := _pt(d[0], d[1], d[2]+s*(ww*0.5-0.02), 1.08)
			_bx("wood", Transform3D(Basis(), p), Vector3(0.07, 2.16, 0.26) if d[0] == "x" else Vector3(0.26, 2.16, 0.07), cc)
		_bx("wood", Transform3D(Basis(), _pt(d[0], d[1], d[2], 2.14)), Vector3(ww, 0.08, 0.26) if d[0] == "x" else Vector3(0.26, 0.08, ww), cc)
	# стулки, відчинені до стіни
	_leaf(Vector3(-28.2, 0, -53.13), 205); _leaf(Vector3(-28.2, 0, -46.87), 150); _leaf(Vector3(-33.8, 0, -51.33), 200)
	_leaf(Vector3(-46.4, 0, -51.33), 218); _leaf(Vector3(-36.8, 0, -48.67), 152); _leaf(Vector3(-44.4, 0, -48.67), 128)
	# вхід: рампа, козирок, вивіска, стулка
	_bx("plinth", _xf(Vector3(-25.45, -0.03, -50), 0, 0, -5.5), Vector3(1.2, 0.12, 2.6), Color(0.8, 0.8, 0.76))
	_col(_xf(Vector3(-25.45, -0.03, -50), 0, 0, -5.5), Vector3(1.2, 0.12, 2.6), "concrete")
	_bx("plinth", _xf(Vector3(-24.95, 2.62, -50), 0, 0, 2), Vector3(2.1, 0.16, 3.4), Color(0.75, 0.74, 0.7))
	_bx("rust", _xf(Vector3(-24.95, 2.72, -50), 0, 0, 2), Vector3(2.2, 0.03, 3.5), Color(0.75, 0.6, 0.5))
	for s in [-1.0, 1.0]:
		_cyl("rust", Vector3(-24.1, 0, -50+s*1.5), Vector3(-24.1, 2.55, -50+s*1.5), 0.045, Color(0.6, 0.5, 0.42), 8)
		_col(Transform3D(Basis(), Vector3(-24.1, 1.25, -50+s*1.5)), Vector3(0.12, 2.5, 0.12), "metal")
	_leaf(Vector3(-26.05, 0, -49.15), -14, Color(0.42, 0.5, 0.46), 0.8)
	_leaf(Vector3(-26.2, 0, -50.85), 196, Color(0.42, 0.5, 0.46), 0.8)
	_bx("flat", _xf(Vector3(-23.90, 3.02, -50), 0, 0, 1.5), Vector3(0.05, 0.52, 4.4), Color(0.30, 0.36, 0.38))
	_bx("rust", Transform3D(Basis(), Vector3(-23.93, 3.02, -50)), Vector3(0.05, 0.6, 4.5), Color(0.6, 0.5, 0.42))
	_text("АМБУЛАТОРІЯ", Vector3(-23.86, 3.02, -50), 90, 0.40, Color(0.74, 0.74, 0.66), 40.0, 1.5)
	for s in [-1.9, 0.0, 1.9]: _cyl("rust", Vector3(-23.96, 3.2, -50+s), Vector3(-25.9, 3.3, -50+s), 0.018, Color(0.6, 0.45, 0.35), 5)
	for s in [-1.4, 1.4]: _cyl("rust", Vector3(-23.96, 2.6, -50+s), Vector3(-23.96, 3.2, -50+s), 0.022, Color(0.6, 0.45, 0.35), 5)
	# хрест
	_bx("flat", Transform3D(Basis(), Vector3(-25.98, 1.75, -48.98)), Vector3(0.02, 0.42, 0.42), Color(0.72, 0.72, 0.68))
	_bx("flat", Transform3D(Basis(), Vector3(-25.965, 1.75, -48.98)), Vector3(0.02, 0.09, 0.3), Color(0.45, 0.09, 0.07))
	_bx("flat", Transform3D(Basis(), Vector3(-25.965, 1.75, -48.98)), Vector3(0.021, 0.3, 0.09), Color(0.45, 0.09, 0.07))
	# водостоки
	for p in [Vector3(-25.88, 0, -59.6), Vector3(-25.88, 0, -42.4), Vector3(-41, 0, -41.88)]:
		_cyl("rust", p+Vector3(0, 0.25, 0), p+Vector3(0, 3.3, 0), 0.055, Color(0.62, 0.5, 0.42), 8)

func _leaf(p: Vector3, yaw: float, col := Color(0.60, 0.60, 0.51), w := 1.4):
	var x := _xf(p+Vector3(0, FL, 0), yaw)
	_bx("flat", x*Transform3D(Basis(), Vector3(-w*0.5, 1.02, 0)), Vector3(w, 2.02, 0.045), col)
	for s in [-1.0, 1.0]:
		_bx("flat", x*Transform3D(Basis(), Vector3(-w*0.5, 0.5, s*0.026)), Vector3(w*0.7, 0.7, 0.012), col*0.86)
		_bx("flat", x*Transform3D(Basis(), Vector3(-w*0.5, 1.45, s*0.026)), Vector3(w*0.7, 0.85, 0.012), col*0.9)
		_cyl("flat", x*Vector3(-w+0.09, 1.0, 0), x*Vector3(-w+0.09, 1.0, s*0.09), 0.014, Color(0.4, 0.4, 0.38), 5)

var _win_i := 0
func _window(ax: String, c: float, t: float, w: float, out: float):
	_win_i += 1
	var fr := Color(0.60, 0.60, 0.54)
	var y0 := 0.95; var y1 := 2.45; var cy := 1.7
	var B := func(tt: float, y: float, st: float, sy: float, off := 0.0, dp := 0.06, col := fr, roll := 0.0):
		var p := _pt(ax, c+off, tt, y)
		var b := Basis(Vector3(0, 0, 1) if ax == "x" else Vector3(1, 0, 0), deg_to_rad(roll))
		_bx("wood", Transform3D(b, p), Vector3(st, sy, dp) if ax == "x" else Vector3(dp, sy, st), col)
	for s in [-1.0, 1.0]: B.call(t+s*(w*0.5-0.035), cy, 0.07, 1.5)
	B.call(t, y0+0.035, w, 0.07); B.call(t, y1-0.035, w, 0.07); B.call(t, cy+0.35, w, 0.05); B.call(t, cy, 0.055, 1.5)
	B.call(t, y0-0.01, w+0.1, 0.04, -out*0.24, 0.2, Color(0.55, 0.55, 0.5))
	# уламки шибок
	var n := Vector3(0, 0, 1) if ax == "x" else Vector3(1, 0, 0)
	for i in 6:
		var a := t-w*0.5+0.05+_rng.randf()*(w-0.1); var up := _rng.randf() < 0.5
		var yy := y1-0.06 if up else y0+0.06
		var hh := _rng.randf_range(0.15, 0.6)*(-1.0 if up else 1.0)
		_quad("glass", _pt(ax, c, a-_rng.randf_range(0.05, 0.25), yy), _pt(ax, c, a+_rng.randf_range(0.05, 0.25), yy), _pt(ax, c, a+0.06, yy+hh), _pt(ax, c, a+0.02, yy+hh), n)
	# дошки
	var mode := _win_i % 4
	if w < 1.0: mode = 1
	if mode != 2:
		var cnt := 5 if mode != 0 else 3
		for i in cnt:
			var y := y0+0.14+(1.5/cnt)*(i+0.25)+_rng.randf_range(-0.05, 0.05)
			var tone := _rng.randf_range(0.34, 0.6)
			B.call(t+_rng.randf_range(-0.05, 0.05), y, w+_rng.randf_range(0.15, 0.5), _rng.randf_range(0.14, 0.2), out*(0.225+i*0.004), 0.028, Color(tone, tone*0.92, tone*0.8), _rng.randf_range(-7, 7))
	# скло на підлозі
	for i in 9:
		var p := _pt(ax, c-out*_rng.randf_range(0.3, 1.1), t+_rng.randf_range(-0.8, 0.8), FL+0.012)
		var r := _rng.randf_range(0.03, 0.12)
		_quad("glass", p+Vector3(-r, 0, -r*0.4), p+Vector3(r, 0, -r*0.7), p+Vector3(r*0.5, 0, r), p+Vector3(-r*0.3, 0, r*0.6), Vector3.UP)
	# радіатор усередині
	if w > 1.5 and _win_i % 3 != 0:
		for i in 9:
			var p := _pt(ax, c-out*0.29, t-0.5+i*0.125, 0.47)
			_bx("flat", Transform3D(Basis(), p), Vector3(0.1, 0.56, 0.11) if ax == "x" else Vector3(0.11, 0.56, 0.1), Color(0.52, 0.5, 0.42))
	_quad("peel", _pt(ax, c+out*0.206, t-w*0.6, y0-0.35), _pt(ax, c+out*0.206, t+w*0.6, y0-0.35), _pt(ax, c+out*0.206, t+w*0.5, y0), _pt(ax, c+out*0.206, t-w*0.5, y0), n*out, Color(0.4, 0.38, 0.33), Color(0.6, 0.58, 0.52))

# ---------- меблі ----------
func _tub(k: String, x: Transform3D, a: Vector3, b: Vector3, r: float, col: Color, seg := 6): _cyl(k, x*a, x*b, r, col, seg)

func _bed(p: Vector3, yaw: float, mattress := true, tip := 0.0):
	var x := _xf(p+Vector3(0, FL, 0), yaw, 0, tip)
	var c := Color(0.62, 0.63, 0.58)
	for z in [-1.0, 1.0]:
		var hh := 1.0 if z < 0 else 0.75
		for s in [-1.0, 1.0]: _tub("flat", x, Vector3(s*0.42, 0, z), Vector3(s*0.42, hh, z), 0.022, c)
		_tub("flat", x, Vector3(-0.42, hh, z), Vector3(0.42, hh, z), 0.022, c)
		for i in 5: _tub("flat", x, Vector3(-0.28+i*0.14, 0.42, z), Vector3(-0.28+i*0.14, hh, z), 0.009, c, 4)
	for s in [-1.0, 1.0]: _bx("flat", x*Transform3D(Basis(), Vector3(s*0.42, 0.42, 0)), Vector3(0.035, 0.06, 2.0), c*0.8)
	for i in 9: _bx("rust", x*Transform3D(Basis(), Vector3(0, 0.42, -0.9+i*0.225)), Vector3(0.84, 0.012, 0.03), Color(0.6, 0.45, 0.35))
	if mattress:
		_bx("cloth", x*_xf(Vector3(0.03, 0.51, 0.04), 2, 1), Vector3(0.82, 0.13, 1.86), Color(0.50, 0.46, 0.36))
		_bx("cloth", x*_xf(Vector3(-0.02, 0.62, -0.72), -8, 8), Vector3(0.55, 0.1, 0.36), Color(0.58, 0.56, 0.48))
		_quad("cloth", x*Vector3(0.45, 0.15, 0.1), x*Vector3(0.47, 0.12, 0.9), x*Vector3(0.43, 0.59, 0.9), x*Vector3(0.43, 0.59, 0.0), x.basis.x, Color(0.36, 0.33, 0.27), Color(0.5, 0.48, 0.4))
	_col(x*Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(0.9, 0.6, 2.05), "metal")

func _iv(p: Vector3, tip := 0.0, yaw := 0.0):
	var x := _xf(p+Vector3(0, FL, 0), yaw, 0, tip); var c := Color(0.6, 0.62, 0.6)
	_tub("flat", x, Vector3(0, 0.05, 0), Vector3(0, 1.85, 0), 0.012, c, 5)
	for i in 4:
		var a := TAU*i/4.0; _tub("flat", x, Vector3(0, 0.08, 0), Vector3(cos(a)*0.28, 0.02, sin(a)*0.28), 0.012, c, 4)
	_tub("flat", x, Vector3(-0.16, 1.85, 0), Vector3(0.16, 1.85, 0), 0.008, c, 4)
	_tub("flat", x, Vector3(0.14, 1.55, 0), Vector3(0.14, 1.78, 0), 0.042, Color(0.42, 0.5, 0.45), 8)
	_tub("flat", x, Vector3(0.14, 1.55, 0), Vector3(0.05, 0.75, 0.03), 0.004, Color(0.6, 0.58, 0.48), 3)

func _gurney(p: Vector3, yaw: float):
	var x := _xf(p+Vector3(0, FL, 0), yaw); var c := Color(0.55, 0.57, 0.55)
	for s in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_tub("flat", x, Vector3(s*0.26, 0.12, z*0.75), Vector3(s*0.26, 0.78, z*0.75), 0.018, c)
			_tub("flat", x, Vector3(s*0.26-0.015, 0.07, z*0.75), Vector3(s*0.26+0.015, 0.07, z*0.75), 0.07, Color(0.12, 0.12, 0.12), 10)
		_tub("flat", x, Vector3(s*0.3, 0.8, -0.95), Vector3(s*0.3, 0.8, 0.95), 0.018, c)
		_tub("flat", x, Vector3(s*0.26, 0.3, -0.75), Vector3(s*0.26, 0.3, 0.75), 0.012, c, 5)
	_bx("flat", x*Transform3D(Basis(), Vector3(0, 0.8, 0)), Vector3(0.58, 0.03, 1.9), c*0.8)
	_bx("cloth", x*Transform3D(Basis(), Vector3(0, 0.86, 0.05)), Vector3(0.54, 0.09, 1.75), Color(0.24, 0.17, 0.13))
	_quad("cloth", x*Vector3(0.3, 0.3, 0.2), x*Vector3(0.33, 0.22, 0.8), x*Vector3(0.28, 0.91, 0.8), x*Vector3(0.28, 0.91, 0.1), x.basis.x, Color(0.42, 0.4, 0.34), Color(0.56, 0.54, 0.47))
	_quad("cloth", x*Vector3(-0.2, 0.912, 0.1), x*Vector3(0.28, 0.912, 0.1), x*Vector3(0.28, 0.912, 0.8), x*Vector3(-0.25, 0.912, 0.75), Vector3.UP, Color(0.56, 0.54, 0.47))
	_col(x*Transform3D(Basis(), Vector3(0, 0.46, 0)), Vector3(0.6, 0.92, 1.9), "metal")

func _cabinet(p: Vector3, yaw: float, glass := true):
	var x := _xf(p+Vector3(0, FL, 0), yaw); var c := Color(0.62, 0.64, 0.58)
	_bx("flat", x*Transform3D(Basis(), Vector3(0, 0.88, -0.19)), Vector3(0.9, 1.75, 0.02), c*0.6)
	for s in [-1.0, 1.0]: _bx("flat", x*Transform3D(Basis(), Vector3(s*0.44, 0.88, 0)), Vector3(0.025, 1.75, 0.4), c)
	for y in [0.12, 0.62, 0.95, 1.28, 1.74]: _bx("flat", x*Transform3D(Basis(), Vector3(0, y, 0)), Vector3(0.88, 0.025, 0.4), c)
	for s in [-1.0, 1.0]:
		_bx("flat", x*_xf(Vector3(s*0.22, 0.37, 0.2)), Vector3(0.42, 0.48, 0.02), c*0.95)
		var ang := 0.0 if s < 0 else 75.0
		var hx := x*_xf(Vector3(s*0.43, 1.2, 0.2), ang)
		for e in [[Vector3(-s*0.02, 0, 0), Vector3(0.04, 1.05, 0.02)], [Vector3(-s*0.4, 0, 0), Vector3(0.04, 1.05, 0.02)], [Vector3(-s*0.21, 0.51, 0), Vector3(0.42, 0.04, 0.02)], [Vector3(-s*0.21, -0.51, 0), Vector3(0.42, 0.04, 0.02)]]:
			_bx("flat", hx*Transform3D(Basis(), e[0]), e[1], c)
		if glass: _quad("glass", hx*Vector3(-s*0.03, -0.5, 0), hx*Vector3(-s*0.38, -0.5, 0), hx*Vector3(-s*0.38, 0.5*(1.0 if s < 0 else -0.3), 0), hx*Vector3(-s*0.03, 0.5*(1.0 if s < 0 else 0.4), 0), hx.basis.z)
	for y in [0.64, 0.97, 1.30]:
		for i in 6:
			if _rng.randf() < 0.35: continue
			var hh := _rng.randf_range(0.08, 0.2); var q := Vector3(-0.36+i*0.14, y, _rng.randf_range(-0.1, 0.08))
			var cc: Color = [Color(0.28, 0.16, 0.07), Color(0.4, 0.46, 0.42), Color(0.55, 0.53, 0.46), Color(0.18, 0.26, 0.2)][_rng.randi() % 4]
			_cyl("flat", x*q, x*(q+Vector3(0, hh, 0)), _rng.randf_range(0.022, 0.04), cc, 7, true)
	_col(x*Transform3D(Basis(), Vector3(0, 0.88, 0)), Vector3(0.92, 1.76, 0.42), "metal")

func _files(p: Vector3, yaw: float):
	var x := _xf(p+Vector3(0, FL, 0), yaw)
	_bx("wood", x*Transform3D(Basis(), Vector3(0, 0.72, 0)), Vector3(1.1, 1.44, 0.5), Color(0.44, 0.33, 0.22))
	for r in 6:
		for c in 4:
			var o := 0.0 if _rng.randf() < 0.75 else _rng.randf_range(0.06, 0.3)
			var q := Vector3(-0.405+c*0.27, 0.14+r*0.23, 0.25+o)
			_bx("wood", x*Transform3D(Basis(), q), Vector3(0.24, 0.2, 0.03), Color(0.55, 0.42, 0.28))
			_bx("flat", x*Transform3D(Basis(), q+Vector3(0, 0.03, 0.017)), Vector3(0.09, 0.05, 0.004), Color(0.66, 0.62, 0.5))
			if o > 0.0:
				_bx("wood", x*Transform3D(Basis(), q+Vector3(0, -0.02, -o*0.5)), Vector3(0.21, 0.13, o), Color(0.6, 0.55, 0.42))
	_col(x*Transform3D(Basis(), Vector3(0, 0.72, 0)), Vector3(1.1, 1.44, 0.55), "wood")

func _desk(p: Vector3, yaw: float, w := 1.3, col := Color(0.42, 0.31, 0.2)):
	var x := _xf(p+Vector3(0, FL, 0), yaw)
	_bx("wood", x*Transform3D(Basis(), Vector3(0, 0.75, 0)), Vector3(w, 0.04, 0.65), col)
	_bx("wood", x*Transform3D(Basis(), Vector3(w*0.5-0.22, 0.38, 0)), Vector3(0.4, 0.7, 0.58), col*0.9)
	for i in 3: _bx("wood", x*Transform3D(Basis(), Vector3(w*0.5-0.22, 0.6-i*0.22, 0.295)), Vector3(0.35, 0.19, 0.02), col*1.1)
	for z in [-1.0, 1.0]: _bx("wood", x*Transform3D(Basis(), Vector3(-w*0.5+0.04, 0.37, z*0.28)), Vector3(0.05, 0.74, 0.05), col)
	_col(x*Transform3D(Basis(), Vector3(0, 0.39, 0)), Vector3(w, 0.78, 0.65), "wood")

func _screen(p: Vector3, yaw: float):
	var x := _xf(p+Vector3(0, FL, 0), yaw)
	for k in 3:
		var y := x*_xf(Vector3(-0.72+k*0.7, 0, 0.12*(k % 2)), 18.0*(1 if k % 2 else -1))
		for s in [-0.34, 0.34]: _tub("flat", y, Vector3(s, 0, 0), Vector3(s, 1.7, 0), 0.013, Color(0.6, 0.6, 0.56), 5)
		_tub("flat", y, Vector3(-0.34, 1.7, 0), Vector3(0.34, 1.7, 0), 0.013, Color(0.6, 0.6, 0.56), 5)
		if k != 1 or _rng.randf() < 0.5:
			_quad("cloth", y*Vector3(-0.32, 0.35, 0), y*Vector3(0.32, 0.28, 0.02), y*Vector3(0.32, 1.66, 0), y*Vector3(-0.32, 1.66, 0), y.basis.z, Color(0.36, 0.35, 0.29), Color(0.60, 0.59, 0.52))

func _debris(x0: float, x1: float, z0: float, z1: float, n: int):
	for i in n:
		var p := Vector3(_rng.randf_range(x0, x1), FL, _rng.randf_range(z0, z1))
		var r := _rng.randf()
		if r < 0.4:
			var s := _rng.randf_range(0.03, 0.14)
			_bx("conc", _xf(p+Vector3(0, s*0.2, 0), _rng.randf()*360, _rng.randf_range(-15, 15)), Vector3(s, s*0.45, s*0.7), Color(0.85, 0.85, 0.8), true)
		elif r < 0.75:
			var y := _xf(p+Vector3(0, 0.006+_rng.randf()*0.006, 0), _rng.randf()*360)
			var t := _rng.randf_range(0.4, 0.62)
			_quad("cloth", y*Vector3(-0.1, 0, -0.145), y*Vector3(0.1, 0.01, -0.145), y*Vector3(0.1, 0, 0.145), y*Vector3(-0.1, 0.012, 0.145), Vector3.UP, Color(t, t*0.96, t*0.84))
		else:
			_blob("hi", p+Vector3(0, 0.008, 0), Vector3.UP, _rng.randf_range(0.05, 0.2), _rng.randf_range(0.05, 0.16), Color(0.75, 0.75, 0.7), 6, 0.5)

func _fixture(p: Vector3, yaw := 0.0, tip := 0.0):
	var x := _xf(p, yaw, 0, tip)
	_bx("flat", x, Vector3(1.25, 0.06, 0.16), Color(0.55, 0.56, 0.52))
	_tub("flat", x, Vector3(-0.58, -0.05, 0), Vector3(0.58, -0.05, 0), 0.017, Color(0.62, 0.64, 0.62), 7)

func _clinic_props():
	# вестибюль
	_files(Vector3(-31.55, 0, -52.0), 90); _desk(Vector3(-31.0, 0, -47.7), 180, 1.5)
	_gurney(Vector3(-27.2, 0, -52.2), 86)
	# реєстратура / картотека
	for i in 3: _files(Vector3(-27.0-i*1.12, 0, -59.3), 0)
	_files(Vector3(-26.75, 0, -54.2), -90)
	_desk(Vector3(-30.4, 0, -55.2), 25)
	# палата N2
	_bed(Vector3(-33.3, 0, -58.3), 0); _bed(Vector3(-36.4, 0, -58.4), 4); _bed(Vector3(-39.8, 0, -58.2), -3)
	_bed(Vector3(-39.6, 0, -55.6), 88, false); _bed(Vector3(-37.8, 0, -52.4), 97, true)
	_iv(Vector3(-34.3, 0, -58.9)); _iv(Vector3(-38.8, 0, -59.0)); _iv(Vector3(-36.0, 0, -52.0), 0)
	_screen(Vector3(-34.9, 0, -56.6), 85)
	_cabinet(Vector3(-32.4, 0, -54.6), -90)
	# процедурна з ключем N3
	_desk(Vector3(-47.0, 0, -57.2), 0, 1.4, Color(0.36, 0.28, 0.2)); _cabinet(Vector3(-49.3, 0, -54.0), 90); _cabinet(Vector3(-45.2, 0, -59.3), 0); _cabinet(Vector3(-43.9, 0, -59.3), 0, false)
	_gurney(Vector3(-43.6, 0, -56.6), 12); _iv(Vector3(-42.6, 0, -57.3)); _screen(Vector3(-46.0, 0, -53.9), 5); _iv(Vector3(-49.2, 0, -58.9))
	# S1 чекальня
	_cabinet(Vector3(-26.7, 0, -46.0), -90, false); _bed(Vector3(-27.1, 0, -43.7), 90, false)
	# S2 палата
	_bed(Vector3(-33.4, 0, -47.5), 90); _bed(Vector3(-34.2, 0, -43.6), 2); _bed(Vector3(-36.6, 0, -43.7), -4, true); _bed(Vector3(-38.8, 0, -43.8), 0)
	_iv(Vector3(-35.4, 0, -43.0)); _iv(Vector3(-38.2, 0, -42.9)); _cabinet(Vector3(-40.6, 0, -47.6), 90)
	# S3 перев'язувальна
	_gurney(Vector3(-46.2, 0, -44.4), 70); _cabinet(Vector3(-49.3, 0, -47.6), 90); _desk(Vector3(-42.4, 0, -47.9), 180); _screen(Vector3(-47.6, 0, -46.3), 10); _iv(Vector3(-47.2, 0, -43.6))
	# коридор
	_gurney(Vector3(-41.8, 0, -50.75), 88)
	_desk(Vector3(-49.1, 0, -49.6), 90, 1.0)
	_iv(Vector3(-40.3, 0, -51.0))
	_debris(-49.5, -32.2, -51.0, -49.0, 95); _debris(-31.8, -26.6, -52.8, -47.2, 34); _debris(-40.8, -32.3, -59.4, -51.5, 70)
	_debris(-49.5, -41.3, -59.4, -51.5, 60); _debris(-40.8, -32.3, -48.6, -42.6, 44); _debris(-49.5, -41.3, -48.6, -42.6, 44); _debris(-31.8, -26.6, -59.4, -53.2, 80); _debris(-31.8, -26.6, -46.8, -42.6, 26)
	# калюжі
	for e in [Vector3(-33.6, 0, -50.2), Vector3(-45.4, 0, -49.7), Vector3(-28.4, 0, -49.6), Vector3(-46.0, 0, -55.4), Vector3(-37.4, 0, -46.2), Vector3(-44.0, 0, -45.4)]:
		_blob("puddle", e+Vector3(0, FL+0.006, 0), Vector3.UP, _rng.randf_range(0.6, 1.3), _rng.randf_range(0.4, 0.9), Color.WHITE, 16, 0.4)
	# труби під стелею, світильники, проводи
	for z in [-51.0, -50.86]: _cyl("rust", Vector3(-49.6, 2.95, z), Vector3(-32, 2.95, z), 0.035, Color(0.6, 0.5, 0.42), 7)
	_cyl("rust", Vector3(-26.6, 2.9, -53.3), Vector3(-26.6, 2.9, -59.4), 0.035, Color(0.6, 0.5, 0.42), 7)
	for e in [[-47.0, 0.0], [-43.5, 0.0], [-35.2, 0.0]]: _fixture(Vector3(e[0], 3.12, -50), 0, e[1])
	_fixture(Vector3(-41.9, 2.72, -49.9), 12, 34); _cyl("flat", Vector3(-42.4, 3.2, -49.9), Vector3(-42.4, 2.45, -49.8), 0.005, Color(0.1, 0.1, 0.1), 3)
	for e in [Vector3(-29, 3.12, -50), Vector3(-29, 3.12, -56), Vector3(-45.5, 3.12, -56), Vector3(-36, 3.12, -45.5), Vector3(-45, 3.12, -45.5)]: _fixture(e, 90)
	for i in 7:
		var p := Vector3(_rng.randf_range(-49, -33), 3.2, _rng.randf_range(-50.8, -49.2))
		_cyl("flat", p, p+Vector3(_rng.randf_range(-0.2, 0.2), -_rng.randf_range(0.3, 0.9), 0.05), 0.006, Color(0.12, 0.12, 0.12), 3)
	# таблички
	for e in [["РЕЄСТРАТУРА", Vector3(-29, 2.35, -52.88), 0.0], ["ПАЛАТА № 1", Vector3(-34.6, 2.35, -51.08), 0.0], ["ПРОЦЕДУРНА", Vector3(-47.2, 2.35, -51.08), 0.0], ["ПАЛАТА № 2", Vector3(-37.6, 2.35, -48.92), 180.0], ["ПЕРЕВ'ЯЗУВАЛЬНА", Vector3(-45.2, 2.35, -48.92), 180.0], ["ДОТРИМУЙТЕСЬ ТИШІ", Vector3(-32, 2.93, -50), 90.0]]:
		var x := _xf(e[1], e[2])
		var w: float = 0.075*String(e[0]).length()+0.12
		if e[2] == 90.0: x.origin.x += 0.12
		_bx("flat", x, Vector3(w, 0.2, 0.02), Color(0.56, 0.55, 0.46))
		_text(e[0], x*Vector3(0, 0, 0.014), e[2], 0.115, Color(0.12, 0.1, 0.08), 14.0)

func _text(s: String, p: Vector3, yaw: float, hgt: float, col: Color, vis := 14.0, roll := 0.0) -> Label3D:
	var l := Label3D.new(); l.text = s; l.font_size = 96; l.pixel_size = hgt/78.0
	l.modulate = col; l.outline_size = 0; l.shaded = true; l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = p; l.rotation_degrees = Vector3(0, yaw, roll); l.visibility_range_end = vis
	_root.add_child(l)
	return l

func _omni(p: Vector3, col: Color, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = e; l.omni_range = r; l.omni_attenuation = 1.3
	l.shadow_enabled = false; l.distance_fade_enabled = true; l.distance_fade_begin = 26.0; l.distance_fade_length = 8.0; l.light_specular = 0.6
	l.position = p; _root.add_child(l); return l

func _spot(p: Vector3, look: Vector3, col: Color, e: float, r: float, ang: float) -> SpotLight3D:
	var l := SpotLight3D.new(); l.light_color = col; l.light_energy = e; l.spot_range = r; l.spot_angle = ang; l.spot_attenuation = 1.0
	l.shadow_enabled = false; l.distance_fade_enabled = true; l.distance_fade_begin = 26.0; l.distance_fade_length = 8.0
	_root.add_child(l)
	l.look_at_from_position(p, look, Vector3.UP if absf((look-p).normalized().y) < 0.95 else Vector3.RIGHT)
	return l

func _beam(p: Vector3, w: float, hh: float, a: float):
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var u := absf(x/31.0*2.0-1.0)
			im.set_pixel(x, y, Color(1, 1, 1, pow(1.0-u, 1.6)*(1.0-smoothstep(0.55, 1.0, y/31.0))*smoothstep(0.0, 0.1, y/31.0+0.05)))
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(im)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.62, 0.72, 0.72, a); m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true; m.proximity_fade_enabled = false; m.disable_fog = true
	var q := QuadMesh.new(); q.size = Vector2(w, hh); q.material = m
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.position = p; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 26
	_root.add_child(mi)

func _probe(c: Vector3, size: Vector3, amb: Color, e: float):
	var r := ReflectionProbe.new(); r.size = size; r.position = c; r.interior = true; r.box_projection = false
	r.ambient_mode = ReflectionProbe.AMBIENT_COLOR; r.ambient_color = amb; r.ambient_color_energy = e
	r.update_mode = ReflectionProbe.UPDATE_ONCE; r.intensity = 0.5; r.max_distance = 30.0; r.blend_distance = 0.3
	r.cull_mask = 1
	_root.add_child(r)

func _drops(p: Vector3, r: float, n: int) -> GPUParticles3D:
	var g := GPUParticles3D.new(); g.amount = n; g.lifetime = 0.8; g.position = p
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(r, 0.05, r)
	pm.direction = Vector3.DOWN; pm.spread = 1.0; pm.initial_velocity_min = 1.0; pm.initial_velocity_max = 2.0; pm.gravity = Vector3(0, -9.8, 0)
	g.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.008, 0.13)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.78, 0.78, 0.22); m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; q.material = m
	g.draw_pass_1 = q; g.visibility_aabb = AABB(Vector3(-2, -4, -2), Vector3(4, 5, 4)); _root.add_child(g)
	return g

func _clinic_live():
	_probe(Vector3(-38, 1.65, -51), Vector3(23.4, 3.3, 17.4), Color(0.42, 0.52, 0.55), 0.7)
	# лампа, що блимає, у коридорі
	_flick = _omni(Vector3(-35.2, 2.75, -50), Color(0.80, 0.95, 0.78), 1.1, 7.0)
	var tube := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.16, 0.035, 0.04); tube.mesh = bm; tube.position = Vector3(-35.2, 3.06, -50)
	_flick_mat = StandardMaterial3D.new(); _flick_mat.emission_enabled = true; _flick_mat.emission = Color(0.8, 0.95, 0.78); _flick_mat.emission_energy_multiplier = 2.0
	tube.material_override = _flick_mat; tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; clinic.add_child(tube)
	_clinic_lights = [_flick,
		_spot(Vector3(-36.6, 3.6, -55.4), Vector3(-36.5, 0, -55.3), Color(0.66, 0.78, 0.82), 5.0, 6.0, 40.0),
		_spot(Vector3(-39.6, 3.6, -50.2), Vector3(-39.5, 0, -50.15), Color(0.66, 0.78, 0.82), 3.5, 5.0, 34.0),
		_spot(Vector3(-49.9, 2.6, -57.0), Vector3(-45.5, 0.4, -56.0), Color(0.60, 0.72, 0.78), 3.2, 8.0, 38.0)]
	_beam(Vector3(-36.6, 1.7, -55.4), 2.4, 3.6, 0.16); _beam(Vector3(-39.6, 1.7, -50.2), 1.6, 3.6, 0.12)
	_drops(Vector3(-36.6, 3.4, -55.4), 0.8, 34); _drops(Vector3(-39.6, 3.4, -50.2), 0.45, 18)
	# стільці
	_chairs([[Vector3(-30.4, FL, -48.9), 170.0, 0.0], [Vector3(-28.0, FL, -46.0), 40.0, 0.0], [Vector3(-31.2, FL, -45.8), 85.0, 0.0], [Vector3(-43.2, FL+0.27, -49.4), 60.0, 90.0], [Vector3(-36.2, FL, -49.3), 200.0, 0.0], [Vector3(-46.6, FL, -56.2), 190.0, 0.0], [Vector3(-38.6, FL, -45.8), 215.0, 0.0], [Vector3(-29.6, FL+0.27, -56.6), 20.0, 90.0]], clinic)
	# ключ
	key_node = _use_body(Vector3(-47.0, FL+0.86, -57.05), Vector3(0.5, 0.4, 0.5), "Взяти ключ від сховища", _take_key, clinic)
	_root = key_node
	_bx("flat", _xf(Vector3(-0.09, -0.075, 0.02), 20), Vector3(0.075, 0.006, 0.045), Color(0.5, 0.08, 0.05))
	_bx("rust", _xf(Vector3(0.05, -0.078, 0.0), 12), Vector3(0.13, 0.008, 0.012), Color(1, 0.85, 0.6))
	for i in 3: _bx("rust", _xf(Vector3(0.10+i*0.012, -0.078, 0.012+0.004*i), 12), Vector3(0.007, 0.007, 0.03), Color(1, 0.85, 0.6))
	for i in 10:
		var a := TAU*i/10.0; var b := TAU*(i+1)/10.0
		_cyl("rust", Vector3(-0.03+cos(a)*0.028, -0.077, sin(a)*0.028), Vector3(-0.03+cos(b)*0.028, -0.077, sin(b)*0.028), 0.0035, Color(1, 0.85, 0.6), 4)
	_quad("cloth", Vector3(-0.2, -0.0815, -0.13), Vector3(0.2, -0.0815, -0.15), Vector3(0.21, -0.0815, 0.14), Vector3(-0.19, -0.0815, 0.15), Vector3.UP, Color(0.62, 0.59, 0.5))
	_flush(0.0)
	key_node.scale = Vector3.ONE*1.0
	var tg := _text("СХОВИЩЕ", Vector3(-0.09, -0.071, 0.02), 0, 0.012, Color(0.9, 0.88, 0.8), 4.0); tg.rotation_degrees = Vector3(-90, 20, 0)
	_root = clinic
	var kl := _omni(Vector3(-47.0, 1.5, -56.7), Color(1.0, 0.66, 0.34), 1.5, 4.5); _clinic_lights.append(kl)
	kl.position = Vector3(-46.55, FL+1.12, -57.2)
	var lp := "res://assets/models/vintage_oil_lamp/vintage_oil_lamp.gltf"
	if ResourceLoader.exists(lp):   # хтось був тут зовсім недавно
		var lm: Node3D = G.model(lp); lm.position = Vector3(-46.55, FL+0.77, -57.25); lm.scale = Vector3.ONE*0.42; clinic.add_child(lm)
		for n in lm.find_children("*", "MeshInstance3D", true, false):
			n.visibility_range_end = 20.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if "flame" in String(n.name).to_lower():
				var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.albedo_color = Color(1.0, 0.72, 0.35); n.material_override = fm

func _chairs(list: Array, par: Node3D):
	var p := "res://assets/models/SchoolChair_01/SchoolChair_01.gltf"
	if not ResourceLoader.exists(p): return
	var src: Node3D = G.model(p); var mi: MeshInstance3D = null
	for n in src.find_children("*", "MeshInstance3D", true, false): mi = n; break
	if mi == null: src.free(); return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mi.mesh; mm.instance_count = list.size()
	for i in list.size():
		var x := _xf(list[i][0], list[i][1], 0, list[i][2]); mm.set_instance_transform(i, x)
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.visibility_range_end = 22; par.add_child(n)
	src.free()

func _use_body(p: Vector3, size: Vector3, prompt: String, fn: Callable, par: Node3D) -> Use:
	var u := Use.new(); u.collision_layer = 16; u.collision_mask = 0; u.position = p; u.fn = fn; u.set_meta("prompt", prompt)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs; u.add_child(cs); par.add_child(u)
	return u

func _take_key():
	if has_key: return
	has_key = true
	key_node.visible = false; key_node.collision_layer = 0
	_sfx("pickup", key_node.global_position)
	if G.hud and G.hud.has_method("hint"): G.hud.hint("Ключ від сховища", 3.0)
	key_taken.emit()
	if G.story and G.story.has_method("on_key"): G.story.on_key()
	else: _after_key = 1.5

# ---------- сховище ----------
const SX0 := 44.0; const SX1 := 54.0; const SZ0 := 54.0; const SZ1 := 62.0; const SH := 2.55
func _shelter_shell():
	var ds := [[57.3, 58.7, 0.0, 2.05]]
	_wall("z", SX0+0.25, 0.5, SZ0, SZ1, ds, "conc", "conc", "concrete", SH, "concw")
	_wall("z", SX1-0.2, 0.4, SZ0, SZ1, [], "conc", "conc", "concrete", SH)
	_wall("x", SZ0+0.2, 0.4, SX0+0.5, SX1-0.4, [], "conc", "conc", "concrete", SH)
	_wall("x", SZ1-0.2, 0.4, SX0+0.5, SX1-0.4, [], "conc", "conc", "concrete", SH)
	_slab("cfloor", FL, Vector3.UP, SX0, SX1, SZ0, SZ1, 1.0, false, 0.0, 0.85)
	_col(Transform3D(Basis(), Vector3(49, FL-0.2, 58)), Vector3(10, 0.4, 8), "concrete")
	_slab("concw", SH, Vector3.DOWN, SX0+0.4, SX1-0.3, SZ0+0.3, SZ1-0.3, 1.0, false, 0.0, 0.72)
	_col(Transform3D(Basis(), Vector3(49, SH+0.2, 58)), Vector3(10, 0.4, 8), "concrete")
	# ребра стелі
	for x in [46.6, 49.0, 51.4]: _bx("concw", Transform3D(Basis(), Vector3(x, SH-0.09, 58)), Vector3(0.28, 0.18, 7.2), Color(0.7, 0.7, 0.66))
	# портал і підпірні стіни
	_bx("conc", Transform3D(Basis(), Vector3(43.8, 1.55, 55.0)), Vector3(0.5, 3.1, 4.6), Color(0.72, 0.72, 0.68)); _bx("conc", Transform3D(Basis(), Vector3(43.8, 1.55, 61.0)), Vector3(0.5, 3.1, 4.6), Color(0.72, 0.72, 0.68))
	_bx("conc", Transform3D(Basis(), Vector3(43.8, 2.58, 58)), Vector3(0.5, 1.05, 1.42), Color(0.72, 0.72, 0.68))
	_col(Transform3D(Basis(), Vector3(43.8, 1.55, 55.0)), Vector3(0.5, 3.1, 4.6), "concrete"); _col(Transform3D(Basis(), Vector3(43.8, 1.55, 61.0)), Vector3(0.5, 3.1, 4.6), "concrete"); _col(Transform3D(Basis(), Vector3(43.8, 2.58, 58)), Vector3(0.5, 1.05, 1.42), "concrete")
	_bx("plinth", Transform3D(Basis(), Vector3(43.15, 2.75, 58)), Vector3(1.7, 0.22, 3.4), Color(0.75, 0.75, 0.7)); _col(Transform3D(Basis(), Vector3(43.15, 2.75, 58)), Vector3(1.7, 0.22, 3.4), "concrete")
	for s in [-1.0, 1.0]:
		_bx("conc", _xf(Vector3(41.9, 0.75, 58+s*2.0), -s*14), Vector3(3.6, 1.7, 0.3), Color(0.66, 0.66, 0.62)); _col(_xf(Vector3(41.9, 0.75, 58+s*2.0), -s*14), Vector3(3.6, 1.7, 0.3), "concrete")
	_bx("plinth", _xf(Vector3(42.3, -0.04, 58), 0, 0, 2.6), Vector3(3.2, 0.12, 3.6), Color(0.7, 0.7, 0.66)); _col(_xf(Vector3(42.3, -0.04, 58), 0, 0, 2.6), Vector3(3.2, 0.12, 3.6), "concrete")
	# рама дверей
	for s in [-1.0, 1.0]: _bx("gmetal", Transform3D(Basis(), Vector3(43.56, 1.07, 58+s*0.75)), Vector3(0.1, 2.14, 0.12), Color(0.8, 0.75, 0.65))
	_bx("gmetal", Transform3D(Basis(), Vector3(43.56, 2.11, 58)), Vector3(0.1, 0.12, 1.62), Color(0.8, 0.75, 0.65))
	_bx("flat", Transform3D(Basis(), Vector3(43.53, 2.42, 58)), Vector3(0.03, 0.34, 2.1), Color(0.60, 0.50, 0.16))
	_text("СХОВИЩЕ № 3", Vector3(43.51, 2.42, 58), -90, 0.2, Color(0.08, 0.07, 0.05), 45.0)
	# дерновий насип
	var X0 := 43.6; var X1 := 60.0; var Z0 := 49.0; var Z1 := 67.0; var nx := 14; var nz := 18
	var hgt := func(x: float, z: float) -> float:
		var dz: float = maxf(absf(z-58)-4.3, 0.0); var dx: float = maxf(x-54.2, 0.0)
		var d := sqrt(dz*dz+dx*dx)
		var y: float = 3.25*(1.0-smoothstep(0.0, 4.6, d))+_nz.get_noise_2d(x*1.4, z*1.4)*0.16
		return y-0.12*smoothstep(3.5, 5.0, d)
	var fa := PackedVector3Array()
	for i in nx:
		for j in nz:
			var p := []
			for o in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var x := lerpf(X0, X1, float(i+o[0])/nx); var z := lerpf(Z0, Z1, float(j+o[1])/nz)
				p.append(Vector3(x, hgt.call(x, z), z))
			var cs := []
			var n: Vector3 = (p[2]-p[0]).cross(p[1]-p[0]).normalized()
			if n.y < 0: n = -n
			for e in p:
				var g := 0.6+0.5*(_nz.get_noise_2d(e.x*2.5, e.z*2.5)*0.5+0.5); cs.append(Color(g, g, g*0.95))
			_mound(p, cs, hgt)
			fa.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
	var sb := StaticBody3D.new(); sb.collision_layer = 1; sb.collision_mask = 0; sb.set_meta("surf", "grass"); var cs2 := CollisionShape3D.new(); var cc := ConcavePolygonShape3D.new(); cc.backface_collision = true; cc.set_faces(fa); cs2.shape = cc; sb.add_child(cs2); shelter.add_child(sb)
	for e in [Vector3(48, 3.9, 56), Vector3(51.5, 3.8, 60)]:
		_cyl("rust", e-Vector3(0, 0.9, 0), e, 0.1, Color(0.7, 0.55, 0.45), 10); _cyl("rust", e, e+Vector3(0, 0.16, 0), 0.2, Color(0.7, 0.55, 0.45), 10, true, 0.04)

func _mound(p: Array, cs: Array, hgt: Callable):
	var q := _buf("turf"); var i0: int = q.v.size(); var s: float = _m["turf"][1]
	for j in 4:
		var e: Vector3 = p[j]
		var n := Vector3(hgt.call(e.x-0.4, e.z)-hgt.call(e.x+0.4, e.z), 0.8, hgt.call(e.x, e.z-0.4)-hgt.call(e.x, e.z+0.4)).normalized()
		q.v.append(e); q.n.append(n); q.u.append(Vector2(e.x, e.z+e.y*0.6)*s); q.c.append(cs[j])
	q.i.append_array([i0, i0+1, i0+2, i0, i0+2, i0+3])

func _bench(p: Vector3, yaw: float, L := 2.4):
	var x := _xf(p+Vector3(0, FL, 0), yaw); var c := Color(0.42, 0.34, 0.24)
	for z in [-0.12, 0.12]: _bx("wood", x*Transform3D(Basis(), Vector3(0, 0.45, z)), Vector3(L, 0.045, 0.2), c)
	for s in [-1.0, 1.0]: _bx("wood", x*Transform3D(Basis(), Vector3(s*(L*0.5-0.25), 0.22, 0)), Vector3(0.06, 0.44, 0.38), c*0.85)
	_col(x*Transform3D(Basis(), Vector3(0, 0.24, 0)), Vector3(L, 0.48, 0.45), "wood")

func _shelter_props():
	_bench(Vector3(46.6, 0, 54.75), 0); _bench(Vector3(49.3, 0, 54.75), 0)
	# полиці з консервами вздовж південної стіни
	for k in 2:
		var x := _xf(Vector3(47.0+k*1.9, FL, 61.3), 180)
		for s in [-0.85, 0.85]:
			for z in [-0.2, 0.2]: _bx("gmetal", x*Transform3D(Basis(), Vector3(s, 1.0, z)), Vector3(0.04, 2.0, 0.04), Color(0.7, 0.7, 0.65))
		for y in [0.25, 0.75, 1.25, 1.75]:
			_bx("wood", x*Transform3D(Basis(), Vector3(0, y, 0)), Vector3(1.74, 0.03, 0.46), Color(0.46, 0.38, 0.27))
			var t := -0.78
			while t < 0.75:
				var r := _rng.randf()
				if r < 0.6:
					var hh := _rng.randf_range(0.1, 0.13)
					var cc: Color = [Color(0.45, 0.42, 0.34), Color(0.38, 0.14, 0.1), Color(0.24, 0.32, 0.2), Color(0.5, 0.48, 0.44), Color(0.42, 0.34, 0.14)][_rng.randi() % 5]
					for z in [-0.1, 0.08]:
						if _rng.randf() < 0.85: _cyl("flat", x*Vector3(t, y+0.015, z), x*Vector3(t, y+0.015+hh, z), 0.05, cc, 9, true)
					t += 0.115
				elif r < 0.75:
					_cyl("flat", x*Vector3(t+0.03, y+0.015, 0), x*Vector3(t+0.03, y+0.24, 0), 0.06, Color(0.30, 0.34, 0.2), 10, true); _cyl("flat", x*Vector3(t+0.03, y+0.24, 0), x*Vector3(t+0.03, y+0.265, 0), 0.05, Color(0.5, 0.45, 0.3), 10, true)
					t += 0.17
				elif r < 0.85:
					_bx("wood", x*Transform3D(Basis(), Vector3(t+0.1, y+0.1, 0)), Vector3(0.24, 0.17, 0.3), Color(0.5, 0.44, 0.33)); t += 0.3
				else: t += 0.2
		_col(x*Transform3D(Basis(), Vector3(0, 1.0, 0)), Vector3(1.78, 2.0, 0.48), "metal")
	# розкладачка з ковдрою
	var bx := _xf(Vector3(52.6, FL, 60.1), 3)
	for s in [-1.0, 1.0]:
		_tub("flat", bx, Vector3(s*0.34, 0.4, -0.95), Vector3(s*0.34, 0.4, 0.95), 0.016, Color(0.5, 0.52, 0.5))
		for z in [-0.7, 0.0, 0.7]: _tub("flat", bx, Vector3(s*0.36, 0, z), Vector3(s*0.3, 0.4, z), 0.013, Color(0.5, 0.52, 0.5), 5)
	_bx("cloth", bx*Transform3D(Basis(), Vector3(0, 0.42, 0)), Vector3(0.66, 0.03, 1.88), Color(0.34, 0.36, 0.24))
	_bx("cloth", bx*_xf(Vector3(0.02, 0.48, 0.2), 3), Vector3(0.7, 0.08, 1.3), Color(0.28, 0.23, 0.2)); _bx("cloth", bx*_xf(Vector3(0, 0.5, -0.72), 6, 6), Vector3(0.44, 0.075, 0.28), Color(0.44, 0.42, 0.36))
	_quad("cloth", bx*Vector3(-0.42, 0.08, -0.4), bx*Vector3(-0.41, 0.12, 0.8), bx*Vector3(-0.34, 0.52, 0.84), bx*Vector3(-0.34, 0.52, -0.44), -bx.basis.x, Color(0.18, 0.15, 0.13), Color(0.28, 0.23, 0.2))
	_col(bx*Transform3D(Basis(), Vector3(0, 0.28, 0)), Vector3(0.75, 0.55, 1.95), "wood")
	# стіл з радіостанцією біля східної стіни
	_desk(Vector3(53.1, 0, 57.4), -90, 1.6)
	var t0 := FL+0.77
	_cyl("flat", Vector3(52.95, t0, 58.0), Vector3(52.95, t0+0.09, 58.0), 0.04, Color(0.56, 0.58, 0.55), 10, true)
	_bx("cloth", _xf(Vector3(52.92, t0+0.008, 57.75), -75), Vector3(0.21, 0.015, 0.29), Color(0.45, 0.38, 0.26))
	_cyl("flat", Vector3(52.9, t0+0.02, 57.68), Vector3(52.98, t0+0.02, 57.82), 0.004, Color(0.6, 0.45, 0.1), 5)
	# бідони, труби, вентиляція
	for e in [[Vector3(50.4, FL, 61.2), 0.17, 0.55], [Vector3(50.85, FL, 61.3), 0.17, 0.55]]:
		var c := Color(0.48, 0.5, 0.48)
		_cyl("flat", e[0], e[0]+Vector3(0, 0.42, 0), 0.17, c, 14); _cyl("flat", e[0]+Vector3(0, 0.42, 0), e[0]+Vector3(0, 0.5, 0), 0.17, c, 14, false, 0.1); _cyl("flat", e[0]+Vector3(0, 0.5, 0), e[0]+Vector3(0, 0.58, 0), 0.11, c*0.9, 14, true)
	for y in [2.28, 2.42]: _cyl("gmetal", Vector3(44.6, y, 54.52), Vector3(53.5, y, 54.52), 0.05 if y > 2.3 else 0.025, Color(0.8, 0.8, 0.75), 8)
	_cyl("gmetal", Vector3(51.6, 0.3, 54.6), Vector3(51.6, 2.4, 54.6), 0.09, Color(0.8, 0.8, 0.75), 10)
	_bx("gmetal", Transform3D(Basis(), Vector3(51.6, 0.95, 54.72)), Vector3(0.6, 0.75, 0.4), Color(0.85, 0.85, 0.8)); _col(Transform3D(Basis(), Vector3(51.6, 0.7, 54.7)), Vector3(0.65, 1.3, 0.45), "metal")
	for i in 12:
		var a := TAU*i/12.0; var b := TAU*(i+1)/12.0
		_cyl("flat", Vector3(51.6+cos(a)*0.2, 1.0+sin(a)*0.2, 54.97), Vector3(51.6+cos(b)*0.2, 1.0+sin(b)*0.2, 54.97), 0.013, Color(0.4, 0.1, 0.07), 5)
	_cyl("flat", Vector3(51.4, 1.0, 54.97), Vector3(51.8, 1.0, 54.97), 0.01, Color(0.4, 0.1, 0.07), 5)
	_text("ФВУ-1", Vector3(51.6, 1.24, 54.925), 0, 0.055, Color(0.75, 0.74, 0.66), 8.0)
	# ковдра на мотузці відгороджує розкладачку
	_cyl("flat", Vector3(51.3, 2.05, 61.6), Vector3(53.6, 2.1, 58.75), 0.005, Color(0.5, 0.48, 0.42), 3)
	for i in 9:
		var a0 := Vector3(51.35, 2.05, 61.5).lerp(Vector3(53.5, 2.1, 58.85), i/9.0*0.42); var a1 := Vector3(51.35, 2.05, 61.5).lerp(Vector3(53.5, 2.1, 58.85), (i+1)/9.0*0.42)
		var w0 := Vector3(0.06, 0, 0.05)*(1 if i % 2 else -1); var g0 := 0.17+0.06*(i % 2)
		_quad("cloth", a0+w0-Vector3(0, 1.5, 0), a1-w0-Vector3(0, 1.52, 0), a1-w0*0.4, a0+w0*0.4, Vector3(-0.8, 0, -0.6), Color(g0*1.4, g0*1.25, g0*1.1), Color(g0*1.9, g0*1.7, g0*1.45))
	for e in [Vector3(51.4, 0, 56.0), Vector3(46.6, 0, 60.0)]:
		_bx("concw", Transform3D(Basis(), e+Vector3(0, SH*0.5, 0)), Vector3(0.32, SH, 0.32), Color(0.72, 0.72, 0.68)); _col(Transform3D(Basis(), e+Vector3(0, SH*0.5, 0)), Vector3(0.32, SH, 0.32), "concrete")
	_debris(44.8, 53.4, 54.6, 61.4, 24)
	# насічки днів на стіні
	for i in 38:
		var g := i/5; var r := i % 5
		var p := Vector3(53.595, 1.72-(g/4)*0.17, 59.1+(g % 4)*0.2+r*0.028)
		if r == 4: _bx("flat", _xf(p+Vector3(0, 0, -0.055), 0, 62), Vector3(0.004, 0.17, 0.007), Color(0.75, 0.74, 0.68))
		else: _bx("flat", Transform3D(Basis(), p), Vector3(0.004, 0.11, 0.007), Color(0.75, 0.74, 0.68))
	# плакат ЦО на північній стіні
	var P := Transform3D(Basis(), Vector3(48.0, 1.62, 54.415))
	_bx("cloth", P, Vector3(0.92, 1.18, 0.012), Color(0.66, 0.60, 0.45))
	_bx("flat", P*Transform3D(Basis(), Vector3(0, 0.45, 0.008)), Vector3(0.86, 0.2, 0.006), Color(0.44, 0.09, 0.06))
	var o := Vector3(0, 0.05, 0.012)   # будинок під хвилею, люди сходами вниз
	_bx("flat", P*Transform3D(Basis(), o+Vector3(0, -0.02, 0)), Vector3(0.8, 0.52, 0.002), Color(0.48, 0.52, 0.42))
	_bx("flat", P*Transform3D(Basis(), o+Vector3(0, -0.19, 0.002)), Vector3(0.8, 0.18, 0.002), Color(0.24, 0.2, 0.15))
	_bx("flat", P*Transform3D(Basis(), o+Vector3(-0.22, 0.0, 0.002)), Vector3(0.2, 0.22, 0.002), Color(0.22, 0.25, 0.24))
	for i in 6: _bx("flat", P*Transform3D(Basis(), o+Vector3(-0.28+(i % 3)*0.06, 0.05-(i/3)*0.08, 0.004)), Vector3(0.03, 0.04, 0.002), Color(0.7, 0.62, 0.35))
	_bx("flat", P*Transform3D(Basis(), o+Vector3(0.2, -0.2, 0.004)), Vector3(0.3, 0.12, 0.002), Color(0.62, 0.58, 0.45))
	for i in 4:
		var h := o+Vector3(0.0+i*0.075, -0.06-i*0.035, 0.005)
		_bx("flat", P*Transform3D(Basis(), h), Vector3(0.028, 0.08, 0.002), Color(0.1, 0.1, 0.1)); _bx("flat", P*Transform3D(Basis(), h+Vector3(0, 0.056, 0)), Vector3(0.022, 0.026, 0.002), Color(0.1, 0.1, 0.1))
	for i in 3: _bx("flat", P*_xf(o+Vector3(0.05+i*0.09, 0.17, 0.004), 0, 0, 35), Vector3(0.16, 0.014, 0.002), Color(0.72, 0.68, 0.32))
	_text("ЦИВІЛЬНА ОБОРОНА", P*Vector3(0, 0.47, 0.014), 0, 0.062, Color(0.86, 0.8, 0.62), 12.0)
	_text("вода біжить угору — біжи вниз", P*Vector3(0, 0.39, 0.014), 0, 0.034, Color(0.86, 0.8, 0.62), 8.0)
	_text("1. Почув сирену — кинь речі.\n2. Зачини гермодвері.\n3. Чекай тиші. Не виходь на голос.", P*Vector3(0, -0.42, 0.012), 0, 0.036, Color(0.1, 0.08, 0.06), 8.0)

func _photo() -> ImageTexture:
	var im := Image.create(96, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 96:
			var v := 0.62-0.22*y/128.0+_nz.get_noise_2d(x*0.5, y*0.5)*0.12
			var hz := 74.0+4.0*sin(x*0.12)
			if y > hz: v = 0.33+_nz.get_noise_2d(x*2.0, y*2.0)*0.08
			for f in [[38.0, 50.0, 7.0, 0.62], [58.0, 41.0, 7.5, 0.55]]:   # двоє: сестра й брат
				var d := Vector2(x-f[0], y-f[1])
				if d.length() < f[2]: v = f[3]+0.08*(-d.x/f[2])
				if (d-Vector2(0, -2.5)).length() < f[2]+1.0 and d.y < -1.5: v = 0.14
				if f[0] < 50 and absf(absf(d.x)-6.5) < 2.2 and d.y > -2 and d.y < 14: v = 0.15
				if d.y > f[2] and absf(d.x) < 7.0+minf(d.y-f[2], 6.0)*0.8 and d.y < 70: v = 0.42 if f[0] < 50 else 0.2
			if x < 5 or x > 90 or y < 5 or y > 116: v = 0.78
			im.set_pixel(x, y, Color(v*1.0, v*0.88, v*0.68))
	return ImageTexture.create_from_image(im)

func _shelter_live():
	_probe(Vector3(49.0, 1.3, 58), Vector3(9.2, 2.7, 7.3), Color(0.50, 0.44, 0.36), 0.5)
	# радіостанція
	var rp := "res://assets/people_creatures_props/army_radio.glb"
	if ResourceLoader.exists(rp):
		radio_node = G.model(rp); radio_node.scale = Vector3.ONE*0.018
		var hold := Node3D.new(); hold.position = Vector3(53.15, FL+0.77, 57.05); hold.rotation_degrees.y = -90; shelter.add_child(hold); hold.add_child(radio_node); radio_node = hold
		for n in hold.find_children("*", "MeshInstance3D", true, false): n.visibility_range_end = 25.0
	# фото на стіні над столом
	var q := QuadMesh.new(); q.size = Vector2(0.15, 0.2)
	var m := StandardMaterial3D.new(); m.albedo_texture = _photo(); m.roughness = 0.5; q.material = m
	var ph := MeshInstance3D.new(); ph.mesh = q; ph.position = Vector3(53.59, 1.55, 57.95); ph.rotation_degrees = Vector3(0, -90, -4); ph.visibility_range_end = 15; shelter.add_child(ph)
	_use_body(ph.position-Vector3(0.05, 0, 0), Vector3(0.15, 0.35, 0.35), "Роздивитися фото", func():
		if G.hud and G.hud.has_method("hint"): G.hud.hint("На звороті: «Орися й Тиміш. Мокрий Кут, літо». Чорнило ще не вицвіло.", 5.0), shelter)
	_chairs([[Vector3(52.2, FL, 57.2), 80.0, 0.0]], shelter)
	var cr := "res://assets/models/wooden_crate_01/wooden_crate_01.gltf"
	if ResourceLoader.exists(cr):
		for e in [[Vector3(52.9, FL, 55.1), 12.0], [Vector3(52.95, FL+0.34, 55.05), -9.0], [Vector3(45.0, FL, 60.9), 84.0]]:
			var c: Node3D = G.model(cr); c.position = e[0]; c.rotation_degrees.y = e[1]; shelter.add_child(c)
			for n in c.find_children("*", "MeshInstance3D", true, false): n.visibility_range_end = 20.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# лампа на дроті
	_lamp_piv = Node3D.new(); _lamp_piv.position = Vector3(49.0, SH-0.18, 57.9); shelter.add_child(_lamp_piv)
	_root = _lamp_piv
	_cyl("flat", Vector3.ZERO, Vector3(0, -0.42, 0), 0.006, Color(0.08, 0.08, 0.08), 4); _cyl("gmetal", Vector3(0, -0.4, 0), Vector3(0, -0.5, 0), 0.04, Color.WHITE, 12, false, 0.17); _cyl("flat", Vector3(0, -0.38, 0), Vector3(0, -0.47, 0), 0.025, Color(0.1, 0.1, 0.1), 8)
	(_m["gmetal"][0] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_flush(0.0)
	var bulb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.035; sm.height = 0.08; sm.radial_segments = 12; sm.rings = 6; bulb.mesh = sm; bulb.position = Vector3(0, -0.51, 0)
	_lamp_mat = StandardMaterial3D.new(); _lamp_mat.albedo_color = Color(1, 0.8, 0.5); _lamp_mat.emission_enabled = true; _lamp_mat.emission = Color(1.0, 0.72, 0.38); _lamp_mat.emission_energy_multiplier = 4.0
	bulb.material_override = _lamp_mat; bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _lamp_piv.add_child(bulb)
	_lamp_light = _omni(Vector3(0, -0.56, 0), Color(1.0, 0.78, 0.52), 3.0, 9.0)
	_root = shelter
	var rl := _omni(Vector3(52.8, 1.35, 57.1), Color(0.95, 0.55, 0.25), 0.45, 1.8); _shelter_lights = [_lamp_light, rl]
	_door_light = _omni(Vector3(42.75, 2.45, 58), Color(1.0, 0.16, 0.07), 3.2, 9.0)
	var bb := MeshInstance3D.new(); bb.mesh = sm; _red_mat = _lamp_mat.duplicate(); _red_mat.albedo_color = Color(1, 0.1, 0.05); _red_mat.emission = Color(1.0, 0.10, 0.04); bb.material_override = _red_mat; bb.position = Vector3(42.75, 2.56, 58); bb.scale = Vector3(2.6, 2.2, 2.6); shelter.add_child(bb); _door_bulb = bb
	# пил зі стелі
	_dust = _dust_sys(Vector3(49, SH-0.12, 58), Vector3(4.2, 0.02, 3.3), 170, 2.2, Vector2(0.012, 0.05), 0.5, -1.6)
	_dust_ring = _dust_sys(Vector3(49, SH-0.3, 58), Vector3(4.0, 0.1, 3.0), 26, 3.5, Vector2(0.5, 1.2), 0.10, -0.25)
	_make_door()

func _dust_sys(p: Vector3, ext: Vector3, n: int, life: float, sz: Vector2, a: float, gr: float) -> GPUParticles3D:
	var g := GPUParticles3D.new(); g.amount = n; g.lifetime = life; g.one_shot = true; g.explosiveness = 0.75; g.emitting = false; g.position = p
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = ext
	pm.direction = Vector3.DOWN; pm.spread = 25.0; pm.initial_velocity_min = 0.1; pm.initial_velocity_max = 0.6; pm.gravity = Vector3(0, gr, 0)
	pm.scale_min = sz.x; pm.scale_max = sz.y; pm.damping_min = 0.1; pm.damping_max = 0.4
	var gt := GradientTexture1D.new(); var gd := Gradient.new(); gd.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); gd.offsets = PackedFloat32Array([0, 0.15, 1]); gt.gradient = gd; pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2.ONE
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32: im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0-Vector2(x-15.5, y-15.5).length()/15.5, 0, 1), 1.4)))
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(im); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.albedo_color = Color(0.55, 0.46, 0.34, a); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; q.material = m
	g.draw_pass_1 = q; g.visibility_aabb = AABB(Vector3(-5, -3, -4), Vector3(10, 4, 8)); shelter.add_child(g)
	return g

func _make_door():
	_door_piv = Node3D.new(); _door_piv.name = "Hinge"; _door_piv.position = Vector3(43.44, 0, 58.78); shelter.add_child(_door_piv)
	var body := AnimatableBody3D.new(); body.sync_to_physics = false; body.collision_layer = 1; body.collision_mask = 0; body.set_meta("surf", "metal"); _door_piv.add_child(body)
	_door_col = CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.14, 2.06, 1.56); _door_col.shape = bs; _door_col.position = Vector3(0, 1.11, -0.78); body.add_child(_door_col)
	_root = body
	var c := Color(0.85, 0.85, 0.78)
	_bx("gmetal", Transform3D(Basis(), Vector3(0, 1.11, -0.78)), Vector3(0.12, 2.06, 1.56), c)
	for s in [-1.0, 1.0]:
		for z in [-0.12, -0.78, -1.44]: _bx("gmetal", Transform3D(Basis(), Vector3(s*0.075, 1.11, z)), Vector3(0.04, 2.0, 0.09), c*0.8)
		for y in [0.16, 0.75, 1.5, 2.06]: _bx("gmetal", Transform3D(Basis(), Vector3(s*0.075, y, -0.78)), Vector3(0.036, 0.09, 1.5), c*0.8)
		for y in [0.35, 1.15, 1.85]: _bx("rust", Transform3D(Basis(), Vector3(s*0.09, y, -1.42)), Vector3(0.06, 0.07, 0.2), Color(0.8, 0.65, 0.5))
	for y in [0.4, 1.8]: _cyl("rust", Vector3(0, y-0.12, 0.03), Vector3(0, y+0.12, 0.03), 0.05, Color(0.8, 0.65, 0.5), 10, true)
	_flush(0.0)
	_text("3", Vector3(-0.105, 1.78, -0.42), -90, 0.22, Color(0.72, 0.68, 0.5), 25.0)
	_wheel = Node3D.new(); _wheel.position = Vector3(0, 1.13, -0.78); body.add_child(_wheel); _root = _wheel
	for s in [-1.0, 1.0]:
		var x: float = s*0.2
		for i in 14:
			var a := TAU*i/14.0; var b := TAU*(i+1)/14.0
			_cyl("rust", Vector3(x, cos(a)*0.2, sin(a)*0.2), Vector3(x, cos(b)*0.2, sin(b)*0.2), 0.015, Color(0.75, 0.6, 0.48), 6)
		for i in 3:
			var a := PI*i/3.0; _cyl("rust", Vector3(x, cos(a)*0.2, sin(a)*0.2), Vector3(x, -cos(a)*0.2, -sin(a)*0.2), 0.011, Color(0.75, 0.6, 0.48), 5)
	_cyl("rust", Vector3(-0.21, 0, 0), Vector3(0.21, 0, 0), 0.025, Color(0.75, 0.6, 0.48), 8, true)
	_flush(0.0)
	_root = shelter
	door_shelter = _use_body(Vector3(0, 1.1, -0.78), Vector3(0.45, 1.9, 1.4), "", _use_door, _door_piv)

func _use_door():
	if _door_k < 1.0: return
	if door_closed:
		if not has_key:
			_sfx("door_metal", _door_piv.global_position, -8.0, 1.4)
			if G.hud and G.hud.has_method("hint"): G.hud.hint("Замкнено. Гермодвері, ключа немає", 3.0)
			return
		open_door()
	else: close_door()

func open_door(): _swing(false)
func close_door(): _swing(true)

func _swing(closed: bool):
	if door_closed == closed and _door_k >= 1.0: return
	door_closed = closed; _door_from = _door_ang; _door_to = 0.0 if closed else 112.0; _door_k = 0.0
	_sfx("creak%d" % (randi() % 3+1), _door_piv.global_position, 2.0, 0.8)
	if not closed: _sfx("door_metal", _door_piv.global_position, 0.0, 0.85); shelter_opened.emit()
	_prompt()

func _set_door(open: bool, _now := true):
	door_closed = not open; _door_ang = 112.0 if open else 0.0; _door_from = _door_ang; _door_to = _door_ang; _door_k = 1.0
	if _door_piv: _door_piv.rotation_degrees.y = _door_ang
	if _wheel: _wheel.rotation.x = 0.0 if not open else 2.4
	_prompt()

func _prompt():
	if door_shelter: door_shelter.set_meta("prompt", ("Відчинити гермодвері" if has_key else "Гермодвері") if door_closed else "Зачинити гермодвері")

func is_inside(p: Vector3) -> bool:
	return p.x > SX0+0.1 and p.x < SX1 and p.z > SZ0 and p.z < SZ1 and p.y < SH+0.3 and p.y > -1.0

func in_clinic(p: Vector3) -> bool:
	return p.x > CX0 and p.x < CX1 and p.z > CZ0 and p.z < CZ1 and p.y < H+0.2

func quake(a := 1.0):
	# можна викликати й щокадру (буря): сильні поштовхи самі рознесені в часі
	if not _dust or a < 0.08: return
	var now := G.t
	if now < _next_burst and now > _next_burst-10.0: return
	_next_burst = now+lerpf(2.4, 0.9, clampf(a, 0.0, 1.0))*randf_range(0.7, 1.2)
	_sway_v += Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()*a*2.6
	_dust.amount_ratio = clampf(0.35+a*0.65, 0.1, 1.0); _dust.restart(); _dust_ring.restart()
	_flick_lamp = maxf(_flick_lamp, 0.25+a*0.5)
	_sfx("creak%d" % (randi() % 3+1), _lamp_piv.global_position+Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), -4.0+a*4.0, 0.6)
	if G.game and G.game.has_method("shake") and G.player and is_inside(G.player.global_position): G.game.shake(0.5*a)

var _flick_lamp := 0.0
var _door_light: OmniLight3D
var _red_mat: StandardMaterial3D
var _door_bulb: Node3D
var _next_burst := 0.0

func _sfx(n: String, p = null, db := 0.0, pitch := 1.0):
	if G.sfx and G.sfx.has_method("play"): G.sfx.play(n, p, db, pitch)

# ---------- моменти ----------
func enter(m: int, jumped: bool):
	_after_key = -1.0; _shut_t = -1.0; _quake_t = 2.5
	_sway = Vector2.ZERO; _sway_v = Vector2(0.15, 0.1)
	if m <= 4:
		has_key = false
		_set_door(false)
	elif m == 5:
		has_key = true; _set_door(true)
	elif m == 6:
		has_key = true
		if jumped: _set_door(false)
	key_node.visible = not has_key; key_node.collision_layer = 0 if has_key else 16
	var on: bool = m == 4 or m == 5
	for l in _clinic_lights: l.visible = on
	for l in _shelter_lights: l.visible = m >= 5
	if _door_light: _door_light.visible = m == 5; _door_bulb.visible = m == 5
	if G.sfx and G.sfx.has_method("loop_at"):
		if _buzz and is_instance_valid(_buzz) and G.sfx.has_method("stop_loop"): G.sfx.stop_loop(_buzz)
		_buzz = null
		if m == 4: _buzz = G.sfx.loop_at("lamp_buzz", _flick, -14.0)
	_prompt()

func _process(d):
	if _door_piv == null: return
	if _door_k < 1.0:
		_door_k = minf(_door_k+d/DOOR_T, 1.0)
		var k := _door_k; var e := k*k*(3.0-2.0*k)
		if door_closed: e = pow(k, 1.7)
		_door_ang = lerpf(_door_from, _door_to, e)
		_door_piv.rotation_degrees.y = _door_ang
		_wheel.rotation.x = (1.0-k)*2.4 if door_closed else k*2.4
		if _door_k >= 1.0 and door_closed:
			_sfx("door_metal", _door_piv.global_position, 4.0, 0.8); quake(0.5); shelter_shut.emit()
	var m: int = G.moment
	var pp := Vector3.ZERO
	if G.player: pp = G.player.global_position
	if m == 4 or m == 5: _clinic_tick(d, m, pp)
	if m >= 5: _shelter_tick(d, m, pp)

func _clinic_tick(d: float, m: int, pp: Vector3):
	_flick_t -= d
	if _flick_t <= 0.0:
		_flick_on = not _flick_on
		_flick_t = randf_range(0.03, 0.12) if not _flick_on or randf() < 0.6 else randf_range(0.8, 4.0)
		if not _flick_on and randf() < 0.12: _flick_t = randf_range(0.7, 1.8)
	var e := (1.0+0.08*sin(G.t*61.0)) if _flick_on else 0.04
	_flick.light_energy = 1.7*e; _flick_mat.emission_energy_multiplier = 2.2*e
	if G.player and in_clinic(pp):
		_drip_t -= d
		if _drip_t <= 0.0:
			_drip_t = randf_range(0.5, 2.2); var h: Vector3 = _holes[randi() % 2]
			_sfx("drip%d" % (randi() % 3+1), Vector3(h.x, 0.2, h.z), -6.0, randf_range(0.85, 1.15))
		_creak_t -= d
		if _creak_t <= 0.0 and m == 4:
			_creak_t = randf_range(9.0, 20.0); _sfx("creak%d" % (randi() % 3+1), beast_points[randi() % beast_points.size()]+Vector3(0, 2, 0), -14.0, 0.8)
	if _after_key >= 0.0 and m == 4:
		_after_key = maxf(_after_key-d, 0.0)
		if _after_key == 0.0 and G.player and not in_clinic(pp):
			_after_key = -1.0
			if G.game: G.game.begin(5)

func _shelter_tick(d: float, m: int, pp: Vector3):
	var ins: bool = G.player != null and is_inside(pp)
	if m == 5:
		if _door_light:      # тривожна лампа над входом
			var pu := pow(0.5+0.5*sin(G.t*5.2), 2.0); _door_light.light_energy = (0.7+4.6*pu)*(1.0 if not ins else (0.0 if door_closed and _door_k >= 1.0 else 0.4)); _red_mat.emission_energy_multiplier = 1.0+7.0*pu
		if ins and pp.x > SX0+1.5 and not door_closed and _door_k >= 1.0:
			_shut_t = 0.35 if _shut_t < 0.0 else _shut_t-d
			if _shut_t <= 0.0: close_door(); _shut_t = -1.0
		if door_closed and ins:
			_quake_t -= d
			if _quake_t <= 0.0: _quake_t = randf_range(2.2, 4.5); quake(randf_range(0.5, 1.0))
	# маятник лампи
	_sway_v += (-_sway*19.0-_sway_v*0.35)*d; _sway += _sway_v*d
	if m == 5: _sway_v += Vector2(sin(G.t*4.3), cos(G.t*3.7))*0.5*d
	_sway = _sway.limit_length(0.6)
	_lamp_piv.rotation = Vector3(_sway.x, 0, _sway.y)
	_flick_lamp = maxf(_flick_lamp-d, 0.0)
	var e := 1.0+0.03*sin(G.t*37.0)
	if _flick_lamp > 0.0 and sin(G.t*47.0)+sin(G.t*31.0) > 0.5: e = 0.25
	_lamp_light.light_energy = 4.4*e; _lamp_mat.emission_energy_multiplier = 4.0*e


